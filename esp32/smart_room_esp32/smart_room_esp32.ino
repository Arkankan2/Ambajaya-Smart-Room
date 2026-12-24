/*
 * Ambajaya SmartRoom - ESP32 DevKit V1 (Zero External Library)
 * Menggunakan library bawaan ESP32 Arduino Core:
 *   - WiFi.h
 *   - WiFiClientSecure.h
 *   - HTTPClient.h
 *
 * Sinkron dengan Firebase Realtime Database (REST API):
 *   /smart_room/sensors  -> temperature, humidity, ir_detected, ldr_value, last_update
 *   /smart_room/control  -> buzzer, led, mode ("automatic" | "manual")
 *   /smart_room/settings -> temperature_limit, humidity_limit, ldr_limit (dibaca aplikasi Flutter)
 *
 * Konfigurasi Pin ESP32:
 *   - FC-51 OUT      : GPIO 27
 *   - DHT11 DATA     : GPIO 4
 *   - LDR AO         : GPIO 34
 *   - Passive Buzzer : GPIO 26
 *   - LED Kecil      : GPIO 25
 */

#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <math.h>

// ==================== KONFIGURASI WIFI & FIREBASE ====================
const char* WIFI_SSID = "Tusk";
const char* WIFI_PASSWORD = "Kaine234";
const String FIREBASE_HOST = "https://smartroom-4d050-default-rtdb.asia-southeast1.firebasedatabase.app";
// Opsional: isi jika Rules Firebase memakai auth token/secret; biarkan "" jika rules .read/.write = true
const String FIREBASE_AUTH = "";

// ==================== KONFIGURASI PIN ESP32 ====================
const uint8_t PIN_FC51 = 27;
const uint8_t PIN_DHT11 = 4;
const uint8_t PIN_LDR = 34;
const uint8_t PIN_BUZZER = 26;
const uint8_t PIN_LED = 25;

WiFiClientSecure apiSecureClient;
HTTPClient apiHttp;
WiFiClientSecure streamClient;
SemaphoreHandle_t stateMutex = nullptr;

// Status kontrol (sinkron dengan Firebase)
String currentMode = "automatic";
bool remoteBuzzer = false;
bool remoteLed = false;
bool autoBuzzerTarget = false;
bool hasInitialControlSync = false;

// Snapshot sensor terbaru dari loop() (Core 1) ke firebaseTask (Core 0)
float sharedTemp = NAN;
float sharedHum = NAN;
bool sharedIrDetected = false;
int sharedLdrValue = 0;
uint32_t sensorSampleVersion = 0;

// Cache pembacaan valid & tracking delta unggah
float lastValidTemp = NAN;
float lastValidHum = NAN;
bool lastIrDetected = false;
int lastLdrValue = 0;

float lastSentTemp = NAN;
float lastSentHum = NAN;
int lastSentLdr = -1;
bool lastSentIr = false;
bool hasInitialUpload = false;

unsigned long lastDhtSampleMs = 0;
unsigned long lastFastSensorSampleMs = 0;
unsigned long lastControlFallbackPollMs = 0;
unsigned long lastAutoControlSyncAttemptMs = 0;
unsigned long lastSensorUploadMs = 0;
unsigned long lastWifiRetryMs = 0;

const unsigned long DHT_SAMPLE_INTERVAL_MS = 2000;
const unsigned long FAST_SENSOR_INTERVAL_MS = 200;
const unsigned long CONTROL_FALLBACK_POLL_MS = 1000;
const unsigned long CONTROL_SYNC_RETRY_MS = 1500;
const unsigned long SENSOR_HEARTBEAT_MS = 8000; // Di bawah threshold offline 15 detik
const unsigned long WIFI_CONNECT_TIMEOUT_MS = 12000;
const unsigned long WIFI_RETRY_INTERVAL_MS = 5000;
const unsigned long SSE_RETRY_INTERVAL_MS = 2000;
const unsigned long SSE_ACTIVITY_TIMEOUT_MS = 45000;

// Pola bunyi buzzer terjeda-jeda (non-blocking)
const unsigned int BUZZER_FREQ_HZ = 2000;
const unsigned long BUZZER_ON_MS = 250;
const unsigned long BUZZER_OFF_MS = 250;

bool buzzerLogicalEnabled = false;
bool activeBuzzerTone = false;
unsigned long buzzerPatternStartMs = 0;

// State parser SSE (Server-Sent Events) Firebase RTDB
enum SseChunkState {
  CHUNK_READ_SIZE,
  CHUNK_READ_DATA,
  CHUNK_READ_TRAILER_CR,
  CHUNK_READ_TRAILER_LF
};

bool sseConnected = false;
bool sseAttemptedOnce = false;
bool sseChunked = false;
SseChunkState sseChunkState = CHUNK_READ_SIZE;
long sseChunkRemaining = 0;
String sseChunkSizeLine;
String sseLine;
String sseEventName;
String sseData;
unsigned long lastSseConnectAttemptMs = 0;
unsigned long lastSseActivityMs = 0;

// ==================== KONTROL PASSIVE BUZZER (POLA TERJEDA) ====================
void setBuzzerToneHardware(bool active) {
  if (activeBuzzerTone == active) return;
  activeBuzzerTone = active;
  if (active) {
    tone(PIN_BUZZER, BUZZER_FREQ_HZ);
  } else {
    noTone(PIN_BUZZER);
  }
}

void updatePassiveBuzzerPattern(bool enabled, unsigned long now) {
  if (!enabled) {
    buzzerLogicalEnabled = false;
    setBuzzerToneHardware(false);
    return;
  }

  if (!buzzerLogicalEnabled) {
    buzzerLogicalEnabled = true;
    buzzerPatternStartMs = now;
  }

  const unsigned long cycleMs = BUZZER_ON_MS + BUZZER_OFF_MS;
  unsigned long phaseMs = (now - buzzerPatternStartMs) % cycleMs;
  bool shouldSoundNow = (phaseMs < BUZZER_ON_MS);
  setBuzzerToneHardware(shouldSoundNow);
}

// ==================== PEMBACAAN DHT11 TANPA LIBRARY EKSTERNAL ====================
bool waitDhtState(uint8_t pin, int targetState, unsigned long timeoutUs) {
  unsigned long start = micros();
  while (digitalRead(pin) != targetState) {
    if (micros() - start > timeoutUs) return false;
  }
  return true;
}

bool readDht11(uint8_t pin, float& outTemp, float& outHum) {
  uint8_t data[5] = {0, 0, 0, 0, 0};

  // Sinyal start ke DHT11 (>= 18ms LOW)
  pinMode(pin, OUTPUT);
  digitalWrite(pin, LOW);
  delay(20);
  digitalWrite(pin, HIGH);
  delayMicroseconds(30);
  pinMode(pin, INPUT_PULLUP);

  // Fase respons sensor (~80us LOW + ~80us HIGH)
  if (!waitDhtState(pin, LOW, 120)) return false;
  if (!waitDhtState(pin, HIGH, 120)) return false;
  if (!waitDhtState(pin, LOW, 120)) return false;

  // Baca 40 bit data (5 byte) dengan timing kritis
  noInterrupts();
  for (int i = 0; i < 40; i++) {
    if (!waitDhtState(pin, HIGH, 100)) {
      interrupts();
      return false;
    }
    unsigned long highStart = micros();
    if (!waitDhtState(pin, LOW, 120)) {
      interrupts();
      return false;
    }
    unsigned long highDuration = micros() - highStart;
    data[i / 8] <<= 1;
    if (highDuration > 40) {
      data[i / 8] |= 1;
    }
  }
  interrupts();

  uint8_t checksum = (data[0] + data[1] + data[2] + data[3]) & 0xFF;
  if (data[4] != checksum) return false;

  outHum = data[0] + (data[1] * 0.1f);
  outTemp = data[2] + (data[3] * 0.1f);
  return true;
}

// ==================== PEMBACAAN LDR (RATA-RATA 8 SAMPEL) ====================
int readAveragedLdr() {
  long total = 0;
  const int samples = 8;
  for (int i = 0; i < samples; i++) {
    total += analogRead(PIN_LDR);
  }
  return (int)(total / samples);
}

// ==================== HELPER PARSING JSON RINGAN ====================
int findJsonValueStart(const String& json, const String& key) {
  String pattern = "\"" + key + "\"";
  int searchFrom = 0;
  while (searchFrom < (int)json.length()) {
    int keyIdx = json.indexOf(pattern, searchFrom);
    if (keyIdx < 0) return -1;

    int afterKey = keyIdx + pattern.length();
    while (afterKey < (int)json.length() &&
           (json[afterKey] == ' ' || json[afterKey] == '\t' ||
            json[afterKey] == '\n' || json[afterKey] == '\r')) {
      afterKey++;
    }
    if (afterKey < (int)json.length() && json[afterKey] == ':') {
      int idx = afterKey + 1;
      while (idx < (int)json.length() &&
             (json[idx] == ' ' || json[idx] == '\t' ||
              json[idx] == '\n' || json[idx] == '\r')) {
        idx++;
      }
      return idx;
    }
    searchFrom = keyIdx + pattern.length();
  }
  return -1;
}

bool extractJsonBool(const String& json, const String& key, bool& outVal) {
  int idx = findJsonValueStart(json, key);
  if (idx < 0) return false;
  if (json.startsWith("true", idx)) {
    outVal = true;
    return true;
  }
  if (json.startsWith("false", idx)) {
    outVal = false;
    return true;
  }
  return false;
}

bool extractJsonString(const String& json, const String& key, String& outVal) {
  int idx = findJsonValueStart(json, key);
  if (idx < 0 || idx >= (int)json.length() || json[idx] != '"') return false;
  outVal = "";
  for (int i = idx + 1; i < (int)json.length(); i++) {
    char c = json[i];
    if (c == '\\' && i + 1 < (int)json.length()) {
      outVal += json[++i];
      continue;
    }
    if (c == '"') {
      return true;
    }
    outVal += c;
  }
  return false;
}

bool extractJsonFloat(const String& json, const String& key, float& outVal) {
  int idx = findJsonValueStart(json, key);
  if (idx < 0) return false;
  int endIdx = idx;
  while (endIdx < (int)json.length()) {
    char c = json[endIdx];
    if ((c >= '0' && c <= '9') || c == '.' || c == '-') {
      endIdx++;
    } else {
      break;
    }
  }
  if (endIdx == idx) return false;
  outVal = json.substring(idx, endIdx).toFloat();
  return true;
}

bool extractJsonInt(const String& json, const String& key, int& outVal) {
  float tmp = 0;
  if (!extractJsonFloat(json, key, tmp)) return false;
  outVal = (int)roundf(tmp);
  return true;
}

// ==================== HELPER FIREBASE REST API & STREAMING (SSE) ====================
String extractFirebaseHostname() {
  String host = FIREBASE_HOST;
  if (host.startsWith("https://")) {
    host = host.substring(8);
  } else if (host.startsWith("http://")) {
    host = host.substring(7);
  }
  int slashIdx = host.indexOf('/');
  if (slashIdx >= 0) {
    host = host.substring(0, slashIdx);
  }
  return host;
}

String buildFirebasePathWithAuth(const String& path) {
  String fullPath = path + ".json";
  if (FIREBASE_AUTH.length() > 0) {
    fullPath += "?auth=" + FIREBASE_AUTH;
  }
  return fullPath;
}

String buildFirebaseUrl(const String& path) {
  return FIREBASE_HOST + buildFirebasePathWithAuth(path);
}

void applyControlUpdate(
  bool hasMode,
  const String& modeVal,
  bool hasBuzzer,
  bool buzzerVal,
  bool hasLed,
  bool ledVal
) {
  if (!hasMode && !hasBuzzer && !hasLed) return;
  if (stateMutex != nullptr) xSemaphoreTake(stateMutex, portMAX_DELAY);
  if (hasMode) currentMode = modeVal;
  if (hasBuzzer) remoteBuzzer = buzzerVal;
  if (hasLed) remoteLed = ledVal;
  String modeNow = currentMode;
  bool buzzerNow = remoteBuzzer;
  bool ledNow = remoteLed;
  if (stateMutex != nullptr) xSemaphoreGive(stateMutex);
  Serial.println(
    "Control update -> mode: " + modeNow +
    ", buzzer: " + String(buzzerNow ? "true" : "false") +
    ", led: " + String(ledNow ? "true" : "false")
  );
}

bool firebaseGet(const String& path, String& outBody) {
  String url = buildFirebaseUrl(path);
  for (int attempt = 0; attempt < 2; attempt++) {
    apiHttp.setTimeout(4000);
    if (!apiHttp.begin(apiSecureClient, url)) {
      apiSecureClient.stop();
      continue;
    }
    int code = apiHttp.GET();
    if (code == HTTP_CODE_OK) {
      outBody = apiHttp.getString();
      apiHttp.end();
      return true;
    }
    apiHttp.end();
    if (code >= 0) {
      return false;
    }
    apiSecureClient.stop();
  }
  return false;
}

bool firebasePatch(const String& path, const String& jsonPayload) {
  String url = buildFirebaseUrl(path);
  for (int attempt = 0; attempt < 2; attempt++) {
    apiHttp.setTimeout(4000);
    if (!apiHttp.begin(apiSecureClient, url)) {
      apiSecureClient.stop();
      continue;
    }
    apiHttp.addHeader("Content-Type", "application/json");
    int code = apiHttp.PATCH(jsonPayload);
    apiHttp.end();
    if (code >= 200 && code < 300) {
      return true;
    }
    if (code >= 0) {
      return false;
    }
    apiSecureClient.stop();
  }
  return false;
}

bool syncControlFromFirebase() {
  String body;
  if (!firebaseGet("/smart_room/control", body)) return false;
  String parsedMode;
  bool parsedBuzzer = false;
  bool parsedLed = false;
  bool hasMode = extractJsonString(body, "mode", parsedMode);
  bool hasBuzzer = extractJsonBool(body, "buzzer", parsedBuzzer);
  bool hasLed = extractJsonBool(body, "led", parsedLed);
  applyControlUpdate(hasMode, parsedMode, hasBuzzer, parsedBuzzer, hasLed, parsedLed);
  hasInitialControlSync = true;
  return true;
}

void closeControlStream() {
  sseConnected = false;
  sseChunked = false;
  sseChunkState = CHUNK_READ_SIZE;
  sseChunkRemaining = 0;
  sseChunkSizeLine = "";
  sseLine = "";
  sseEventName = "";
  sseData = "";
  streamClient.stop();
}

bool connectControlStream() {
  closeControlStream();
  String host = extractFirebaseHostname();
  if (!streamClient.connect(host.c_str(), 443)) {
    return false;
  }

  String reqPath = buildFirebasePathWithAuth("/smart_room/control");
  streamClient.print("GET " + reqPath + " HTTP/1.1\r\n");
  streamClient.print("Host: " + host + "\r\n");
  streamClient.print("Accept: text/event-stream\r\n");
  streamClient.print("Cache-Control: no-cache\r\n");
  streamClient.print("Connection: keep-alive\r\n\r\n");

  unsigned long startMs = millis();
  String headerLine;
  int statusCode = 0;
  bool gotStatusLine = false;

  while (millis() - startMs < 4000) {
    while (streamClient.available() > 0) {
      char c = (char)streamClient.read();
      if (c == '\r') continue;
      if (c == '\n') {
        if (!gotStatusLine) {
          gotStatusLine = true;
          int firstSpace = headerLine.indexOf(' ');
          if (firstSpace > 0) {
            statusCode = headerLine.substring(firstSpace + 1).toInt();
          }
        } else if (headerLine.length() == 0) {
          if (statusCode == 200) {
            sseConnected = true;
            lastSseActivityMs = millis();
            return true;
          }
          closeControlStream();
          return false;
        } else {
          String lower = headerLine;
          lower.toLowerCase();
          if (lower.startsWith("transfer-encoding:") && lower.indexOf("chunked") >= 0) {
            sseChunked = true;
          }
        }
        headerLine = "";
      } else if (headerLine.length() < 512) {
        headerLine += c;
      }
    }
    if (!streamClient.connected() && streamClient.available() == 0) {
      break;
    }
    vTaskDelay(pdMS_TO_TICKS(5));
  }

  closeControlStream();
  return false;
}

void handleSseEvent(const String& eventName, const String& dataJson) {
  lastSseActivityMs = millis();
  if (eventName == "keep-alive" || eventName.length() == 0) return;
  if (eventName == "cancel" || eventName == "auth_revoked") {
    closeControlStream();
    return;
  }
  if (eventName != "put" && eventName != "patch") return;

  String path;
  if (!extractJsonString(dataJson, "path", path)) return;

  if (path == "/") {
    int dataStart = findJsonValueStart(dataJson, "data");
    if (dataStart < 0) return;
    String payload = dataJson.substring(dataStart);
    String parsedMode;
    bool parsedBuzzer = false;
    bool parsedLed = false;
    bool hasMode = extractJsonString(payload, "mode", parsedMode);
    bool hasBuzzer = extractJsonBool(payload, "buzzer", parsedBuzzer);
    bool hasLed = extractJsonBool(payload, "led", parsedLed);
    applyControlUpdate(hasMode, parsedMode, hasBuzzer, parsedBuzzer, hasLed, parsedLed);
  } else if (path == "/buzzer") {
    bool parsedBuzzer = false;
    if (extractJsonBool(dataJson, "data", parsedBuzzer)) {
      applyControlUpdate(false, "", true, parsedBuzzer, false, false);
    }
  } else if (path == "/led") {
    bool parsedLed = false;
    if (extractJsonBool(dataJson, "data", parsedLed)) {
      applyControlUpdate(false, "", false, false, true, parsedLed);
    }
  } else if (path == "/mode") {
    String parsedMode;
    if (extractJsonString(dataJson, "data", parsedMode)) {
      applyControlUpdate(true, parsedMode, false, false, false, false);
    }
  }
}

void feedSseByte(char c) {
  if (c == '\r') return;
  if (c == '\n') {
    if (sseLine.length() == 0) {
      if (sseEventName.length() > 0 || sseData.length() > 0) {
        handleSseEvent(sseEventName, sseData);
      }
      sseEventName = "";
      sseData = "";
    } else {
      if (sseLine.startsWith("event:")) {
        sseEventName = sseLine.substring(6);
        sseEventName.trim();
      } else if (sseLine.startsWith("data:")) {
        sseData = sseLine.substring(5);
        sseData.trim();
      }
      sseLine = "";
    }
  } else if (sseLine.length() < 1024) {
    sseLine += c;
  }
}

void pollControlStream() {
  if (!sseConnected) return;

  int processed = 0;
  while (streamClient.available() > 0 && processed < 512) {
    char c = (char)streamClient.read();
    processed++;

    if (!sseChunked) {
      feedSseByte(c);
      continue;
    }

    switch (sseChunkState) {
      case CHUNK_READ_SIZE:
        if (c == '\r') break;
        if (c == '\n') {
          int semiIdx = sseChunkSizeLine.indexOf(';');
          if (semiIdx >= 0) {
            sseChunkSizeLine = sseChunkSizeLine.substring(0, semiIdx);
          }
          sseChunkSizeLine.trim();
          if (sseChunkSizeLine.length() == 0) break;
          sseChunkRemaining = strtol(sseChunkSizeLine.c_str(), nullptr, 16);
          sseChunkSizeLine = "";
          if (sseChunkRemaining <= 0) {
            closeControlStream();
            return;
          }
          sseChunkState = CHUNK_READ_DATA;
        } else if (sseChunkSizeLine.length() < 16) {
          sseChunkSizeLine += c;
        }
        break;

      case CHUNK_READ_DATA:
        feedSseByte(c);
        sseChunkRemaining--;
        if (sseChunkRemaining <= 0) {
          sseChunkState = CHUNK_READ_TRAILER_CR;
        }
        break;

      case CHUNK_READ_TRAILER_CR:
        if (c == '\r') {
          sseChunkState = CHUNK_READ_TRAILER_LF;
        } else if (c == '\n') {
          sseChunkState = CHUNK_READ_SIZE;
        }
        break;

      case CHUNK_READ_TRAILER_LF:
        sseChunkState = CHUNK_READ_SIZE;
        break;
    }
  }

  unsigned long now = millis();
  if ((!streamClient.connected() && streamClient.available() == 0) ||
      (now - lastSseActivityMs > SSE_ACTIVITY_TIMEOUT_MS)) {
    closeControlStream();
  }
}

bool shouldUploadSensors(float temp, float hum, bool irDetected, int ldrValue, unsigned long now) {
  if (!hasInitialUpload) return true;
  if (now - lastSensorUploadMs >= SENSOR_HEARTBEAT_MS) return true;
  if (irDetected != lastSentIr) return true;
  if (abs(ldrValue - lastSentLdr) >= 40) return true;
  if (!isnan(temp) && (isnan(lastSentTemp) || fabs(temp - lastSentTemp) >= 0.2f)) return true;
  if (!isnan(hum) && (isnan(lastSentHum) || fabs(hum - lastSentHum) >= 1.0f)) return true;
  return false;
}

// Task jaringan Firebase di Core 0 agar loop() (Core 1) & pola buzzer tidak pernah terblokir
void firebaseTask(void* param) {
  (void)param;
  for (;;) {
    unsigned long now = millis();

    if (WiFi.status() != WL_CONNECTED) {
      if (sseConnected) closeControlStream();
      apiSecureClient.stop();
      if (now - lastWifiRetryMs >= WIFI_RETRY_INTERVAL_MS) {
        lastWifiRetryMs = now;
        WiFi.disconnect(false);
        WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
      }
      vTaskDelay(pdMS_TO_TICKS(100));
      continue;
    }

    if (!hasInitialControlSync) {
      syncControlFromFirebase();
    }

    // 1. Pertahankan koneksi SSE real-time ke /smart_room/control
    if (!sseConnected && (!sseAttemptedOnce || now - lastSseConnectAttemptMs >= SSE_RETRY_INTERVAL_MS)) {
      sseAttemptedOnce = true;
      lastSseConnectAttemptMs = now;
      connectControlStream();
    }
    pollControlStream();

    // Fallback polling hanya jika SSE sedang terputus
    if (!sseConnected && now - lastControlFallbackPollMs >= CONTROL_FALLBACK_POLL_MS) {
      lastControlFallbackPollMs = now;
      syncControlFromFirebase();
    }

    // 2. Sinkronkan status buzzer otomatis ke Firebase jika berubah (dengan backoff jika gagal)
    String modeSnap;
    bool remoteSnap = false;
    bool autoTargetSnap = false;
    xSemaphoreTake(stateMutex, portMAX_DELAY);
    modeSnap = currentMode;
    remoteSnap = remoteBuzzer;
    autoTargetSnap = autoBuzzerTarget;
    xSemaphoreGive(stateMutex);

    if (modeSnap == "automatic" &&
        autoTargetSnap != remoteSnap &&
        (lastAutoControlSyncAttemptMs == 0 ||
         now - lastAutoControlSyncAttemptMs >= CONTROL_SYNC_RETRY_MS)) {
      pollControlStream();
      xSemaphoreTake(stateMutex, portMAX_DELAY);
      modeSnap = currentMode;
      autoTargetSnap = autoBuzzerTarget;
      xSemaphoreGive(stateMutex);

      if (modeSnap == "automatic") {
        lastAutoControlSyncAttemptMs = now;
        String ctrlPayload = String("{\"buzzer\":") + (autoTargetSnap ? "true" : "false") + "}";
        if (firebasePatch("/smart_room/control", ctrlPayload)) {
          lastAutoControlSyncAttemptMs = 0;
          xSemaphoreTake(stateMutex, portMAX_DELAY);
          if (currentMode == "automatic") {
            remoteBuzzer = autoTargetSnap;
          }
          xSemaphoreGive(stateMutex);
        }
      }
    }

    // 3. Kirim data sensor + timestamp server dalam 1 request PATCH (keep-alive)
    float tSnap = NAN;
    float hSnap = NAN;
    bool irSnap = false;
    int ldrSnap = 0;
    uint32_t sampleVer = 0;

    xSemaphoreTake(stateMutex, portMAX_DELAY);
    tSnap = sharedTemp;
    hSnap = sharedHum;
    irSnap = sharedIrDetected;
    ldrSnap = sharedLdrValue;
    sampleVer = sensorSampleVersion;
    xSemaphoreGive(stateMutex);

    if (sampleVer > 0 && shouldUploadSensors(tSnap, hSnap, irSnap, ldrSnap, now)) {
      String payload = "{";
      if (!isnan(tSnap)) {
        payload += "\"temperature\":" + String(tSnap, 1) + ",";
      }
      if (!isnan(hSnap)) {
        payload += "\"humidity\":" + String(hSnap, 1) + ",";
      }
      payload += String("\"ir_detected\":") + (irSnap ? "true" : "false") + ",";
      payload += "\"ldr_value\":" + String(ldrSnap) + ",";
      payload += "\"last_update\":{\".sv\":\"timestamp\"}";
      payload += "}";

      if (firebasePatch("/smart_room/sensors", payload)) {
        hasInitialUpload = true;
        lastSensorUploadMs = now;
        lastSentTemp = tSnap;
        lastSentHum = hSnap;
        lastSentLdr = ldrSnap;
        lastSentIr = irSnap;
        Serial.println("Data terkirim: " + payload);
      }
      pollControlStream();
    }

    vTaskDelay(pdMS_TO_TICKS(15));
  }
}

void setup() {
  Serial.begin(115200);
  pinMode(PIN_FC51, INPUT);
  pinMode(PIN_LDR, INPUT);
  pinMode(PIN_BUZZER, OUTPUT);
  pinMode(PIN_LED, OUTPUT);
  setBuzzerToneHardware(false);
  digitalWrite(PIN_LED, LOW);

  // Bip singkat saat boot untuk memastikan wiring passive buzzer GPIO 26 aktif
  tone(PIN_BUZZER, BUZZER_FREQ_HZ);
  delay(120);
  noTone(PIN_BUZZER);

  lastIrDetected = (digitalRead(PIN_FC51) == LOW);
  lastLdrValue = readAveragedLdr();
  float initTemp = 0.0f;
  float initHum = 0.0f;
  if (readDht11(PIN_DHT11, initTemp, initHum)) {
    lastValidTemp = initTemp;
    lastValidHum = initHum;
  }
  lastDhtSampleMs = millis();

  sharedTemp = lastValidTemp;
  sharedHum = lastValidHum;
  sharedIrDetected = lastIrDetected;
  sharedLdrValue = lastLdrValue;
  sensorSampleVersion = 1;

  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.print("Menghubungkan ke WiFi");
  unsigned long wifiStartMs = millis();
  while (WiFi.status() != WL_CONNECTED &&
         millis() - wifiStartMs < WIFI_CONNECT_TIMEOUT_MS) {
    delay(400);
    Serial.print(".");
  }
  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("\nWiFi terhubung. IP: " + WiFi.localIP().toString());
  } else {
    Serial.println("\nWiFi belum terhubung saat boot, lanjut mode lokal & reconnect di background.");
  }

  stateMutex = xSemaphoreCreateMutex();
  apiSecureClient.setInsecure();
  apiHttp.setReuse(true);
  streamClient.setInsecure();

  if (WiFi.status() == WL_CONNECTED) {
    syncControlFromFirebase();
  }

  xTaskCreatePinnedToCore(
    firebaseTask,
    "FirebaseTask",
    12288,
    nullptr,
    1,
    nullptr,
    0
  );
}

void loop() {
  unsigned long now = millis();

  // 1. Sampling DHT11 setiap 2 detik
  if (now - lastDhtSampleMs >= DHT_SAMPLE_INTERVAL_MS) {
    lastDhtSampleMs = now;
    float t = 0.0f;
    float h = 0.0f;
    if (readDht11(PIN_DHT11, t, h)) {
      lastValidTemp = t;
      lastValidHum = h;
    }
  }

  // 2. Sampling FC-51 & LDR setiap 200 ms agar deteksi responsif
  if (now - lastFastSensorSampleMs >= FAST_SENSOR_INTERVAL_MS) {
    lastFastSensorSampleMs = now;
    lastIrDetected = (digitalRead(PIN_FC51) == LOW); // FC-51 aktif LOW saat objek terdeteksi
    lastLdrValue = readAveragedLdr();

    xSemaphoreTake(stateMutex, portMAX_DELAY);
    sharedTemp = lastValidTemp;
    sharedHum = lastValidHum;
    sharedIrDetected = lastIrDetected;
    sharedLdrValue = lastLdrValue;
    sensorSampleVersion++;
    xSemaphoreGive(stateMutex);
  }

  // 3. Evaluasi target buzzer sesuai mode (update dari SSE nyaris instan)
  // DHT11 & LDR hanya mencatat kondisi ruangan; pada mode otomatis hanya sensor IR FC-51 yang memicu buzzer.
  String modeSnap;
  bool remoteSnap = false;
  bool ledSnap = false;

  xSemaphoreTake(stateMutex, portMAX_DELAY);
  modeSnap = currentMode;
  remoteSnap = remoteBuzzer;
  ledSnap = remoteLed;
  xSemaphoreGive(stateMutex);

  digitalWrite(PIN_LED, ledSnap ? HIGH : LOW);

  bool targetBuzzer = false;
  if (modeSnap == "manual") {
    targetBuzzer = remoteSnap;
  } else {
    targetBuzzer = lastIrDetected;

    xSemaphoreTake(stateMutex, portMAX_DELAY);
    autoBuzzerTarget = targetBuzzer;
    xSemaphoreGive(stateMutex);
  }

  // 4. Jalankan bunyi passive buzzer dengan pola terjeda-jeda (250ms ON / 250ms OFF)
  updatePassiveBuzzerPattern(targetBuzzer, now);

  delay(10);
}

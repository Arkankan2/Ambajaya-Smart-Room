/// Konstanta aplikasi Smart Room Monitoring & Alert.
/// Menjaga konsistensi key Firebase Realtime Database dan parameter hardware ESP32.
class AppConstants {
  AppConstants._();

  static const String appName = 'Ambajaya SmartRoom';
  static const String appSubtitle = 'Monitoring & Kontrol Ruangan IoT';
  static const String appLogoAsset = 'logo/logo aplikasi.jpg';

  // Opsional: isi URL Realtime Database jika tidak tercantum di google-services.json
  // Contoh: 'https://nama-project-default-rtdb.asia-southeast1.firebasedatabase.app'
  static const String firebaseDatabaseUrl =
      'https://smartroom-4d050-default-rtdb.asia-southeast1.firebasedatabase.app';

  // Root & node path Firebase Realtime Database (harus identik dengan firmware ESP32)
  static const String dbRoot = 'smart_room';
  static const String dbSensorsPath = '$dbRoot/sensors';
  static const String dbControlPath = '$dbRoot/control';
  static const String dbSettingsPath = '$dbRoot/settings';
  static const String dbHistoryPath = '$dbRoot/history';

  // Key field di smart_room/sensors
  static const String keyTemperature = 'temperature';
  static const String keyHumidity = 'humidity';
  static const String keyIrDetected = 'ir_detected';
  static const String keyLdrValue = 'ldr_value';
  static const String keyLastUpdate = 'last_update';

  // Key field di smart_room/control
  static const String keyBuzzer = 'buzzer';
  static const String keyLed = 'led';
  static const String keyMode = 'mode';
  static const String modeAutomatic = 'automatic';
  static const String modeManual = 'manual';

  // Key field di smart_room/settings
  static const String keyTemperatureLimit = 'temperature_limit';
  static const String keyHumidityLimit = 'humidity_limit';
  static const String keyLdrLimit = 'ldr_limit';

  // Batas default sesuai struktur awal
  static const double defaultTemperatureLimit = 30.0;
  static const double defaultHumidityLimit = 70.0;
  static const int defaultLdrLimit = 1500;

  // Parameter ADC LDR 12-bit ESP32 (GPIO 34)
  static const int ldrMinAdc = 0;
  static const int ldrMaxAdc = 4095;
  static const int ldrBrightOffset = 900;

  // Threshold deteksi perangkat ESP32 offline berdasarkan timestamp pembaruan sensor
  static const Duration espOfflineThreshold = Duration(seconds: 15);

  // Maksimum entri riwayat yang dimuat agar performa tetap ringan
  static const int historyFetchLimit = 100;

  // Referensi pin perangkat keras ESP32 DevKit V1
  static const String pinFc51 = 'GPIO 27';
  static const String pinDht11 = 'GPIO 4';
  static const String pinLdr = 'GPIO 34';
  static const String pinBuzzer = 'GPIO 26';
  static const String pinLed = 'GPIO 25';

  // Konfigurasi REST API eksternal (Open-Meteo GET + JSONPlaceholder POST)
  static const String openMeteoBaseUrl =
      'https://api.open-meteo.com/v1/forecast';
  static const String reportApiUrl =
      'https://jsonplaceholder.typicode.com/posts';
  static const Duration apiTimeout = Duration(seconds: 8);
}

# Ambajaya SmartRoom
### Smart Room Monitoring & Alert System (IoT + Mobile Android)

Aplikasi Android berbasis **Flutter** yang terintegrasi secara real-time dengan mikrokontroler **ESP32 DevKit V1** melalui **Firebase Realtime Database (RTDB)**, dilengkapi layanan **Firebase Authentication**, **Cloud Firestore**, **Firebase Cloud Messaging (FCM)**, **REST API Open-Meteo**, serta penyimpanan lokal offline-first (**SQLite** & **shared_preferences**).

---

## Daftar Isi

- [Fitur Utama](#-fitur-utama)
- [Teknologi & Perangkat Keras](#-teknologi--perangkat-keras)
- [Struktur Direktori](#-struktur-direktori)
- [Struktur Database](#-struktur-database)
- [Konfigurasi Firebase & Keamanan](#-konfigurasi-firebase--keamanan)
- [Instalasi, Pengujian, dan Build Rilis](#-instalasi-pengujian-dan-build-rilis)
- [Catatan Pengembangan](#-catatan-pengembangan)

---

## Fitur Utama

| Fitur | Deskripsi |
|---|---|
| Autentikasi Pengguna | Login & registrasi email/kata sandi dengan `AuthGate` yang menjaga sesi tetap aktif. |
| Dashboard Real-Time | Memantau suhu, kelembapan, cahaya LDR, deteksi objek FC-51, status buzzer, status LED, dan status online/offline ESP32 berdasarkan timestamp sensor. |
| Detail Sensor | Halaman `SensorDetailPage` dengan *passing object model* (`DeviceSensorSummary`) berisi spesifikasi pin GPIO dan ambang batas. |
| Monitoring & Cuaca Luar | Mengonsumsi Open-Meteo API (`GET`) sebagai pembanding suhu/kelembapan luar ruangan (`FutureBuilder`: loading, error, empty, timeout) + kirim ringkasan via `POST` JSONPlaceholder. |
| Kontrol Aktuator & Mode | Saklar Mode **Otomatis** (mengikuti sensor IR FC-51) / **Manual**, kontrol **Passive Buzzer** (`GPIO 26`), dan kontrol **Lampu LED Kecil** (`GPIO 25`). |
| Ambang Batas & Firestore | Pengaturan batas suhu, kelembapan, dan cahaya LDR ke RTDB + CRUD perangkat milik pengguna (`users/{uid}/devices`) di Cloud Firestore. |
| Riwayat & Offline-First | Log aktivitas tersimpan ke RTDB, Firestore, serta cache lokal SQLite (`sensor_cache` & `offline_events`) agar tetap terbaca saat offline dan tersinkron saat online kembali. |
| Notifikasi FCM | Penerimaan notifikasi peringatan FCM pada kondisi *foreground*, *background*, dan *terminated*. |
| Desain 3 Base Warna | Antarmuka konsisten berbasis 3 warna utama: Navy Tua (`#0A1E3D`), Putih (`#FFFFFF`), dan Cyan (`#00B4D8`). |

---

## Teknologi & Perangkat Keras

### Software
- **Flutter & Dart** (`provider`, `firebase_core`, `firebase_auth`, `firebase_database`, `cloud_firestore`, `firebase_messaging`, `http`, `shared_preferences`, `sqflite`)
- **Pengujian:** `flutter_test`, `sqflite_common_ffi`, `integration_test`

### Hardware (ESP32 DevKit V1)

| Komponen | Pin ESP32 | Fungsi |
|---|---|---|
| FC-51 (IR Obstacle) | `GPIO 27` | Mendeteksi keberadaan objek (aktif LOW) dan memicu buzzer pada Mode Otomatis. |
| DHT11 | `GPIO 4` | Membaca suhu (°C) dan kelembapan (%) ruangan. |
| LDR | `GPIO 34` | Membaca nilai ADC 12-bit (0–4095) dan mengklasifikasikan cahaya (`Terang`, `Redup`, `Gelap`). |
| Passive Buzzer | `GPIO 26` | Peringatan suara pada Mode Otomatis/Manual. |
| Lampu LED Kecil | `GPIO 25` | Lampu indikator yang dikontrol ON/OFF langsung dari aplikasi. |

Firmware ESP32 tersedia pada [esp32/smart_room_esp32/smart_room_esp32.ino](esp32/smart_room_esp32/smart_room_esp32.ino).

---

## Struktur Direktori

```text
Mobile/
├── lib/
│   ├── main.dart
│   ├── auth_gate.dart
│   ├── models/
│   │   ├── sensor_model.dart
│   │   └── weather_model.dart
│   ├── state/
│   │   ├── auth_provider.dart
│   │   ├── smart_room_provider.dart
│   │   └── weather_provider.dart
│   ├── services/
│   │   ├── auth_service.dart
│   │   ├── fcm_service.dart
│   │   ├── firebase_service.dart
│   │   ├── firestore_service.dart
│   │   ├── history_service.dart
│   │   └── weather_api_service.dart
│   ├── storage/
│   │   ├── local_database_helper.dart
│   │   └── preferences_service.dart
│   ├── pages/
│   │   ├── login_page.dart
│   │   ├── dashboard_page.dart
│   │   ├── monitoring_page.dart
│   │   ├── sensor_detail_page.dart
│   │   ├── control_page.dart
│   │   ├── history_page.dart
│   │   └── settings_page.dart
│   ├── widgets/
│   │   ├── app_logo.dart
│   │   ├── custom_bottom_nav.dart
│   │   ├── sensor_card.dart
│   │   └── status_indicator.dart
│   └── utils/
│       ├── app_theme.dart
│       └── constants.dart
├── test/
│   ├── helpers/
│   │   └── fakes.dart
│   ├── unit/
│   │   └── smart_room_unit_test.dart
│   └── widget/
│       └── smart_room_widget_test.dart
├── integration_test/
│   └── app_test.dart
├── esp32/
│   └── smart_room_esp32/
│       └── smart_room_esp32.ino
├── firestore.rules
└── pubspec.yaml
```

---

## Struktur Database

### 1. Firebase Realtime Database (`smart_room`)
```json
{
  "smart_room": {
    "sensors": {
      "temperature": 29.0,
      "humidity": 65.0,
      "ir_detected": false,
      "ldr_value": 1800,
      "last_update": 0
    },
    "control": {
      "buzzer": false,
      "led": false,
      "mode": "automatic"
    },
    "settings": {
      "temperature_limit": 30,
      "humidity_limit": 70,
      "ldr_limit": 1500
    }
  }
}
```
Riwayat aktivitas disimpan pada `smart_room/history`.

### 2. Cloud Firestore (`users/{uid}`)
- `users/{uid}`: `email`, `fcmToken`, `preferredCity`, `updatedAtMs`
- `users/{uid}/devices/{deviceId}`: `name`, `location`, `temperatureLimit`, `humidityLimit`, `ldrLimit`, `lastTemperature`, `lastHumidity`, `lastLdr`, `irDetected`, `buzzer`, `led`, `mode`, `espStatus`, `updatedAtMs`
- `users/{uid}/logs/{logId}`: `category`, `severity`, `title`, `description`, `timestampMs`, `source`

### 3. SQLite Lokal (`ambajaya_smartroom.db`, v2)
- `sensor_cache`: cache nilai sensor terakhir, kontrol (`buzzer`, `led`, `mode`), ambang batas, dan cuaca luar.
- `offline_events`: log kejadian & antrean sinkronisasi (`is_synced = 0` saat offline).

### 4. Endpoint REST API
- **GET Cuaca Luar:** `https://api.open-meteo.com/v1/forecast`
- **POST Laporan Kondisi Ruangan:** `https://jsonplaceholder.typicode.com/posts`

---

## Konfigurasi Firebase & Keamanan

1. Letakkan file konfigurasi Firebase Android pada `android/app/google-services.json` dan sesuaikan `AppConstants.firebaseDatabaseUrl` di `lib/utils/constants.dart` bila diperlukan.
2. Publikasikan aturan keamanan Firestore di `firestore.rules` (membatasi akses read/write hanya untuk `request.auth != null && request.auth.uid == userId`).
3. Untuk build rilis bertanda tangan, buat `android/key.properties` dan keystore `.jks` secara lokal (**tidak boleh di-commit**; keduanya sudah dikecualikan di `.gitignore`).

---

## Instalasi, Pengujian, dan Build Rilis

### 1. Unduh Dependensi & Analisis Statis
```bash
flutter pub get
flutter analyze
```

### 2. Jalankan Unit Test & Widget Test
```bash
flutter test
```

### 3. Jalankan Integration Test pada Perangkat Android
```bash
flutter test integration_test/app_test.dart -d <device_id>
```

### 4. Build Debug / Release APK & Android App Bundle (AAB)
```bash
flutter build apk --debug
flutter build apk --release
flutter build appbundle --release
```
Hasil build tersedia pada:
- `build/app/outputs/flutter-apk/app-debug.apk`
- `build/app/outputs/flutter-apk/app-release.apk`
- `build/app/outputs/bundle/release/app-release.aab`

---

## Catatan Pengembangan

- Untuk `flutter run` / `flutter build` di Windows jika path proyek mengandung karakter `&` (misalnya `D:\Kuliah Semester 5\UAS Sensor & IOT\Mobile`), `android/gradlew.bat` sudah dilengkapi pengutipan variabel `DIRNAME`, `APP_HOME`, dan `CLASSPATH`, serta `kotlin.incremental=false` pada `android/gradle.properties`.
- Jangan menuliskan kredensial WiFi, password, atau `key.properties` ke dalam repository Git.

# Ambajaya SmartRoom (Flutter + ESP32 + Firebase RTDB)

Aplikasi Android Flutter untuk pemantauan kondisi ruangan secara real-time, peringatan buzzer, kontrol mode otomatis/manual, pengaturan ambang batas sensor, serta pencatatan riwayat aktivitas terintegrasi dengan ESP32 DevKit V1 dan Firebase Realtime Database.

## Struktur Proyek

- `lib/main.dart` — Entry point dan pengelola navigasi 5 halaman utama.
- `lib/models/sensor_model.dart` — Model `SensorData`, `ControlData`, `RoomSettings`, `HistoryEntry`, dan `SmartRoomState`.
- `lib/services/firebase_service.dart` — Listener real-time RTDB, evaluasi status offline ESP32 berbasis timestamp, dan aksi kontrol/pengaturan.
- `lib/services/history_service.dart` — Pencatatan dan pembacaan log aktivitas pada `smart_room/history`.
- `lib/screens/` — Halaman `DashboardScreen`, `MonitoringScreen`, `ControlScreen`, `HistoryScreen`, dan `SettingsScreen`.
- `lib/widgets/` — Komponen `SensorCard`, `StatusIndicator`, `SystemStatusBanner`, dan `CustomBottomNav`.
- `lib/utils/` — `AppTheme` dan `AppConstants`.
- `esp32/smart_room_esp32.ino` — Firmware referensi ESP32 DevKit V1 dengan pin dan struktur key JSON yang identik.

## Konfigurasi Firebase Realtime Database

1. Buat project di Firebase Console dan aktifkan **Realtime Database**.
2. Daftarkan aplikasi Android dengan package name:
   `com.smartroom.iot.smart_room_monitoring`
3. Unduh `google-services.json` dari Firebase Console dan letakkan di:
   `android/app/google-services.json`
4. (Opsional) Jika URL RTDB berbeda/regional dan tidak terbaca otomatis, isi `AppConstants.firebaseDatabaseUrl` di `lib/utils/constants.dart`.
5. Pastikan struktur awal RTDB sesuai acuan:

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

## Menjalankan & Menguji Aplikasi

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Untuk build APK debug Android:

```bash
flutter build apk --debug
```

> **Catatan Windows:** Jika folder proyek berada di dalam path yang mengandung karakter `&` (misalnya `UAS Sensor & IOT`), `android/gradlew.bat` bawaan Gradle dapat gagal di `cmd.exe`. Jalankan build dari path tanpa `&` (misalnya dengan memindahkan folder atau menggunakan `subst S: "D:\Kuliah Semester 5\UAS Sensor & IOT\Mobile"` lalu build dari `S:\`).


# Tahap 0 — Perancangan, Keamanan Repository, dan Verifikasi Endpoint
**Proyek:** Ambajaya SmartRoom (Monitoring & Otomasi Ruangan Berbasis IoT + Mobile)  
**Acuan Soal:** Subbab 14.4.4 — **Soal D: SmartRoom (Monitoring dan Otomasi Ruangan)**  
**Target Platform:** Android (Flutter & Dart) + ESP32 DevKit V1  

---

## 1. Tujuan & Ringkasan Arsitektur Hybrid
Aplikasi **Ambajaya SmartRoom** menggabungkan komunikasi hardware real-time ESP32 (untuk proyek IoT) dengan seluruh persyaratan teknis Proyek Akhir Pemrograman Mobile (Praktikum 6–12):
- **Firebase Realtime Database (RTDB):** Jalur komunikasi real-time dengan perangkat keras **ESP32 DevKit V1** (sensor DHT11, FC-51, LDR, serta passive buzzer).
- **Firebase Authentication (`AuthGate`):** Login dan registrasi email/kata sandi dengan sesi aktif per pengguna.
- **Cloud Firestore:** Penyimpanan profil pengguna, daftar perangkat/sensor, aturan otomasi (*set point*), serta log kejadian per `uid` yang dibatasi **Security Rules**.
- **Firebase Cloud Messaging (FCM):** Pengiriman notifikasi peringatan saat suhu melewati *set point* (diuji pada *foreground*, *background*, dan *terminated*).
- **REST API Eksternal:** Mengonsumsi **Open-Meteo** (`GET`) sebagai pembanding suhu & kelembapan luar ruangan + 1 operasi tulis (`POST`) untuk pelaporan/sinkronisasi REST API.
- **Penyimpanan Lokal Offline-First:** `shared_preferences` (preferensi pengguna) + **SQLite** (minimal 2 tabel untuk cache sensor/cuaca dan antrean log offline).

---

## 2. Pengamanan Repository (`.gitignore`)
Aturan berikut telah ditambahkan ke `.gitignore` agar kredensial signing dan rahasia tidak pernah masuk ke Git:
- `android/key.properties`
- `*.jks`, `*.keystore`, `*.p12`
- `.env`, `.env.*`

> **Catatan:** Berkas konfigurasi `android/app/google-services.json` boleh berada di repository sesuai panduan Subbab 14.2, namun Security Rules Firestore dan RTDB wajib dikonfigurasi dengan benar sebelum rilis. Jangan menuliskan kata sandi WiFi atau Database Secret asli ke `esp32/smart_room_esp32.ino` saat melakukan commit.

---

## 3. Verifikasi Endpoint REST API (Pertemuan 1)

| Kebutuhan | Endpoint | Metode | Status Verifikasi | Catatan |
|---|---|---|---|---|
| **Pembanding Suhu Luar Ruangan (Soal D)** | `https://api.open-meteo.com/v1/forecast?latitude=-6.2088&longitude=106.8456&current=temperature_2m,relative_humidity_2m,weather_code` | `GET` | **Terverifikasi Aktif** (`temp=26.6`, `hum=91`) | Tanpa API key; mendukung parameter koordinat kota dari `shared_preferences`. |
| **Operasi Tulis REST API & Cadangan Simulasi** | `https://jsonplaceholder.typicode.com/posts` | `POST` | **Terverifikasi Aktif** (`id=101`) | Dipakai untuk memenuhi syarat 1 operasi tulis REST API (kirim laporan/ringkasan kondisi ruangan) dan sebagai cadangan simulasi API. |

---

## 4. User Story (10 User Story)

| ID | Peran | Kebutuhan (User Story) | Kriteria Penerimaan |
|---|---|---|---|
| **US-01** | Pengguna | Sebagai pengguna, saya ingin login atau mendaftar dengan email dan kata sandi agar data ruangan serta aturan saya tersimpan aman per akun. | Tersedia halaman Login/Register melalui `AuthGate`; sesi login tetap bertahan saat aplikasi dibuka ulang. |
| **US-02** | Pengguna | Sebagai pengguna, saya ingin memantau suhu, kelembapan, cahaya LDR, objek FC-51, dan status buzzer secara real-time di dashboard. | Nilai sensor diperbarui real-time; indikator normal/peringatan dan status ESP32 Online/Offline tampil jelas. |
| **US-03** | Pengguna | Sebagai pengguna, saya ingin membuka halaman detail sensor/perangkat dari dashboard untuk melihat informasi teknis pin, grafik/status, dan batasnya. | Tap kartu di Dashboard membuka halaman Detail via `Navigator.push` dengan **passing object model** (`SensorDetailArgs`). |
| **US-04** | Pengguna | Sebagai pengguna, saya ingin membandingkan suhu dalam ruangan dengan suhu luar ruangan dari Open-Meteo API. | Halaman Monitoring menampilkan suhu & kelembapan luar ruangan via `FutureBuilder` lengkap dengan state *loading*, *error*, *empty*, dan *timeout*. |
| **US-05** | Pengguna | Sebagai pengguna, saya ingin mengirim laporan ringkasan kondisi ruangan melalui REST API (`POST`). | Pengguna dapat menekan tombol kirim laporan REST API dan melihat respons/status berhasil atau gagal. |
| **US-06** | Pengguna | Sebagai pengguna, saya ingin mengatur mode Otomatis/Manual serta menyalakan/mematikan buzzer pada mode Manual. | Saat mode Otomatis, tombol manual terkunci agar tidak bentrok; saat mode Manual, perintah buzzer dikirim ke perangkat. |
| **US-07** | Pengguna | Sebagai pengguna, saya ingin mengubah *set point* suhu, kelembapan, dan batas cahaya LDR lalu menyimpannya ke cloud dan lokal. | Perubahan batas disimpan ke Firestore (`users/{uid}`), RTDB (`smart_room/settings`), dan SQLite lokal. |
| **US-08** | Pengguna | Sebagai pengguna, saya tetap dapat melihat data sensor terakhir, cuaca terakhir, dan riwayat saat ponsel tidak memiliki internet (offline). | Data dimuat dari SQLite (`sensor_cache` & `offline_events`); perubahan/log offline ditandai belum sinkron (`is_synced = 0`) dan tersinkron saat online. |
| **US-09** | Pengguna | Sebagai pengguna, saya ingin menyimpan preferensi kota pembanding cuaca dan satuan suhu agar tidak perlu mengatur ulang setiap membuka aplikasi. | Preferensi tersimpan di `shared_preferences` dan langsung diterapkan saat aplikasi dibuka. |
| **US-10** | Pengguna | Sebagai pengguna, saya ingin menerima notifikasi peringatan FCM ketika suhu ruangan melewati *set point* meskipun aplikasi di background atau tertutup. | Izin notifikasi aktif, token FCM tersimpan di Firestore, dan notifikasi diterima di kondisi *foreground*, *background*, serta *terminated*. |

---

## 5. Wireframe & Alur Navigasi (≥ 6 Halaman)

### Peta Navigasi (7 Halaman Berbeda)
1. **`LoginPage` / `RegisterPage`** (dikelola oleh `AuthGate`) → masuk ke `HomeShell` setelah autentikasi.
2. **`DashboardPage`** (Tab 1 `BottomNavigationBar`) → ringkasan kondisi ruangan, status ESP32, dan pembanding suhu luar.
3. **`MonitoringPage`** (Tab 2 `BottomNavigationBar`) → detail DHT11, FC-51, LDR, perbandingan cuaca Open-Meteo (`FutureBuilder`), dan tombol kirim laporan REST (`POST`).
4. **`SensorDetailPage`** (dibuka lewat `Navigator.push` dari kartu di `DashboardPage` / `MonitoringPage` dengan passing object model `DeviceSensorSummary`).
5. **`ControlPage`** (Tab 3 `BottomNavigationBar`) → saklar mode Otomatis/Manual & kontrol buzzer.
6. **`HistoryPage`** (Tab 4 `BottomNavigationBar`) → log kejadian & indikator status sinkronisasi offline/online.
7. **`SettingsPage`** (Tab 5 `BottomNavigationBar`) → set point suhu/kelembapan/LDR, pemilihan kota Open-Meteo, satuan suhu (`°C`/`°F`), status token FCM, dan tombol Logout.

### Sketsa Wireframe Ringkas
```text
[AuthGate] --(belum login)--> [1. Login / Register Page]
     |
  (sudah login)
     v
[HomeShell (BottomNavigationBar: 5 Tab)]
 ├── Tab 0: [2. DashboardPage]
 │     ├── Hero Card (Ambajaya SmartRoom | ESP32 Online/Offline | Suhu Luar vs Dalam)
 │     ├── Grid 4 Kartu Sensor ---> tap kartu ---> [4. SensorDetailPage (passing object model)]
 │     └── Ringkasan Buzzer & Mode
 ├── Tab 1: [3. MonitoringPage]
 │     ├── Panel Perbandingan Cuaca Open-Meteo (GET + FutureBuilder + Tombol POST Laporan)
 │     └── Detail DHT11, FC-51, LDR
 ├── Tab 2: [5. ControlPage]
 │     ├── Pemilih Mode (Otomatis / Manual)
 │     └── Kontrol Buzzer (Nyalakan / Matikan)
 ├── Tab 3: [6. HistoryPage]
 │     ├── Filter Kategori + Status Sync SQLite/Firestore
 │     └── Daftar Log Kejadian
 └── Tab 4: [7. SettingsPage]
       ├── Set Point Suhu, Kelembapan, LDR
       ├── Preferensi Kota & Satuan Suhu (shared_preferences)
       └── Info Akun, Status FCM, & Logout
```

---

## 6. Rancangan Struktur Data

### A. Model Dart (`lib/models/`)
- `SensorData`: `temperature`, `humidity`, `irDetected`, `ldrValue`, `lastUpdate`.
- `ControlData`: `buzzer`, `mode`.
- `RoomSettings`: `temperatureLimit`, `humidityLimit`, `ldrLimit`.
- `WeatherModel` (`fromJson`/`toJson`): `locationName`, `latitude`, `longitude`, `outdoorTemp`, `outdoorHumidity`, `weatherCode`, `fetchedAt`.
- `RoomReportPayload` (`fromJson`/`toJson`): payload untuk operasi tulis `POST` REST API.
- `DeviceSensorSummary`: object model yang dipassing antar halaman ke `SensorDetailPage`.
- `HistoryEntry`: `id`, `category`, `severity`, `title`, `description`, `timestampMs`, `source`, `isSynced`.

### B. Penyimpanan Lokal — `shared_preferences`
Minimal 2 preferensi:
1. `pref_weather_city` (`String`): kota/koordinat untuk query Open-Meteo (default: `'Jakarta'`).
2. `pref_temp_unit` (`String`): `'C'` atau `'F'` untuk preferensi tampilan suhu.
3. `pref_alerts_enabled` (`bool`): mengaktifkan/menonaktifkan notifikasi peringatan lokal/FCM.

### C. Penyimpanan Lokal — SQLite (`ambajaya_smartroom.db`)
Minimal 2 tabel dengan operasi CRUD *parameterized query* (`?`):

1. **Tabel `sensor_cache`** (menyimpan cache data terbaru agar tetap tampil saat offline)
   ```sql
   CREATE TABLE sensor_cache (
     id TEXT PRIMARY KEY,
     temperature REAL,
     humidity REAL,
     ir_detected INTEGER,
     ldr_value INTEGER,
     buzzer INTEGER,
     mode TEXT,
     temp_limit REAL,
     hum_limit REAL,
     ldr_limit INTEGER,
     outdoor_temp REAL,
     outdoor_humidity INTEGER,
     updated_at INTEGER NOT NULL
   );
   ```

2. **Tabel `offline_events`** (menyimpan log kejadian & antrean sinkronisasi offline-first ke Firestore)
   ```sql
   CREATE TABLE offline_events (
     id TEXT PRIMARY KEY,
     uid TEXT NOT NULL,
     category TEXT NOT NULL,
     severity TEXT NOT NULL,
     title TEXT NOT NULL,
     description TEXT NOT NULL,
     timestamp_ms INTEGER NOT NULL,
     source TEXT NOT NULL,
     is_synced INTEGER NOT NULL DEFAULT 0
   );
   ```

### D. Cloud Firestore (Data per Pengguna)
- **`users/{uid}`:** `email`, `displayName`, `fcmToken`, `preferredCity`, `updatedAt`.
- **`users/{uid}/devices/{deviceId}`:** `name`, `location`, `lastTemperature`, `lastHumidity`, `lastLdr`, `irDetected`, `buzzer`, `mode`, `temperatureLimit`, `humidityLimit`, `ldrLimit`, `espStatus`, `updatedAt`.
- **`users/{uid}/logs/{logId}`:** `category`, `severity`, `title`, `description`, `timestampMs`, `source`.

**Rancangan Security Rules Firestore:**
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
  }
}
```

### E. Firebase Realtime Database (Sinkronisasi ESP32 — Tidak Diubah)
Tetap menggunakan path `smart_room/sensors`, `smart_room/control`, `smart_room/settings`, dan `smart_room/history` agar kompatibel 100% dengan [smart_room_esp32.ino](file:///d:/Kuliah%20Semester%205/UAS%20Sensor%20&%20IOT/Mobile/esp32/smart_room_esp32.ino).

---

## 7. Rencana Struktur Folder Proyek Akhir (Subbab 14.6)
```text
lib/
├── main.dart
├── auth_gate.dart
├── models/
├── state/          (ChangeNotifier untuk Provider: AuthProvider, SmartRoomProvider, WeatherProvider)
├── services/       (FirebaseService, FirestoreService, WeatherApiService, FcmService, SyncService)
├── storage/        (PreferencesService, LocalDatabaseHelper)
├── pages/          (LoginPage, RegisterPage, DashboardPage, MonitoringPage, SensorDetailPage, ControlPage, HistoryPage, SettingsPage)
├── widgets/
└── utils/
test/
├── helpers/
├── unit/
└── widget/
integration_test/
```

---

## 8. Daftar Periksa Keluaran Tahap 0
- [x] Soal terpilih ditetapkan (**Soal D: SmartRoom**).
- [x] `.gitignore` mengamankan `key.properties`, `.jks`, `.keystore`, dan `.env`.
- [x] Endpoint Open-Meteo (`GET`) & cadangan operasi tulis (`POST` JSONPlaceholder) terverifikasi aktif.
- [x] Minimal 8 user story tersusun (10 user story).
- [x] Wireframe & alur navigasi ≥ 6 halaman + passing object model terancang.
- [x] Struktur data Dart, `shared_preferences`, SQLite (2 tabel), Cloud Firestore (per `uid` + Rules), dan RTDB terancang.

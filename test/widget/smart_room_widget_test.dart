import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_room_monitoring/main.dart';
import 'package:smart_room_monitoring/models/sensor_model.dart';
import 'package:smart_room_monitoring/pages/monitoring_page.dart';
import 'package:smart_room_monitoring/pages/settings_page.dart';
import 'package:smart_room_monitoring/services/fcm_service.dart';
import 'package:smart_room_monitoring/storage/preferences_service.dart';

import '../helpers/fakes.dart';

void main() {
  group('SmartRoomApp UI & interaction flows', () {
    testWidgets(
      'Displays ESP32 offline banner even when Firebase is connected',
      (WidgetTester tester) async {
        final dataService = FakeRoomDataService(
          SmartRoomState(
            sensors: const SensorData(
              temperature: 29.0,
              humidity: 65.0,
              irDetected: false,
              ldrValue: 1800,
              lastUpdate: 1700000000,
            ),
            control: const ControlData(buzzer: false, mode: RoomMode.automatic),
            settings: const RoomSettings.defaults(),
            espStatus: EspConnectionStatus.offline,
            isLoading: false,
            isFirebaseConnected: true,
          ),
        );
        final historyService = FakeRoomHistoryService(const []);

        await tester.pumpWidget(
          SmartRoomApp(
            authService: FakeAuthService(),
            dataService: dataService,
            historyService: historyService,
            firestoreService: FakeFirestoreService(),
            fcmService: FakeFcmService(),
            weatherService: FakeWeatherService(),
            localDb: FakeLocalDatabaseStore(),
            preferencesStore: FakePreferencesStore(),
            initialAuthenticated: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ambajaya SmartRoom'), findsWidgets);
        expect(find.text('ESP32 Offline'), findsOneWidget);
        expect(find.textContaining('ESP32 Offline:'), findsOneWidget);
        expect(find.text('29.0'), findsOneWidget);
        expect(find.text('65.0'), findsOneWidget);
      },
    );

    testWidgets(
      'Prevents manual buzzer control in Automatic mode and allows in Manual mode',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final dataService = FakeRoomDataService(
          SmartRoomState(
            sensors: SensorData(
              temperature: 28.5,
              humidity: 60.0,
              irDetected: false,
              ldrValue: 2600,
              lastUpdate: now.millisecondsSinceEpoch,
            ),
            control: const ControlData(buzzer: false, mode: RoomMode.automatic),
            settings: const RoomSettings.defaults(),
            espStatus: EspConnectionStatus.online,
            lastObservedUpdateAt: now,
            isLoading: false,
            isFirebaseConnected: true,
          ),
        );
        final historyService = FakeRoomHistoryService(const []);

        await tester.pumpWidget(
          SmartRoomApp(
            authService: FakeAuthService(),
            dataService: dataService,
            historyService: historyService,
            firestoreService: FakeFirestoreService(),
            fcmService: FakeFcmService(),
            weatherService: FakeWeatherService(),
            localDb: FakeLocalDatabaseStore(),
            preferencesStore: FakePreferencesStore(),
            initialAuthenticated: true,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Kontrol'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('dikunci saat Mode Otomatis'),
          findsOneWidget,
        );

        await tester.tap(find.text('Manual'));
        await tester.pumpAndSettle();
        expect(dataService.lastModeSet, RoomMode.manual);

        await tester.ensureVisible(find.text('Nyalakan'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Nyalakan'));
        await tester.pumpAndSettle();
        expect(dataService.lastBuzzerSet, isTrue);

        await tester.scrollUntilVisible(
          find.text('Hidupkan'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hidupkan'));
        await tester.pumpAndSettle();
        expect(dataService.lastLedSet, isTrue);
      },
    );

    testWidgets('Navigates to History and Settings tabs and saves thresholds', (
      WidgetTester tester,
    ) async {
      final now = DateTime.now();
      final dataService = FakeRoomDataService(
        SmartRoomState(
          sensors: SensorData(
            temperature: 28.0,
            humidity: 62.0,
            irDetected: true,
            ldrValue: 1700,
            lastUpdate: now.millisecondsSinceEpoch,
          ),
          control: const ControlData(buzzer: false, mode: RoomMode.automatic),
          settings: const RoomSettings.defaults(),
          espStatus: EspConnectionStatus.online,
          lastObservedUpdateAt: now,
          isLoading: false,
          isFirebaseConnected: true,
        ),
      );
      final historyService = FakeRoomHistoryService([
        HistoryEntry(
          id: 'h1',
          category: HistoryCategory.irObject,
          severity: HistorySeverity.info,
          title: 'Objek Terdeteksi (FC-51)',
          description: 'Sensor mendeteksi objek.',
          timestampMs: now.millisecondsSinceEpoch,
        ),
      ]);

      await tester.pumpWidget(
        SmartRoomApp(
          authService: FakeAuthService(),
          dataService: dataService,
          historyService: historyService,
          firestoreService: FakeFirestoreService(),
          fcmService: FakeFcmService(),
          weatherService: FakeWeatherService(),
          localDb: FakeLocalDatabaseStore(),
          preferencesStore: FakePreferencesStore(),
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Objek Terdeteksi (FC-51)'), findsOneWidget);

      await tester.tap(find.text('Batas'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Simpan Pengaturan'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Simpan Pengaturan'));
      await tester.pumpAndSettle();

      expect(dataService.lastSavedSettings, isNotNull);
      expect(dataService.lastSavedSettings!.temperatureLimit, 30.0);
    });

    testWidgets(
      'AuthGate navigates from LoginPage to Dashboard and opens SensorDetailPage with passed model',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final dataService = FakeRoomDataService(
          SmartRoomState(
            sensors: SensorData(
              temperature: 31.4,
              humidity: 66.0,
              irDetected: false,
              ldrValue: 1800,
              lastUpdate: now.millisecondsSinceEpoch,
            ),
            control: const ControlData(buzzer: false, mode: RoomMode.automatic),
            settings: const RoomSettings.defaults(),
            espStatus: EspConnectionStatus.online,
            lastObservedUpdateAt: now,
            isLoading: false,
            isFirebaseConnected: true,
          ),
        );
        final historyService = FakeRoomHistoryService(const []);

        await tester.pumpWidget(
          SmartRoomApp(
            authService: FakeAuthService(),
            dataService: dataService,
            historyService: historyService,
            firestoreService: FakeFirestoreService(),
            fcmService: FakeFcmService(),
            weatherService: FakeWeatherService(),
            localDb: FakeLocalDatabaseStore(),
            preferencesStore: FakePreferencesStore(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Masuk ke Akun'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'mahasiswa@kampus.ac.id',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Kata Sandi'),
          'password123',
        );
        await tester.ensureVisible(find.text('Masuk'));
        await tester.tap(find.text('Masuk'));
        await tester.pumpAndSettle();

        expect(find.text('Suhu Ruangan'), findsOneWidget);

        await tester.tap(find.text('Suhu Ruangan'));
        await tester.pumpAndSettle();

        expect(find.text('Sensor DHT11'), findsOneWidget);
        expect(find.text('Pin ESP32: GPIO 4'), findsOneWidget);
        expect(find.text('dht11_temperature'), findsOneWidget);

        await tester.scrollUntilVisible(find.text('Kembali'), 200);
        await tester.tap(find.text('Kembali'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Batas'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Keluar'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -120));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Keluar'));
        await tester.pumpAndSettle();

        expect(find.text('Masuk ke Akun'), findsOneWidget);
      },
    );

    testWidgets(
      'MonitoringPage displays Open-Meteo comparison, empty/timeout states, and sends POST report',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final dataService = FakeRoomDataService(
          SmartRoomState(
            sensors: SensorData(
              temperature: 29.5,
              humidity: 64.0,
              irDetected: false,
              ldrValue: 1800,
              lastUpdate: now.millisecondsSinceEpoch,
            ),
            control: const ControlData(buzzer: false, mode: RoomMode.automatic),
            settings: const RoomSettings.defaults(),
            espStatus: EspConnectionStatus.online,
            lastObservedUpdateAt: now,
            isLoading: false,
            isFirebaseConnected: true,
          ),
        );
        final historyService = FakeRoomHistoryService(const []);
        final weatherService = FakeWeatherService(outdoorTemp: 26.5);

        await tester.pumpWidget(
          SmartRoomApp(
            authService: FakeAuthService(),
            dataService: dataService,
            historyService: historyService,
            firestoreService: FakeFirestoreService(),
            fcmService: FakeFcmService(),
            weatherService: weatherService,
            localDb: FakeLocalDatabaseStore(),
            preferencesStore: FakePreferencesStore(),
            initialAuthenticated: true,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Sensor'));
        await tester.pumpAndSettle();

        final monitoringScrollable = find
            .descendant(
              of: find.byType(MonitoringPage),
              matching: find.byType(Scrollable),
            )
            .first;

        await tester.scrollUntilVisible(
          find.text('Kirim Laporan (POST)'),
          200,
          scrollable: monitoringScrollable,
        );
        await tester.drag(monitoringScrollable, const Offset(0, -140));
        await tester.pumpAndSettle();

        expect(find.text('26.5 °C'), findsOneWidget);
        expect(find.text('Selisih +3.0 °C'), findsOneWidget);

        await tester.tap(find.text('Kirim Laporan (POST)'));
        await tester.pumpAndSettle();

        expect(weatherService.lastReportRequest, isNotNull);
        expect(find.text('Laporan terakhir terkirim (#101)'), findsOneWidget);

        weatherService.mode = FakeWeatherMode.timeout;
        await tester.scrollUntilVisible(
          find.byTooltip('Muat Ulang'),
          -150,
          scrollable: monitoringScrollable,
        );
        await tester.tap(find.byTooltip('Muat Ulang'));
        await tester.pumpAndSettle();
        expect(find.textContaining('timeout'), findsOneWidget);

        weatherService.mode = FakeWeatherMode.empty;
        await tester.tap(find.text('Coba Lagi'));
        await tester.pumpAndSettle();
        expect(find.text('Data cuaca kosong.'), findsOneWidget);
      },
    );

    testWidgets(
      'SettingsPage updates temperature unit preference to Fahrenheit across Dashboard',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final dataService = FakeRoomDataService(
          SmartRoomState(
            sensors: SensorData(
              temperature: 25.0,
              humidity: 60.0,
              irDetected: false,
              ldrValue: 1800,
              lastUpdate: now.millisecondsSinceEpoch,
            ),
            control: const ControlData(buzzer: false, mode: RoomMode.automatic),
            settings: const RoomSettings.defaults(),
            espStatus: EspConnectionStatus.online,
            lastObservedUpdateAt: now,
            isLoading: false,
            isFirebaseConnected: true,
          ),
        );
        final prefsStore = FakePreferencesStore();

        await tester.pumpWidget(
          SmartRoomApp(
            authService: FakeAuthService(),
            dataService: dataService,
            historyService: FakeRoomHistoryService(const []),
            firestoreService: FakeFirestoreService(),
            fcmService: FakeFcmService(),
            weatherService: FakeWeatherService(),
            localDb: FakeLocalDatabaseStore(),
            preferencesStore: prefsStore,
            initialAuthenticated: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('25.0'), findsOneWidget);

        await tester.tap(find.text('Batas'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('°F'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.text('°F'));
        await tester.pumpAndSettle();

        expect(prefsStore.data.temperatureUnit, TemperatureUnit.fahrenheit);

        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();
        expect(find.text('77.0'), findsOneWidget);
      },
    );

    testWidgets(
      'SettingsPage supports Cloud Firestore per-user CRUD via StreamBuilder and displays FCM notifications',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final dataService = FakeRoomDataService(
          SmartRoomState(
            sensors: SensorData(
              temperature: 30.5,
              humidity: 66.0,
              irDetected: true,
              ldrValue: 1700,
              lastUpdate: now.millisecondsSinceEpoch,
            ),
            control: const ControlData(buzzer: true, mode: RoomMode.automatic),
            settings: const RoomSettings.defaults(),
            espStatus: EspConnectionStatus.online,
            lastObservedUpdateAt: now,
            isLoading: false,
            isFirebaseConnected: true,
          ),
        );
        final firestoreService = FakeFirestoreService();
        final fcmService = FakeFcmService();

        await tester.pumpWidget(
          SmartRoomApp(
            authService: FakeAuthService(),
            dataService: dataService,
            historyService: FakeRoomHistoryService(const []),
            firestoreService: firestoreService,
            fcmService: fcmService,
            weatherService: FakeWeatherService(),
            localDb: FakeLocalDatabaseStore(),
            preferencesStore: FakePreferencesStore(),
            initialAuthenticated: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          firestoreService.profiles['test_uid_1']?['fcmToken'],
          'fcm_test_token_1234567890',
        );

        fcmService.emitNotification(
          FcmNotificationEvent(
            title: 'Peringatan Suhu',
            body: 'Suhu ruangan melewati batas.',
            deliveryState: FcmDeliveryState.foreground,
            receivedAt: now,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Peringatan Suhu'), findsOneWidget);

        await tester.tap(find.text('Batas'));
        await tester.pumpAndSettle();

        final settingsScrollable = find
            .descendant(
              of: find.byType(SettingsPage),
              matching: find.byType(Scrollable),
            )
            .first;

        await tester.scrollUntilVisible(
          find.text('Tambah'),
          200,
          scrollable: settingsScrollable,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('Tambah')),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tambah'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Nama Perangkat'),
          'ESP32 Lab 1',
        );
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        expect(find.text('ESP32 Lab 1'), findsOneWidget);

        await tester.tap(find.byTooltip('Hapus Perangkat'));
        await tester.pumpAndSettle();
        expect(find.text('ESP32 Lab 1'), findsNothing);

        await tester.scrollUntilVisible(
          find.text('Notifikasi FCM'),
          200,
          scrollable: settingsScrollable,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('Notifikasi FCM')),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        expect(find.text('Diizinkan'), findsOneWidget);
      },
    );

    testWidgets(
      'Renders all 5 tabs on narrow 320x1600 screen without RenderFlex overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final now = DateTime.now();
        final dataService = FakeRoomDataService(
          SmartRoomState(
            sensors: SensorData(
              temperature: 31.2,
              humidity: 72.5,
              irDetected: true,
              ldrValue: 1900,
              lastUpdate: now.millisecondsSinceEpoch,
            ),
            control: const ControlData(
              buzzer: true,
              led: true,
              mode: RoomMode.automatic,
            ),
            settings: const RoomSettings.defaults(),
            espStatus: EspConnectionStatus.online,
            lastObservedUpdateAt: now,
            isLoading: false,
            isFirebaseConnected: true,
          ),
        );

        await tester.pumpWidget(
          SmartRoomApp(
            authService: FakeAuthService(),
            dataService: dataService,
            historyService: FakeRoomHistoryService(const []),
            firestoreService: FakeFirestoreService(),
            fcmService: FakeFcmService(),
            weatherService: FakeWeatherService(),
            localDb: FakeLocalDatabaseStore(),
            preferencesStore: FakePreferencesStore(),
            initialAuthenticated: true,
          ),
        );
        await tester.pumpAndSettle();

        for (final tab in ['Sensor', 'Kontrol', 'Riwayat', 'Batas', 'Dashboard']) {
          await tester.tap(find.text(tab));
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'Side Drawer displays Firebase account details and quick navigation',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final dataService = FakeRoomDataService(
          SmartRoomState(
            sensors: SensorData(
              temperature: 28.5,
              humidity: 60.0,
              irDetected: false,
              ldrValue: 1800,
              lastUpdate: now.millisecondsSinceEpoch,
            ),
            control: const ControlData(buzzer: false, mode: RoomMode.automatic),
            settings: const RoomSettings.defaults(),
            espStatus: EspConnectionStatus.online,
            lastObservedUpdateAt: now,
            isLoading: false,
            isFirebaseConnected: true,
          ),
        );

        await tester.pumpWidget(
          SmartRoomApp(
            authService: FakeAuthService(),
            dataService: dataService,
            historyService: FakeRoomHistoryService(const []),
            firestoreService: FakeFirestoreService(),
            fcmService: FakeFcmService(),
            weatherService: FakeWeatherService(),
            localDb: FakeLocalDatabaseStore(),
            preferencesStore: FakePreferencesStore(),
            initialAuthenticated: true,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();

        expect(find.text('Informasi Akun Firebase'), findsOneWidget);
        expect(find.text('demo@ambajaya.local'), findsWidgets);
        expect(find.text('test_uid_1'), findsOneWidget);
        expect(find.text('Keluar Akun'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Monitoring Sensor'),
          150,
          scrollable: find.descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.text('Monitoring Sensor'));
        await tester.pumpAndSettle();
        expect(find.text('Monitoring Sensor'), findsOneWidget);
      },
    );
  });
}

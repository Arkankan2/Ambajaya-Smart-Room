import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_room_monitoring/main.dart';
import 'package:smart_room_monitoring/models/sensor_model.dart';
import 'package:smart_room_monitoring/services/firebase_service.dart';
import 'package:smart_room_monitoring/services/history_service.dart';
import 'package:smart_room_monitoring/state/auth_provider.dart';
import 'package:smart_room_monitoring/state/smart_room_provider.dart';

class FakeRoomDataService implements RoomDataService {
  FakeRoomDataService(this._state);

  final StreamController<SmartRoomState> _controller =
      StreamController<SmartRoomState>.broadcast();

  SmartRoomState _state;
  RoomMode? lastModeSet;
  bool? lastBuzzerSet;
  RoomSettings? lastSavedSettings;

  @override
  SmartRoomState get currentState => _state;

  @override
  Stream<SmartRoomState> get stateStream => _controller.stream;

  void emit(SmartRoomState next) {
    _state = next;
    _controller.add(next);
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<void> retryConnection() async {}

  @override
  Future<void> setMode(RoomMode mode) async {
    lastModeSet = mode;
    final nextControl =
        (_state.control ??
                const ControlData(buzzer: false, mode: RoomMode.automatic))
            .copyWith(mode: mode);
    emit(
      SmartRoomState(
        sensors: _state.sensors,
        control: nextControl,
        settings: _state.settings,
        espStatus: _state.espStatus,
        lastObservedUpdateAt: _state.lastObservedUpdateAt,
        isLoading: false,
        isFirebaseConnected: _state.isFirebaseConnected,
      ),
    );
  }

  @override
  Future<void> setBuzzer(bool active) async {
    lastBuzzerSet = active;
    final nextControl =
        (_state.control ??
                const ControlData(buzzer: false, mode: RoomMode.manual))
            .copyWith(buzzer: active);
    emit(
      SmartRoomState(
        sensors: _state.sensors,
        control: nextControl,
        settings: _state.settings,
        espStatus: _state.espStatus,
        lastObservedUpdateAt: _state.lastObservedUpdateAt,
        isLoading: false,
        isFirebaseConnected: _state.isFirebaseConnected,
      ),
    );
  }

  @override
  Future<void> saveSettings(RoomSettings settings) async {
    lastSavedSettings = settings;
    emit(
      SmartRoomState(
        sensors: _state.sensors,
        control: _state.control,
        settings: settings,
        espStatus: _state.espStatus,
        lastObservedUpdateAt: _state.lastObservedUpdateAt,
        isLoading: false,
        isFirebaseConnected: _state.isFirebaseConnected,
      ),
    );
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}

class FakeRoomHistoryService implements RoomHistoryService {
  FakeRoomHistoryService(this._entries);

  final StreamController<List<HistoryEntry>> _controller =
      StreamController<List<HistoryEntry>>.broadcast();
  List<HistoryEntry> _entries;

  @override
  List<HistoryEntry> get currentEntries => _entries;

  @override
  Stream<List<HistoryEntry>> get historyStream => _controller.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> processStateTransition(SmartRoomState state) async {}

  @override
  Future<void> logEvent({
    required HistoryCategory category,
    required HistorySeverity severity,
    required String title,
    required String description,
    String source = 'app',
  }) async {
    _entries = [
      HistoryEntry(
        id: 'log_${_entries.length + 1}',
        category: category,
        severity: severity,
        title: title,
        description: description,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        source: source,
      ),
      ..._entries,
    ];
    _controller.add(_entries);
  }

  @override
  Future<void> clearHistory() async {
    _entries = const [];
    _controller.add(_entries);
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}

void main() {
  group('Model parsing & light classification', () {
    test('SensorData.fromMap parses valid and null values safely', () {
      final parsed = SensorData.fromMap({
        'temperature': 29,
        'humidity': 65.5,
        'ir_detected': true,
        'ldr_value': 1800,
        'last_update': 1733500000,
      });

      expect(parsed.temperature, 29.0);
      expect(parsed.humidity, 65.5);
      expect(parsed.irDetected, isTrue);
      expect(parsed.ldrValue, 1800);
      expect(parsed.lastUpdateDateTime, isNotNull);

      final empty = SensorData.fromMap(null);
      expect(empty.temperature, isNull);
      expect(empty.lastUpdateDateTime, isNull);
    });

    test('SensorData.classifyLight categorizes Dark, Dim, and Bright', () {
      const limit = 1500;
      expect(
        const SensorData(ldrValue: 900).classifyLight(limit),
        LightCondition.dark,
      );
      expect(
        const SensorData(ldrValue: 1800).classifyLight(limit),
        LightCondition.dim,
      );
      expect(
        const SensorData(ldrValue: 3000).classifyLight(limit),
        LightCondition.bright,
      );
    });
  });

  group('Provider state management', () {
    test('AuthProvider manages sign in, demo mode, and sign out', () async {
      final auth = AuthProvider();
      expect(auth.isAuthenticated, isFalse);

      final invalid = await auth.signIn(email: 'invalid', password: '123');
      expect(invalid, isFalse);
      expect(auth.errorMessage, isNotNull);

      final valid = await auth.signIn(
        email: 'mahasiswa@kampus.ac.id',
        password: 'password123',
      );
      expect(valid, isTrue);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.userEmail, 'mahasiswa@kampus.ac.id');

      await auth.signOut();
      expect(auth.isAuthenticated, isFalse);

      auth.signInDemo();
      expect(auth.isAuthenticated, isTrue);
      expect(auth.userEmail, 'demo@ambajaya.local');
    });

    test('SmartRoomProvider updates mode, buzzer, and settings via services',
        () async {
      final now = DateTime.now();
      final dataService = FakeRoomDataService(
        SmartRoomState(
          sensors: SensorData(
            temperature: 28.0,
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
      final historyService = FakeRoomHistoryService(const []);
      final provider = SmartRoomProvider(
        dataService: dataService,
        historyService: historyService,
      );
      await provider.initialize();

      final modeRes = await provider.setMode(RoomMode.manual);
      expect(modeRes.success, isTrue);
      expect(provider.roomState.control?.mode, RoomMode.manual);

      final buzzerRes = await provider.setBuzzer(true);
      expect(buzzerRes.success, isTrue);
      expect(provider.roomState.control?.buzzer, isTrue);

      final saveRes = await provider.updateLdrLimit(1900);
      expect(saveRes.success, isTrue);
      expect(provider.roomState.settings.ldrLimit, 1900);
      expect(provider.historyEntries, isNotEmpty);

      provider.dispose();
      await dataService.dispose();
      await historyService.dispose();
    });
  });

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
            dataService: dataService,
            historyService: historyService,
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
            dataService: dataService,
            historyService: historyService,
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
          dataService: dataService,
          historyService: historyService,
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
        find.text('Simpan ke Firebase'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Simpan ke Firebase'));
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
            dataService: dataService,
            historyService: historyService,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Masuk ke Akun'), findsOneWidget);
        await tester.ensureVisible(find.text('Masuk Cepat (Mode Demo)'));
        await tester.tap(find.text('Masuk Cepat (Mode Demo)'));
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
        await tester.drag(
          find.byType(Scrollable).last,
          const Offset(0, -120),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Keluar'));
        await tester.pumpAndSettle();

        expect(find.text('Masuk ke Akun'), findsOneWidget);
      },
    );
  });
}

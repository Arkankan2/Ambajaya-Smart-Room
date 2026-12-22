import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_room_monitoring/main.dart';
import 'package:smart_room_monitoring/models/sensor_model.dart';
import 'package:smart_room_monitoring/models/weather_model.dart';
import 'package:smart_room_monitoring/services/auth_service.dart';
import 'package:smart_room_monitoring/services/fcm_service.dart';
import 'package:smart_room_monitoring/services/firebase_service.dart';
import 'package:smart_room_monitoring/services/firestore_service.dart';
import 'package:smart_room_monitoring/services/history_service.dart';
import 'package:smart_room_monitoring/services/weather_api_service.dart';
import 'package:smart_room_monitoring/storage/local_database_helper.dart';
import 'package:smart_room_monitoring/storage/preferences_service.dart';

class _IntegrationDataService implements RoomDataService {
  _IntegrationDataService(this._state);

  final StreamController<SmartRoomState> _controller =
      StreamController<SmartRoomState>.broadcast();
  SmartRoomState _state;

  @override
  SmartRoomState get currentState => _state;

  @override
  Stream<SmartRoomState> get stateStream => _controller.stream;

  void _emitControl(ControlData control) {
    _state = SmartRoomState(
      sensors: _state.sensors,
      control: control,
      settings: _state.settings,
      espStatus: _state.espStatus,
      lastObservedUpdateAt: _state.lastObservedUpdateAt,
      isLoading: false,
      isFirebaseConnected: true,
    );
    _controller.add(_state);
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<void> retryConnection() async {}

  @override
  Future<void> setMode(RoomMode mode) async {
    final current =
        _state.control ?? const ControlData(buzzer: false, mode: RoomMode.automatic);
    _emitControl(current.copyWith(mode: mode));
  }

  @override
  Future<void> setBuzzer(bool active) async {
    final current =
        _state.control ?? const ControlData(buzzer: false, mode: RoomMode.manual);
    _emitControl(current.copyWith(buzzer: active));
  }

  @override
  Future<void> setLed(bool active) async {
    final current =
        _state.control ?? const ControlData(buzzer: false, mode: RoomMode.automatic);
    _emitControl(current.copyWith(led: active));
  }

  @override
  Future<void> saveSettings(RoomSettings settings) async {
    _state = SmartRoomState(
      sensors: _state.sensors,
      control: _state.control,
      settings: settings,
      espStatus: _state.espStatus,
      lastObservedUpdateAt: _state.lastObservedUpdateAt,
      isLoading: false,
      isFirebaseConnected: true,
    );
    _controller.add(_state);
  }

  @override
  Future<void> dispose() async => _controller.close();
}

class _IntegrationHistoryService implements RoomHistoryService {
  final StreamController<List<HistoryEntry>> _controller =
      StreamController<List<HistoryEntry>>.broadcast();
  List<HistoryEntry> _entries = const [];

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
        id: 'it_${_entries.length + 1}',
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
  Future<void> dispose() async => _controller.close();
}

class _IntegrationAuthService implements AuthService {
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  AuthUser? get currentUser => _user;

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _user = AuthUser(uid: 'it_uid_1', email: email);
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String email,
    required String password,
  }) =>
      signInWithEmail(email: email, password: password);

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }
}

class _IntegrationFirestoreService implements FirestoreRoomService {
  final List<UserDeviceRecord> _devices = [];

  @override
  Future<void> upsertUserProfile({
    required String uid,
    required String email,
    String? fcmToken,
    String? preferredCity,
  }) async {}

  @override
  Stream<List<UserDeviceRecord>> watchUserDevices(String uid) =>
      Stream.value(List.unmodifiable(_devices));

  @override
  Future<void> saveUserDevice(String uid, UserDeviceRecord device) async {
    _devices.add(device);
  }

  @override
  Future<void> deleteUserDevice(String uid, String deviceId) async {
    _devices.removeWhere((d) => d.id == deviceId);
  }

  @override
  Stream<List<HistoryEntry>> watchUserLogs(String uid) => Stream.value(const []);

  @override
  Future<void> addUserLog(String uid, HistoryEntry entry) async {}

  @override
  Future<void> deleteUserLog(String uid, String logId) async {}
}

class _IntegrationFcmService implements PushNotificationService {
  final StreamController<FcmNotificationEvent> _notif =
      StreamController<FcmNotificationEvent>.broadcast();
  final StreamController<String> _token = StreamController<String>.broadcast();

  @override
  Stream<FcmNotificationEvent> get onNotification => _notif.stream;

  @override
  Stream<String> get onTokenRefresh => _token.stream;

  @override
  String? get currentToken => 'it_fcm_token_sample';

  @override
  String get permissionStatus => 'Diizinkan';

  @override
  String? get errorMessage => null;

  @override
  FcmNotificationEvent? get lastNotification => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> dispose() async {
    await _notif.close();
    await _token.close();
  }
}

class _IntegrationWeatherService implements OutdoorWeatherService {
  @override
  Future<WeatherModel?> fetchCurrentWeather(CityLocation city) async {
    return WeatherModel(
      locationName: city.name,
      latitude: city.latitude,
      longitude: city.longitude,
      outdoorTemp: 27.2,
      outdoorHumidity: 78,
      weatherCode: 1,
      fetchedAt: DateTime.now(),
    );
  }

  @override
  Future<RoomReportResponse> sendRoomReport(RoomReportRequest request) async {
    return RoomReportResponse(
      id: 101,
      title: request.title,
      body: request.body,
      sentAt: DateTime.now(),
    );
  }

  @override
  void dispose() {}
}

class _IntegrationPrefsStore implements PreferencesStore {
  UserPreferencesData _data = const UserPreferencesData();

  @override
  Future<UserPreferencesData> load() async => _data;

  @override
  Future<void> setAlertsEnabled(bool enabled) async {
    _data = _data.copyWith(alertsEnabled: enabled);
  }

  @override
  Future<void> setTemperatureUnit(TemperatureUnit unit) async {
    _data = _data.copyWith(temperatureUnit: unit);
  }

  @override
  Future<void> setWeatherCity(String city) async {
    _data = _data.copyWith(weatherCity: city);
  }
}

class _IntegrationLocalDb implements LocalDatabaseStore {
  CachedRoomSnapshot? _cache;
  final List<HistoryEntry> _events = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<void> upsertSensorCache(CachedRoomSnapshot snapshot) async {
    _cache = snapshot;
  }

  @override
  Future<CachedRoomSnapshot?> getSensorCache({String id = 'latest'}) async =>
      _cache;

  @override
  Future<void> deleteSensorCache({String id = 'latest'}) async {
    _cache = null;
  }

  @override
  Future<void> insertOfflineEvent(
    HistoryEntry entry, {
    String uid = 'local',
  }) async {
    _events.add(entry);
  }

  @override
  Future<List<HistoryEntry>> getOfflineEvents({int limit = 100}) async =>
      _events.take(limit).toList();

  @override
  Future<List<HistoryEntry>> getPendingSyncEvents() async =>
      _events.where((e) => !e.isSynced).toList();

  @override
  Future<void> markEventSynced(String id) async {}

  @override
  Future<void> deleteOfflineEvent(String id) async {
    _events.removeWhere((e) => e.id == id);
  }

  @override
  Future<void> clearOfflineEvents() async => _events.clear();

  @override
  Future<void> close() async {}
}

Future<void> _scrollToAndCenter(WidgetTester tester, Finder finder) async {
  final verticalScrollable = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: verticalScrollable.first,
  );
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.5,
  );
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Alur end-to-end Login hingga seluruh 6+ halaman berjalan lancar', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final dataService = _IntegrationDataService(
      SmartRoomState(
        sensors: SensorData(
          temperature: 29.4,
          humidity: 64.0,
          irDetected: false,
          ldrValue: 1850,
          lastUpdate: now.millisecondsSinceEpoch,
        ),
        control: const ControlData(
          buzzer: false,
          led: false,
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
        authService: _IntegrationAuthService(),
        dataService: dataService,
        historyService: _IntegrationHistoryService(),
        firestoreService: _IntegrationFirestoreService(),
        fcmService: _IntegrationFcmService(),
        weatherService: _IntegrationWeatherService(),
        localDb: _IntegrationLocalDb(),
        preferencesStore: _IntegrationPrefsStore(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. LoginPage -> AuthGate -> Dashboard
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'mahasiswa@ambajaya.ac.id',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kata Sandi'),
      'password123',
    );
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Ambajaya SmartRoom'), findsWidgets);
    expect(find.text('29.4'), findsOneWidget);

    // 2. Dashboard -> SensorDetailPage (Navigator.push passing object model)
    await tester.tap(find.text('Suhu Ruangan'));
    await tester.pumpAndSettle();
    expect(find.text('Pin ESP32: GPIO 4'), findsOneWidget);
    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();

    // 3. MonitoringPage (Cuaca Open-Meteo + POST laporan)
    await tester.tap(find.text('Sensor'));
    await tester.pumpAndSettle();
    await _scrollToAndCenter(tester, find.textContaining('27.2 °C'));
    expect(find.textContaining('27.2 °C'), findsOneWidget);

    await _scrollToAndCenter(tester, find.text('Kirim Laporan (POST)'));
    await tester.tap(find.text('Kirim Laporan (POST)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Laporan terkirim'), findsOneWidget);

    // 4. ControlPage (Mode Manual, Buzzer ON, LED ON)
    await tester.tap(find.text('Kontrol'));
    await tester.pumpAndSettle();
    await _scrollToAndCenter(tester, find.text('Manual'));
    await tester.tap(find.text('Manual'));
    await tester.pumpAndSettle();
    await _scrollToAndCenter(tester, find.text('Nyalakan'));
    await tester.tap(find.text('Nyalakan'));
    await tester.pumpAndSettle();
    expect(dataService.currentState.control?.buzzer, isTrue);

    await _scrollToAndCenter(tester, find.text('Hidupkan'));
    await tester.tap(find.text('Hidupkan'));
    await tester.pumpAndSettle();
    expect(dataService.currentState.control?.led, isTrue);

    // 5. HistoryPage
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Log Aktivitas'), findsOneWidget);

    // 6. SettingsPage (Simpan Pengaturan)
    await tester.tap(find.text('Batas'));
    await tester.pumpAndSettle();
    await _scrollToAndCenter(tester, find.text('Simpan Pengaturan'));
    await tester.tap(find.text('Simpan Pengaturan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('disimpan'), findsOneWidget);
  });
}

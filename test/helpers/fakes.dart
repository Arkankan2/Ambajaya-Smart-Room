import 'dart:async';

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

class FakeRoomDataService implements RoomDataService {
  FakeRoomDataService(this._state);

  final StreamController<SmartRoomState> _controller =
      StreamController<SmartRoomState>.broadcast();

  SmartRoomState _state;
  RoomMode? lastModeSet;
  bool? lastBuzzerSet;
  bool? lastLedSet;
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
  Future<void> setLed(bool active) async {
    lastLedSet = active;
    final nextControl =
        (_state.control ??
                const ControlData(buzzer: false, mode: RoomMode.automatic))
            .copyWith(led: active);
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

enum FakeWeatherMode { success, empty, error, timeout }

class FakeWeatherService implements OutdoorWeatherService {
  FakeWeatherService({
    this.mode = FakeWeatherMode.success,
    this.outdoorTemp = 26.5,
  });

  FakeWeatherMode mode;
  final double outdoorTemp;
  RoomReportRequest? lastReportRequest;

  @override
  Future<WeatherModel?> fetchCurrentWeather(CityLocation city) async {
    switch (mode) {
      case FakeWeatherMode.success:
        return WeatherModel(
          locationName: city.name,
          latitude: city.latitude,
          longitude: city.longitude,
          outdoorTemp: outdoorTemp,
          outdoorHumidity: 80,
          weatherCode: 2,
          fetchedAt: DateTime.now(),
        );
      case FakeWeatherMode.empty:
        return null;
      case FakeWeatherMode.error:
        throw const WeatherApiException(
          'Server cuaca sedang bermasalah.',
          WeatherApiErrorType.server,
        );
      case FakeWeatherMode.timeout:
        throw const WeatherApiException(
          'Permintaan ke API cuaca melewati batas waktu (timeout).',
          WeatherApiErrorType.timeout,
        );
    }
  }

  @override
  Future<RoomReportResponse> sendRoomReport(RoomReportRequest request) async {
    lastReportRequest = request;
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

class FakePreferencesStore implements PreferencesStore {
  FakePreferencesStore([UserPreferencesData? initial])
    : data = initial ?? const UserPreferencesData();

  UserPreferencesData data;

  @override
  Future<UserPreferencesData> load() async => data;

  @override
  Future<void> setAlertsEnabled(bool enabled) async {
    data = data.copyWith(alertsEnabled: enabled);
  }

  @override
  Future<void> setTemperatureUnit(TemperatureUnit unit) async {
    data = data.copyWith(temperatureUnit: unit);
  }

  @override
  Future<void> setWeatherCity(String city) async {
    data = data.copyWith(weatherCity: city);
  }
}

class FakeLocalDatabaseStore implements LocalDatabaseStore {
  CachedRoomSnapshot? cachedSnapshot;
  final Map<String, HistoryEntry> _events = {};

  @override
  Future<void> initialize() async {}

  @override
  Future<void> upsertSensorCache(CachedRoomSnapshot snapshot) async {
    cachedSnapshot = snapshot;
  }

  @override
  Future<CachedRoomSnapshot?> getSensorCache({String id = 'latest'}) async =>
      cachedSnapshot;

  @override
  Future<void> deleteSensorCache({String id = 'latest'}) async {
    cachedSnapshot = null;
  }

  @override
  Future<void> insertOfflineEvent(
    HistoryEntry entry, {
    String uid = 'local',
  }) async {
    _events[entry.id] = entry;
  }

  @override
  Future<List<HistoryEntry>> getOfflineEvents({int limit = 100}) async {
    final list = _events.values.toList()
      ..sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
    return list.take(limit).toList();
  }

  @override
  Future<List<HistoryEntry>> getPendingSyncEvents() async {
    final list = _events.values.where((e) => !e.isSynced).toList()
      ..sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    return list;
  }

  @override
  Future<void> markEventSynced(String id) async {
    final existing = _events[id];
    if (existing != null) {
      _events[id] = existing.copyWith(isSynced: true);
    }
  }

  @override
  Future<void> deleteOfflineEvent(String id) async {
    _events.remove(id);
  }

  @override
  Future<void> clearOfflineEvents() async {
    _events.clear();
  }

  @override
  Future<void> close() async {}
}

class FakeAuthService implements AuthService {
  FakeAuthService({AuthUser? initialUser}) : _currentUser = initialUser;

  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _currentUser = AuthUser(uid: 'uid_${email.hashCode}', email: email);
    _controller.add(_currentUser);
    return _currentUser!;
  }

  @override
  Future<AuthUser> registerWithEmail({
    required String email,
    required String password,
  }) {
    return signInWithEmail(email: email, password: password);
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }
}

class FakeFirestoreService implements FirestoreRoomService {
  final Map<String, Map<String, dynamic>> profiles = {};
  final Map<String, List<UserDeviceRecord>> _devicesByUid = {};
  final Map<String, List<HistoryEntry>> _logsByUid = {};
  final StreamController<void> _devicesTick =
      StreamController<void>.broadcast();
  final StreamController<void> _logsTick = StreamController<void>.broadcast();

  @override
  Future<void> upsertUserProfile({
    required String uid,
    required String email,
    String? fcmToken,
    String? preferredCity,
  }) async {
    profiles[uid] = {
      'email': email,
      'fcmToken': ?fcmToken,
      'preferredCity': ?preferredCity,
    };
  }

  @override
  Stream<List<UserDeviceRecord>> watchUserDevices(String uid) async* {
    yield List.unmodifiable(_devicesByUid[uid] ?? const []);
    await for (final _ in _devicesTick.stream) {
      yield List.unmodifiable(_devicesByUid[uid] ?? const []);
    }
  }

  @override
  Future<void> saveUserDevice(String uid, UserDeviceRecord device) async {
    final list = List<UserDeviceRecord>.from(_devicesByUid[uid] ?? const []);
    final idx = list.indexWhere((d) => d.id == device.id);
    if (idx >= 0) {
      list[idx] = device;
    } else {
      list.insert(0, device);
    }
    _devicesByUid[uid] = list;
    _devicesTick.add(null);
  }

  @override
  Future<void> deleteUserDevice(String uid, String deviceId) async {
    final list = List<UserDeviceRecord>.from(_devicesByUid[uid] ?? const [])
      ..removeWhere((d) => d.id == deviceId);
    _devicesByUid[uid] = list;
    _devicesTick.add(null);
  }

  @override
  Stream<List<HistoryEntry>> watchUserLogs(String uid) async* {
    yield List.unmodifiable(_logsByUid[uid] ?? const []);
    await for (final _ in _logsTick.stream) {
      yield List.unmodifiable(_logsByUid[uid] ?? const []);
    }
  }

  @override
  Future<void> addUserLog(String uid, HistoryEntry entry) async {
    final list = List<HistoryEntry>.from(_logsByUid[uid] ?? const [])
      ..insert(0, entry);
    _logsByUid[uid] = list;
    _logsTick.add(null);
  }

  @override
  Future<void> deleteUserLog(String uid, String logId) async {
    final list = List<HistoryEntry>.from(_logsByUid[uid] ?? const [])
      ..removeWhere((e) => e.id == logId);
    _logsByUid[uid] = list;
    _logsTick.add(null);
  }
}

class FakeFcmService implements PushNotificationService {
  FakeFcmService({this.fakeToken = 'fcm_test_token_1234567890'});

  final String? fakeToken;
  final StreamController<FcmNotificationEvent> _notifController =
      StreamController<FcmNotificationEvent>.broadcast();
  final StreamController<String> _tokenController =
      StreamController<String>.broadcast();
  FcmNotificationEvent? _last;

  @override
  Stream<FcmNotificationEvent> get onNotification => _notifController.stream;

  @override
  Stream<String> get onTokenRefresh => _tokenController.stream;

  @override
  String? get currentToken => fakeToken;

  @override
  String get permissionStatus => 'Diizinkan';

  @override
  String? get errorMessage => null;

  @override
  FcmNotificationEvent? get lastNotification => _last;

  @override
  Future<void> initialize() async {}

  void emitNotification(FcmNotificationEvent event) {
    _last = event;
    _notifController.add(event);
  }

  @override
  Future<void> dispose() async {
    await _notifController.close();
    await _tokenController.close();
  }
}

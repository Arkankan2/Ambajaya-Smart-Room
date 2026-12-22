import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_room_monitoring/main.dart';
import 'package:smart_room_monitoring/models/sensor_model.dart';
import 'package:smart_room_monitoring/models/weather_model.dart';
import 'package:smart_room_monitoring/pages/monitoring_page.dart';
import 'package:smart_room_monitoring/services/auth_service.dart';
import 'package:smart_room_monitoring/services/fcm_service.dart';
import 'package:smart_room_monitoring/services/firebase_service.dart';
import 'package:smart_room_monitoring/services/firestore_service.dart';
import 'package:smart_room_monitoring/services/history_service.dart';
import 'package:smart_room_monitoring/services/weather_api_service.dart';
import 'package:smart_room_monitoring/state/auth_provider.dart';
import 'package:smart_room_monitoring/state/smart_room_provider.dart';
import 'package:smart_room_monitoring/storage/local_database_helper.dart';
import 'package:smart_room_monitoring/storage/preferences_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
        const SensorData(ldrValue: 400).classifyLight(limit),
        LightCondition.bright,
      );
      expect(
        const SensorData(ldrValue: 1000).classifyLight(limit),
        LightCondition.dim,
      );
      expect(
        const SensorData(ldrValue: 2200).classifyLight(limit),
        LightCondition.dark,
      );
    });
  });

  group('Provider state management', () {
    test(
      'AuthProvider manages email/password sign in, register, and sign out',
      () async {
        final auth = AuthProvider(authService: FakeAuthService());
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
        expect(auth.uid, isNotNull);

        await auth.signOut();
        expect(auth.isAuthenticated, isFalse);
        expect(auth.uid, isNull);

        final regOk = await auth.register(
          email: 'baru@kampus.ac.id',
          password: 'password123',
        );
        expect(regOk, isTrue);
        expect(auth.isAuthenticated, isTrue);
        expect(auth.userEmail, 'baru@kampus.ac.id');
      },
    );

    test(
      'SmartRoomProvider updates mode, buzzer, and settings via services',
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
          firestoreService: FakeFirestoreService(),
          fcmService: FakeFcmService(),
          localDb: FakeLocalDatabaseStore(),
          preferencesStore: FakePreferencesStore(),
        );
        await provider.initialize();

        final modeRes = await provider.setMode(RoomMode.manual);
        expect(modeRes.success, isTrue);
        expect(provider.roomState.control?.mode, RoomMode.manual);

        final buzzerRes = await provider.setBuzzer(true);
        expect(buzzerRes.success, isTrue);
        expect(provider.roomState.control?.buzzer, isTrue);

        final ledRes = await provider.setLed(true);
        expect(ledRes.success, isTrue);
        expect(provider.roomState.control?.led, isTrue);

        final saveRes = await provider.updateLdrLimit(1900);
        expect(saveRes.success, isTrue);
        expect(provider.roomState.settings.ldrLimit, 1900);
        expect(provider.historyEntries, isNotEmpty);

        provider.dispose();
        await dataService.dispose();
        await historyService.dispose();
      },
    );

    test('SmartRoomProvider loads offline SQLite cache and syncs pending edits when online', () async {
      final now = DateTime.now();
      final fakeDb = FakeLocalDatabaseStore();
      await fakeDb.upsertSensorCache(
        CachedRoomSnapshot(
          temperature: 27.5,
          humidity: 61.0,
          irDetected: false,
          ldrValue: 1650,
          buzzer: false,
          mode: RoomMode.automatic,
          settings: const RoomSettings.defaults(),
          updatedAtMs: now.millisecondsSinceEpoch,
        ),
      );

      final dataService = FakeRoomDataService(
        const SmartRoomState(
          sensors: null,
          control: null,
          settings: RoomSettings.defaults(),
          espStatus: EspConnectionStatus.waiting,
          isLoading: false,
          isFirebaseConnected: false,
        ),
      );
      final historyService = FakeRoomHistoryService(const []);
      final provider = SmartRoomProvider(
        dataService: dataService,
        historyService: historyService,
        firestoreService: FakeFirestoreService(),
        fcmService: FakeFcmService(),
        localDb: fakeDb,
        preferencesStore: FakePreferencesStore(),
      );
      await provider.initialize();

      // Saat offline, cache SQLite tetap tampil
      expect(provider.roomState.sensors?.temperature, 27.5);
      expect(provider.roomState.isCachedOffline, isTrue);

      // Perubahan pengaturan saat offline disimpan sebagai draf di SQLite
      final offlineRes = await provider.updateLdrLimit(2100);
      expect(offlineRes.success, isTrue);
      expect(provider.pendingSyncCount, 1);

      // Saat online kembali, data otomatis tersinkron ke cloud service
      dataService.emit(
        SmartRoomState(
          sensors: SensorData(
            temperature: 28.0,
            humidity: 62.0,
            irDetected: false,
            ldrValue: 2200,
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
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(dataService.lastSavedSettings?.ldrLimit, 2100);
      expect(provider.pendingSyncCount, 0);

      provider.dispose();
      await dataService.dispose();
      await historyService.dispose();
    });
  });

  group('Local Storage (shared_preferences & SQLite)', () {
    test(
      'PreferencesService persists city, temperature unit, and alert flag',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefsService = PreferencesService();

        final initial = await prefsService.load();
        expect(initial.weatherCity, 'Jakarta');
        expect(initial.temperatureUnit, TemperatureUnit.celsius);
        expect(initial.alertsEnabled, isTrue);

        await prefsService.setWeatherCity('Bandung');
        await prefsService.setTemperatureUnit(TemperatureUnit.fahrenheit);
        await prefsService.setAlertsEnabled(false);

        final updated = await prefsService.load();
        expect(updated.weatherCity, 'Bandung');
        expect(updated.temperatureUnit, TemperatureUnit.fahrenheit);
        expect(updated.alertsEnabled, isFalse);
        expect(
          updated.temperatureUnit.convertFromCelsius(25.0),
          closeTo(77.0, 0.01),
        );
      },
    );

    test('LocalDatabaseHelper performs CRUD with parameterized queries on 2 tables', () async {
      sqfliteFfiInit();
      final db = LocalDatabaseHelper(
        databaseFactoryOverride: databaseFactoryFfi,
        customDbPathOverride: inMemoryDatabasePath,
      );
      await db.initialize();

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await db.upsertSensorCache(
        CachedRoomSnapshot(
          temperature: 30.2,
          humidity: 68.0,
          irDetected: true,
          ldrValue: 1400,
          buzzer: true,
          led: true,
          mode: RoomMode.manual,
          settings: const RoomSettings(
            temperatureLimit: 31.0,
            humidityLimit: 75.0,
            ldrLimit: 1300,
          ),
          outdoorTemp: 26.9,
          outdoorHumidity: 85,
          outdoorCity: 'Bandung',
          updatedAtMs: nowMs,
        ),
      );

      final loadedCache = await db.getSensorCache();
      expect(loadedCache, isNotNull);
      expect(loadedCache!.temperature, 30.2);
      expect(loadedCache.irDetected, isTrue);
      expect(loadedCache.led, isTrue);
      expect(loadedCache.outdoorCity, 'Bandung');

      await db.insertOfflineEvent(
        HistoryEntry(
          id: 'evt_1',
          category: HistoryCategory.settings,
          severity: HistorySeverity.info,
          title: 'Draf Offline',
          description: 'Disimpan saat offline',
          timestampMs: nowMs,
          source: 'offline',
          isSynced: false,
        ),
        uid: 'user_1',
      );

      var pending = await db.getPendingSyncEvents();
      expect(pending.length, 1);
      expect(pending.first.id, 'evt_1');

      await db.markEventSynced('evt_1');
      pending = await db.getPendingSyncEvents();
      expect(pending, isEmpty);

      final allEvents = await db.getOfflineEvents();
      expect(allEvents.length, 1);
      expect(allEvents.first.isSynced, isTrue);

      await db.deleteOfflineEvent('evt_1');
      expect(await db.getOfflineEvents(), isEmpty);

      await db.deleteSensorCache();
      expect(await db.getSensorCache(), isNull);

      await db.close();
    });
  });

  group('REST API models and WeatherApiService', () {
    test(
      'WeatherModel and RoomReport serialize fromJson and toJson accurately',
      () {
        final weather = WeatherModel.fromJson({
          'latitude': -6.2,
          'longitude': 106.8,
          'current': {
            'temperature_2m': 27.4,
            'relative_humidity_2m': 84,
            'weather_code': 3,
          },
        }, locationName: 'Jakarta');
        expect(weather.outdoorTemp, 27.4);
        expect(weather.outdoorHumidity, 84);
        expect(weather.weatherLabel, 'Berawan');
        expect(weather.toJson()['location_name'], 'Jakarta');

        const req = RoomReportRequest(
          title: 'Laporan Uji',
          body: 'Suhu normal',
          userId: 1,
          indoorTemp: 28.0,
          outdoorTemp: 27.4,
          locationName: 'Jakarta',
        );
        final roundTrip = RoomReportRequest.fromJson(req.toJson());
        expect(roundTrip.title, 'Laporan Uji');
        expect(roundTrip.indoorTemp, 28.0);
      },
    );

    test('WeatherApiService handles GET success, empty, server error, timeout, and POST', () async {
      final successClient = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'latitude': -6.2,
              'longitude': 106.8,
              'current': {
                'temperature_2m': 26.8,
                'relative_humidity_2m': 88,
                'weather_code': 0,
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'id': 101, 'title': 'Ok', 'body': 'Terkirim'}),
          201,
        );
      });

      final api = WeatherApiService(client: successClient);
      final weather = await api.fetchCurrentWeather(CityLocation.presets.first);
      expect(weather, isNotNull);
      expect(weather!.outdoorTemp, 26.8);

      final report = await api.sendRoomReport(
        const RoomReportRequest(
          title: 'Ok',
          body: 'Terkirim',
          userId: 1,
          indoorTemp: 28.0,
          outdoorTemp: 26.8,
          locationName: 'Jakarta',
        ),
      );
      expect(report.id, 101);
      api.dispose();

      final emptyApi = WeatherApiService(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      expect(
        await emptyApi.fetchCurrentWeather(CityLocation.presets.first),
        isNull,
      );
      emptyApi.dispose();

      final errorApi = WeatherApiService(
        client: MockClient((_) async => http.Response('error', 503)),
      );
      expect(
        () => errorApi.fetchCurrentWeather(CityLocation.presets.first),
        throwsA(
          isA<WeatherApiException>().having(
            (e) => e.type,
            'type',
            WeatherApiErrorType.server,
          ),
        ),
      );
      errorApi.dispose();

      final timeoutApi = WeatherApiService(
        timeout: const Duration(milliseconds: 20),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return http.Response('{}', 200);
        }),
      );
      expect(
        () => timeoutApi.fetchCurrentWeather(CityLocation.presets.first),
        throwsA(
          isA<WeatherApiException>().having(
            (e) => e.type,
            'type',
            WeatherApiErrorType.timeout,
          ),
        ),
      );
      timeoutApi.dispose();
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

        await tester.scrollUntilVisible(
          find.text('Perangkat Cloud Firestore'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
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
          scrollable: find.byType(Scrollable).last,
        );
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

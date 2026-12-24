import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_room_monitoring/models/sensor_model.dart';
import 'package:smart_room_monitoring/models/weather_model.dart';
import 'package:smart_room_monitoring/services/weather_api_service.dart';
import 'package:smart_room_monitoring/state/auth_provider.dart';
import 'package:smart_room_monitoring/state/smart_room_provider.dart';
import 'package:smart_room_monitoring/storage/local_database_helper.dart';
import 'package:smart_room_monitoring/storage/preferences_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fakes.dart';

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
      'SmartRoomProvider updates mode, buzzer, led, and settings via services',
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

      expect(provider.roomState.sensors?.temperature, 27.5);
      expect(provider.roomState.isCachedOffline, isTrue);

      final offlineRes = await provider.updateLdrLimit(2100);
      expect(offlineRes.success, isTrue);
      expect(provider.pendingSyncCount, 1);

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
}

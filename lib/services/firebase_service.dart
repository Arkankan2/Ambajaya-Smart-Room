import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/sensor_model.dart';
import '../utils/constants.dart';

/// Abstraksi layanan data Smart Room agar UI terpisah dari logika Firebase
/// dan mudah diuji dengan unit/widget test.
abstract class RoomDataService {
  Stream<SmartRoomState> get stateStream;
  SmartRoomState get currentState;

  Future<void> initialize();
  Future<void> retryConnection();
  Future<void> setMode(RoomMode mode);
  Future<void> setBuzzer(bool active);
  Future<void> setLed(bool active);
  Future<void> saveSettings(RoomSettings settings);
  Future<void> dispose();
}

/// Implementasi Firebase Realtime Database untuk komunikasi real-time dengan ESP32.
class FirebaseService implements RoomDataService {
  FirebaseService({
    FirebaseDatabase? database,
    this.databaseUrlOverride,
  }) : _injectedDatabase = database;

  final FirebaseDatabase? _injectedDatabase;
  final String? databaseUrlOverride;

  final StreamController<SmartRoomState> _stateController =
      StreamController<SmartRoomState>.broadcast();

  FirebaseDatabase? _database;
  StreamSubscription<DatabaseEvent>? _roomSubscription;
  StreamSubscription<DatabaseEvent>? _connectedSubscription;
  Timer? _offlineWatchdogTimer;

  SensorData? _latestSensors;
  ControlData? _latestControl;
  RoomSettings _latestSettings = const RoomSettings.defaults();
  bool _hasReceivedSnapshot = false;
  bool _isFirebaseConnected = false;
  String? _errorMessage;
  bool _isLoading = true;

  int? _lastRawTimestampValue;
  DateTime? _lastObservedUpdateAt;

  SmartRoomState _currentState = const SmartRoomState(
    sensors: null,
    control: null,
    settings: RoomSettings.defaults(),
    espStatus: EspConnectionStatus.waiting,
    isLoading: true,
    isFirebaseConnected: false,
  );

  @override
  Stream<SmartRoomState> get stateStream => _stateController.stream;

  @override
  SmartRoomState get currentState => _currentState;

  DatabaseReference get _rootRef => _database!.ref(AppConstants.dbRoot);

  @override
  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    _emitState();

    try {
      if (_injectedDatabase != null) {
        _database = _injectedDatabase;
      } else {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp();
        }
        final url = databaseUrlOverride;
        final db = (url != null && url.isNotEmpty)
            ? FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: url)
            : FirebaseDatabase.instance;
        _configurePersistence(db);
        _database = db;
      }

      _attachListeners();
      _startOfflineWatchdog();
    } on FirebaseException catch (e) {
      _isLoading = false;
      _errorMessage = _friendlyFirebaseError(e);
      _emitState();
    } catch (e) {
      _isLoading = false;
      _errorMessage =
          'Gagal menginisialisasi Firebase Realtime Database: $e';
      _emitState();
    }
  }

  @override
  Future<void> retryConnection() async {
    await _cancelSubscriptions();
    await initialize();
  }

  void _configurePersistence(FirebaseDatabase db) {
    try {
      db.setPersistenceEnabled(true);
      db.ref(AppConstants.dbSettingsPath).keepSynced(true);
      db.ref(AppConstants.dbControlPath).keepSynced(true);
    } catch (_) {
      // Abaikan jika sudah diinisialisasi sebelumnya atau tidak didukung platform.
    }
  }

  void _attachListeners() {
    final db = _database;
    if (db == null) return;

    _connectedSubscription = db.ref('.info/connected').onValue.listen(
      (event) {
        final connected = event.snapshot.value == true;
        if (connected == _isFirebaseConnected) return;
        _isFirebaseConnected = connected;
        _emitState();
      },
      onError: (_) {
        if (!_isFirebaseConnected) return;
        _isFirebaseConnected = false;
        _emitState();
      },
    );

    _roomSubscription = _rootRef.onValue.listen(
      (event) {
        _isLoading = false;
        _errorMessage = null;
        _hasReceivedSnapshot = true;

        final raw = event.snapshot.value;
        if (raw is Map) {
          final sensorsMap = raw['sensors'];
          final controlMap = raw['control'];
          final settingsMap = raw['settings'];

          _latestSensors = sensorsMap is Map
              ? SensorData.fromMap(sensorsMap)
              : null;
          _latestControl = controlMap is Map
              ? ControlData.fromMap(controlMap)
              : null;
          _latestSettings = settingsMap is Map
              ? RoomSettings.fromMap(settingsMap)
              : const RoomSettings.defaults();

          _trackTimestampObservation(_latestSensors);
        } else {
          _latestSensors = null;
          _latestControl = null;
          _latestSettings = const RoomSettings.defaults();
        }

        _emitState();
      },
      onError: (Object error) {
        _isLoading = false;
        _errorMessage =
            'Gagal membaca data real-time Firebase: $error';
        _emitState();
      },
    );
  }

  void _trackTimestampObservation(SensorData? sensors) {
    final rawTs = sensors?.lastUpdate;
    if (rawTs == null || rawTs <= 0) {
      _lastRawTimestampValue = rawTs;
      _lastObservedUpdateAt = null;
      return;
    }

    final epochDt = sensors?.lastUpdateDateTime;
    if (epochDt != null) {
      _lastRawTimestampValue = rawTs;
      _lastObservedUpdateAt = epochDt;
      return;
    }

    // Jika ESP32 mengirim counter uptime (bukan Unix timestamp), catat waktu terima
    // saat nilai counter berubah agar status offline tetap terdeteksi.
    if (_lastRawTimestampValue != rawTs) {
      _lastRawTimestampValue = rawTs;
      _lastObservedUpdateAt = DateTime.now();
    }
  }

  void _startOfflineWatchdog() {
    _offlineWatchdogTimer?.cancel();
    _offlineWatchdogTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) {
        if (_isLoading || !_hasReceivedSnapshot) return;
        // Hanya emit saat status online/offline benar-benar berubah
        // agar UI tidak melakukan rebuild setiap detik secara sia-sia.
        if (_evaluateEspStatus() != _currentState.espStatus) {
          _emitState();
        }
      },
    );
  }

  EspConnectionStatus _evaluateEspStatus() {
    final sensors = _latestSensors;
    final rawTs = sensors?.lastUpdate;
    if (sensors == null || rawTs == null || rawTs <= 0) {
      return EspConnectionStatus.waiting;
    }

    final referenceTime = sensors.lastUpdateDateTime ?? _lastObservedUpdateAt;
    if (referenceTime == null) {
      return EspConnectionStatus.waiting;
    }

    final age = DateTime.now().difference(referenceTime);
    if (age > AppConstants.espOfflineThreshold) {
      return EspConnectionStatus.offline;
    }
    return EspConnectionStatus.online;
  }

  void _emitState() {
    if (_stateController.isClosed) return;
    final nextEspStatus = _evaluateEspStatus();
    final nextState = SmartRoomState(
      sensors: _latestSensors,
      control: _latestControl,
      settings: _latestSettings,
      espStatus: nextEspStatus,
      lastObservedUpdateAt: _lastObservedUpdateAt,
      isLoading: _isLoading,
      isFirebaseConnected: _isFirebaseConnected,
      errorMessage: _errorMessage,
      isMockup: false,
    );

    final unchanged = _currentState.sensors == nextState.sensors &&
        _currentState.control == nextState.control &&
        _currentState.settings == nextState.settings &&
        _currentState.espStatus == nextState.espStatus &&
        _currentState.isLoading == nextState.isLoading &&
        _currentState.isFirebaseConnected == nextState.isFirebaseConnected &&
        _currentState.errorMessage == nextState.errorMessage;
    if (unchanged && _hasReceivedSnapshot) return;

    _currentState = nextState;
    _stateController.add(_currentState);
  }

  @override
  Future<void> setMode(RoomMode mode) async {
    final db = _database;
    if (db == null) {
      throw StateError('Firebase belum terhubung.');
    }

    // Pembaruan terstruktur pada node control agar perpindahan mode tidak bentrok.
    final updates = <String, dynamic>{
      AppConstants.keyMode: mode.firebaseValue,
    };
    if (mode == RoomMode.manual && _latestControl == null) {
      updates[AppConstants.keyBuzzer] = false;
    }

    await db.ref(AppConstants.dbControlPath).update(updates);
  }

  @override
  Future<void> setBuzzer(bool active) async {
    final db = _database;
    if (db == null) {
      throw StateError('Firebase belum terhubung.');
    }

    final currentMode = _latestControl?.mode ?? RoomMode.automatic;
    if (currentMode != RoomMode.manual) {
      throw StateError(
        'Kontrol buzzer manual hanya diizinkan pada Mode Manual.',
      );
    }

    await db.ref(AppConstants.dbControlPath).update({
      AppConstants.keyBuzzer: active,
      AppConstants.keyMode: AppConstants.modeManual,
    });
  }

  @override
  Future<void> setLed(bool active) async {
    final db = _database;
    if (db == null) {
      throw StateError('Firebase belum terhubung.');
    }

    await db.ref(AppConstants.dbControlPath).update({
      AppConstants.keyLed: active,
    });
  }

  @override
  Future<void> saveSettings(RoomSettings settings) async {
    final db = _database;
    if (db == null) {
      throw StateError('Firebase belum terhubung.');
    }

    await db.ref(AppConstants.dbSettingsPath).update(settings.toMap());
  }

  String _friendlyFirebaseError(FirebaseException e) {
    if (e.code == 'not-initialized' ||
        (e.message?.contains('google-services') ?? false) ||
        (e.message?.contains('FirebaseApp') ?? false)) {
      return 'Konfigurasi Firebase belum tersedia. Pastikan google-services.json sudah dipasang di android/app/.';
    }
    return 'Kesalahan Firebase (${e.code}): ${e.message ?? 'Tidak diketahui'}';
  }

  Future<void> _cancelSubscriptions() async {
    _offlineWatchdogTimer?.cancel();
    _offlineWatchdogTimer = null;
    await _roomSubscription?.cancel();
    _roomSubscription = null;
    await _connectedSubscription?.cancel();
    _connectedSubscription = null;
  }

  @override
  Future<void> dispose() async {
    await _cancelSubscriptions();
    await _stateController.close();
  }
}

import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/sensor_model.dart';
import '../utils/constants.dart';

/// Abstraksi layanan riwayat aktivitas agar terpisah dari UI dan mudah diuji.
abstract class RoomHistoryService {
  Stream<List<HistoryEntry>> get historyStream;
  List<HistoryEntry> get currentEntries;

  Future<void> initialize();
  Future<void> processStateTransition(SmartRoomState state);
  Future<void> logEvent({
    required HistoryCategory category,
    required HistorySeverity severity,
    required String title,
    required String description,
    String source = 'app',
  });
  Future<void> clearHistory();
  Future<void> dispose();
}

/// Layanan pencatatan & pembacaan riwayat aktivitas di `smart_room/history`
/// tanpa mengganggu struktur utama `sensors`, `control`, dan `settings`.
class HistoryService implements RoomHistoryService {
  HistoryService({
    FirebaseDatabase? database,
    this.databaseUrlOverride,
  }) : _injectedDatabase = database;

  final FirebaseDatabase? _injectedDatabase;
  final String? databaseUrlOverride;

  final StreamController<List<HistoryEntry>> _historyController =
      StreamController<List<HistoryEntry>>.broadcast();

  FirebaseDatabase? _database;
  StreamSubscription<DatabaseEvent>? _historySubscription;
  List<HistoryEntry> _entries = const [];

  // Snapshot kondisi sebelumnya untuk mendeteksi transisi event secara akurat
  bool _hasBaseline = false;
  bool _prevTempAlert = false;
  bool _prevHumidityAlert = false;
  bool _prevIrDetected = false;
  LightCondition? _prevLightCondition;
  bool _prevBuzzer = false;
  bool _prevLed = false;
  RoomMode? _prevMode;

  // Cooldown per kategori sensor agar osilasi nilai di sekitar batas tidak membanjiri RTDB
  static const Duration _sensorLogCooldown = Duration(seconds: 30);
  final Map<HistoryCategory, DateTime> _lastLoggedAt = {};

  bool _canLogWithCooldown(HistoryCategory category) {
    final last = _lastLoggedAt[category];
    if (last == null) return true;
    return DateTime.now().difference(last) >= _sensorLogCooldown;
  }

  @override
  Stream<List<HistoryEntry>> get historyStream => _historyController.stream;

  @override
  List<HistoryEntry> get currentEntries => _entries;

  DatabaseReference get _historyRef =>
      _database!.ref(AppConstants.dbHistoryPath);

  @override
  Future<void> initialize() async {
    try {
      if (_injectedDatabase != null) {
        _database = _injectedDatabase;
      } else {
        if (Firebase.apps.isEmpty) {
          return;
        }
        final url = databaseUrlOverride;
        _database = (url != null && url.isNotEmpty)
            ? FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: url)
            : FirebaseDatabase.instance;
      }

      await _historySubscription?.cancel();
      _historySubscription = _historyRef
          .orderByChild('timestamp')
          .limitToLast(AppConstants.historyFetchLimit)
          .onValue
          .listen(
        (event) {
          final raw = event.snapshot.value;
          final parsed = <HistoryEntry>[];
          if (raw is Map) {
            raw.forEach((key, value) {
              if (value is Map) {
                parsed.add(HistoryEntry.fromMap(key.toString(), value));
              }
            });
          }
          parsed.sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
          _entries = parsed;
          if (!_historyController.isClosed) {
            _historyController.add(_entries);
          }
        },
      );
    } catch (_) {
      // Kegagalan inisialisasi Firebase utama sudah dilaporkan oleh FirebaseService.
    }
  }

  /// Mendeteksi perubahan status sensor, buzzer, dan mode dari snapshot real-time
  /// lalu mencatatnya ke `smart_room/history` saat terjadi perubahan status.
  @override
  Future<void> processStateTransition(SmartRoomState state) async {
    if (state.isLoading || state.errorMessage != null || state.isMockup) return;
    final sensors = state.sensors;
    final control = state.control;
    if (sensors == null && control == null) return;

    final tempAlert = state.isTemperatureAlert;
    final humidityAlert = state.isHumidityAlert;
    final irDetected = sensors?.irDetected ?? false;
    final lightCond = state.lightCondition;
    final buzzer = control?.buzzer ?? false;
    final led = control?.led ?? false;
    final mode = control?.mode;

    if (!_hasBaseline) {
      _hasBaseline = true;
      _prevTempAlert = tempAlert;
      _prevHumidityAlert = humidityAlert;
      _prevIrDetected = irDetected;
      _prevLightCondition = lightCond;
      _prevBuzzer = buzzer;
      _prevLed = led;
      _prevMode = mode;
      return;
    }

    if (tempAlert && !_prevTempAlert && _canLogWithCooldown(HistoryCategory.temperature)) {
      _lastLoggedAt[HistoryCategory.temperature] = DateTime.now();
      await logEvent(
        category: HistoryCategory.temperature,
        severity: HistorySeverity.warning,
        title: 'Suhu Melewati Batas',
        description:
            'Suhu mencapai ${sensors?.temperature?.toStringAsFixed(1)} °C (batas ${state.settings.temperatureLimit.toStringAsFixed(1)} °C).',
        source: 'sensor',
      );
    }
    _prevTempAlert = tempAlert;

    if (humidityAlert &&
        !_prevHumidityAlert &&
        _canLogWithCooldown(HistoryCategory.humidity)) {
      _lastLoggedAt[HistoryCategory.humidity] = DateTime.now();
      await logEvent(
        category: HistoryCategory.humidity,
        severity: HistorySeverity.warning,
        title: 'Kelembapan Melewati Batas',
        description:
            'Kelembapan mencapai ${sensors?.humidity?.toStringAsFixed(1)} % (batas ${state.settings.humidityLimit.toStringAsFixed(1)} %).',
        source: 'sensor',
      );
    }
    _prevHumidityAlert = humidityAlert;

    if (irDetected &&
        !_prevIrDetected &&
        _canLogWithCooldown(HistoryCategory.irObject)) {
      _lastLoggedAt[HistoryCategory.irObject] = DateTime.now();
      await logEvent(
        category: HistoryCategory.irObject,
        severity: HistorySeverity.info,
        title: 'Objek Terdeteksi (FC-51)',
        description:
            'Sensor inframerah mendeteksi keberadaan objek di area pantauan.',
        source: 'sensor',
      );
    }
    _prevIrDetected = irDetected;

    if (lightCond != null &&
        _prevLightCondition != null &&
        lightCond != _prevLightCondition &&
        _canLogWithCooldown(HistoryCategory.light)) {
      _lastLoggedAt[HistoryCategory.light] = DateTime.now();
      await logEvent(
        category: HistoryCategory.light,
        severity: lightCond == LightCondition.dark
            ? HistorySeverity.warning
            : HistorySeverity.info,
        title: 'Perubahan Kondisi Cahaya',
        description:
            'Kondisi cahaya berubah dari ${_prevLightCondition!.label} menjadi ${lightCond.label} (${sensors?.ldrValue ?? '-'} ADC).',
        source: 'sensor',
      );
    }
    if (lightCond != null) {
      _prevLightCondition = lightCond;
    }

    if (buzzer != _prevBuzzer) {
      await logEvent(
        category: HistoryCategory.buzzer,
        severity: buzzer ? HistorySeverity.alert : HistorySeverity.info,
        title: buzzer ? 'Buzzer Aktif' : 'Buzzer Nonaktif',
        description: buzzer
            ? 'Buzzer peringatan diaktifkan.'
            : 'Buzzer peringatan dimatikan.',
        source: 'control',
      );
      _prevBuzzer = buzzer;
    }

    if (led != _prevLed) {
      await logEvent(
        category: HistoryCategory.led,
        severity: HistorySeverity.info,
        title: led ? 'Lampu LED Menyala' : 'Lampu LED Mati',
        description: led
            ? 'Lampu LED indikator dinyalakan.'
            : 'Lampu LED indikator dimatikan.',
        source: 'control',
      );
      _prevLed = led;
    }

    if (mode != null && _prevMode != null && mode != _prevMode) {
      await logEvent(
        category: HistoryCategory.mode,
        severity: HistorySeverity.info,
        title: 'Perubahan Mode Sistem',
        description:
            'Mode berubah dari ${_prevMode!.label} ke ${mode.label}.',
        source: 'control',
      );
    }
    if (mode != null) {
      _prevMode = mode;
    }
  }

  @override
  Future<void> logEvent({
    required HistoryCategory category,
    required HistorySeverity severity,
    required String title,
    required String description,
    String source = 'app',
  }) async {
    final db = _database;
    if (db == null) return;

    await _historyRef.push().set({
      'category': category.name,
      'severity': severity.name,
      'title': title,
      'description': description,
      'timestamp': ServerValue.timestamp,
      'source': source,
    });
  }

  @override
  Future<void> clearHistory() async {
    final db = _database;
    if (db == null) return;
    await _historyRef.remove();
  }

  @override
  Future<void> dispose() async {
    await _historySubscription?.cancel();
    _historySubscription = null;
    await _historyController.close();
  }
}

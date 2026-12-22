import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/sensor_model.dart';
import '../utils/constants.dart';

/// Data cache kondisi ruangan & cuaca luar terakhir yang disimpan di SQLite (`sensor_cache`).
class CachedRoomSnapshot {
  const CachedRoomSnapshot({
    this.id = 'latest',
    this.temperature,
    this.humidity,
    this.irDetected,
    this.ldrValue,
    this.buzzer = false,
    this.led = false,
    this.mode = RoomMode.automatic,
    this.settings = const RoomSettings.defaults(),
    this.outdoorTemp,
    this.outdoorHumidity,
    this.outdoorCity,
    required this.updatedAtMs,
  });

  final String id;
  final double? temperature;
  final double? humidity;
  final bool? irDetected;
  final int? ldrValue;
  final bool buzzer;
  final bool led;
  final RoomMode mode;
  final RoomSettings settings;
  final double? outdoorTemp;
  final int? outdoorHumidity;
  final String? outdoorCity;
  final int updatedAtMs;

  SensorData toSensorData() {
    return SensorData(
      temperature: temperature,
      humidity: humidity,
      irDetected: irDetected,
      ldrValue: ldrValue,
      lastUpdate: updatedAtMs,
    );
  }

  ControlData toControlData() {
    return ControlData(buzzer: buzzer, led: led, mode: mode);
  }

  factory CachedRoomSnapshot.fromDbMap(Map<String, dynamic> map) {
    return CachedRoomSnapshot(
      id: map['id']?.toString() ?? 'latest',
      temperature: (map['temperature'] as num?)?.toDouble(),
      humidity: (map['humidity'] as num?)?.toDouble(),
      irDetected:
          map['ir_detected'] == null ? null : (map['ir_detected'] as int) != 0,
      ldrValue: map['ldr_value'] as int?,
      buzzer: (map['buzzer'] as int? ?? 0) != 0,
      led: (map['led'] as int? ?? 0) != 0,
      mode: RoomMode.fromString(map['mode']?.toString()),
      settings: RoomSettings(
        temperatureLimit: (map['temp_limit'] as num?)?.toDouble() ??
            AppConstants.defaultTemperatureLimit,
        humidityLimit: (map['hum_limit'] as num?)?.toDouble() ??
            AppConstants.defaultHumidityLimit,
        ldrLimit:
            map['ldr_limit'] as int? ?? AppConstants.defaultLdrLimit,
      ),
      outdoorTemp: (map['outdoor_temp'] as num?)?.toDouble(),
      outdoorHumidity: map['outdoor_humidity'] as int?,
      outdoorCity: map['outdoor_city']?.toString(),
      updatedAtMs: map['updated_at'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'temperature': temperature,
      'humidity': humidity,
      'ir_detected': irDetected == null ? null : (irDetected! ? 1 : 0),
      'ldr_value': ldrValue,
      'buzzer': buzzer ? 1 : 0,
      'led': led ? 1 : 0,
      'mode': mode.firebaseValue,
      'temp_limit': settings.temperatureLimit,
      'hum_limit': settings.humidityLimit,
      'ldr_limit': settings.ldrLimit,
      'outdoor_temp': outdoorTemp,
      'outdoor_humidity': outdoorHumidity,
      'outdoor_city': outdoorCity,
      'updated_at': updatedAtMs,
    };
  }
}

/// Kontrak penyimpanan SQLite lokal agar terpisah dari UI dan mudah diuji.
abstract class LocalDatabaseStore {
  Future<void> initialize();
  Future<void> upsertSensorCache(CachedRoomSnapshot snapshot);
  Future<CachedRoomSnapshot?> getSensorCache({String id = 'latest'});
  Future<void> deleteSensorCache({String id = 'latest'});

  Future<void> insertOfflineEvent(
    HistoryEntry entry, {
    String uid = 'local',
  });
  Future<List<HistoryEntry>> getOfflineEvents({int limit = 100});
  Future<List<HistoryEntry>> getPendingSyncEvents();
  Future<void> markEventSynced(String id);
  Future<void> deleteOfflineEvent(String id);
  Future<void> clearOfflineEvents();
  Future<void> close();
}

/// Helper SQLite dengan 2 tabel (`sensor_cache` dan `offline_events`)
/// serta operasi CRUD menggunakan parameterized query (`?`).
class LocalDatabaseHelper implements LocalDatabaseStore {
  LocalDatabaseHelper({
    DatabaseFactory? databaseFactoryOverride,
    String? customDbPathOverride,
  })  : _databaseFactory = databaseFactoryOverride,
        _customDbPath = customDbPathOverride;

  static const String dbName = 'ambajaya_smartroom.db';
  static const int dbVersion = 2;
  static const String tableSensorCache = 'sensor_cache';
  static const String tableOfflineEvents = 'offline_events';

  final DatabaseFactory? _databaseFactory;
  final String? _customDbPath;
  Database? _db;

  Future<Database> _getDatabase() async {
    if (_db != null && _db!.isOpen) return _db!;
    await initialize();
    return _db!;
  }

  @override
  Future<void> initialize() async {
    if (_db != null && _db!.isOpen) return;

    final factory = _databaseFactory ?? databaseFactory;
    final path = _customDbPath ?? p.join(await factory.getDatabasesPath(), dbName);

    _db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: dbVersion,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE $tableSensorCache (
              id TEXT PRIMARY KEY,
              temperature REAL,
              humidity REAL,
              ir_detected INTEGER,
              ldr_value INTEGER,
              buzzer INTEGER NOT NULL DEFAULT 0,
              led INTEGER NOT NULL DEFAULT 0,
              mode TEXT NOT NULL,
              temp_limit REAL NOT NULL,
              hum_limit REAL NOT NULL,
              ldr_limit INTEGER NOT NULL,
              outdoor_temp REAL,
              outdoor_humidity INTEGER,
              outdoor_city TEXT,
              updated_at INTEGER NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE $tableOfflineEvents (
              id TEXT PRIMARY KEY,
              uid TEXT NOT NULL,
              category TEXT NOT NULL,
              severity TEXT NOT NULL,
              title TEXT NOT NULL,
              description TEXT NOT NULL,
              timestamp_ms INTEGER NOT NULL,
              source TEXT NOT NULL,
              is_synced INTEGER NOT NULL DEFAULT 0
            )
          ''');
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'ALTER TABLE $tableSensorCache ADD COLUMN led INTEGER NOT NULL DEFAULT 0',
            );
          }
        },
      ),
    );
  }

  @override
  Future<void> upsertSensorCache(CachedRoomSnapshot snapshot) async {
    final db = await _getDatabase();
    await db.rawInsert(
      '''
      INSERT OR REPLACE INTO $tableSensorCache (
        id, temperature, humidity, ir_detected, ldr_value, buzzer, led, mode,
        temp_limit, hum_limit, ldr_limit, outdoor_temp, outdoor_humidity,
        outdoor_city, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        snapshot.id,
        snapshot.temperature,
        snapshot.humidity,
        snapshot.irDetected == null ? null : (snapshot.irDetected! ? 1 : 0),
        snapshot.ldrValue,
        snapshot.buzzer ? 1 : 0,
        snapshot.led ? 1 : 0,
        snapshot.mode.firebaseValue,
        snapshot.settings.temperatureLimit,
        snapshot.settings.humidityLimit,
        snapshot.settings.ldrLimit,
        snapshot.outdoorTemp,
        snapshot.outdoorHumidity,
        snapshot.outdoorCity,
        snapshot.updatedAtMs,
      ],
    );
  }

  @override
  Future<CachedRoomSnapshot?> getSensorCache({String id = 'latest'}) async {
    final db = await _getDatabase();
    final rows = await db.query(
      tableSensorCache,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return CachedRoomSnapshot.fromDbMap(rows.first);
  }

  @override
  Future<void> deleteSensorCache({String id = 'latest'}) async {
    final db = await _getDatabase();
    await db.delete(
      tableSensorCache,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> insertOfflineEvent(
    HistoryEntry entry, {
    String uid = 'local',
  }) async {
    final db = await _getDatabase();
    await db.rawInsert(
      '''
      INSERT OR REPLACE INTO $tableOfflineEvents (
        id, uid, category, severity, title, description, timestamp_ms, source, is_synced
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        entry.id,
        uid,
        entry.category.name,
        entry.severity.name,
        entry.title,
        entry.description,
        entry.timestampMs,
        entry.source,
        entry.isSynced ? 1 : 0,
      ],
    );
  }

  @override
  Future<List<HistoryEntry>> getOfflineEvents({int limit = 100}) async {
    final db = await _getDatabase();
    final rows = await db.query(
      tableOfflineEvents,
      orderBy: 'timestamp_ms DESC',
      limit: limit,
    );
    return rows.map(_mapRowToHistoryEntry).toList(growable: false);
  }

  @override
  Future<List<HistoryEntry>> getPendingSyncEvents() async {
    final db = await _getDatabase();
    final rows = await db.query(
      tableOfflineEvents,
      where: 'is_synced = ?',
      whereArgs: [0],
      orderBy: 'timestamp_ms ASC',
    );
    return rows.map(_mapRowToHistoryEntry).toList(growable: false);
  }

  @override
  Future<void> markEventSynced(String id) async {
    final db = await _getDatabase();
    await db.update(
      tableOfflineEvents,
      {'is_synced': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> deleteOfflineEvent(String id) async {
    final db = await _getDatabase();
    await db.delete(
      tableOfflineEvents,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> clearOfflineEvents() async {
    final db = await _getDatabase();
    await db.delete(tableOfflineEvents);
  }

  HistoryEntry _mapRowToHistoryEntry(Map<String, dynamic> row) {
    return HistoryEntry(
      id: row['id'].toString(),
      category: HistoryCategory.fromKey(row['category']?.toString()),
      severity: HistorySeverity.fromKey(row['severity']?.toString()),
      title: row['title']?.toString() ?? 'Aktivitas',
      description: row['description']?.toString() ?? '-',
      timestampMs: row['timestamp_ms'] as int? ?? 0,
      source: row['source']?.toString() ?? 'offline',
      isSynced: (row['is_synced'] as int? ?? 0) != 0,
    );
  }

  @override
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}

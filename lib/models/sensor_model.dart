import '../utils/constants.dart';

/// Kategori kondisi cahaya relatif berdasarkan nilai ADC mentah LDR (0–4095).
/// Tidak menggunakan satuan lux karena sensor LDR belum dikalibrasi.
enum LightCondition {
  bright('Terang'),
  dim('Redup'),
  dark('Gelap');

  const LightCondition(this.label);
  final String label;
}

/// Mode operasi sistem monitoring ruangan.
enum RoomMode {
  automatic(AppConstants.modeAutomatic, 'Otomatis'),
  manual(AppConstants.modeManual, 'Manual');

  const RoomMode(this.firebaseValue, this.label);
  final String firebaseValue;
  final String label;

  static RoomMode fromString(String? value) {
    if (value == AppConstants.modeManual) return RoomMode.manual;
    return RoomMode.automatic;
  }
}

/// Status koneksi perangkat keras ESP32 berdasarkan timestamp pembaruan sensor.
enum EspConnectionStatus {
  online('Online'),
  offline('Offline'),
  waiting('Menunggu Data');

  const EspConnectionStatus(this.label);
  final String label;
}

/// Data pembacaan sensor pada node `smart_room/sensors`.
class SensorData {
  const SensorData({
    this.temperature,
    this.humidity,
    this.irDetected,
    this.ldrValue,
    this.lastUpdate,
  });

  final double? temperature;
  final double? humidity;
  final bool? irDetected;
  final int? ldrValue;
  final int? lastUpdate;

  factory SensorData.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return const SensorData();
    return SensorData(
      temperature: _toDouble(map[AppConstants.keyTemperature]),
      humidity: _toDouble(map[AppConstants.keyHumidity]),
      irDetected: _toBool(map[AppConstants.keyIrDetected]),
      ldrValue: _toInt(map[AppConstants.keyLdrValue]),
      lastUpdate: _toInt(map[AppConstants.keyLastUpdate]),
    );
  }

  /// Mengonversi `last_update` menjadi [DateTime] jika bernilai Unix epoch (detik/ms).
  /// Mengembalikan null jika `last_update` belum tersedia, 0, atau bukan Unix timestamp.
  DateTime? get lastUpdateDateTime {
    final raw = lastUpdate;
    if (raw == null || raw <= 0) return null;
    if (raw >= 1000000000000) {
      return DateTime.fromMillisecondsSinceEpoch(raw);
    }
    if (raw >= 1000000000) {
      return DateTime.fromMillisecondsSinceEpoch(raw * 1000);
    }
    return null;
  }

  /// Mengklasifikasikan cahaya menjadi Terang, Redup, atau Gelap
  /// berdasarkan nilai ADC mentah (0–4095) dan batas `ldr_limit`.
  LightCondition? classifyLight(int ldrLimit) {
    final value = ldrValue;
    if (value == null) return null;
    if (value < ldrLimit) {
      return LightCondition.dark;
    }
    final brightThreshold = (ldrLimit + AppConstants.ldrBrightOffset)
        .clamp(AppConstants.ldrMinAdc, AppConstants.ldrMaxAdc);
    if (value >= brightThreshold) {
      return LightCondition.bright;
    }
    return LightCondition.dim;
  }

  SensorData copyWith({
    double? temperature,
    double? humidity,
    bool? irDetected,
    int? ldrValue,
    int? lastUpdate,
  }) {
    return SensorData(
      temperature: temperature ?? this.temperature,
      humidity: humidity ?? this.humidity,
      irDetected: irDetected ?? this.irDetected,
      ldrValue: ldrValue ?? this.ldrValue,
      lastUpdate: lastUpdate ?? this.lastUpdate,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SensorData &&
            other.temperature == temperature &&
            other.humidity == humidity &&
            other.irDetected == irDetected &&
            other.ldrValue == ldrValue &&
            other.lastUpdate == lastUpdate);
  }

  @override
  int get hashCode =>
      Object.hash(temperature, humidity, irDetected, ldrValue, lastUpdate);
}

/// Data kontrol aktuator pada node `smart_room/control`.
class ControlData {
  const ControlData({
    required this.buzzer,
    required this.mode,
  });

  final bool buzzer;
  final RoomMode mode;

  factory ControlData.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return const ControlData(buzzer: false, mode: RoomMode.automatic);
    }
    return ControlData(
      buzzer: _toBool(map[AppConstants.keyBuzzer]) ?? false,
      mode: RoomMode.fromString(map[AppConstants.keyMode]?.toString()),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      AppConstants.keyBuzzer: buzzer,
      AppConstants.keyMode: mode.firebaseValue,
    };
  }

  ControlData copyWith({
    bool? buzzer,
    RoomMode? mode,
  }) {
    return ControlData(
      buzzer: buzzer ?? this.buzzer,
      mode: mode ?? this.mode,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ControlData &&
            other.buzzer == buzzer &&
            other.mode == mode);
  }

  @override
  int get hashCode => Object.hash(buzzer, mode);
}

/// Pengaturan ambang batas pada node `smart_room/settings`.
class RoomSettings {
  const RoomSettings({
    required this.temperatureLimit,
    required this.humidityLimit,
    required this.ldrLimit,
  });

  const RoomSettings.defaults()
      : temperatureLimit = AppConstants.defaultTemperatureLimit,
        humidityLimit = AppConstants.defaultHumidityLimit,
        ldrLimit = AppConstants.defaultLdrLimit;

  final double temperatureLimit;
  final double humidityLimit;
  final int ldrLimit;

  factory RoomSettings.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return const RoomSettings.defaults();
    return RoomSettings(
      temperatureLimit: _toDouble(map[AppConstants.keyTemperatureLimit]) ??
          AppConstants.defaultTemperatureLimit,
      humidityLimit: _toDouble(map[AppConstants.keyHumidityLimit]) ??
          AppConstants.defaultHumidityLimit,
      ldrLimit: _toInt(map[AppConstants.keyLdrLimit]) ??
          AppConstants.defaultLdrLimit,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      AppConstants.keyTemperatureLimit: temperatureLimit,
      AppConstants.keyHumidityLimit: humidityLimit,
      AppConstants.keyLdrLimit: ldrLimit,
    };
  }

  RoomSettings copyWith({
    double? temperatureLimit,
    double? humidityLimit,
    int? ldrLimit,
  }) {
    return RoomSettings(
      temperatureLimit: temperatureLimit ?? this.temperatureLimit,
      humidityLimit: humidityLimit ?? this.humidityLimit,
      ldrLimit: ldrLimit ?? this.ldrLimit,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is RoomSettings &&
            other.temperatureLimit == temperatureLimit &&
            other.humidityLimit == humidityLimit &&
            other.ldrLimit == ldrLimit);
  }

  @override
  int get hashCode =>
      Object.hash(temperatureLimit, humidityLimit, ldrLimit);
}

/// Kategori entri riwayat aktivitas pada node `smart_room/history`.
enum HistoryCategory {
  temperature('Suhu'),
  humidity('Kelembapan'),
  irObject('Sensor FC-51'),
  light('Cahaya LDR'),
  buzzer('Buzzer'),
  mode('Mode'),
  settings('Pengaturan');

  const HistoryCategory(this.label);
  final String label;

  static HistoryCategory fromKey(String? key) {
    return HistoryCategory.values.firstWhere(
      (item) => item.name == key,
      orElse: () => HistoryCategory.temperature,
    );
  }
}

/// Tingkat urgensi log aktivitas.
enum HistorySeverity {
  info,
  warning,
  alert;

  static HistorySeverity fromKey(String? key) {
    return HistorySeverity.values.firstWhere(
      (item) => item.name == key,
      orElse: () => HistorySeverity.info,
    );
  }
}

/// Satu entri log aktivitas ruangan.
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.category,
    required this.severity,
    required this.title,
    required this.description,
    required this.timestampMs,
    this.source = 'app',
  });

  final String id;
  final HistoryCategory category;
  final HistorySeverity severity;
  final String title;
  final String description;
  final int timestampMs;
  final String source;

  DateTime get timestamp => DateTime.fromMillisecondsSinceEpoch(timestampMs);

  factory HistoryEntry.fromMap(String id, Map<dynamic, dynamic> map) {
    final rawTs = _toInt(map['timestamp']) ?? 0;
    final normalizedTs = rawTs > 0 && rawTs < 1000000000000 ? rawTs * 1000 : rawTs;
    return HistoryEntry(
      id: id,
      category: HistoryCategory.fromKey(map['category']?.toString()),
      severity: HistorySeverity.fromKey(map['severity']?.toString()),
      title: map['title']?.toString() ?? 'Aktivitas Ruangan',
      description: map['description']?.toString() ?? '-',
      timestampMs: normalizedTs,
      source: map['source']?.toString() ?? 'system',
    );
  }

  Map<String, dynamic> toMap({bool useServerTimestamp = false}) {
    return {
      'category': category.name,
      'severity': severity.name,
      'title': title,
      'description': description,
      'timestamp': timestampMs,
      'source': source,
    };
  }
}

/// Snapshot lengkap status Smart Room untuk dikonsumsi oleh UI.
class SmartRoomState {
  const SmartRoomState({
    required this.sensors,
    required this.control,
    required this.settings,
    required this.espStatus,
    this.lastObservedUpdateAt,
    this.isLoading = false,
    this.isFirebaseConnected = false,
    this.errorMessage,
    this.isMockup = false,
  });

  final SensorData? sensors;
  final ControlData? control;
  final RoomSettings settings;
  final EspConnectionStatus espStatus;
  final DateTime? lastObservedUpdateAt;
  final bool isLoading;
  final bool isFirebaseConnected;
  final String? errorMessage;
  final bool isMockup;

  bool get isEspOnline => espStatus == EspConnectionStatus.online;

  bool get isTemperatureAlert {
    final temp = sensors?.temperature;
    return temp != null && temp >= settings.temperatureLimit;
  }

  bool get isHumidityAlert {
    final hum = sensors?.humidity;
    return hum != null && hum >= settings.humidityLimit;
  }

  LightCondition? get lightCondition =>
      sensors?.classifyLight(settings.ldrLimit);

  bool get isLightAlert => lightCondition == LightCondition.dark;

  bool get isObjectDetected => sensors?.irDetected == true;

  bool get hasAnySensorAlert =>
      isTemperatureAlert || isHumidityAlert || isLightAlert;

  DateTime? get effectiveLastUpdate =>
      sensors?.lastUpdateDateTime ?? lastObservedUpdateAt;

  /// Data mockup khusus Tahap 1 (diberi label eksplisit sebagai mockup).
  factory SmartRoomState.mockup() {
    final now = DateTime.now();
    return SmartRoomState(
      sensors: SensorData(
        temperature: 29.0,
        humidity: 65.0,
        irDetected: false,
        ldrValue: 1800,
        lastUpdate: now.millisecondsSinceEpoch,
      ),
      control: const ControlData(
        buzzer: false,
        mode: RoomMode.automatic,
      ),
      settings: const RoomSettings.defaults(),
      espStatus: EspConnectionStatus.online,
      lastObservedUpdateAt: now,
      isLoading: false,
      isFirebaseConnected: false,
      isMockup: true,
    );
  }

  /// Daftar riwayat mockup khusus Tahap 1.
  static List<HistoryEntry> mockupHistory() {
    final now = DateTime.now();
    return [
      HistoryEntry(
        id: 'mock_1',
        category: HistoryCategory.mode,
        severity: HistorySeverity.info,
        title: 'Mode Otomatis Aktif (Mockup)',
        description: 'Sistem beralih ke mode pemantauan otomatis.',
        timestampMs: now.subtract(const Duration(minutes: 4)).millisecondsSinceEpoch,
        source: 'mockup',
      ),
      HistoryEntry(
        id: 'mock_2',
        category: HistoryCategory.irObject,
        severity: HistorySeverity.info,
        title: 'Objek Terdeteksi FC-51 (Mockup)',
        description: 'Sensor inframerah mendeteksi objek di area sensor.',
        timestampMs: now.subtract(const Duration(minutes: 12)).millisecondsSinceEpoch,
        source: 'mockup',
      ),
      HistoryEntry(
        id: 'mock_3',
        category: HistoryCategory.temperature,
        severity: HistorySeverity.warning,
        title: 'Suhu Melewati Batas (Mockup)',
        description: 'Suhu ruangan mencapai 31.2 °C (batas 30.0 °C).',
        timestampMs: now.subtract(const Duration(minutes: 28)).millisecondsSinceEpoch,
        source: 'mockup',
      ),
      HistoryEntry(
        id: 'mock_4',
        category: HistoryCategory.buzzer,
        severity: HistorySeverity.alert,
        title: 'Buzzer Aktif (Mockup)',
        description: 'Peringatan buzzer menyala saat ambang batas terlampaui.',
        timestampMs: now.subtract(const Duration(minutes: 29)).millisecondsSinceEpoch,
        source: 'mockup',
      ),
    ];
  }
}

double? _toDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

bool? _toBool(dynamic value) {
  if (value == null) return null;
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = value.toString().toLowerCase().trim();
  if (text == 'true' || text == '1') return true;
  if (text == 'false' || text == '0') return false;
  return null;
}

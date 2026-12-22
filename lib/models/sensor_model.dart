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
  /// Modul LDR menghasilkan ADC rendah saat terang dan ADC tinggi saat gelap.
  LightCondition? classifyLight(int ldrLimit) {
    final value = ldrValue;
    if (value == null) return null;
    if (value >= ldrLimit) {
      return LightCondition.dark;
    }
    final brightThreshold = ldrLimit > AppConstants.ldrBrightOffset
        ? ldrLimit - AppConstants.ldrBrightOffset
        : (ldrLimit * 0.5).round();
    if (value <= brightThreshold) {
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
    this.led = false,
    required this.mode,
  });

  final bool buzzer;
  final bool led;
  final RoomMode mode;

  factory ControlData.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) {
      return const ControlData(
        buzzer: false,
        led: false,
        mode: RoomMode.automatic,
      );
    }
    return ControlData(
      buzzer: _toBool(map[AppConstants.keyBuzzer]) ?? false,
      led: _toBool(map[AppConstants.keyLed]) ?? false,
      mode: RoomMode.fromString(map[AppConstants.keyMode]?.toString()),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      AppConstants.keyBuzzer: buzzer,
      AppConstants.keyLed: led,
      AppConstants.keyMode: mode.firebaseValue,
    };
  }

  ControlData copyWith({
    bool? buzzer,
    bool? led,
    RoomMode? mode,
  }) {
    return ControlData(
      buzzer: buzzer ?? this.buzzer,
      led: led ?? this.led,
      mode: mode ?? this.mode,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ControlData &&
            other.buzzer == buzzer &&
            other.led == led &&
            other.mode == mode);
  }

  @override
  int get hashCode => Object.hash(buzzer, led, mode);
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
  led('Lampu LED'),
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
    this.isSynced = true,
  });

  final String id;
  final HistoryCategory category;
  final HistorySeverity severity;
  final String title;
  final String description;
  final int timestampMs;
  final String source;
  final bool isSynced;

  DateTime get timestamp => DateTime.fromMillisecondsSinceEpoch(timestampMs);

  HistoryEntry copyWith({
    String? id,
    HistoryCategory? category,
    HistorySeverity? severity,
    String? title,
    String? description,
    int? timestampMs,
    String? source,
    bool? isSynced,
  }) {
    return HistoryEntry(
      id: id ?? this.id,
      category: category ?? this.category,
      severity: severity ?? this.severity,
      title: title ?? this.title,
      description: description ?? this.description,
      timestampMs: timestampMs ?? this.timestampMs,
      source: source ?? this.source,
      isSynced: isSynced ?? this.isSynced,
    );
  }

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
    this.isCachedOffline = false,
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
  final bool isCachedOffline;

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

/// Jenis sensor fisik pada perangkat ESP32 untuk tampilan detail.
enum SensorKind {
  temperature,
  humidity,
  light,
  irObject,
}

/// Tingkat kondisi pembacaan sensor untuk pemetaan warna indikator.
enum SensorHealth {
  normal,
  warning,
  danger,
  offline,
  info,
}

/// Object model ringkasan sensor yang dikirim antar halaman via Navigator
/// ke [SensorDetailPage].
class DeviceSensorSummary {
  const DeviceSensorSummary({
    required this.id,
    required this.kind,
    required this.title,
    required this.moduleName,
    required this.pinLabel,
    required this.valueText,
    required this.unit,
    required this.thresholdText,
    required this.statusLabel,
    required this.health,
    required this.description,
    required this.technicalNotes,
    this.progress,
    this.lastUpdate,
  });

  final String id;
  final SensorKind kind;
  final String title;
  final String moduleName;
  final String pinLabel;
  final String valueText;
  final String unit;
  final String thresholdText;
  final String statusLabel;
  final SensorHealth health;
  final String description;
  final String technicalNotes;
  final double? progress;
  final DateTime? lastUpdate;

  static DeviceSensorSummary temperatureFromState(SmartRoomState state) {
    final temp = state.sensors?.temperature;
    final hasValue = temp != null;
    final isAlert = hasValue && temp >= state.settings.temperatureLimit;
    return DeviceSensorSummary(
      id: 'dht11_temperature',
      kind: SensorKind.temperature,
      title: 'Suhu Ruangan',
      moduleName: 'Sensor DHT11',
      pinLabel: AppConstants.pinDht11,
      valueText: hasValue ? temp.toStringAsFixed(1) : '--',
      unit: '°C',
      thresholdText:
          '${state.settings.temperatureLimit.toStringAsFixed(1)} °C',
      statusLabel: !hasValue
          ? 'Belum Ada Data'
          : (isAlert ? 'Melewati Batas' : 'Normal'),
      health: !hasValue
          ? SensorHealth.offline
          : (isAlert ? SensorHealth.danger : SensorHealth.normal),
      description: isAlert
          ? 'Suhu ruangan melewati batas pencatatan. Sensor DHT11 hanya mencatat kondisi ruangan.'
          : 'Suhu ruangan berada di bawah batas pencatatan.',
      technicalNotes:
          'Pembacaan suhu diambil dari sensor digital DHT11 pada ${AppConstants.pinDht11} dan dikirim berkala ke Firebase Realtime Database.',
      progress: hasValue ? (temp / 50.0).clamp(0.0, 1.0) : null,
      lastUpdate: state.effectiveLastUpdate,
    );
  }

  static DeviceSensorSummary humidityFromState(SmartRoomState state) {
    final hum = state.sensors?.humidity;
    final hasValue = hum != null;
    final isAlert = hasValue && hum >= state.settings.humidityLimit;
    return DeviceSensorSummary(
      id: 'dht11_humidity',
      kind: SensorKind.humidity,
      title: 'Kelembapan Udara',
      moduleName: 'Sensor DHT11',
      pinLabel: AppConstants.pinDht11,
      valueText: hasValue ? hum.toStringAsFixed(1) : '--',
      unit: '%',
      thresholdText:
          '${state.settings.humidityLimit.toStringAsFixed(1)} %',
      statusLabel: !hasValue
          ? 'Belum Ada Data'
          : (isAlert ? 'Melewati Batas' : 'Normal'),
      health: !hasValue
          ? SensorHealth.offline
          : (isAlert ? SensorHealth.warning : SensorHealth.normal),
      description: isAlert
          ? 'Kelembapan udara melewati batas aman ruangan.'
          : 'Kelembapan udara berada dalam kondisi normal.',
      technicalNotes:
          'Kelembapan relatif (%) dibaca bersamaan dengan suhu dari DHT11 pada ${AppConstants.pinDht11}.',
      progress: hasValue ? (hum / 100.0).clamp(0.0, 1.0) : null,
      lastUpdate: state.effectiveLastUpdate,
    );
  }

  static DeviceSensorSummary lightFromState(SmartRoomState state) {
    final ldr = state.sensors?.ldrValue;
    final condition = state.lightCondition;
    final health = switch (condition) {
      LightCondition.bright => SensorHealth.normal,
      LightCondition.dim => SensorHealth.info,
      LightCondition.dark => SensorHealth.warning,
      null => SensorHealth.offline,
    };
    return DeviceSensorSummary(
      id: 'ldr_light',
      kind: SensorKind.light,
      title: 'Intensitas Cahaya (LDR)',
      moduleName: 'Sensor LDR Analog',
      pinLabel: AppConstants.pinLdr,
      valueText: ldr != null ? '$ldr' : '--',
      unit: 'ADC',
      thresholdText: '>= ${state.settings.ldrLimit} ADC (Gelap)',
      statusLabel: condition?.label ?? 'Belum Ada Data',
      health: health,
      description: condition == LightCondition.dark
          ? 'Kondisi ruangan tergolong gelap berdasarkan nilai ADC mentah yang mencapai atau melebihi ambang batas.'
          : 'Intensitas cahaya relatif berada di bawah batas kondisi gelap.',
      technicalNotes:
          'Nilai 0–4095 merupakan pembacaan ADC 12-bit mentah ESP32 pada ${AppConstants.pinLdr} (rata-rata 8 sampel), bukan satuan lux.',
      progress: ldr != null
          ? (ldr / AppConstants.ldrMaxAdc).clamp(0.0, 1.0)
          : null,
      lastUpdate: state.effectiveLastUpdate,
    );
  }

  static DeviceSensorSummary fc51FromState(SmartRoomState state) {
    final detected = state.sensors?.irDetected;
    final hasValue = detected != null;
    return DeviceSensorSummary(
      id: 'fc51_object',
      kind: SensorKind.irObject,
      title: 'Deteksi Objek (FC-51)',
      moduleName: 'Sensor Inframerah FC-51',
      pinLabel: AppConstants.pinFc51,
      valueText: !hasValue ? '--' : (detected ? 'Ada' : 'Kosong'),
      unit: '',
      thresholdText: 'Logika Digital (Aktif LOW)',
      statusLabel: !hasValue
          ? 'Belum Ada Data'
          : (detected ? 'Objek Terdeteksi' : 'Tidak Terdeteksi'),
      health: !hasValue
          ? SensorHealth.offline
          : (detected ? SensorHealth.warning : SensorHealth.normal),
      description: !hasValue
          ? 'Menunggu sinyal pembacaan dari sensor inframerah FC-51.'
          : (detected
              ? 'Objek terdeteksi oleh FC-51. Pada mode Otomatis, kondisi ini memicu buzzer aktif.'
              : 'Area pantauan sensor FC-51 saat ini bebas objek.'),
      technicalNotes:
          'Sensor FC-51 terhubung ke ${AppConstants.pinFc51} dan mengirimkan sinyal digital status deteksi objek.',
      progress: hasValue ? (detected ? 1.0 : 0.0) : null,
      lastUpdate: state.effectiveLastUpdate,
    );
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

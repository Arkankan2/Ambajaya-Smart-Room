import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/sensor_model.dart';
import '../services/firebase_service.dart';
import '../services/history_service.dart';
import '../storage/local_database_helper.dart';
import '../storage/preferences_service.dart';
import '../utils/constants.dart';

/// Hasil operasi aksi pengguna untuk ditampilkan sebagai umpan balik UI.
class ActionResult {
  const ActionResult({required this.success, required this.message});

  final bool success;
  final String message;
}

/// State management utama data ruangan, kontrol aktuator, pengaturan ambang batas,
/// preferensi pengguna, serta cache & sinkronisasi offline-first berbasis [ChangeNotifier].
class SmartRoomProvider extends ChangeNotifier {
  SmartRoomProvider({
    RoomDataService? dataService,
    RoomHistoryService? historyService,
    LocalDatabaseStore? localDb,
    PreferencesStore? preferencesStore,
  })  : _ownsServices = dataService == null,
        _ownsLocalDb = localDb == null,
        _dataService = dataService ??
            FirebaseService(
              databaseUrlOverride: AppConstants.firebaseDatabaseUrl,
            ),
        _historyService = historyService ??
            HistoryService(
              databaseUrlOverride: AppConstants.firebaseDatabaseUrl,
            ),
        _localDb = localDb ?? LocalDatabaseHelper(),
        _preferencesStore = preferencesStore ?? PreferencesService() {
    _roomState = _dataService.currentState;
    _historyEntries = _historyService.currentEntries;
  }

  final bool _ownsServices;
  final bool _ownsLocalDb;
  final RoomDataService _dataService;
  final RoomHistoryService _historyService;
  final LocalDatabaseStore _localDb;
  final PreferencesStore _preferencesStore;

  StreamSubscription<SmartRoomState>? _stateSubscription;
  StreamSubscription<List<HistoryEntry>>? _historySubscription;

  late SmartRoomState _roomState;
  List<HistoryEntry> _historyEntries = const [];
  List<HistoryEntry> _cloudHistoryEntries = const [];
  UserPreferencesData _preferences = const UserPreferencesData();

  bool _isLoadingHistory = true;
  bool _isUpdatingControl = false;
  bool _isSavingSettings = false;
  bool _isSyncing = false;
  bool _initialized = false;
  bool _disposed = false;

  RoomSettings? _pendingOfflineSettings;
  int _pendingSyncCount = 0;

  SmartRoomState get roomState => _roomState;
  List<HistoryEntry> get historyEntries => _historyEntries;
  UserPreferencesData get preferences => _preferences;
  bool get isLoadingHistory => _isLoadingHistory;
  bool get isUpdatingControl => _isUpdatingControl;
  bool get isSavingSettings => _isSavingSettings;
  bool get isSyncing => _isSyncing;
  int get pendingSyncCount => _pendingSyncCount;

  /// Memformat suhu sesuai preferensi satuan pengguna (`°C` atau `°F`).
  String formatTemperature(double? celsius, {int decimals = 1}) {
    if (celsius == null) return '--';
    final converted = _preferences.temperatureUnit.convertFromCelsius(celsius);
    return converted.toStringAsFixed(decimals);
  }

  String get temperatureUnitSymbol => _preferences.temperatureUnit.symbol;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    await _loadInitialPreferencesAndCache();

    _stateSubscription = _dataService.stateStream.listen((state) {
      if (_disposed) return;
      _onDataServiceState(state);
    });

    _historySubscription = _historyService.historyStream.listen((entries) {
      if (_disposed) return;
      _cloudHistoryEntries = entries;
      _isLoadingHistory = false;
      _mergeAndRefreshHistory(persistSyncedToDb: true);
    });

    await _dataService.initialize();
    await _historyService.initialize();

    if (!_disposed) {
      _onDataServiceState(_dataService.currentState);
      if (_historyService.currentEntries.isNotEmpty) {
        _cloudHistoryEntries = _historyService.currentEntries;
      }
      await _mergeAndRefreshHistory(persistSyncedToDb: false);
      _isLoadingHistory = false;
      _safeNotify();
    }
  }

  Future<void> _loadInitialPreferencesAndCache() async {
    try {
      _preferences = await _preferencesStore.load();
    } catch (_) {
      // Abaikan jika preferences belum tersedia di lingkungan pengujian tertentu.
    }

    try {
      await _localDb.initialize();
      final cached = await _localDb.getSensorCache();
      final localEvents = await _localDb.getOfflineEvents();
      final pending = await _localDb.getPendingSyncEvents();
      _pendingSyncCount = pending.length;

      if (localEvents.isNotEmpty) {
        _historyEntries = localEvents;
        _isLoadingHistory = false;
      }

      if (cached != null && _roomState.sensors == null) {
        _roomState = SmartRoomState(
          sensors: cached.toSensorData(),
          control: cached.toControlData(),
          settings: cached.settings,
          espStatus: EspConnectionStatus.offline,
          lastObservedUpdateAt:
              DateTime.fromMillisecondsSinceEpoch(cached.updatedAtMs),
          isLoading: false,
          isFirebaseConnected: _roomState.isFirebaseConnected,
          isCachedOffline: true,
        );
      }
      _safeNotify();
    } catch (_) {
      // Abaikan kegagalan inisialisasi SQLite jika belum tersedia.
    }
  }

  void _onDataServiceState(SmartRoomState incoming) {
    final prevState = _roomState;

    // Pola offline-first: pertahankan cache lokal jika cloud belum mengirim data
    // atau sedang error/offline.
    SmartRoomState effectiveState = incoming;
    if ((incoming.sensors == null && incoming.control == null) &&
        prevState.sensors != null) {
      effectiveState = SmartRoomState(
        sensors: prevState.sensors,
        control: prevState.control,
        settings: prevState.settings,
        espStatus: EspConnectionStatus.offline,
        lastObservedUpdateAt: prevState.lastObservedUpdateAt,
        isLoading: incoming.isLoading,
        isFirebaseConnected: incoming.isFirebaseConnected,
        errorMessage: incoming.errorMessage,
        isCachedOffline: true,
      );
    } else if (incoming.sensors != null || incoming.control != null) {
      _persistSensorCache(incoming);
    }

    final shouldCheckHistory = effectiveState.sensors != prevState.sensors ||
        effectiveState.control != prevState.control ||
        effectiveState.settings != prevState.settings;

    _roomState = effectiveState;
    _safeNotify();

    if (shouldCheckHistory &&
        effectiveState.isFirebaseConnected &&
        !effectiveState.isCachedOffline) {
      _historyService.processStateTransition(effectiveState);
    }

    if (incoming.isFirebaseConnected &&
        (_pendingSyncCount > 0 || _pendingOfflineSettings != null)) {
      unawaited(syncPendingEvents());
    }
  }

  Future<void> _persistSensorCache(SmartRoomState state) async {
    try {
      final existing = await _localDb.getSensorCache();
      await _localDb.upsertSensorCache(
        CachedRoomSnapshot(
          temperature: state.sensors?.temperature ?? existing?.temperature,
          humidity: state.sensors?.humidity ?? existing?.humidity,
          irDetected: state.sensors?.irDetected ?? existing?.irDetected,
          ldrValue: state.sensors?.ldrValue ?? existing?.ldrValue,
          buzzer: state.control?.buzzer ?? existing?.buzzer ?? false,
          mode: state.control?.mode ?? existing?.mode ?? RoomMode.automatic,
          settings: state.settings,
          outdoorTemp: existing?.outdoorTemp,
          outdoorHumidity: existing?.outdoorHumidity,
          outdoorCity: existing?.outdoorCity,
          updatedAtMs: (state.effectiveLastUpdate ?? DateTime.now())
              .millisecondsSinceEpoch,
        ),
      );
    } catch (_) {
      // Cache lokal bersifat best-effort.
    }
  }

  Future<void> _mergeAndRefreshHistory({
    required bool persistSyncedToDb,
  }) async {
    try {
      if (persistSyncedToDb) {
        for (final entry in _cloudHistoryEntries) {
          await _localDb.insertOfflineEvent(entry.copyWith(isSynced: true));
        }
      }
      final pending = await _localDb.getPendingSyncEvents();
      _pendingSyncCount = pending.length;

      final merged = <String, HistoryEntry>{};
      for (final entry in _cloudHistoryEntries) {
        merged[entry.id] = entry.copyWith(isSynced: true);
      }
      for (final local in await _localDb.getOfflineEvents()) {
        if (!local.isSynced || _cloudHistoryEntries.isEmpty) {
          merged[local.id] = local;
        }
      }
      final sorted = merged.values.toList()
        ..sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
      _historyEntries = sorted;
      _safeNotify();
    } catch (_) {
      if (_cloudHistoryEntries.isNotEmpty) {
        _historyEntries = _cloudHistoryEntries;
        _safeNotify();
      }
    }
  }

  Future<ActionResult> syncPendingEvents() async {
    if (_isSyncing) {
      return const ActionResult(
        success: false,
        message: 'Sinkronisasi sedang berjalan.',
      );
    }
    if (!_roomState.isFirebaseConnected) {
      return const ActionResult(
        success: false,
        message: 'Tidak dapat sinkron saat perangkat offline.',
      );
    }

    _isSyncing = true;
    _safeNotify();
    try {
      if (_pendingOfflineSettings != null) {
        await _dataService.saveSettings(_pendingOfflineSettings!);
        _pendingOfflineSettings = null;
      }

      final pending = await _localDb.getPendingSyncEvents();
      for (final entry in pending) {
        await _historyService.logEvent(
          category: entry.category,
          severity: entry.severity,
          title: entry.title,
          description: entry.description,
          source: entry.source,
        );
        await _localDb.markEventSynced(entry.id);
      }

      _pendingSyncCount = 0;
      await _mergeAndRefreshHistory(persistSyncedToDb: false);
      return const ActionResult(
        success: true,
        message: 'Data offline berhasil disinkronkan.',
      );
    } catch (e) {
      return ActionResult(
        success: false,
        message: 'Sinkronisasi tertunda: $e',
      );
    } finally {
      _isSyncing = false;
      _safeNotify();
    }
  }

  Future<void> setTemperatureUnit(TemperatureUnit unit) async {
    _preferences = _preferences.copyWith(temperatureUnit: unit);
    _safeNotify();
    try {
      await _preferencesStore.setTemperatureUnit(unit);
    } catch (_) {}
  }

  Future<void> setAlertsEnabled(bool enabled) async {
    _preferences = _preferences.copyWith(alertsEnabled: enabled);
    _safeNotify();
    try {
      await _preferencesStore.setAlertsEnabled(enabled);
    } catch (_) {}
  }

  Future<void> retryConnection() async {
    await _dataService.retryConnection();
    await _historyService.initialize();
    if (_roomState.isFirebaseConnected) {
      await syncPendingEvents();
    }
  }

  Future<ActionResult> setMode(RoomMode mode) async {
    if (_isUpdatingControl) {
      return const ActionResult(
        success: false,
        message: 'Perintah sebelumnya masih diproses.',
      );
    }
    _isUpdatingControl = true;
    _safeNotify();
    try {
      await _dataService.setMode(mode);
      return ActionResult(
        success: true,
        message: 'Mode diubah ke ${mode.label}.',
      );
    } catch (e) {
      return ActionResult(
        success: false,
        message: 'Gagal mengubah mode: $e',
      );
    } finally {
      _isUpdatingControl = false;
      _safeNotify();
    }
  }

  Future<ActionResult> setBuzzer(bool active) async {
    if (_isUpdatingControl) {
      return const ActionResult(
        success: false,
        message: 'Perintah sebelumnya masih diproses.',
      );
    }
    _isUpdatingControl = true;
    _safeNotify();
    try {
      await _dataService.setBuzzer(active);
      return ActionResult(
        success: true,
        message: active
            ? 'Perintah menyalakan buzzer dikirim.'
            : 'Perintah mematikan buzzer dikirim.',
      );
    } catch (e) {
      return ActionResult(
        success: false,
        message: 'Gagal mengirim perintah buzzer: $e',
      );
    } finally {
      _isUpdatingControl = false;
      _safeNotify();
    }
  }

  Future<ActionResult> saveSettings(RoomSettings settings) async {
    if (_isSavingSettings) {
      return const ActionResult(
        success: false,
        message: 'Pengaturan sedang disimpan.',
      );
    }
    _isSavingSettings = true;
    _safeNotify();
    try {
      if (!_roomState.isFirebaseConnected) {
        return await _saveSettingsOffline(settings);
      }
      await _dataService.saveSettings(settings);
      await _historyService.logEvent(
        category: HistoryCategory.settings,
        severity: HistorySeverity.info,
        title: 'Ambang Batas Diperbarui',
        description:
            'Suhu ${settings.temperatureLimit.toStringAsFixed(1)} °C, Kelembapan ${settings.humidityLimit.toStringAsFixed(1)} %, LDR ${settings.ldrLimit} ADC.',
        source: 'app',
      );
      if (_historyService.currentEntries.isNotEmpty) {
        _cloudHistoryEntries = _historyService.currentEntries;
        await _mergeAndRefreshHistory(persistSyncedToDb: true);
      }
      await _persistSensorCache(
        SmartRoomState(
          sensors: _roomState.sensors,
          control: _roomState.control,
          settings: settings,
          espStatus: _roomState.espStatus,
          lastObservedUpdateAt: _roomState.lastObservedUpdateAt,
          isFirebaseConnected: _roomState.isFirebaseConnected,
        ),
      );
      return const ActionResult(
        success: true,
        message: 'Pengaturan ambang batas disimpan.',
      );
    } catch (_) {
      return await _saveSettingsOffline(settings);
    } finally {
      _isSavingSettings = false;
      _safeNotify();
    }
  }

  Future<ActionResult> _saveSettingsOffline(RoomSettings settings) async {
    _pendingOfflineSettings = settings;
    final draftEntry = HistoryEntry(
      id: 'offline_${DateTime.now().microsecondsSinceEpoch}',
      category: HistoryCategory.settings,
      severity: HistorySeverity.info,
      title: 'Ambang Batas (Draft Offline)',
      description:
          'Suhu ${settings.temperatureLimit.toStringAsFixed(1)} °C, Kelembapan ${settings.humidityLimit.toStringAsFixed(1)} %, LDR ${settings.ldrLimit} ADC.',
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      source: 'offline',
      isSynced: false,
    );

    _roomState = SmartRoomState(
      sensors: _roomState.sensors,
      control: _roomState.control,
      settings: settings,
      espStatus: _roomState.espStatus,
      lastObservedUpdateAt: _roomState.lastObservedUpdateAt,
      isLoading: false,
      isFirebaseConnected: false,
      isCachedOffline: true,
    );

    try {
      await _persistSensorCache(_roomState);
      await _localDb.insertOfflineEvent(draftEntry);
      final pending = await _localDb.getPendingSyncEvents();
      _pendingSyncCount = pending.length;
      await _mergeAndRefreshHistory(persistSyncedToDb: false);
    } catch (_) {}

    return const ActionResult(
      success: true,
      message: 'Disimpan ke SQLite lokal (akan sinkron saat online).',
    );
  }

  Future<ActionResult> updateLdrLimit(int newLimit) {
    final updated = _roomState.settings.copyWith(ldrLimit: newLimit);
    return saveSettings(updated);
  }

  Future<ActionResult> clearHistory() async {
    try {
      if (_roomState.isFirebaseConnected) {
        await _historyService.clearHistory();
      }
      await _localDb.clearOfflineEvents();
      _cloudHistoryEntries = const [];
      _historyEntries = const [];
      _pendingSyncCount = 0;
      _safeNotify();
      return const ActionResult(
        success: true,
        message: 'Riwayat aktivitas dibersihkan.',
      );
    } catch (e) {
      return ActionResult(
        success: false,
        message: 'Gagal menghapus riwayat: $e',
      );
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stateSubscription?.cancel();
    _historySubscription?.cancel();
    if (_ownsServices) {
      _dataService.dispose();
      _historyService.dispose();
    }
    if (_ownsLocalDb) {
      _localDb.close();
    }
    super.dispose();
  }
}

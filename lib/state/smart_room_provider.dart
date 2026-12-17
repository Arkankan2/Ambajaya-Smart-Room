import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/sensor_model.dart';
import '../services/firebase_service.dart';
import '../services/history_service.dart';
import '../utils/constants.dart';

/// Hasil operasi aksi pengguna untuk ditampilkan sebagai umpan balik UI.
class ActionResult {
  const ActionResult({required this.success, required this.message});

  final bool success;
  final String message;
}

/// State management utama data ruangan, kontrol aktuator, pengaturan ambang batas,
/// dan riwayat aktivitas berbasis [ChangeNotifier].
class SmartRoomProvider extends ChangeNotifier {
  SmartRoomProvider({
    RoomDataService? dataService,
    RoomHistoryService? historyService,
  })  : _ownsServices = dataService == null,
        _dataService = dataService ??
            FirebaseService(
              databaseUrlOverride: AppConstants.firebaseDatabaseUrl,
            ),
        _historyService = historyService ??
            HistoryService(
              databaseUrlOverride: AppConstants.firebaseDatabaseUrl,
            ) {
    _roomState = _dataService.currentState;
    _historyEntries = _historyService.currentEntries;
  }

  final bool _ownsServices;
  final RoomDataService _dataService;
  final RoomHistoryService _historyService;

  StreamSubscription<SmartRoomState>? _stateSubscription;
  StreamSubscription<List<HistoryEntry>>? _historySubscription;

  late SmartRoomState _roomState;
  List<HistoryEntry> _historyEntries = const [];
  bool _isLoadingHistory = true;
  bool _isUpdatingControl = false;
  bool _isSavingSettings = false;
  bool _initialized = false;
  bool _disposed = false;

  SmartRoomState get roomState => _roomState;
  List<HistoryEntry> get historyEntries => _historyEntries;
  bool get isLoadingHistory => _isLoadingHistory;
  bool get isUpdatingControl => _isUpdatingControl;
  bool get isSavingSettings => _isSavingSettings;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    _stateSubscription = _dataService.stateStream.listen((state) {
      if (_disposed) return;
      final shouldCheckHistory = state.sensors != _roomState.sensors ||
          state.control != _roomState.control ||
          state.settings != _roomState.settings;
      _roomState = state;
      _safeNotify();
      if (shouldCheckHistory) {
        _historyService.processStateTransition(state);
      }
    });

    _historySubscription = _historyService.historyStream.listen((entries) {
      if (_disposed) return;
      _historyEntries = entries;
      _isLoadingHistory = false;
      _safeNotify();
    });

    await _dataService.initialize();
    await _historyService.initialize();

    if (!_disposed) {
      _roomState = _dataService.currentState;
      _historyEntries = _historyService.currentEntries;
      _isLoadingHistory = false;
      _safeNotify();
    }
  }

  Future<void> retryConnection() async {
    await _dataService.retryConnection();
    await _historyService.initialize();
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
      await _dataService.saveSettings(settings);
      await _historyService.logEvent(
        category: HistoryCategory.settings,
        severity: HistorySeverity.info,
        title: 'Ambang Batas Diperbarui',
        description:
            'Suhu ${settings.temperatureLimit.toStringAsFixed(1)} °C, Kelembapan ${settings.humidityLimit.toStringAsFixed(1)} %, LDR ${settings.ldrLimit} ADC.',
        source: 'app',
      );
      return const ActionResult(
        success: true,
        message: 'Pengaturan ambang batas disimpan.',
      );
    } catch (e) {
      return ActionResult(
        success: false,
        message: 'Gagal menyimpan pengaturan: $e',
      );
    } finally {
      _isSavingSettings = false;
      _safeNotify();
    }
  }

  Future<ActionResult> updateLdrLimit(int newLimit) {
    final updated = _roomState.settings.copyWith(ldrLimit: newLimit);
    return saveSettings(updated);
  }

  Future<ActionResult> clearHistory() async {
    try {
      await _historyService.clearHistory();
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
    super.dispose();
  }
}

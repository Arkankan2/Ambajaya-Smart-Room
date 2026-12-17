import 'dart:async';
import 'package:flutter/material.dart';
import 'auth_gate.dart';
import 'models/sensor_model.dart';
import 'pages/control_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/history_page.dart';
import 'pages/monitoring_page.dart';
import 'pages/settings_page.dart';
import 'services/firebase_service.dart';
import 'services/history_service.dart';
import 'utils/app_theme.dart';
import 'utils/constants.dart';
import 'widgets/custom_bottom_nav.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartRoomApp());
}

class SmartRoomApp extends StatelessWidget {
  const SmartRoomApp({
    super.key,
    this.dataService,
    this.historyService,
    this.initialAuthenticated = false,
  });

  final RoomDataService? dataService;
  final RoomHistoryService? historyService;
  final bool initialAuthenticated;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: AuthGate(
        initialAuthenticated: initialAuthenticated,
        authenticatedBuilder: (context, userEmail, onSignOut) {
          return SmartRoomHomePage(
            dataService: dataService,
            historyService: historyService,
            userEmail: userEmail,
            onSignOut: onSignOut,
          );
        },
      ),
    );
  }
}

/// Shell utama aplikasi dengan Bottom Navigation Bar (5 tab utama + Auth & DetailPage).
/// Mengelola siklus hidup layanan Firebase Realtime Database dan Riwayat Aktivitas.
class SmartRoomHomePage extends StatefulWidget {
  const SmartRoomHomePage({
    super.key,
    this.dataService,
    this.historyService,
    this.userEmail,
    this.onSignOut,
  });

  final RoomDataService? dataService;
  final RoomHistoryService? historyService;
  final String? userEmail;
  final VoidCallback? onSignOut;

  @override
  State<SmartRoomHomePage> createState() => _SmartRoomHomePageState();
}

class _SmartRoomHomePageState extends State<SmartRoomHomePage> {
  int _currentIndex = 0;
  final Set<int> _visitedTabs = {0};
  late final RoomDataService _dataService;
  late final RoomHistoryService _historyService;
  late final bool _ownsServices;

  StreamSubscription<SmartRoomState>? _stateSubscription;
  StreamSubscription<List<HistoryEntry>>? _historySubscription;

  late SmartRoomState _roomState;
  List<HistoryEntry> _historyEntries = const [];

  bool _isUpdatingControl = false;
  bool _isSavingSettings = false;
  bool _isLoadingHistory = true;

  static const List<String> _titles = [
    AppConstants.appName,
    'Monitoring Sensor',
    'Kontrol & Mode',
    'Riwayat Aktivitas',
    'Pengaturan Batas',
  ];

  @override
  void initState() {
    super.initState();
    _ownsServices = widget.dataService == null;
    _dataService = widget.dataService ??
        FirebaseService(databaseUrlOverride: AppConstants.firebaseDatabaseUrl);
    _historyService = widget.historyService ??
        HistoryService(databaseUrlOverride: AppConstants.firebaseDatabaseUrl);

    _roomState = _dataService.currentState;
    _historyEntries = _historyService.currentEntries;

    _initServices();
  }

  Future<void> _initServices() async {
    _stateSubscription = _dataService.stateStream.listen((state) {
      if (!mounted) return;
      final shouldCheckHistory = state.sensors != _roomState.sensors ||
          state.control != _roomState.control ||
          state.settings != _roomState.settings;
      setState(() => _roomState = state);
      if (shouldCheckHistory) {
        _historyService.processStateTransition(state);
      }
    });

    _historySubscription = _historyService.historyStream.listen((entries) {
      if (!mounted) return;
      setState(() {
        _historyEntries = entries;
        _isLoadingHistory = false;
      });
    });

    await _dataService.initialize();
    await _historyService.initialize();

    if (mounted) {
      setState(() {
        _roomState = _dataService.currentState;
        _historyEntries = _historyService.currentEntries;
        _isLoadingHistory = false;
      });
    }
  }

  Future<void> _retryConnection() async {
    await _dataService.retryConnection();
    await _historyService.initialize();
  }

  Future<void> _handleModeChanged(RoomMode mode) async {
    if (_isUpdatingControl) return;
    setState(() => _isUpdatingControl = true);
    try {
      await _dataService.setMode(mode);
      _showSnackBar('Mode diubah ke ${mode.label}.');
    } catch (e) {
      _showSnackBar('Gagal mengubah mode: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isUpdatingControl = false);
    }
  }

  Future<void> _handleBuzzerChanged(bool active) async {
    if (_isUpdatingControl) return;
    setState(() => _isUpdatingControl = true);
    try {
      await _dataService.setBuzzer(active);
      _showSnackBar(
        active
            ? 'Perintah menyalakan buzzer dikirim ke ESP32.'
            : 'Perintah mematikan buzzer dikirim ke ESP32.',
      );
    } catch (e) {
      _showSnackBar('Gagal mengirim perintah buzzer: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isUpdatingControl = false);
    }
  }

  Future<void> _handleSaveSettings(RoomSettings settings) async {
    if (_isSavingSettings) return;
    setState(() => _isSavingSettings = true);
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
      _showSnackBar('Pengaturan ambang batas berhasil disimpan.');
    } catch (e) {
      _showSnackBar('Gagal menyimpan pengaturan: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSavingSettings = false);
    }
  }

  Future<void> _handleQuickLdrLimit(int newLimit) async {
    final updated = _roomState.settings.copyWith(ldrLimit: newLimit);
    await _handleSaveSettings(updated);
  }

  Future<void> _handleClearHistory() async {
    try {
      await _historyService.clearHistory();
      _showSnackBar('Riwayat aktivitas dibersihkan.');
    } catch (e) {
      _showSnackBar('Gagal menghapus riwayat: $e', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
              isError ? AppTheme.statusDanger : AppTheme.navyPrimary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    _historySubscription?.cancel();
    if (_ownsServices) {
      _dataService.dispose();
      _historyService.dispose();
    }
    super.dispose();
  }

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    setState(() {
      _currentIndex = index;
      _visitedTabs.add(index);
    });
  }

  Widget _buildTab(int index) {
    if (!_visitedTabs.contains(index)) {
      return const SizedBox.shrink();
    }
    switch (index) {
      case 0:
        return DashboardPage(
          state: _roomState,
          onNavigateTab: _selectTab,
          onRetryConnection: _retryConnection,
        );
      case 1:
        return MonitoringPage(
          state: _roomState,
          onUpdateLdrLimit: _handleQuickLdrLimit,
          onOpenSettings: () => _selectTab(4),
          onRetryConnection: _retryConnection,
        );
      case 2:
        return ControlPage(
          state: _roomState,
          isSubmitting: _isUpdatingControl,
          onModeChanged: _handleModeChanged,
          onBuzzerChanged: _handleBuzzerChanged,
          onRetryConnection: _retryConnection,
        );
      case 3:
        return HistoryPage(
          state: _roomState,
          entries: _historyEntries,
          isLoadingHistory: _isLoadingHistory,
          onClearHistory: _handleClearHistory,
        );
      case 4:
        return SettingsPage(
          state: _roomState,
          userEmail: widget.userEmail,
          isSaving: _isSavingSettings,
          onSaveSettings: _handleSaveSettings,
          onSignOut: widget.onSignOut,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.cyanAccent.withValues(alpha: 0.3),
                    AppTheme.cyanBright.withValues(alpha: 0.14),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.cyanAccent.withValues(alpha: 0.45),
                ),
              ),
              child: const Icon(
                Icons.hub_rounded,
                color: AppTheme.cyanBright,
                size: 19,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _titles[_currentIndex],
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (_currentIndex == 0)
                    const Text(
                      AppConstants.appSubtitle,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF94A3B8),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: (_roomState.isFirebaseConnected
                          ? AppTheme.statusNormal
                          : AppTheme.statusWarning)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: (_roomState.isFirebaseConnected
                            ? AppTheme.statusNormal
                            : AppTheme.statusWarning)
                        .withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _roomState.isFirebaseConnected
                            ? AppTheme.statusNormal
                            : AppTheme.statusWarning,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _roomState.isFirebaseConnected ? 'RTDB' : 'Offline',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(_currentIndex),
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, t, child) {
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, (1 - t) * 8),
                child: child,
              ),
            );
          },
          child: IndexedStack(
            index: _currentIndex,
            children: List<Widget>.generate(5, _buildTab),
          ),
        ),
      ),
      bottomNavigationBar: CustomBottomNav(
        currentIndex: _currentIndex,
        onTap: _selectTab,
      ),
    );
  }
}

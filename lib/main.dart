import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'auth_gate.dart';
import 'pages/control_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/history_page.dart';
import 'pages/monitoring_page.dart';
import 'pages/settings_page.dart';
import 'services/firebase_service.dart';
import 'services/history_service.dart';
import 'services/weather_api_service.dart';
import 'state/auth_provider.dart';
import 'state/smart_room_provider.dart';
import 'state/weather_provider.dart';
import 'storage/local_database_helper.dart';
import 'storage/preferences_service.dart';
import 'utils/app_theme.dart';
import 'utils/constants.dart';
import 'widgets/app_logo.dart';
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
    this.weatherService,
    this.localDb,
    this.preferencesStore,
    this.initialAuthenticated = false,
  });

  final RoomDataService? dataService;
  final RoomHistoryService? historyService;
  final OutdoorWeatherService? weatherService;
  final LocalDatabaseStore? localDb;
  final PreferencesStore? preferencesStore;
  final bool initialAuthenticated;

  @override
  Widget build(BuildContext context) {
    final sharedLocalDb = localDb ?? LocalDatabaseHelper();
    final sharedPrefs = preferencesStore ?? PreferencesService();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(
            initialAuthenticated: initialAuthenticated,
          ),
        ),
        ChangeNotifierProvider<SmartRoomProvider>(
          create: (_) => SmartRoomProvider(
            dataService: dataService,
            historyService: historyService,
            localDb: sharedLocalDb,
            preferencesStore: sharedPrefs,
          )..initialize(),
        ),
        ChangeNotifierProvider<WeatherProvider>(
          create: (_) => WeatherProvider(
            weatherService: weatherService,
            localDb: sharedLocalDb,
            preferencesStore: sharedPrefs,
          ),
        ),
      ],
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AuthGate(
          authenticatedChild: SmartRoomHomePage(),
        ),
      ),
    );
  }
}

/// Shell utama navigasi 5 tab; state bisnis dikelola oleh [SmartRoomProvider].
class SmartRoomHomePage extends StatefulWidget {
  const SmartRoomHomePage({super.key});

  @override
  State<SmartRoomHomePage> createState() => _SmartRoomHomePageState();
}

class _SmartRoomHomePageState extends State<SmartRoomHomePage> {
  int _currentIndex = 0;
  final Set<int> _visitedTabs = {0};

  static const List<String> _titles = [
    AppConstants.appName,
    'Monitoring Sensor',
    'Kontrol & Mode',
    'Riwayat Aktivitas',
    'Pengaturan Batas',
  ];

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
        return DashboardPage(onNavigateTab: _selectTab);
      case 1:
        return MonitoringPage(onOpenSettings: () => _selectTab(4));
      case 2:
        return const ControlPage();
      case 3:
        return const HistoryPage();
      case 4:
        return const SettingsPage();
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
            const AppLogo(size: 34, borderRadius: 10),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                _titles[_currentIndex],
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: Selector<SmartRoomProvider, bool>(
                selector: (_, provider) => provider.roomState.isFirebaseConnected,
                builder: (_, isConnected, _) {
                  final toneColor = isConnected
                      ? AppTheme.statusNormal
                      : AppTheme.statusWarning;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: toneColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: toneColor.withValues(alpha: 0.45),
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
                            color: toneColor,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isConnected ? 'RTDB' : 'Offline',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  );
                },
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

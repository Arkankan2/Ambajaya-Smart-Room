import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'auth_gate.dart';
import 'pages/control_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/history_page.dart';
import 'pages/monitoring_page.dart';
import 'pages/settings_page.dart';
import 'services/auth_service.dart';
import 'services/fcm_service.dart';
import 'services/firebase_service.dart';
import 'services/firestore_service.dart';
import 'services/history_service.dart';
import 'services/weather_api_service.dart';
import 'state/auth_provider.dart';
import 'state/smart_room_provider.dart';
import 'state/weather_provider.dart';
import 'storage/local_database_helper.dart';
import 'storage/preferences_service.dart';
import 'utils/app_theme.dart';
import 'utils/constants.dart';
import 'widgets/account_drawer.dart';
import 'widgets/app_logo.dart';
import 'widgets/custom_bottom_nav.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (_) {}
  runApp(const SmartRoomApp());
}
class SmartRoomApp extends StatelessWidget {
  const SmartRoomApp({
    super.key,
    this.authService,
    this.dataService,
    this.historyService,
    this.firestoreService,
    this.fcmService,
    this.weatherService,
    this.localDb,
    this.preferencesStore,
    this.initialAuthenticated = false,
  });

  final AuthService? authService;
  final RoomDataService? dataService;
  final RoomHistoryService? historyService;
  final FirestoreRoomService? firestoreService;
  final PushNotificationService? fcmService;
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
            authService: authService,
            initialAuthenticated: initialAuthenticated,
          ),
        ),
        ChangeNotifierProxyProvider<AuthProvider, SmartRoomProvider>(
          create: (_) => SmartRoomProvider(
            dataService: dataService,
            historyService: historyService,
            firestoreService: firestoreService,
            fcmService: fcmService,
            localDb: sharedLocalDb,
            preferencesStore: sharedPrefs,
          )..initialize(),
          update: (_, auth, roomProvider) {
            final target = roomProvider!;
            target.attachAuthenticatedUser(
              uid: auth.uid,
              email: auth.userEmail,
            );
            return target;
          },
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

class _SmartRoomHomePageState extends State<SmartRoomHomePage>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  int? _previousIndex;
  double _slideDirection = 1.0;
  final Map<int, Widget> _cachedTabs = {};
  late final AnimationController _tabController;
  late final Animation<double> _tabAnimation;
  StreamSubscription<FcmNotificationEvent>? _fcmSub;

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
    _tabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 1.0,
    );
    _tabAnimation = CurvedAnimation(
      parent: _tabController,
      curve: Curves.easeOutCubic,
    );
    _tabController.addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          _previousIndex != null &&
          mounted) {
        setState(() {
          _previousIndex = null;
        });
      }
    });

    final roomProvider = context.read<SmartRoomProvider>();
    _fcmSub = roomProvider.fcmNotificationStream.listen((event) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '[${event.deliveryState.label}] ${event.title}: ${event.body}',
            ),
            backgroundColor: AppTheme.navyPrimary,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
    });
  }

  @override
  void dispose() {
    _fcmSub?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    setState(() {
      _previousIndex = _currentIndex;
      _slideDirection = index > _currentIndex ? 1.0 : -1.0;
      _currentIndex = index;
      _cachedTabs[index] ??= _createTab(index);
    });
    _tabController.forward(from: 0.0);
  }

  Widget _buildTab(int index) {
    if (index == 0) {
      return _cachedTabs[0] ??= _createTab(0);
    }
    return _cachedTabs[index] ?? const SizedBox.shrink();
  }

  Widget _createTab(int index) {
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
      drawer: AccountDrawer(
        currentIndex: _currentIndex,
        onSelectTab: _selectTab,
      ),
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          children: [
            const AppLogo(size: 34, borderRadius: 10),
            const SizedBox(width: 11),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: child,
                ),
                child: Align(
                  key: ValueKey(_currentIndex),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _titles[_currentIndex],
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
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
                      ? AppTheme.cyanAccent
                      : AppTheme.textOnDarkMuted;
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
                            color: AppTheme.baseWhite,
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
        child: ClipRect(
          child: AnimatedBuilder(
            animation: _tabAnimation,
            builder: (context, _) {
              final t = _tabAnimation.value;
              final isTransitioning = _previousIndex != null && t < 1.0;

              return Stack(
                fit: StackFit.expand,
                children: List<Widget>.generate(5, (i) {
                  final isCurrent = i == _currentIndex;
                  final isPrevious = isTransitioning && i == _previousIndex;
                  final isVisible = isCurrent || isPrevious;

                  final translation = isTransitioning
                      ? (isCurrent
                          ? Offset(_slideDirection * (1.0 - t), 0)
                          : (isPrevious
                              ? Offset(-_slideDirection * t, 0)
                              : Offset.zero))
                      : Offset.zero;

                  return Offstage(
                    offstage: !isVisible,
                    child: TickerMode(
                      enabled: isCurrent,
                      child: IgnorePointer(
                        ignoring: !isCurrent,
                        child: FractionalTranslation(
                          translation: translation,
                          child: _buildTab(i),
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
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

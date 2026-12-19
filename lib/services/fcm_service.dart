import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Handler pesan FCM saat aplikasi dalam kondisi background atau terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp();
  }
}

/// Kondisi aplikasi saat notifikasi FCM diterima.
enum FcmDeliveryState {
  foreground('Foreground'),
  background('Background'),
  terminated('Terminated');

  const FcmDeliveryState(this.label);
  final String label;
}

/// Representasi event notifikasi FCM untuk ditampilkan di UI.
class FcmNotificationEvent {
  const FcmNotificationEvent({
    required this.title,
    required this.body,
    required this.deliveryState,
    required this.receivedAt,
  });

  final String title;
  final String body;
  final FcmDeliveryState deliveryState;
  final DateTime receivedAt;
}

/// Kontrak layanan Firebase Cloud Messaging agar terpisah dari UI dan mudah diuji.
abstract class PushNotificationService {
  Stream<FcmNotificationEvent> get onNotification;
  Stream<String> get onTokenRefresh;
  String? get currentToken;
  String get permissionStatus;
  String? get errorMessage => null;
  FcmNotificationEvent? get lastNotification;

  Future<void> initialize();
  Future<void> dispose();
}

/// Implementasi Firebase Cloud Messaging untuk izin notifikasi, token FCM,
/// serta penanganan pesan foreground, background, dan terminated.
class FcmService implements PushNotificationService {
  FcmService({FirebaseMessaging? messaging}) : _injectedMessaging = messaging;

  final FirebaseMessaging? _injectedMessaging;
  FirebaseMessaging get _messaging =>
      _injectedMessaging ?? FirebaseMessaging.instance;

  final StreamController<FcmNotificationEvent> _notificationController =
      StreamController<FcmNotificationEvent>.broadcast();
  final StreamController<String> _tokenController =
      StreamController<String>.broadcast();

  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;
  StreamSubscription<String>? _tokenSub;

  String? _currentToken;
  String _permissionStatus = 'Belum Diperiksa';
  String? _errorMessage;
  FcmNotificationEvent? _lastNotification;
  bool _initialized = false;

  @override
  Stream<FcmNotificationEvent> get onNotification =>
      _notificationController.stream;

  @override
  Stream<String> get onTokenRefresh => _tokenController.stream;

  @override
  String? get currentToken => _currentToken;

  @override
  String get permissionStatus => _permissionStatus;

  @override
  String? get errorMessage => _errorMessage;

  @override
  FcmNotificationEvent? get lastNotification => _lastNotification;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      if (_injectedMessaging == null && Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      _permissionStatus = _formatAuthStatus(settings.authorizationStatus);

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Gunakan token registrasi FCM standar agar kompatibel dengan
      // Firebase Console Messaging tanpa perlu mengaktifkan mode FID.
      // ignore: deprecated_member_use
      _currentToken = await _messaging.getToken();
      if (_currentToken != null && !_tokenController.isClosed) {
        _tokenController.add(_currentToken!);
      }

      // ignore: deprecated_member_use
      _tokenSub = _messaging.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        if (!_tokenController.isClosed) {
          _tokenController.add(newToken);
        }
      });

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _emitMessage(initialMessage, FcmDeliveryState.terminated);
      }

      _foregroundSub = FirebaseMessaging.onMessage.listen((msg) {
        _emitMessage(msg, FcmDeliveryState.foreground);
      });

      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        _emitMessage(msg, FcmDeliveryState.background);
      });
      _errorMessage = null;
    } catch (e) {
      _permissionStatus = 'Gagal';
      _errorMessage = e.toString();
    }
  }

  void _emitMessage(RemoteMessage message, FcmDeliveryState state) {
    final title =
        message.notification?.title ??
        message.data['title']?.toString() ??
        'Peringatan SmartRoom';
    final body =
        message.notification?.body ??
        message.data['body']?.toString() ??
        'Notifikasi baru diterima.';
    final event = FcmNotificationEvent(
      title: title,
      body: body,
      deliveryState: state,
      receivedAt: DateTime.now(),
    );
    _lastNotification = event;
    if (!_notificationController.isClosed) {
      _notificationController.add(event);
    }
  }

  String _formatAuthStatus(AuthorizationStatus status) {
    switch (status) {
      case AuthorizationStatus.authorized:
        return 'Diizinkan';
      case AuthorizationStatus.provisional:
        return 'Provisional';
      case AuthorizationStatus.denied:
        return 'Ditolak';
      case AuthorizationStatus.deniedPermanently:
        return 'Ditolak Permanen';
      case AuthorizationStatus.notDetermined:
        return 'Belum Ditentukan';
    }
  }

  @override
  Future<void> dispose() async {
    await _foregroundSub?.cancel();
    await _openedAppSub?.cancel();
    await _tokenSub?.cancel();
    await _notificationController.close();
    await _tokenController.close();
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

import '../../routes/app_routes.dart';
import '../constants/api_endpoints.dart';
import '../network/api_client.dart';
import 'logger_service.dart';
import 'storage_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Ignore background init failures on unsupported platforms/configs
  }
}

class PushNotificationService extends GetxService {
  final StorageService storageService;
  final ApiClient apiClient;

  PushNotificationService({
    required this.storageService,
    required this.apiClient,
  });

  static const String _channelId = 'ftracker_credit_reminders';
  static const String _channelName = 'Credit Reminders';
  static const String _channelDescription =
      'Notifications for upcoming and due credit installments.';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  String? _currentToken;
  Map<String, dynamic>? _pendingNotificationData;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundMsgSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  static bool get hasPendingNotification =>
      Get.isRegistered<PushNotificationService>() &&
      Get.find<PushNotificationService>()._pendingNotificationData != null;

  static bool shouldOpenCreditsRoute(Map<String, dynamic> data) {
    final route = data['route']?.toString().trim();
    final type = data['type']?.toString().trim();
    return route == '/credits' || type == 'credit_reminder';
  }

  Future<PushNotificationService> init() async {
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) {
      return this;
    }

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      await _initLocalNotifications();

      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _foregroundMsgSub = FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        _handleNotificationData(msg.data);
      });
      _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        _uploadTokenIfLoggedIn(newToken);
      });

      final initialMsg = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMsg != null) {
        _pendingNotificationData = Map<String, dynamic>.from(initialMsg.data);
      }

      _isInitialized = true;
      LoggerService.i('PushNotificationService initialized', tag: 'FCM');
    } catch (e) {
      LoggerService.w('PushNotificationService init skipped: $e', tag: 'FCM');
    }

    return this;
  }

  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      ),
      onDidReceiveNotificationResponse: (response) {
        final rawPayload = response.payload;
        if (rawPayload != null && rawPayload.isNotEmpty) {
          try {
            final map = Map<String, dynamic>.from(jsonDecode(rawPayload) as Map);
            _handleNotificationData(map);
          } catch (_) {}
        }
      },
    );

    if (Platform.isAndroid) {
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.high,
        ),
      );
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    // On iOS, native foreground presentation options already display alert/sound.
    if (Platform.isIOS) return;

    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
      title: notification.title,
      body: notification.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  void onNavigationReady() {
    final pending = _pendingNotificationData;
    if (pending == null) return;
    _pendingNotificationData = null;
    _handleNotificationData(pending);
  }

  void _handleNotificationData(Map<String, dynamic> data) {
    if (!storageService.isLoggedIn) return;
    if (shouldOpenCreditsRoute(data)) {
      if (Get.currentRoute != Routes.credits) {
        Get.toNamed(Routes.credits);
      }
    }
  }

  Future<void> syncDeviceToken() async {
    if (!_isInitialized || !storageService.isLoggedIn) return;
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) return;

    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      // On iOS, wait briefly for APNs token before requesting FCM token
      if (Platform.isIOS) {
        String? apnsToken;
        for (int attempt = 0; attempt < 5; attempt++) {
          apnsToken = await FirebaseMessaging.instance.getAPNSToken();
          if (apnsToken != null) break;
          await Future.delayed(const Duration(seconds: 1));
        }
        if (apnsToken == null) {
          LoggerService.w('APNs token not ready yet; will retry on token refresh', tag: 'FCM');
          return;
        }
      }

      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        _currentToken = token;
        await _uploadTokenIfLoggedIn(token);
      }
    } catch (e) {
      LoggerService.w('Failed to sync FCM device token: $e', tag: 'FCM');
    }
  }

  Future<void> _uploadTokenIfLoggedIn(String token) async {
    if (!storageService.isLoggedIn) return;
    try {
      final platform = Platform.isIOS ? 'ios' : 'android';
      await apiClient.post(
        ApiEndpoints.userDeviceTokens,
        data: {'token': token, 'platform': platform},
      );
      LoggerService.i('FCM device token registered ($platform)', tag: 'FCM');
    } catch (e) {
      LoggerService.w('Failed to register FCM token on backend: $e', tag: 'FCM');
    }
  }

  Future<void> unregisterDeviceToken() async {
    if (!_isInitialized || !storageService.isLoggedIn) return;
    try {
      final token = _currentToken ?? await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await apiClient.delete(
          ApiEndpoints.userDeviceTokens,
          data: {'token': token},
        );
        LoggerService.i('FCM device token unregistered', tag: 'FCM');
      }
    } catch (e) {
      LoggerService.w('Failed to unregister FCM token: $e', tag: 'FCM');
    } finally {
      _currentToken = null;
    }
  }

  @override
  void onClose() {
    _tokenRefreshSub?.cancel();
    _foregroundMsgSub?.cancel();
    _openedAppSub?.cancel();
    super.onClose();
  }
}

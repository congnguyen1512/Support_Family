import 'dart:async';
import 'dart:ui';

import 'package:family_guard/core/constants/app_routes.dart';
import 'package:family_guard/core/services/app_control_sync_service.dart';
import 'package:family_guard/core/services/kid_reminder_notification_scheduler.dart';
import 'package:family_guard/core/services/reminder_sync_service.dart';
import 'package:family_guard/core/storage/user_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase may fail to initialize in development when config files are missing.
  }

  if (message.data['type'] == _remindersChangedType) {
    DartPluginRegistrant.ensureInitialized();
    await ReminderSyncService.instance.sync();
  } else if (message.data['type'] == _appControlChangedType) {
    DartPluginRegistrant.ensureInitialized();
    await AppControlSyncService.instance.sync();
  }
}

/// Máy chủ gửi khi lịch nhắc của người dùng này bị thêm, sửa hoặc xóa.
const _remindersChangedType = 'reminders_changed';

/// Máy chủ gửi khi phụ huynh đổi luật quản lý ứng dụng của bé.
const _appControlChangedType = 'app_control_changed';

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const previewFull = 'Hiển thị đầy đủ';
  static const previewHidden = 'Ẩn nội dung';

  static String previewModeOf(UserPreferences prefs) {
    final saved = prefs.text(PrefKeys.previewMode, fallback: previewFull);
    return saved == previewHidden ? previewHidden : previewFull;
  }

  static bool isQuietTime(DateTime time) => time.hour >= 22 || time.hour < 6;

  final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _localReady = false;
  void Function()? _onOpenNotifications;
  Future<void> Function(String token)? _onFcmToken;

  Future<void> initialize({
    void Function()? onOpenNotifications,
    Future<void> Function(String token)? onFcmToken,
  }) async {
    if (_initialized) {
      return;
    }

    _onOpenNotifications = onOpenNotifications;
    _onFcmToken = onFcmToken;
    try {
      await Firebase.initializeApp();
    } catch (error) {
      debugPrint('Firebase initialize failed: $error');
      // Van bat thong bao cuc bo de canh bao trong app (khong phu thuoc FCM).
      try {
        await _initLocalNotifications();
        await _localNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      } catch (localError) {
        debugPrint('Local notifications init failed: $localError');
      }
      return;
    }

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    debugPrint('Push permission: ${settings.authorizationStatus}');

    await _initLocalNotifications();
    await _setupForegroundHandler();
    await _setupTapHandlers();
    await _logFcmToken();

    _initialized = true;
  }

  Future<void> _initLocalNotifications() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    const settings = InitializationSettings(android: android, iOS: ios);
    localNotificationTapHandler = (payload) {
      // Chạm vào chuông nhắc chỉ cần mở app, không mở màn hình thông báo.
      final isReminder =
          payload?.startsWith(ReminderNotificationScheduler.payloadPrefix) ??
          false;
      if (!isReminder) {
        _openNotificationsScreen();
      }
    };
    await _localNotificationsPlugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) =>
          localNotificationTapHandler?.call(response.payload),
    );

    const channel = AndroidNotificationChannel(
      'family_guard_high_importance',
      'Support Family Alerts',
      description: 'Kênh thông báo khẩn và cập nhật an toàn',
      importance: Importance.max,
    );

    await _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
    _localReady = true;
  }

  /// Hien thong bao he thong cho 1 ban ghi notification cua BE.
  /// Dung chung tag `fg_notification_<id>` voi push FCM -> neu ca hai cung den
  /// thi Android chi hien 1 thong bao.
  Future<bool> showNotificationAlert({
    required int notificationId,
    required String title,
    required String body,
    bool isUrgent = false,
  }) async {
    if (!_localReady) {
      return false;
    }
    try {
      final prefs = UserPreferences.instance;
      await prefs.load();
      final hidden = previewModeOf(prefs) == previewHidden;
      final shownBody = hidden ? 'Mở app để xem nội dung.' : body;
      final silent =
          !isUrgent &&
          prefs.flag(PrefKeys.quietHours, fallback: false) &&
          isQuietTime(DateTime.now());
      await _localNotificationsPlugin.show(
        0,
        hidden && !isUrgent ? 'Support Family' : title,
        shownBody,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'family_guard_high_importance',
            'Support Family Alerts',
            channelDescription: 'Kênh thông báo khẩn và cập nhật an toàn',
            importance: Importance.max,
            priority: Priority.high,
            tag: 'fg_notification_$notificationId',
            silent: silent,
            styleInformation: BigTextStyleInformation(shownBody),
          ),
          iOS: DarwinNotificationDetails(presentSound: !silent),
        ),
      );
      return true;
    } catch (error) {
      debugPrint('Show local alert failed: $error');
      return false;
    }
  }

  /// Trả về `false` khi người dùng chưa cho phép thông báo.
  Future<bool> showTestNotification() async {
    final allowed = await _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    if (allowed == false) {
      return false;
    }
    return showNotificationAlert(
      notificationId: 0,
      title: 'Thông báo thử',
      body: 'Support Family gửi thông báo được trên máy này.',
    );
  }

  Future<void> _setupForegroundHandler() async {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final notification = message.notification;
      final data = message.data;
      if (data['type'] == _remindersChangedType) {
        await ReminderSyncService.instance.sync();
        return;
      }
      if (data['type'] == _appControlChangedType) {
        await AppControlSyncService.instance.sync();
        return;
      }

      final type = data['type']?.toString();
      final isZoneExit = type == 'safe_zone_exited';
      await UserPreferences.instance.load();
      if (isZoneExit &&
          !UserPreferences.instance.flag(
            PrefKeys.safeZoneAlerts,
            fallback: true,
          )) {
        return;
      }
      if (type == 'safe_zone_entered' &&
          !UserPreferences.instance.flag(
            PrefKeys.zoneEnterAlerts,
            fallback: true,
          )) {
        return;
      }

      final title =
          notification?.title ?? data['title']?.toString() ?? 'Thông báo';
      final body =
          notification?.body ??
          data['body']?.toString() ??
          'Bạn có thông báo mới từ Support Family';

      debugPrint(
        'Push foreground message: title="$title", body="$body", data=$data',
      );

      final backendNotificationId = int.tryParse(
        data['notification_id']?.toString() ?? '',
      );
      if (backendNotificationId != null) {
        await showNotificationAlert(
          notificationId: backendNotificationId,
          title: title,
          body: body,
          isUrgent:
              isZoneExit || type == 'fall_alert' || type == 'sos_alert',
        );
        return;
      }

      await _localNotificationsPlugin.show(
        message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'family_guard_high_importance',
            'Support Family Alerts',
            channelDescription: 'Kênh thông báo khẩn và cập nhật an toàn',
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    });
  }

  Future<void> _setupTapHandlers() async {
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('Push tapped from background: data=${message.data}');
      _openNotificationsScreen();
    });

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('Push opened from terminated app: data=${initialMessage.data}');
      _openNotificationsScreen();
    }
  }

  Future<void> _logFcmToken() async {
    final token = await FirebaseMessaging.instance.getToken();
    debugPrint('FCM token: $token');
    await _syncToken(token);

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      debugPrint('FCM token refreshed: $newToken');
      await _syncToken(newToken);
    });
  }

  Future<void> syncCurrentTokenToServer() async {
    final token = await FirebaseMessaging.instance.getToken();
    await _syncToken(token);
  }

  Future<void> _syncToken(String? token) async {
    final normalizedToken = token?.trim();
    if (normalizedToken == null || normalizedToken.isEmpty) {
      return;
    }

    if (_onFcmToken == null) {
      return;
    }

    try {
      await _onFcmToken!.call(normalizedToken);
      debugPrint('FCM token synced to backend');
    } catch (error) {
      debugPrint('FCM token sync failed: $error');
    }
  }

  void _openNotificationsScreen() {
    if (_onOpenNotifications != null) {
      _onOpenNotifications!.call();
    }
  }

  void openDefaultNotificationsRoute(NavigatorState navigatorState) {
    navigatorState.pushNamed(AppRoutes.notifications);
  }
}

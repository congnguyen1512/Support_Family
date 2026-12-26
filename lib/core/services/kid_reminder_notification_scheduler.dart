import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Nguồn của lịch nhắc. Hai bảng dùng id riêng nên có thể trùng số.
enum ReminderSource { family, kid }

class ReminderNotificationItem {
  const ReminderNotificationItem({
    required this.id,
    required this.title,
    required this.reminderTime,
    this.subtitle,
    this.source = ReminderSource.family,
    this.scheduleType = 'daily',
    this.scheduleDate,
    this.weekdays = const [],
  });

  final int id;
  final String title;

  /// Giờ nhắc dạng `HH:mm`.
  final String reminderTime;
  final String? subtitle;
  final ReminderSource source;

  /// `daily` | `weekly` | `once` | `custom`.
  final String scheduleType;

  /// Ngày nhắc dạng `yyyy-MM-dd`, chỉ dùng khi [scheduleType] là `once`.
  final String? scheduleDate;

  /// 1 = thứ Hai … 7 = Chủ nhật.
  final List<int> weekdays;
}

/// Một lần đặt chuông với hệ điều hành.
@visibleForTesting
class ReminderAlarm {
  const ReminderAlarm({
    required this.notificationId,
    required this.at,
    required this.repeat,
  });

  final int notificationId;
  final DateTime at;
  final DateTimeComponents? repeat;
}

/// Được gọi khi người dùng chạm vào một thông báo cục bộ.
///
/// Plugin chỉ giữ một callback cho toàn app, nên mọi nơi khởi tạo plugin
/// phải dùng chung hàm này để không ghi đè lẫn nhau.
void Function(String? payload)? localNotificationTapHandler;

/// Giao lịch nhắc cho hệ điều hành, để chuông vẫn kêu khi app đã tắt hoặc
/// điện thoại vừa khởi động lại.
class ReminderNotificationScheduler {
  ReminderNotificationScheduler._();

  static final ReminderNotificationScheduler instance =
      ReminderNotificationScheduler._();

  static const payloadPrefix = 'reminder:';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Đặt lại toàn bộ chuông theo [reminders]; chuông cũ không còn trong danh
  /// sách sẽ bị hủy.
  Future<void> replaceAll(List<ReminderNotificationItem> reminders) async {
    await _ensureInitialized();

    final now = DateTime.now();
    final canUseExact =
        await _android?.canScheduleExactNotifications() ?? true;
    final mode = canUseExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final keptIds = <int>{};
    for (final reminder in reminders) {
      for (final alarm in alarmsFor(reminder, now)) {
        keptIds.add(alarm.notificationId);
        await _plugin.zonedSchedule(
          alarm.notificationId,
          'Nhắc nhở: ${reminder.title}',
          _bodyOf(reminder),
          // Dùng thời điểm tuyệt đối (UTC) nên không cần tên múi giờ của máy.
          tz.TZDateTime.from(alarm.at, tz.UTC),
          _details,
          androidScheduleMode: mode,
          matchDateTimeComponents: alarm.repeat,
          payload: '$payloadPrefix${reminder.source.name}:${reminder.id}',
        );
      }
    }

    await _cancelWhere((id) => !keptIds.contains(id));
  }

  /// Hủy mọi chuông nhắc, ví dụ khi đăng xuất.
  Future<void> cancelAll() async {
    await _ensureInitialized();
    await _cancelWhere((_) => true);
  }

  Future<void> _cancelWhere(bool Function(int id) test) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final request in pending) {
      final isReminder = request.payload?.startsWith(payloadPrefix) ?? false;
      if (isReminder && test(request.id)) {
        await _plugin.cancel(request.id);
      }
    }
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) {
      return;
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    const settings = InitializationSettings(android: android, iOS: ios);
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) =>
          localNotificationTapHandler?.call(response.payload),
    );

    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'family_guard_reminders',
        'Support Family Reminders',
        description: 'Nhắc nhở thuốc men, lịch hẹn và sinh hoạt gia đình',
        importance: Importance.max,
      ),
    );

    _initialized = true;
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'family_guard_reminders',
      'Support Family Reminders',
      channelDescription: 'Nhắc nhở thuốc men, lịch hẹn và sinh hoạt gia đình',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      playSound: true,
      enableVibration: true,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  static String _bodyOf(ReminderNotificationItem reminder) {
    final subtitle = reminder.subtitle?.trim() ?? '';
    return subtitle.isNotEmpty
        ? subtitle
        : 'Đã đến giờ nhắc nhở của bạn (${reminder.reminderTime})';
  }

  /// Tính các chuông cần đặt cho một lịch nhắc, kể từ [now].
  @visibleForTesting
  static List<ReminderAlarm> alarmsFor(
    ReminderNotificationItem reminder,
    DateTime now,
  ) {
    final time = _parseTime(reminder.reminderTime);
    if (time == null) {
      return const [];
    }
    final (hour, minute) = time;
    // Mỗi lịch nhắc chiếm 8 id: 0 cho hằng ngày/một lần, 1-7 cho từng thứ.
    final baseId =
        (reminder.source == ReminderSource.kid ? 0x40000000 : 0) +
        (reminder.id * 8) % 0x40000000;

    if (reminder.scheduleType == 'once') {
      final date = DateTime.tryParse(reminder.scheduleDate ?? '');
      if (date == null) {
        return const [];
      }
      final at = DateTime(date.year, date.month, date.day, hour, minute);
      return at.isAfter(now)
          ? [ReminderAlarm(notificationId: baseId, at: at, repeat: null)]
          : const [];
    }

    final weekdays = {
      for (final day in reminder.weekdays)
        if (day >= 0 && day <= 7) day == 0 ? 7 : day,
    };
    final isWeekly =
        reminder.scheduleType == 'weekly' || reminder.scheduleType == 'custom';
    // Lịch cũ thiếu danh sách thứ thì nhắc mỗi ngày, để không bỏ sót.
    if (isWeekly && weekdays.isNotEmpty && weekdays.length < 7) {
      return [
        for (final day in weekdays)
          ReminderAlarm(
            notificationId: baseId + day,
            at: _next(now, hour, minute, weekday: day),
            repeat: DateTimeComponents.dayOfWeekAndTime,
          ),
      ];
    }

    return [
      ReminderAlarm(
        notificationId: baseId,
        at: _next(now, hour, minute),
        repeat: DateTimeComponents.time,
      ),
    ];
  }

  static DateTime _next(
    DateTime now,
    int hour,
    int minute, {
    int? weekday,
  }) {
    for (var offset = 0; ; offset++) {
      final at = DateTime(now.year, now.month, now.day + offset, hour, minute);
      if (at.isAfter(now) && (weekday == null || at.weekday == weekday)) {
        return at;
      }
    }
  }

  static (int, int)? _parseTime(String value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(value.trim());
    if (match == null) {
      return null;
    }
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    return hour > 23 || minute > 59 ? null : (hour, minute);
  }
}

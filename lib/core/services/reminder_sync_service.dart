import 'package:family_guard/core/network/api_base_url_resolver.dart';
import 'package:family_guard/core/network/api_client.dart';
import 'package:family_guard/core/network/api_endpoints.dart';
import 'package:family_guard/core/services/kid_reminder_notification_scheduler.dart';
import 'package:family_guard/core/storage/session_storage.dart';
import 'package:family_guard/features/login/data/datasources/auth_local_data_source.dart';
import 'package:family_guard/features/reminder/data/models/reminder_model.dart';
import 'package:flutter/foundation.dart';

/// Tải lịch nhắc của người đang đăng nhập và giao cho hệ điều hành.
///
/// Không dùng `AppDependencies` để chạy được cả khi app đã tắt, lúc máy nhận
/// tin `reminders_changed` từ máy chủ.
class ReminderSyncService {
  ReminderSyncService._();

  static final ReminderSyncService instance = ReminderSyncService._();

  final AuthLocalDataSource _auth = AuthLocalDataSourceImpl(SessionStorage());
  ApiClient? _apiClient;
  Future<void>? _running;
  bool _runAgain = false;

  /// Đồng bộ lại chuông. Nếu mất mạng thì giữ nguyên các chuông đã đặt.
  Future<void> sync() {
    final running = _running;
    if (running != null) {
      _runAgain = true;
      return running;
    }
    return _running = _run().whenComplete(() => _running = null);
  }

  Future<void> _run() async {
    do {
      _runAgain = false;
      try {
        await _syncOnce();
      } catch (error) {
        debugPrint('Không đồng bộ được lịch nhắc: $error');
      }
    } while (_runAgain);
  }

  Future<void> _syncOnce() async {
    final userId = await _currentUserId();
    if (userId.isEmpty) {
      await ReminderNotificationScheduler.instance.cancelAll();
      return;
    }

    final api = _apiClient ??= ApiClient(
      tokenProvider: _auth,
      baseUrl: await const ApiBaseUrlResolver().resolve(),
    );
    final (family, kid) = await (
      api.get(ApiEndpoints.reminders),
      api.get(
        ApiEndpoints.kidReminders,
        queryParameters: {'member_uid': userId, 'all': 'true'},
      ),
    ).wait;

    final items = [
      // Danh sách này gồm cả lịch mình tạo cho người khác, chỉ máy của người
      // được nhắc mới kêu.
      for (final json in _maps(family))
        if (json['member_uid']?.toString() == userId)
          ?_toItem(ReminderModel.fromJson(json), ReminderSource.family),
      for (final json in _maps(kid))
        ?_toItem(ReminderModel.fromJson(json), ReminderSource.kid),
    ];

    // Có thể vừa đăng xuất hoặc đổi tài khoản trong lúc tải.
    if (await _currentUserId() != userId) {
      _runAgain = true;
      return;
    }
    await ReminderNotificationScheduler.instance.replaceAll(items);
  }

  Future<String> _currentUserId() async {
    final session = await _auth.getSavedSession();
    return session?.userId.trim() ?? '';
  }

  static Iterable<Map<String, dynamic>> _maps(Object? response) =>
      response is List
      ? response.whereType<Map>().map(Map<String, dynamic>.from)
      : const [];

  static ReminderNotificationItem? _toItem(
    ReminderModel reminder,
    ReminderSource source,
  ) {
    if (!reminder.isActive || reminder.id <= 0) {
      return null;
    }
    return ReminderNotificationItem(
      id: reminder.id,
      title: reminder.title,
      reminderTime: reminder.reminderTime,
      subtitle: reminder.subtitle,
      source: source,
      scheduleType: reminder.scheduleType,
      scheduleDate: reminder.scheduleDate,
      weekdays: reminder.weekdays,
    );
  }
}

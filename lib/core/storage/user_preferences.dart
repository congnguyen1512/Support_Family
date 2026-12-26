import 'dart:async';

import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/network/api_endpoints.dart';
import 'package:family_guard/core/storage/session_storage.dart';
import 'package:flutter/foundation.dart';

/// Tên các cài đặt được lưu.
abstract final class PrefKeys {
  static const safeZoneAlerts = 'notify_safe_zone';
  static const lowBatteryAlerts = 'notify_low_battery';
  static const moodAlerts = 'notify_mood';
  static const dailySummary = 'notify_daily_summary';
  static const quietHours = 'notify_quiet_hours';
  static const previewMode = 'notify_preview_mode';
  static const sosShareLocation = 'sos_share_location';
  static const sosConfirmation = 'sos_confirmation';
  static const fallDetection = 'fall_detection';
  static const routeHistory = 'route_history';
  static const theme = 'theme';
  static const zoneEnterAlerts = 'zone_enter_alerts';
  static const zoneUrgency = 'zone_urgency';
  static const priorityContacts = 'priority_contacts';
  static const cameras = 'cameras';
}

/// Cài đặt của tài khoản đang đăng nhập: lưu trên máy và đồng bộ lên máy chủ.
///
/// Mất mạng vẫn dùng được; khóa chưa gửi được nằm trong `_unsynced` và được gửi
/// lại ở lần sau.
///
/// Mỗi tài khoản một tệp riêng nên đổi tài khoản không lẫn cài đặt.
class UserPreferences extends ChangeNotifier {
  UserPreferences._();

  static final UserPreferences instance = UserPreferences._();

  String? _userId;
  SessionStorage? _storage;
  Map<String, dynamic> _values = {};

  static const _unsyncedKey = '_unsynced';

  /// Địa chỉ camera có thể chứa mật khẩu nên chỉ nằm trên máy.
  static const _localOnly = {PrefKeys.cameras, _unsyncedKey};
  Future<void>? _syncing;

  /// Gọi trước khi đọc; chỉ đọc lại tệp khi đã đổi tài khoản.
  Future<void> load() async {
    final session = await AppDependencies.instance.authLocalDataSource
        .getSavedSession();
    final userId = session?.userId ?? '';
    if (_storage != null && userId == _userId) {
      return;
    }
    final safeId = userId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    final storage = SessionStorage(
      fileName: 'family_guard_prefs_${safeId.isEmpty ? 'guest' : safeId}.json',
    );
    Map<String, dynamic>? saved;
    try {
      saved = await storage.readJson();
    } on FormatException {
      saved = null; // Tệp hỏng: dùng lại giá trị mặc định.
    }
    _userId = userId;
    _storage = storage;
    _values = saved ?? {};
    notifyListeners();
    if (userId.isNotEmpty) {
      unawaited(sync());
    }
  }

  Set<String> get _unsynced => {
    for (final key in _values[_unsyncedKey] as List? ?? const []) '$key',
  };

  /// Gửi thay đổi còn chờ rồi lấy cài đặt mới nhất từ máy chủ.
  Future<void> sync() =>
      _syncing ??= _sync().whenComplete(() => _syncing = null);

  Future<void> _sync() async {
    final storage = _storage;
    if (storage == null) {
      return;
    }
    final api = AppDependencies.instance.apiClient;
    try {
      final remote = Map<String, dynamic>.from(
        await api.get(ApiEndpoints.mePreferences) as Map,
      );
      if (!identical(storage, _storage)) {
        return; // Đã đổi tài khoản trong lúc tải.
      }
      final pending = _unsynced;
      final changes = {
        for (final entry in _values.entries)
          if (!_localOnly.contains(entry.key) &&
              (pending.contains(entry.key) || !remote.containsKey(entry.key)))
            entry.key: entry.value,
      };
      if (changes.isNotEmpty) {
        await api.patch(ApiEndpoints.mePreferences, body: changes);
        if (!identical(storage, _storage)) {
          return;
        }
      }
      // Khóa vừa đổi lại trong lúc gửi thì vẫn còn phải gửi tiếp.
      final stillPending = {
        for (final key in _unsynced)
          if (!identical(changes[key], _values[key])) key,
      };
      final next = {
        ..._values,
        for (final entry in remote.entries)
          if (!_localOnly.contains(entry.key) &&
              !changes.containsKey(entry.key) &&
              !stillPending.contains(entry.key))
            entry.key: entry.value,
        _unsyncedKey: stillPending.toList(),
      };
      _values = next;
      await storage.writeJson(next);
      notifyListeners();
    } catch (error) {
      debugPrint('Chưa đồng bộ được cài đặt: $error');
    }
  }

  bool flag(String key, {required bool fallback}) {
    final value = _values[key];
    return value is bool ? value : fallback;
  }

  String text(String key, {required String fallback}) {
    final value = _values[key];
    return value is String ? value : fallback;
  }

  List<Map<String, dynamic>> list(String key) {
    final value = _values[key];
    return value is List
        ? value.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : const [];
  }

  /// Trả về `false` khi không ghi được; giá trị cũ được giữ nguyên.
  Future<bool> set(String key, Object value) async {
    await load();
    final next = {
      ..._values,
      key: value,
      if (!_localOnly.contains(key))
        _unsyncedKey: {..._unsynced, key}.toList(),
    };
    try {
      await _storage!.writeJson(next);
    } catch (error) {
      debugPrint('Không lưu được cài đặt $key: $error');
      notifyListeners();
      return false;
    }
    _values = next;
    notifyListeners();
    if (!_localOnly.contains(key) && (_userId ?? '').isNotEmpty) {
      unawaited(sync());
    }
    return true;
  }
}

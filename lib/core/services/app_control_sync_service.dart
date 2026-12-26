import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:family_guard/core/network/api_base_url_resolver.dart';
import 'package:family_guard/core/network/api_client.dart';
import 'package:family_guard/core/network/api_endpoints.dart';
import 'package:family_guard/core/storage/session_storage.dart';
import 'package:family_guard/features/login/data/datasources/auth_local_data_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

/// `AppControlService` chạy hàm này trong tiến trình nền của nó, nên luật vẫn
/// được cập nhật khi bé đã vuốt tắt app.
@pragma('vm:entry-point')
void appControlBackground() {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final service = AppControlSyncService.instance;
  unawaited(service.sync());
  Timer.periodic(
    AppControlSyncService._interval,
    (_) => unawaited(service.sync()),
  );
}

/// Phần quản lý ứng dụng chạy trên máy của bé.
///
/// Dịch vụ Android (`AppControlService`) đo thời gian dùng và che ứng dụng bị
/// chặn. Lớp này gửi số đo lên máy chủ và lưu luật mới vào tệp cho dịch vụ đọc.
/// Không dùng `AppDependencies` để chạy được cả khi app đã tắt.
class AppControlSyncService {
  AppControlSyncService._();

  static final AppControlSyncService instance = AppControlSyncService._();

  static const _channel = MethodChannel('family_guard/app_control');
  static const _interval = Duration(seconds: 30);

  final AuthLocalDataSource _auth = AuthLocalDataSourceImpl(SessionStorage());
  final SessionStorage _snapshot = SessionStorage(
    fileName: 'app_control_snapshot.json',
  );
  final SessionStorage _rules = SessionStorage(
    fileName: 'app_control_rules.json',
  );
  ApiClient? _apiClient;
  Future<void>? _running;

  /// Gọi khi mở app, đăng nhập hoặc đăng xuất.
  Future<void> restart() async {
    if (!Platform.isAndroid) {
      return;
    }
    try {
      if (await _prepareRules() == null) {
        return;
      }
      await _channel.invokeMethod<void>('start');
    } catch (error) {
      debugPrint('Không bật được quản lý ứng dụng: $error');
    }
  }

  /// Mất mạng thì giữ nguyên luật đã lưu, máy vẫn chặn như cũ.
  Future<void> sync() => _running ??= _syncOnce()
      .catchError((Object error) {
        debugPrint('Không đồng bộ được quản lý ứng dụng: $error');
      })
      .whenComplete(() => _running = null);

  Future<void> _syncOnce() async {
    if (!Platform.isAndroid) {
      return;
    }
    final userId = await _prepareRules();
    if (userId == null) {
      return;
    }
    final api = _apiClient ??= ApiClient(
      tokenProvider: _auth,
      baseUrl: await const ApiBaseUrlResolver().resolve(),
    );
    final snapshot = await _readSnapshot();
    final response = snapshot == null
        ? await api.get(ApiEndpoints.appControl(userId))
        : await api.put(ApiEndpoints.appControlReport, body: snapshot);
    if (response is! Map || await _childUserId() != userId) {
      return;
    }
    await _saveRules({
      'enabled': true,
      'member_uid': userId,
      'paused': (response['device'] as Map?)?['paused'] == true,
      'apps': [
        for (final app in (response['apps'] as List? ?? const []))
          if (app is Map &&
              (app['blocked'] == true || app['daily_limit_minutes'] != null))
            {
              'package_name': app['package_name'],
              'blocked': app['blocked'] == true,
              'daily_limit_minutes': app['daily_limit_minutes'] ?? 0,
            },
      ],
    });
  }

  /// Bật hoặc tắt luật theo tài khoản đang đăng nhập. Trả về id của bé, hoặc
  /// `null` khi máy này không đăng nhập tài khoản trẻ em.
  Future<String?> _prepareRules() async {
    final userId = await _childUserId();
    final saved = await _readRules();
    if (userId == null) {
      if (saved?['enabled'] == true) {
        await _saveRules({'enabled': false});
      }
      return null;
    }
    if (saved?['enabled'] != true || saved?['member_uid'] != userId) {
      await _saveRules({'enabled': true, 'member_uid': userId, 'apps': []});
    }
    return userId;
  }

  Future<String?> _childUserId() async {
    final session = await _auth.getSavedSession();
    final userId = session?.userId.trim() ?? '';
    return session?.homeType == 'child' && userId.isNotEmpty ? userId : null;
  }

  Future<Map<String, dynamic>?> _readRules() async {
    try {
      return await _rules.readJson();
    } on FormatException {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _readSnapshot() async {
    try {
      return await _snapshot.readJson();
    } on FormatException {
      return null;
    }
  }

  /// Ghi ra tệp tạm rồi đổi tên, để dịch vụ không đọc phải tệp ghi dở.
  Future<void> _saveRules(Map<String, dynamic> rules) async {
    final directory = await getApplicationSupportDirectory();
    final temp = File('${directory.path}/${_rules.fileName}.tmp');
    await temp.writeAsString(jsonEncode(rules), flush: true);
    await temp.rename('${directory.path}/${_rules.fileName}');
  }

  Future<({bool usage, bool overlay})> permissions() async {
    if (!Platform.isAndroid) {
      return (usage: true, overlay: true);
    }
    final status = await _channel.invokeMapMethod<String, bool>('status');
    return (
      usage: status?['usage'] ?? false,
      overlay: status?['overlay'] ?? false,
    );
  }

  Future<void> openUsageSettings() =>
      _channel.invokeMethod<void>('openUsageSettings');

  Future<void> openOverlaySettings() =>
      _channel.invokeMethod<void>('openOverlaySettings');
}

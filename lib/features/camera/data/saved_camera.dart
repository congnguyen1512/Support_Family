import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:family_guard/core/storage/user_preferences.dart';

/// Camera người dùng đã thêm, lưu trên máy này theo tài khoản.
class SavedCamera {
  const SavedCamera({required this.name, required this.url});

  final String name;
  final String url;

  /// Địa chỉ để hiển thị, không lộ tên đăng nhập và mật khẩu.
  String get displayAddress {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) {
      return 'Địa chỉ không hợp lệ';
    }
    return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
  }

  static bool isValidUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null && uri.isScheme('rtsp') && uri.host.isNotEmpty;
  }

  /// Hỏi thử camera bằng lệnh RTSP OPTIONS. Chỉ `true` khi có câu trả lời RTSP.
  static Future<bool> isReachable(String url) async {
    if (!isValidUrl(url)) {
      return false;
    }
    const timeout = Duration(seconds: 6);
    final uri = Uri.parse(url.trim());
    Socket? socket;
    try {
      socket = await Socket.connect(
        uri.host,
        uri.hasPort ? uri.port : 554,
        timeout: timeout,
      );
      final target = uri.replace(userInfo: '');
      socket.write('OPTIONS $target RTSP/1.0\r\nCSeq: 1\r\n\r\n');
      final reply = await socket.first.timeout(timeout);
      return latin1.decode(reply).startsWith('RTSP/');
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }
}

class CameraStore {
  const CameraStore._();

  static Future<List<SavedCamera>> load() async {
    await UserPreferences.instance.load();
    return [
      for (final item in UserPreferences.instance.list(PrefKeys.cameras))
        SavedCamera(
          name: item['name']?.toString() ?? 'Camera',
          url: item['url']?.toString() ?? '',
        ),
    ];
  }

  static Future<bool> save(List<SavedCamera> cameras) {
    return UserPreferences.instance.set(PrefKeys.cameras, [
      for (final camera in cameras) {'name': camera.name, 'url': camera.url},
    ]);
  }
}

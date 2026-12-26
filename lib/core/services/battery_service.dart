import 'package:flutter/services.dart';

/// Đọc phần trăm pin của máy qua mã gốc Android/iOS.
class BatteryService {
  const BatteryService._();

  static const _channel = MethodChannel('family_guard/battery');

  /// Trả về `null` khi nền tảng không hỗ trợ hoặc không đọc được.
  static Future<int?> level() async {
    try {
      final level = await _channel.invokeMethod<int>('level');
      return level != null && level >= 0 && level <= 100 ? level : null;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

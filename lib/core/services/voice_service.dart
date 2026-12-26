import 'dart:convert';

import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/network/api_endpoints.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ghi âm và phát lời nhắc bằng giọng nói. Hiện chỉ có mã gốc cho Android.
class VoiceService {
  VoiceService._() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'playbackEnded') {
        playingReminderId.value = null;
      }
    });
  }

  static final VoiceService instance = VoiceService._();
  static const _channel = MethodChannel('family_guard/voice');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Lịch nhắc đang được phát; `null` khi không phát gì.
  final ValueNotifier<int?> playingReminderId = ValueNotifier(null);

  Future<bool> requestPermission() async =>
      await _channel.invokeMethod<bool>('requestPermission') ?? false;

  Future<void> start() => _channel.invokeMethod('start');
  Future<void> pause() => _channel.invokeMethod('pause');
  Future<void> resume() => _channel.invokeMethod('resume');
  Future<void> cancel() => _channel.invokeMethod('cancel');
  Future<Uint8List?> stop() => _channel.invokeMethod<Uint8List>('stop');

  /// Trả về đường dẫn để gắn vào lịch nhắc.
  Future<String> upload(Uint8List audio) async {
    final response = await AppDependencies.instance.apiClient.post(
      ApiEndpoints.reminderVoice,
      body: {'base64Data': base64Encode(audio)},
    );
    return (response as Map)['path'] as String;
  }

  Future<void> play(int reminderId) async {
    final response = await AppDependencies.instance.apiClient.get(
      ApiEndpoints.reminderVoiceById(reminderId),
    );
    await _channel.invokeMethod('play', {'url': (response as Map)['url']});
    playingReminderId.value = reminderId;
  }

  Future<void> stopPlayback() => _channel.invokeMethod('stopPlayback');
}

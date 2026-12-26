import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/network/api_endpoints.dart';
import 'package:family_guard/core/network/api_exception.dart';
import 'package:family_guard/core/storage/user_preferences.dart';
import 'package:flutter/material.dart';

/// Gửi SOS tới mọi người chăm sóc đã liên kết và báo kết quả trên màn hình.
Future<void> sendSos(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  String message;
  var sent = false;
  try {
    await UserPreferences.instance.load();
    final shareLocation = UserPreferences.instance.flag(
      PrefKeys.sosShareLocation,
      fallback: true,
    );
    final location = shareLocation
        ? AppDependencies.instance.locationTrackingService.lastLocation
        : null;
    final response = await AppDependencies.instance.apiClient.post(
      ApiEndpoints.notificationsSos,
      body: {
        if (location != null)
          'location': {
            'latitude': location.latitude,
            'longitude': location.longitude,
          },
      },
    );
    sent = true;
    message = 'Đã gửi SOS đến ${(response as Map)['recipients']} người thân.';
  } catch (error) {
    debugPrint('Lỗi gửi SOS: $error');
    message = error is ApiException
        ? 'Chưa gửi được SOS: ${error.message}'
        : 'Chưa gửi được SOS. Hãy gọi điện trực tiếp cho người thân.';
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: sent
            ? const Color(0xFF1D9C63)
            : const Color(0xFFBA1A1A),
        duration: const Duration(seconds: 6),
      ),
    );
}

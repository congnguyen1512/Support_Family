import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/network/api_client.dart';
import 'package:family_guard/core/network/api_endpoints.dart';

class ManagedApp {
  const ManagedApp({
    required this.packageName,
    required this.label,
    required this.minutesToday,
    required this.blocked,
    required this.dailyLimitMinutes,
  });

  factory ManagedApp.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final today =
        '${now.year}-${'${now.month}'.padLeft(2, '0')}-${'${now.day}'.padLeft(2, '0')}';
    return ManagedApp(
      packageName: json['package_name'] as String,
      label: json['label'] as String,
      // Số đo của hôm trước không tính cho hôm nay.
      minutesToday: json['usage_date'] == today
          ? (json['minutes_today'] as num?)?.toInt() ?? 0
          : 0,
      blocked: json['blocked'] == true,
      dailyLimitMinutes: (json['daily_limit_minutes'] as num?)?.toInt(),
    );
  }

  final String packageName;
  final String label;
  final int minutesToday;
  final bool blocked;
  final int? dailyLimitMinutes;

  bool get outOfTime =>
      dailyLimitMinutes != null && minutesToday >= dailyLimitMinutes!;
}

class ManagedDevice {
  const ManagedDevice({
    required this.name,
    required this.osVersion,
    required this.usageAccess,
    required this.overlayAccess,
    required this.paused,
    required this.lastSeen,
  });

  factory ManagedDevice.fromJson(Map<String, dynamic> json) => ManagedDevice(
    name: json['device_name'] as String? ?? 'Máy của bé',
    osVersion: json['os_version'] as String? ?? '',
    usageAccess: json['usage_access'] == true,
    overlayAccess: json['overlay_access'] == true,
    paused: json['paused'] == true,
    lastSeen: DateTime.tryParse(
      json['last_seen_at'] as String? ?? '',
    )?.toLocal(),
  );

  final String name;
  final String osVersion;
  final bool usageAccess;
  final bool overlayAccess;
  final bool paused;
  final DateTime? lastSeen;
}

/// `device` là `null` khi máy của bé chưa kết nối lần nào.
typedef AppControlState = ({ManagedDevice? device, List<ManagedApp> apps});

class AppControlRepository {
  const AppControlRepository();

  ApiClient get _api => AppDependencies.instance.apiClient;

  Future<AppControlState> load(String memberId) async {
    final json = Map<String, dynamic>.from(
      await _api.get(ApiEndpoints.appControl(memberId)) as Map,
    );
    final device = json['device'];
    final apps = [
      for (final app in (json['apps'] as List? ?? const []))
        ManagedApp.fromJson(Map<String, dynamic>.from(app as Map)),
    ];
    apps.sort((a, b) {
      final byUsage = b.minutesToday.compareTo(a.minutesToday);
      return byUsage != 0
          ? byUsage
          : a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });
    return (
      device: device is Map
          ? ManagedDevice.fromJson(Map<String, dynamic>.from(device))
          : null,
      apps: apps,
    );
  }

  Future<void> setBlocked(String memberId, String packageName, bool blocked) =>
      _api.patch(
        ApiEndpoints.appControlApp(memberId),
        body: {'package_name': packageName, 'blocked': blocked},
      );

  Future<void> setLimit(String memberId, String packageName, int? minutes) =>
      _api.patch(
        ApiEndpoints.appControlApp(memberId),
        body: {'package_name': packageName, 'daily_limit_minutes': minutes},
      );

  Future<void> setPaused(String memberId, bool paused) => _api.patch(
    ApiEndpoints.appControlDevice(memberId),
    body: {'paused': paused},
  );
}

String formatMinutes(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) {
    return '$rest phút';
  }
  return rest == 0 ? '$hours giờ' : '$hours giờ $rest phút';
}

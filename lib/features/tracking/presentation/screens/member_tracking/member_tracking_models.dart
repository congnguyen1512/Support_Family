import 'package:family_guard/core/utils/relative_time.dart';
import 'package:family_guard/features/location_tracking/domain/entities/user_location.dart';
import 'package:family_guard/features/safe_zone/domain/entities/safe_zone.dart';
import 'package:latlong2/latlong.dart';

enum MemberRole { child, adult, senior }

enum MemberZoneState { pending, noLocation, noZone, inside, outside }

/// Thành viên đang ở trong hay ngoài vùng an toàn, tính từ vị trí thật.
class MemberZoneStatus {
  const MemberZoneStatus(this.state, {this.zoneName});

  final MemberZoneState state;
  final String? zoneName;

  /// Quy tắc giống máy chủ: chỉ xét vùng đang bật và khoảng cách tới tâm.
  factory MemberZoneStatus.resolve({
    required String memberId,
    required UserLocation? location,
    required Iterable<SafeZone> zones,
    bool invitationPending = false,
  }) {
    if (invitationPending) {
      return const MemberZoneStatus(MemberZoneState.pending);
    }
    if (location == null || !location.hasLocation) {
      return const MemberZoneStatus(MemberZoneState.noLocation);
    }
    final active = zones
        .where((zone) => zone.isActive && zone.recipientIds.contains(memberId))
        .toList();
    if (active.isEmpty) {
      return const MemberZoneStatus(MemberZoneState.noZone);
    }
    final position = LatLng(location.latitude!, location.longitude!);
    for (final zone in active) {
      if (zoneContains(zone, position)) {
        return MemberZoneStatus(MemberZoneState.inside, zoneName: zone.name);
      }
    }
    return const MemberZoneStatus(MemberZoneState.outside);
  }

  static bool zoneContains(SafeZone zone, LatLng position) {
    final meters = const Distance(roundResult: false).as(
      LengthUnit.Meter,
      LatLng(zone.latitude, zone.longitude),
      position,
    );
    return meters <= zone.radius;
  }

  String get label {
    switch (state) {
      case MemberZoneState.pending:
        return 'Chờ xác nhận';
      case MemberZoneState.noLocation:
        return 'Chưa có vị trí';
      case MemberZoneState.noZone:
        return 'Chưa đặt vùng';
      case MemberZoneState.inside:
        return 'Trong vùng an toàn';
      case MemberZoneState.outside:
        return 'Ngoài vùng an toàn';
    }
  }
}

/// Thông tin một thành viên cho các màn chi tiết và xem lại lộ trình.
///
/// Màn hình tự tải lại dữ liệu mới bằng `MemberTrackingLoader`, nên nơi mở
/// màn hình chỉ cần truyền những gì đang có.
class MemberTrackingArgs {
  const MemberTrackingArgs({
    required this.memberId,
    required this.role,
    required this.name,
    this.avatarUrl = '',
    this.phoneNumber = '',
    this.relationship = '',
    this.relationshipId,
    this.invitationPending = false,
    this.location,
    this.zone = const MemberZoneStatus(MemberZoneState.noLocation),
  });

  final String memberId;
  final MemberRole role;
  final String name;
  final String avatarUrl;
  final String phoneNumber;
  final String relationship;
  final int? relationshipId;
  final bool invitationPending;
  final UserLocation? location;
  final MemberZoneStatus zone;

  LatLng? get position => location != null && location!.hasLocation
      ? LatLng(location!.latitude!, location!.longitude!)
      : null;

  String get status => zone.label;

  String get batteryLabel => batteryLabelFor(location?.batteryLevel);

  String get lastActive => location != null && location!.hasLocation
      ? relativeTimeLabel(location!.updatedAt)
      : 'Chưa cập nhật';

  /// App gửi vị trí mỗi phút khi đang mở, nên quá 5 phút xem như ngoại tuyến.
  String get connectionLabel {
    if (invitationPending) {
      return 'Chờ xác nhận';
    }
    final updatedAt = location?.updatedAt;
    if (updatedAt == null) {
      return 'Chưa có dữ liệu';
    }
    return DateTime.now().difference(updatedAt).inMinutes < 5
        ? 'Trực tuyến'
        : 'Ngoại tuyến';
  }

  String get accuracyLabel {
    final accuracy = location?.accuracy;
    return accuracy == null ? 'Chưa có dữ liệu' : '± ${accuracy.round()} m';
  }

  String get roleLabel {
    switch (role) {
      case MemberRole.child:
        return 'Trẻ em';
      case MemberRole.adult:
        return 'Người lớn';
      case MemberRole.senior:
        return 'Người già';
    }
  }
}

String batteryLabelFor(int? level) => level == null ? '--' : '$level%';

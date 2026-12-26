import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/features/location_tracking/domain/entities/user_location.dart';
import 'package:family_guard/features/member_management/domain/entities/relationship.dart';
import 'package:family_guard/features/member_management/domain/entities/relationship_user.dart';
import 'package:family_guard/features/tracking/domain/day_route.dart';
import 'package:family_guard/features/tracking/presentation/screens/member_tracking/member_tracking_models.dart';
import 'package:latlong2/latlong.dart';

/// Tải dữ liệu thật của thành viên: quan hệ, vị trí, vùng an toàn, lộ trình.
class MemberTrackingLoader {
  const MemberTrackingLoader._();

  /// Trả về `null` khi người này không còn trong danh sách thành viên.
  static Future<MemberTrackingArgs?> loadMember(String memberId) async {
    final deps = AppDependencies.instance;
    final (relationships, locations, _) = await (
      deps.getRelationshipsUseCase(),
      deps.getFamilyLocationsUseCase(),
      deps.safeZoneService.initialize(),
    ).wait;

    final relationship = relationships
        .where((r) => r.relationId == memberId && r.processing != 'huy')
        .firstOrNull;
    if (relationship == null) {
      return null;
    }
    final location = locations.where((l) => l.uid == memberId).firstOrNull;
    return fromRelationship(relationship, location);
  }

  static MemberTrackingArgs fromRelationship(
    Relationship relationship,
    UserLocation? location,
  ) {
    final user = relationship.relationUser;
    final pending = relationship.processing == 'chuachapnhan';
    return MemberTrackingArgs(
      memberId: relationship.relationId,
      relationshipId: relationship.id,
      role: roleOf(user, location),
      name: nameOf(user),
      avatarUrl: user?.avata ?? '',
      phoneNumber: user?.phone ?? '',
      relationship: relationLabel(relationship.relationType),
      invitationPending: pending,
      location: location,
      zone: zoneOf(relationship.relationId, location, pending: pending),
    );
  }

  static MemberZoneStatus zoneOf(
    String memberId,
    UserLocation? location, {
    bool pending = false,
  }) {
    return MemberZoneStatus.resolve(
      memberId: memberId,
      location: location,
      zones: AppDependencies.instance.safeZoneService.zones,
      invitationPending: pending,
    );
  }

  static Future<DayRoute> loadDay(String memberId, DateTime day) async {
    final from = DateTime(day.year, day.month, day.day);
    final to = DateTime(day.year, day.month, day.day + 1);
    final history = await AppDependencies.instance.locationRepository
        .getLocationHistory(memberId: memberId, from: from, to: to);
    return DayRoute.fromPoints([
      for (final item in history)
        if (item.hasLocation && item.createdAt != null)
          TrackingPoint(
            position: LatLng(item.latitude!, item.longitude!),
            time: item.createdAt!.toLocal(),
            placeLabel: item.formattedAddress,
            accuracy: item.accuracy,
          ),
    ]);
  }

  static String nameOf(RelationshipUser? user) {
    for (final value in [user?.name, user?.email]) {
      final trimmed = value?.trim() ?? '';
      if (trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return 'Thành viên';
  }

  /// Ưu tiên loại tài khoản đã đăng ký, sau đó mới suy từ tuổi.
  static MemberRole roleOf(RelationshipUser? user, UserLocation? location) {
    switch (location?.userType) {
      case 'tre_em':
        return MemberRole.child;
      case 'nguoi_gia':
        return MemberRole.senior;
      case 'nguoi_lon':
        return MemberRole.adult;
    }
    final birthday = DateTime.tryParse(user?.birthday?.trim() ?? '');
    if (birthday != null) {
      final now = DateTime.now();
      var age = now.year - birthday.year;
      if (now.month < birthday.month ||
          (now.month == birthday.month && now.day < birthday.day)) {
        age--;
      }
      if (age < 16) {
        return MemberRole.child;
      }
      if (age >= 60) {
        return MemberRole.senior;
      }
    }
    return MemberRole.adult;
  }

  /// Đổi mã như "cha_con" thành nhãn tiếng Việt.
  static String relationLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Người thân';
    }
    final token = trimmed.split('_').lastWhere(
      (part) => part.trim().isNotEmpty,
      orElse: () => trimmed,
    ).trim();
    const labels = {
      'cha': 'Cha',
      'bo': 'Bố',
      'me': 'Mẹ',
      'con': 'Con',
      'ong': 'Ông',
      'ba': 'Bà',
      'vo': 'Vợ',
      'chong': 'Chồng',
      'anh': 'Anh',
      'chi': 'Chị',
      'em': 'Em',
      'chau': 'Cháu',
      'co': 'Cô',
      'chu': 'Chú',
      'bac': 'Bác',
    };
    return labels[token.toLowerCase()] ??
        '${token[0].toUpperCase()}${token.substring(1)}';
  }
}

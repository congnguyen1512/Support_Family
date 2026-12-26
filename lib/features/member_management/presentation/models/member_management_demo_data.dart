import 'package:family_guard/features/location_tracking/domain/entities/user_location.dart';
import 'package:family_guard/features/member_management/domain/entities/relationship.dart';
import 'package:family_guard/features/member_management/domain/entities/search_user.dart';
import 'package:family_guard/features/tracking/data/member_tracking_loader.dart';
import 'package:family_guard/features/calling/presentation/screens/call_flow_models.dart';
import 'package:family_guard/features/chat/presentation/screens/chat_models.dart';
import 'package:family_guard/features/tracking/presentation/screens/member_tracking/member_tracking_models.dart';

enum AddMemberEntryMode { phone, email }

class AddMemberFlowArgs {
  const AddMemberFlowArgs({
    this.initialMode = AddMemberEntryMode.phone,
    this.prefilledValue = '',
    this.member,
  });

  factory AddMemberFlowArgs.edit(MemberManagementMember member) {
    return AddMemberFlowArgs(
      initialMode: AddMemberEntryMode.phone,
      prefilledValue: member.phoneNumber,
      member: member,
    );
  }

  final AddMemberEntryMode initialMode;
  final String prefilledValue;
  final MemberManagementMember? member;

  bool get isEditing => member != null;
}

class MemberSelectionArgs {
  const MemberSelectionArgs({
    this.query = '',
    this.mode = AddMemberEntryMode.phone,
  });

  final String query;
  final AddMemberEntryMode mode;
}

class MemberManagementMember {
  const MemberManagementMember({
    required this.id,
    required this.name,
    required this.relation,
    required this.role,
    required this.status,
    required this.address,
    required this.phoneNumber,
    required this.email,
    required this.avatarUrl,
    this.location,
    this.zone = const MemberZoneStatus(MemberZoneState.noLocation),
    this.relationshipId,
    this.invitationPending = false,
  });

  final String id;
  final String name;
  final String relation;
  final MemberRole role;
  final String status;
  final String address;
  final String phoneNumber;
  final String email;
  final String avatarUrl;
  final UserLocation? location;
  final MemberZoneStatus zone;
  final int? relationshipId;
  final bool invitationPending;

  factory MemberManagementMember.fromSearchUser(
    SearchUser user, {
    required AddMemberEntryMode mode,
  }) {
    return MemberManagementMember(
      id: user.uid,
      name: user.name.isNotEmpty ? user.name : user.email,
      relation: 'Người thân',
      role: user.role == 'nguoiduocchamsoc' ? MemberRole.child : MemberRole.adult,
      status: mode == AddMemberEntryMode.phone ? user.phone ?? '' : user.email,
      address: user.phone?.isNotEmpty == true
          ? user.phone!
          : (user.email.isNotEmpty ? user.email : 'Chưa cập nhật'),
      phoneNumber: user.phone ?? '',
      email: user.email,
      avatarUrl: user.avata ?? '',
    );
  }

  /// Thành viên trong gia đình kèm vị trí thật, nếu họ đã chia sẻ.
  factory MemberManagementMember.fromRelationship(
    Relationship relationship,
    UserLocation? location,
  ) {
    final info = MemberTrackingLoader.fromRelationship(relationship, location);
    final user = relationship.relationUser;
    return MemberManagementMember(
      id: info.memberId,
      name: info.name,
      relation: relationship.relationType,
      role: info.role,
      status: info.invitationPending
          ? 'Chờ xác nhận'
          : info.position == null
          ? 'Chưa chia sẻ vị trí'
          : 'Cập nhật ${info.lastActive.toLowerCase()}',
      address:
          location?.formattedAddress ??
          location?.coordinateLabel ??
          'Chưa có vị trí',
      phoneNumber: info.phoneNumber,
      email: user?.email ?? '',
      avatarUrl: info.avatarUrl,
      location: location,
      zone: info.zone,
      relationshipId: relationship.id,
      invitationPending: info.invitationPending,
    );
  }

  String get roleChipLabel {
    switch (role) {
      case MemberRole.child:
        return 'TRẺ EM';
      case MemberRole.adult:
        return 'NGƯỜI LỚN';
      case MemberRole.senior:
        return 'NGƯỜI GIÀ';
    }
  }

  String get connectionLabel => invitationPending ? 'Đã gửi lời mời' : 'Đã kết nối';

  String get presenceLabel => trackingArgs.connectionLabel;

  InAppCallArgs get inAppCallArgs => InAppCallArgs(
    name: name,
    avatarUrl: avatarUrl,
    role: role,
  );

  ChatThreadArgs get chatThreadArgs => ChatThreadArgs.forMember(
    id: id,
    name: name,
    avatarUrl: avatarUrl,
    role: role,
  );

  MemberTrackingArgs get trackingArgs => MemberTrackingArgs(
    memberId: id,
    relationshipId: relationshipId,
    role: role,
    name: name,
    avatarUrl: avatarUrl,
    phoneNumber: phoneNumber,
    relationship: MemberTrackingLoader.relationLabel(relation),
    invitationPending: invitationPending,
    location: location,
    zone: zone,
  );
}

/// Lọc thành viên theo tên, số điện thoại, email hoặc quan hệ.
List<MemberManagementMember> filterMemberManagementMembers(
  List<MemberManagementMember> members,
  String query,
) {
  final text = query.trim().toLowerCase();
  if (text.isEmpty) {
    return members;
  }
  final phone = _normalizePhoneForSearch(query);
  return members.where((member) {
    return member.name.toLowerCase().contains(text) ||
        member.email.toLowerCase().contains(text) ||
        MemberTrackingLoader.relationLabel(
          member.relation,
        ).toLowerCase().contains(text) ||
        (phone.isNotEmpty &&
            _normalizePhoneForSearch(member.phoneNumber).contains(phone));
  }).toList();
}

String _normalizePhoneForSearch(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('84') && digits.length == 11) {
    return '0${digits.substring(2)}';
  }
  return digits;
}

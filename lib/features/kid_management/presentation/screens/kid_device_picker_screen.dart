import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/network/api_exception.dart';
import 'package:family_guard/core/widgets/display/app_avatar.dart';
import 'package:family_guard/features/app_control/data/app_control_repository.dart';
import 'package:family_guard/features/kid_management/presentation/screens/kid_device_control_screen.dart';
import 'package:family_guard/features/kid_management/presentation/shared/kid_management_data.dart';
import 'package:family_guard/features/kid_management/presentation/shared/kid_management_ui.dart';
import 'package:family_guard/features/tracking/data/member_tracking_loader.dart';
import 'package:family_guard/features/tracking/presentation/screens/member_tracking/member_tracking_models.dart';
import 'package:flutter/material.dart';

/// Vào Quản lý ứng dụng: chọn thành viên có máy muốn kết nối.
class KidDevicePickerScreen extends StatefulWidget {
  const KidDevicePickerScreen({super.key});

  @override
  State<KidDevicePickerScreen> createState() => _KidDevicePickerScreenState();
}

enum _Connection { connected, missingPermission, none, unknown }

class _KidDevicePickerScreenState extends State<KidDevicePickerScreen> {
  static const _repository = AppControlRepository();

  List<MemberTrackingArgs>? _members;
  Map<String, _Connection> _connections = const {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final relationships = await AppDependencies.instance
          .getRelationshipsUseCase();
      final members = [
        for (final item in relationships)
          if (item.processing == 'xacnhan')
            MemberTrackingLoader.fromRelationship(item, null),
      ];
      // Trẻ em lên đầu, vì chỉ máy của trẻ em mới quản lý được.
      members.sort((a, b) {
        final byRole = (_isKid(a) ? 0 : 1).compareTo(_isKid(b) ? 0 : 1);
        return byRole != 0
            ? byRole
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      final connections = Map.fromEntries(
        await Future.wait([
          for (final member in members.where(_isKid)) _connectionOf(member),
        ]),
      );
      if (mounted) {
        setState(() {
          _members = members;
          _connections = connections;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiException
              ? error.message
              : 'Không kết nối được máy chủ. Vui lòng thử lại.',
        );
      }
    }
  }

  static bool _isKid(MemberTrackingArgs member) =>
      member.role == MemberRole.child;

  /// Lỗi ở một máy không được làm mất cả danh sách.
  Future<MapEntry<String, _Connection>> _connectionOf(
    MemberTrackingArgs member,
  ) async {
    _Connection connection;
    try {
      final device = (await _repository.load(member.memberId)).device;
      connection = device?.lastSeen == null
          ? _Connection.none
          : device!.usageAccess && device.overlayAccess
          ? _Connection.connected
          : _Connection.missingPermission;
    } catch (_) {
      connection = _Connection.unknown;
    }
    return MapEntry(member.memberId, connection);
  }

  Future<void> _open(MemberTrackingArgs member) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KidDeviceControlScreen(member: member),
      ),
    );
    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = _members;
    return KidDetailScaffold(
      title: 'Quản lý ứng dụng',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const KidSectionHeading('Chọn thành viên'),
          const SizedBox(height: 4),
          _text('Chọn người có điện thoại bạn muốn kết nối và quản lý.'),
          const SizedBox(height: 16),
          if (_error != null) ...[
            _text('Không tải được danh sách.\n$_error'),
            const SizedBox(height: 12),
            KidFilledPillButton(
              label: 'Thử lại',
              backgroundColor: const Color(0xFF00ACB2),
              foregroundColor: Colors.white,
              onTap: _load,
            ),
          ] else if (members == null)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (members.isEmpty)
            _text('Gia đình chưa có thành viên nào đã liên kết.')
          else
            for (final member in members) ...[
              _memberCard(member),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  Widget _memberCard(MemberTrackingArgs member) {
    final isKid = _isKid(member);
    final (label, color) = switch (_connections[member.memberId]) {
      _ when !isKid => ('Chỉ quản lý được máy của trẻ em', _muted),
      _Connection.connected => ('Đã kết nối', const Color(0xFF00696C)),
      _Connection.missingPermission => (
        'Đã kết nối, còn thiếu quyền',
        const Color(0xFF9A4E22),
      ),
      _Connection.none => ('Chưa kết nối, chạm để xem cách làm', _muted),
      _ => ('Chưa rõ trạng thái', _muted),
    };
    return Opacity(
      opacity: isKid ? 1 : 0.55,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: isKid ? () => _open(member) : null,
        child: KidSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              AppAvatar(
                imageUrl: member.avatarUrl.trim(),
                initials: member.name.characters.first,
                size: 48,
                backgroundColor: const Color(0x3301ADB2),
                textColor: const Color(0xFF00696C),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${member.name} (${member.relationship})',
                      style: kidTextStyle(
                        size: 16,
                        weight: FontWeight.w600,
                        color: const Color(0xFF171D1D),
                      ),
                    ),
                    const SizedBox(height: 2),
                    _text(label, color: color),
                  ],
                ),
              ),
              if (isKid)
                const Icon(Icons.chevron_right_rounded, color: _muted),
            ],
          ),
        ),
      ),
    );
  }

  static const _muted = Color(0xFF64748B);

  Widget _text(String value, {Color color = const Color(0xFF3C4949)}) => Text(
    value,
    style: kidTextStyle(
      size: 13,
      weight: FontWeight.w400,
      color: color,
      height: 19 / 13,
    ),
  );
}

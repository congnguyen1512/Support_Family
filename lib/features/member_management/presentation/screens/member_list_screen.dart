import 'dart:async';

import 'package:family_guard/core/constants/app_routes.dart';
import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/routes/app_route_observer.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/features/location_tracking/domain/entities/user_location.dart';
import 'package:family_guard/features/member_management/presentation/cubit/member_management_cubit.dart';
import 'package:family_guard/features/member_management/presentation/models/member_management_demo_data.dart';
import 'package:family_guard/features/member_management/presentation/widgets/member_detail_figma_screen.dart';
import 'package:family_guard/features/tracking/data/member_tracking_loader.dart';
import 'package:family_guard/features/tracking/presentation/screens/member_tracking/member_tracking_models.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ThanhVienScreen extends StatefulWidget {
  const ThanhVienScreen({super.key});

  @override
  State<ThanhVienScreen> createState() => _ThanhVienScreenState();
}

class _ThanhVienScreenState extends State<ThanhVienScreen> with RouteAware {
  late final MemberManagementCubit _cubit;
  ModalRoute<dynamic>? _route;
  Map<String, UserLocation> _locations = const {};
  String _query = '';
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _cubit = MemberManagementCubit(
      getRelationshipsUseCase: AppDependencies.instance.getRelationshipsUseCase,
      searchUsersUseCase: AppDependencies.instance.searchUsersUseCase,
      inviteRelationshipUseCase:
          AppDependencies.instance.inviteRelationshipUseCase,
      updateRelationshipUseCase:
          AppDependencies.instance.updateRelationshipUseCase,
      deleteRelationshipUseCase:
          AppDependencies.instance.deleteRelationshipUseCase,
      realtimeClient: AppDependencies.instance.realtimeClient,
    )..loadMemberList();
    _cubit.startRealtime();
    _loadLocations();
    _refreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _loadLocations(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute && route != _route) {
      if (_route is PageRoute) {
        appRouteObserver.unsubscribe(this);
      }
      _route = route;
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _refreshTimer?.cancel();
    _cubit.dispose();
    super.dispose();
  }

  @override
  void didPopNext() {
    _refresh();
  }

  Future<void> _refresh() async {
    await Future.wait([
      _cubit.loadMemberList(showLoader: false),
      _loadLocations(),
    ]);
  }

  /// Vị trí và vùng an toàn dùng để hiện trạng thái thật trên từng thẻ.
  Future<void> _loadLocations() async {
    final deps = AppDependencies.instance;
    try {
      final (locations, _) = await (
        deps.getFamilyLocationsUseCase(),
        deps.safeZoneService.initialize(),
      ).wait;
      if (mounted) {
        setState(() {
          _locations = {for (final item in locations) item.uid: item};
        });
      }
    } catch (_) {
      // Giữ dữ liệu cũ; lần làm mới sau sẽ thử lại.
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _cubit,
      builder: (context, _) {
        final state = _cubit.state;
        final members = state.relationships
            .where((item) => item.processing != 'huy')
            .map(
              (item) => MemberManagementMember.fromRelationship(
                item,
                _locations[item.relationId],
              ),
            )
            .toList();
        final visibleMembers = filterMemberManagementMembers(members, _query);

        return Scaffold(
          backgroundColor: const Color(0xFFF0F8F7),
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                const _TopAppBar(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 13, 24, 24),
                    children: [
                      _SearchField(
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Thành viên gia đình',
                        style: GoogleFonts.beVietnamPro(
                          fontSize: 20,
                          height: 28 / 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (state.isLoadingMembers)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 32),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (state.errorMessage != null)
                        _InlineMessageCard(
                          message: state.errorMessage!,
                          backgroundColor: const Color(0xFFFFF1F2),
                          foregroundColor: const Color(0xFF9F1239),
                        )
                      else if (members.isEmpty)
                        const _InlineMessageCard(
                          message: 'Chưa có thành viên nào trong gia đình.',
                        )
                      else if (visibleMembers.isEmpty)
                        _InlineMessageCard(
                          message: 'Không tìm thấy thành viên "$_query".',
                        )
                      else
                        ...visibleMembers.expand(
                          (member) => [
                            _MemberCard(
                              member: member,
                              onTap: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => MemberDetailFigmaScreen(
                                      member: member,
                                    ),
                                  ),
                                );
                                if (!mounted) {
                                  return;
                                }
                                await _refresh();
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TopAppBar extends StatelessWidget {
  const _TopAppBar();

  @override
  Widget build(BuildContext context) {
    return AppBackHeaderBar(
      title: 'Danh sách thành viên',
      trailing: AppHeaderAction(
        icon: Icons.add_rounded,
        tooltip: 'Thêm thành viên',
        onTap: () => Navigator.pushNamed(context, AppRoutes.addMember),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.beVietnamPro(
      fontSize: 16,
      fontWeight: FontWeight.w400,
      color: const Color(0xFF171D1D),
    );
    return TextField(
      onChanged: onChanged,
      style: style,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        prefixIcon: const Icon(
          Icons.search,
          size: 20,
          color: Color(0xFF6B7280),
        ),
        hintText: 'Tìm kiếm thành viên',
        hintStyle: style.copyWith(color: const Color(0xFF6B7280)),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.member, required this.onTap});

  final MemberManagementMember member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (badgeColor, dotColor, badgeTextColor) = switch (member.zone.state) {
      MemberZoneState.inside => (
        const Color(0xFFECFDF5),
        const Color(0xFF10B981),
        const Color(0xFF047857),
      ),
      MemberZoneState.outside => (
        const Color(0xFFFEF2F2),
        const Color(0xFFEF4444),
        const Color(0xFFB91C1C),
      ),
      _ => (
        const Color(0xFFF1F5F9),
        const Color(0xFF94A3B8),
        const Color(0xFF475569),
      ),
    };
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(32),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(32),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(avatarUrl: member.avatarUrl),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final nameStyle = GoogleFonts.beVietnamPro(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF171D1D),
                              height: 28 / 18,
                            );
                            final displayName = _resolveMemberTitle(
                              fullName: member.name,
                              relation: member.relation,
                              maxWidth: constraints.maxWidth,
                              textStyle: nameStyle,
                              textDirection: Directionality.of(context),
                            );

                            return Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: nameStyle,
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              member.invitationPending
                                  ? Icons.hourglass_empty_rounded
                                  : Icons.schedule_rounded,
                              size: 14,
                              color: const Color(0xFF3C4949),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                member.status,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.beVietnamPro(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF3C4949),
                                  height: 20 / 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        children: [
                          Icon(
                            member.location?.batteryLevel == null
                                ? Icons.battery_unknown_rounded
                                : Icons.battery_std_rounded,
                            size: 15,
                            color: const Color(0xFF3C4949),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            batteryLabelFor(member.location?.batteryLevel),
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF3C4949),
                              height: 16 / 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Icon(
                        Icons.chevron_right,
                        color: Color(0xFFB8C5C5),
                        size: 18,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, thickness: 1, color: Color(0xFFEFF5F4)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: Color(0xFF3C4949),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            member.address,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.beVietnamPro(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF3C4949),
                              height: 16 / 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          member.zone.label,
                          style: GoogleFonts.beVietnamPro(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: badgeTextColor,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _resolveMemberTitle({
    required String fullName,
    required String relation,
    required double maxWidth,
    required TextStyle textStyle,
    required TextDirection textDirection,
  }) {
    final relationLabel = MemberTrackingLoader.relationLabel(relation);
    final fullLabel = '$fullName ($relationLabel)';
    if (_fitsInOneLine(
      text: fullLabel,
      maxWidth: maxWidth,
      textStyle: textStyle,
      textDirection: textDirection,
    )) {
      return fullLabel;
    }

    final shortLabel = '${_extractGivenName(fullName)} ($relationLabel)';
    return shortLabel;
  }

  bool _fitsInOneLine({
    required String text,
    required double maxWidth,
    required TextStyle textStyle,
    required TextDirection textDirection,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: textDirection,
      maxLines: 1,
    )..layout(maxWidth: maxWidth);

    return !textPainter.didExceedMaxLines;
  }

  String _extractGivenName(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return fullName;
    }

    return parts.last;
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.avatarUrl});

  final String avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 56,
          height: 56,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFEFF5F4), width: 2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Image.network(
              avatarUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: const Color(0xFFE2E8F0),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.person,
                  size: 24,
                  color: Color(0xFF64748B),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: -1,
          bottom: -1,
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: const Color(0xFF00ACB2),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineMessageCard extends StatelessWidget {
  const _InlineMessageCard({
    required this.message,
    this.backgroundColor = Colors.white,
    this.foregroundColor = const Color(0xFF475569),
  });

  final String message;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        message,
        style: GoogleFonts.beVietnamPro(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: foregroundColor,
        ),
      ),
    );
  }
}

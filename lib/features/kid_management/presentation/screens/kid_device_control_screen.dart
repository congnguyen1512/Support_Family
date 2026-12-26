import 'dart:async';

import 'package:family_guard/core/network/api_exception.dart';
import 'package:family_guard/features/app_control/data/app_control_repository.dart';
import 'package:family_guard/features/kid_management/presentation/shared/kid_management_data.dart';
import 'package:family_guard/features/kid_management/presentation/shared/kid_management_ui.dart';
import 'package:family_guard/features/tracking/presentation/screens/member_tracking/member_tracking_models.dart';
import 'package:flutter/material.dart';

/// Phụ huynh xem thời gian dùng, chặn và giới hạn ứng dụng trên máy của bé.
class KidDeviceControlScreen extends StatefulWidget {
  const KidDeviceControlScreen({super.key, required this.member});

  final MemberTrackingArgs member;

  @override
  State<KidDeviceControlScreen> createState() => _KidDeviceControlScreenState();
}

class _KidDeviceControlScreenState extends State<KidDeviceControlScreen> {
  static const _repository = AppControlRepository();
  static const _limitChoices = [15, 30, 60, 90, 120, 180];

  MemberTrackingArgs get _kid => widget.member;

  AppControlState? _state;
  String? _error;
  bool _saving = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!_saving) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final state = await _repository.load(_kid.memberId);
      if (mounted && !_saving) {
        setState(() {
          _state = (
            device: state.device,
            apps: _keepOrder(_state?.apps, state.apps),
          );
          _error = null;
        });
      }
    } catch (error) {
      _showLoadError(error);
    }
  }

  /// Tự tải lại không được đổi chỗ các dòng, nếu không phụ huynh dễ bấm nhầm
  /// ứng dụng khác. Ứng dụng mới cài nằm cuối danh sách.
  static List<ManagedApp> _keepOrder(
    List<ManagedApp>? shown,
    List<ManagedApp> loaded,
  ) {
    if (shown == null) {
      return loaded;
    }
    final byPackage = {for (final app in loaded) app.packageName: app};
    return [
      for (final app in shown) ?byPackage.remove(app.packageName),
      ...byPackage.values,
    ];
  }

  void _showLoadError(Object error) {
    if (mounted) {
      setState(() => _error = _messageOf(error));
    }
  }

  static String _messageOf(Object error) => error is ApiException
      ? error.message
      : 'Không kết nối được máy chủ. Vui lòng thử lại.';

  Future<void> _save(Future<void> Function(String memberId) change) async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    String? failure;
    try {
      await change(_kid.memberId);
    } catch (error) {
      failure = _messageOf(error);
    }
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    if (failure != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Chưa lưu được: $failure')));
    }
    await _load();
  }

  Future<void> _pickLimit(ManagedApp app) async {
    // 0 nghĩa là bỏ giới hạn; null là đóng bảng mà không chọn.
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Giới hạn ${app.label} mỗi ngày',
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            for (final minutes in [0, ..._limitChoices])
              ListTile(
                title: Text(
                  minutes == 0 ? 'Không giới hạn' : formatMinutes(minutes),
                ),
                trailing: minutes == (app.dailyLimitMinutes ?? 0)
                    ? const Icon(Icons.check_rounded, color: Color(0xFF00ACB2))
                    : null,
                onTap: () => Navigator.pop(sheetContext, minutes),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    await _save(
      (memberId) => _repository.setLimit(
        memberId,
        app.packageName,
        picked == 0 ? null : picked,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return KidDetailScaffold(
      title: 'Quản lý ứng dụng',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _body(),
      ),
    );
  }

  List<Widget> _body() {
    final state = _state;
    if (state == null && _error != null) {
      return [
        _note('Không tải được dữ liệu.\n$_error'),
        const SizedBox(height: 12),
        KidFilledPillButton(
          label: 'Thử lại',
          backgroundColor: const Color(0xFF00ACB2),
          foregroundColor: Colors.white,
          onTap: _load,
        ),
      ];
    }
    if (state == null) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: 80),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    final device = state.device;
    if (device == null) {
      return [
        _note(
          'Máy của ${_kid.name} chưa kết nối. Hãy đăng nhập tài khoản của bé '
          'trên điện thoại Android của bé, rồi mở app một lần.',
        ),
      ];
    }
    final total = state.apps.fold(0, (sum, app) => sum + app.minutesToday);
    return [
      _deviceCard(device, total),
      if (!device.usageAccess || !device.overlayAccess) ...[
        const SizedBox(height: 12),
        _note(
          'Máy của bé chưa cấp đủ quyền nên chưa chặn được. Trên máy của bé, '
          'mở Cá nhân, chọn Quản lý ứng dụng rồi bật các quyền còn thiếu.',
        ),
      ],
      const SizedBox(height: 16),
      KidSurfaceCard(
        padding: const EdgeInsets.all(20),
        child: KidDeviceToggleRow(
          icon: Icons.pause_circle_outline_rounded,
          iconBackground: const Color(0x4DFFDAD6),
          title: 'Tạm dừng mọi ứng dụng',
          subtitle: 'Bé chỉ còn gọi điện và mở Support Family',
          value: device.paused,
          onChanged: (value) =>
              _save((memberId) => _repository.setPaused(memberId, value)),
        ),
      ),
      const SizedBox(height: 24),
      const KidSectionHeading('Ứng dụng'),
      const SizedBox(height: 12),
      KidSurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(children: [for (final app in state.apps) _appRow(app)]),
      ),
    ];
  }

  Widget _deviceCard(ManagedDevice device, int totalMinutes) {
    return KidSurfaceCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_kid.name} dùng hôm nay',
                  style: _small,
                ),
                const SizedBox(height: 4),
                Text(
                  device.usageAccess ? formatMinutes(totalMinutes) : '--',
                  style: kidTextStyle(
                    size: 28,
                    weight: FontWeight.w800,
                    color: const Color(0xFF171D1D),
                  ),
                ),
                const SizedBox(height: 8),
                Text('${device.name} · ${device.osVersion}', style: _small),
                Text(_lastSeen(device.lastSeen), style: _small),
              ],
            ),
          ),
          const Icon(
            Icons.smartphone_rounded,
            size: 44,
            color: Color(0xFF00ACB2),
          ),
        ],
      ),
    );
  }

  static String _lastSeen(DateTime? time) {
    if (time == null) {
      return 'Chưa cập nhật';
    }
    final ago = DateTime.now().difference(time);
    if (ago.inMinutes < 2) {
      return 'Vừa cập nhật';
    }
    if (ago.inHours < 1) {
      return 'Cập nhật ${ago.inMinutes} phút trước';
    }
    return ago.inDays < 1
        ? 'Cập nhật ${ago.inHours} giờ trước'
        : 'Cập nhật ${ago.inDays} ngày trước';
  }

  Widget _appRow(ManagedApp app) {
    final limit = app.dailyLimitMinutes;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: const Color(0x3301ADB2),
            foregroundColor: const Color(0xFF00696C),
            child: Text(app.label.characters.first.toUpperCase()),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: kidTextStyle(
                    size: 15,
                    weight: FontWeight.w600,
                    color: const Color(0xFF171D1D),
                  ),
                ),
                Text(
                  app.blocked
                      ? 'Đang chặn'
                      : limit == null
                      ? formatMinutes(app.minutesToday)
                      : '${formatMinutes(app.minutesToday)} / ${formatMinutes(limit)}',
                  style: app.blocked || app.outOfTime
                      ? _small.copyWith(color: const Color(0xFFBA1A1A))
                      : _small,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Giới hạn giờ dùng',
            icon: Icon(
              Icons.timer_outlined,
              color: limit == null
                  ? const Color(0xFF94A3B8)
                  : const Color(0xFF00ACB2),
            ),
            onPressed: () => _pickLimit(app),
          ),
          // Bật nghĩa là bé được mở ứng dụng này.
          KidHubSwitch(
            value: !app.blocked,
            onChanged: (allowed) => _save(
              (memberId) =>
                  _repository.setBlocked(memberId, app.packageName, !allowed),
            ),
          ),
        ],
      ),
    );
  }

  static final _small = kidTextStyle(
    size: 13,
    weight: FontWeight.w400,
    color: const Color(0xFF3C4949),
    height: 19 / 13,
  );

  Widget _note(String text) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4E5),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Text(text, style: _small),
  );
}

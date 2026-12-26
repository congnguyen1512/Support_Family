import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/services/app_control_sync_service.dart';
import 'package:family_guard/features/app_control/data/app_control_repository.dart';
import 'package:family_guard/features/kid_management/presentation/shared/kid_management_data.dart';
import 'package:family_guard/features/kid_management/presentation/shared/kid_management_ui.dart';
import 'package:flutter/material.dart';

/// Màn hình trên máy của bé: cấp quyền và xem luật bố mẹ đã đặt.
class KidAppControlScreen extends StatefulWidget {
  const KidAppControlScreen({super.key});

  @override
  State<KidAppControlScreen> createState() => _KidAppControlScreenState();
}

class _KidAppControlScreenState extends State<KidAppControlScreen>
    with WidgetsBindingObserver {
  final _agent = AppControlSyncService.instance;
  ({bool usage, bool overlay})? _permissions;
  AppControlState? _state;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Vừa quay lại từ trang cấp quyền của hệ thống.
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final permissions = await _agent.permissions();
    if (!mounted) {
      return;
    }
    setState(() => _permissions = permissions);
    try {
      await _agent.sync();
      final session = await AppDependencies.instance.getSavedSessionUseCase();
      final state = await const AppControlRepository().load(
        session?.userId ?? '',
      );
      if (mounted) {
        setState(() {
          _state = state;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final permissions = _permissions;
    final apps = [
      for (final app in _state?.apps ?? const <ManagedApp>[])
        if (app.minutesToday > 0 ||
            app.blocked ||
            app.dailyLimitMinutes != null)
          app,
    ];
    return KidDetailScaffold(
      title: 'Quản lý ứng dụng',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _text(
            'Bố mẹ xem được con dùng mỗi ứng dụng bao lâu, và có thể chặn hoặc '
            'giới hạn giờ. Bố mẹ không đọc được nội dung bên trong ứng dụng.',
          ),
          const SizedBox(height: 16),
          if (permissions != null) ...[
            _PermissionTile(
              title: 'Xem thời gian sử dụng',
              granted: permissions.usage,
              onTap: _agent.openUsageSettings,
            ),
            const SizedBox(height: 12),
            _PermissionTile(
              title: 'Hiện trên ứng dụng khác',
              granted: permissions.overlay,
              onTap: _agent.openOverlaySettings,
            ),
            const SizedBox(height: 24),
          ],
          const KidSectionHeading('Hôm nay'),
          const SizedBox(height: 12),
          if (_failed)
            _text('Chưa tải được dữ liệu. Con kiểm tra mạng rồi mở lại nhé.')
          else if (_state == null)
            const Center(child: CircularProgressIndicator())
          else if (apps.isEmpty)
            _text('Chưa có ứng dụng nào được dùng hoặc bị giới hạn.')
          else
            KidSurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                children: [
                  for (final app in apps)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(app.label),
                      subtitle: Text(
                        app.blocked
                            ? 'Đã bị chặn'
                            : app.dailyLimitMinutes != null
                            ? 'Giới hạn ${formatMinutes(app.dailyLimitMinutes!)} mỗi ngày'
                            : 'Không giới hạn',
                      ),
                      trailing: Text(formatMinutes(app.minutesToday)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _text(String value) => Text(
    value,
    style: kidTextStyle(
      size: 14,
      weight: FontWeight.w400,
      color: const Color(0xFF3C4949),
      height: 21 / 14,
    ),
  );
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.title,
    required this.granted,
    required this.onTap,
  });

  final String title;
  final bool granted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KidSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Icon(
            granted ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            color: granted ? const Color(0xFF00ACB2) : const Color(0xFFBA1A1A),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: kidTextStyle(
                size: 15,
                weight: FontWeight.w600,
                color: const Color(0xFF171D1D),
              ),
            ),
          ),
          if (granted)
            const Text('Đã bật')
          else
            FilledButton(onPressed: onTap, child: const Text('Bật')),
        ],
      ),
    );
  }
}

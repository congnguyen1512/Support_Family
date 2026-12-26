import 'package:flutter/material.dart';
import 'package:family_guard/core/widgets/app_map_layer.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:family_guard/core/theme/app_colors.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/features/safe_zone/data/datasources/safe_zone_service.dart';
import 'package:family_guard/features/safe_zone/domain/entities/safe_zone.dart';

/// ============================================================
/// SAFE ZONE DELETE CONFIRM SCREEN - Xác nhận xóa vùng an toàn
/// Được dịch và sửa lỗi từ Figma Dev Mode export
/// Hiển thị map nền + modal bottom sheet xác nhận xóa
/// ============================================================
class SafeZoneDeleteConfirmScreen extends StatefulWidget {
  const SafeZoneDeleteConfirmScreen({super.key});

  @override
  State<SafeZoneDeleteConfirmScreen> createState() =>
      _SafeZoneDeleteConfirmScreenState();
}

class _SafeZoneDeleteConfirmScreenState
    extends State<SafeZoneDeleteConfirmScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _slideAnim;
  late Animation<double> _fadeAnim;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _slideAnim = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeIn),
    );
    // Tự động mở modal khi vào màn hình
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _animController.forward();
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _dismiss() {
    _animController.reverse().then((_) {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  /// Vùng cần xóa theo id của route. Không bao giờ đoán vùng khác thay thế.
  SafeZone? _findZone(SafeZoneService service) {
    final id = ModalRoute.of(context)?.settings.arguments;
    return id is String ? service.getZone(id) : null;
  }

  Future<void> _confirmDelete() async {
    final messenger = ScaffoldMessenger.of(context);
    final service = SafeZoneProvider.read(context);
    final zone = _findZone(service);
    if (zone == null || _isDeleting) {
      return;
    }

    setState(() => _isDeleting = true);
    final deleted = await service.removeZone(zone.id);
    if (!mounted) {
      return;
    }
    if (!deleted) {
      setState(() => _isDeleting = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Chưa xóa được vùng an toàn. Vui lòng thử lại.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text('Đã xóa vùng an toàn "${zone.name}"'),
        backgroundColor: const Color(0xFF111827),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'HOÀN TÁC',
          textColor: const Color(0xFF00ACB2),
          onPressed: () => service.addZone(zone),
        ),
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final zone = _findZone(SafeZoneProvider.of(context));

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // ── Nền: map + zone circle + AppBar + search bar ──────
          _buildMapBackground(context, zone),

          // ── Lớp mờ overlay ─────────────────────────────────────
          AnimatedBuilder(
            animation: _fadeAnim,
            builder: (_, _) => Opacity(
              opacity: _fadeAnim.value * 0.45,
              child: Container(color: Colors.black),
            ),
          ),

          // ── Modal bottom sheet xác nhận ─────────────────────────
          AnimatedBuilder(
            animation: _slideAnim,
            builder: (_, child) => FractionalTranslation(
              translation: Offset(0, _slideAnim.value),
              child: child,
            ),
            child: _buildConfirmSheet(context, zone),
          ),
        ],
      ),
    );
  }

  // ── Nền bản đồ ────────────────────────────────────────────────────
  Widget _buildMapBackground(BuildContext context, SafeZone? zone) {
    if (zone == null) {
      return const ColoredBox(color: Colors.white, child: SizedBox.expand());
    }
    final center = LatLng(zone.latitude, zone.longitude);

    return Column(
      children: [
        SizedBox(
          height: 530,
          child: Stack(
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: 15,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
                children: [
                  const AppMapLayer(),
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: center,
                        radius: zone.radius,
                        useRadiusInMeter: true,
                        color: const Color(0x4C00ACB2),
                        borderColor: const Color(0xFF00ACB2),
                        borderStrokeWidth: 2,
                      ),
                    ],
                  ),
                ],
              ),
              ColoredBox(
                color: AppColors.background,
                child: AppBackHeaderBar(
                  title: 'Vùng an toàn',
                  onBack: _dismiss,
                ),
              ),
            ],
          ),
        ),
        const Expanded(child: ColoredBox(color: Colors.white)),
      ],
    );
  }

  // ── Modal xác nhận xóa ────────────────────────────────────────────
  Widget _buildConfirmSheet(BuildContext context, SafeZone? zone) {
    final zoneName = zone?.name ?? 'Không tìm thấy vùng này';
    final radiusText = zone != null
        ? 'Bán kính: ${zone.radius.round()}m'
        : 'Có thể vùng đã bị xóa trước đó';

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(32),
            topRight: Radius.circular(32),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x1A000000),
              blurRadius: 40,
              offset: Offset(0, -12),
              spreadRadius: 0,
            ),
          ],
        ),
        padding: const EdgeInsets.only(
            top: 20, left: 24, right: 24, bottom: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Pull handle
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: const Color(0xFFE5E7EB),
                borderRadius: BorderRadius.circular(9999),
              ),
            ),

            // Icon cảnh báo
            Container(
              width: 72,
              height: 72,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                shape: BoxShape.circle,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14EF4444),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                    spreadRadius: -4,
                  ),
                ],
              ),
              child: const Icon(
                Icons.delete_rounded,
                color: Color(0xFFEF4444),
                size: 36,
              ),
            ),

            // Tiêu đề
            const Text(
              'Xóa vùng an toàn?',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF111827),
                fontSize: 22,
                fontFamily: 'BeVietnamPro',
                fontWeight: FontWeight.w700,
                height: 1.36,
              ),
            ),

            const SizedBox(height: 12),

            // Tên + địa chỉ vùng
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: ShapeDecoration(
                color: const Color(0xFFFFFBEB),
                shape: RoundedRectangleBorder(
                  side: const BorderSide(width: 1, color: Color(0xFFFDE68A)),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.home_rounded,
                      color: Color(0xFFD97706),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          zoneName,
                          style: const TextStyle(
                            color: Color(0xFF111827),
                            fontSize: 16,
                            fontFamily: 'BeVietnamPro',
                            fontWeight: FontWeight.w700,
                            height: 1.50,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          radiusText,
                          style: const TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 13,
                            fontFamily: 'BeVietnamPro',
                            fontWeight: FontWeight.w400,
                            height: 1.43,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),


            // Thông báo cảnh báo
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              margin: const EdgeInsets.only(bottom: 28),
              decoration: ShapeDecoration(
                color: const Color(0xFFFEF2F2),
                shape: RoundedRectangleBorder(
                  side: const BorderSide(width: 1, color: Color(0xFFFECACA)),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFEF4444),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Sau khi xóa, tất cả dữ liệu liên quan tới vùng an toàn này sẽ bị xóa, gồm cả lịch sử ra vào vùng.',
                      style: TextStyle(
                        color: Color(0xFFDC2626),
                        fontSize: 13,
                        fontFamily: 'BeVietnamPro',
                        fontWeight: FontWeight.w400,
                        height: 1.54,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Nút hành động
            Row(
              children: [
                // Nút Hủy
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: OutlinedButton(
                      onPressed: _dismiss,
                      child: const Text('Hủy'),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Nút Xóa
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: ElevatedButton.icon(
                      onPressed: zone == null || _isDeleting
                          ? null
                          : _confirmDelete,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFEF4444),
                      ),
                      icon: const Icon(Icons.delete_rounded, size: 20),
                      label: const Text('Xóa vùng'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}





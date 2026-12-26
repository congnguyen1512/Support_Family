import 'dart:ui';

import 'package:family_guard/core/constants/app_routes.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/features/camera/data/saved_camera.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const _kScreenBackground = Color(0xFFF0F8F7);
const _kPrimaryCta = Color(0xFF00ACB2);
const _kBodyText = Color(0xFF3C4949);

class CameraListScreen extends StatefulWidget {
  const CameraListScreen({
    super.key,
    this.showSuccessPopup = false,
  });

  final bool showSuccessPopup;

  @override
  State<CameraListScreen> createState() => _CameraListScreenState();
}

class _CameraListScreenState extends State<CameraListScreen> {
  List<SavedCamera>? _cameras;
  final Map<String, bool> _reachable = {};
  bool _didShowSuccessPopup = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.showSuccessPopup || _didShowSuccessPopup) {
      return;
    }
    _didShowSuccessPopup = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _showCameraSuccessPopup(context);
    });
  }

  Future<void> _showCameraSuccessPopup(BuildContext context) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          elevation: 0,
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            width: 320,
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2F5F4),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Color(0xFF1DA8AA),
                    size: 34,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Đã lưu camera',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.beVietnamPro(
                    color: const Color(0xFF0F172A),
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Camera đã có trong danh sách. Tính năng xem hình trực tiếp sẽ có trong bản sau.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.beVietnamPro(
                    color: const Color(0xFF3C4949),
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kPrimaryCta,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Xong',
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 20 / 1.25,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _load() async {
    final cameras = await CameraStore.load();
    if (!mounted) {
      return;
    }
    setState(() => _cameras = cameras);
    await Future.wait(cameras.map(_check));
  }

  Future<void> _check(SavedCamera camera) async {
    setState(() => _reachable.remove(camera.url));
    final reachable = await SavedCamera.isReachable(camera.url);
    if (mounted) {
      setState(() => _reachable[camera.url] = reachable);
    }
  }

  Future<void> _remove(int index) async {
    final cameras = [..._cameras!];
    final camera = cameras[index];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa camera'),
        content: Text('Xóa ${camera.name} khỏi danh sách?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    cameras.removeAt(index);
    final saved = await CameraStore.save(cameras);
    if (mounted && saved) {
      setState(() => _cameras = cameras);
    }
  }

  void _startAddCameraFlow(BuildContext context) {
    Navigator.pushNamed(context, AppRoutes.cameraAddConnect);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kScreenBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AppBackHeaderBar(
                  title: 'Danh sách camera',
                  trailing: AppHeaderAction(
                    icon: Icons.add_rounded,
                    tooltip: 'Thêm camera',
                    onTap: () => _startAddCameraFlow(context),
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      const Positioned(
                        right: -64,
                        top: -40,
                        child: _BackgroundOrb(
                          size: 220,
                          color: Color(0xFF93F0E7),
                          opacity: 0.3,
                        ),
                      ),
                      const Positioned(
                        left: -80,
                        top: 250,
                        child: _BackgroundOrb(
                          size: 192,
                          color: Color(0xFF00ACB2),
                          opacity: 0.2,
                        ),
                      ),
                      SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                        child: Column(
                          children: [
                            const SizedBox(height: 8),
                            if (_cameras == null)
                              const Padding(
                                padding: EdgeInsets.only(top: 80),
                                child: CircularProgressIndicator(),
                              )
                            else if (_cameras!.isNotEmpty) ...[
                              for (var i = 0; i < _cameras!.length; i++)
                                _CameraCard(
                                  camera: _cameras![i],
                                  reachable: _reachable[_cameras![i].url],
                                  onCheck: () => _check(_cameras![i]),
                                  onRemove: () => _remove(i),
                                ),
                              Text(
                                'Chưa xem được hình trực tiếp trong bản này.',
                                style: GoogleFonts.beVietnamPro(
                                  color: _kBodyText,
                                  fontSize: 13,
                                ),
                              ),
                            ] else ...[
                              const SizedBox(height: 16),
                              const _HeroIllustration(),
                              const SizedBox(height: 24),
                              _EmptyCard(
                                onConnectNow: () =>
                                    _startAddCameraFlow(context),
                              ),
                              const SizedBox(height: 40),
                              const _SupportChip(),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraCard extends StatelessWidget {
  const _CameraCard({
    required this.camera,
    required this.reachable,
    required this.onCheck,
    required this.onRemove,
  });

  final SavedCamera camera;

  /// `null` khi đang kiểm tra.
  final bool? reachable;
  final VoidCallback onCheck;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (reachable) {
      null => ('Đang kiểm tra...', const Color(0xFF94A3B8)),
      true => ('Kết nối được', const Color(0xFF00ACB2)),
      false => ('Không kết nối được', const Color(0xFFEF4444)),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
          child: Row(
            children: [
              const Icon(Icons.videocam_rounded, color: _kPrimaryCta, size: 28),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      camera.name,
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      camera.displayAddress,
                      style: GoogleFonts.beVietnamPro(
                        color: _kBodyText,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      style: GoogleFonts.beVietnamPro(
                        color: color,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Kiểm tra lại',
                onPressed: onCheck,
                icon: const Icon(Icons.refresh_rounded),
              ),
              IconButton(
                tooltip: 'Xóa camera',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroIllustration extends StatelessWidget {
  const _HeroIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 256,
      height: 256,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 32,
            top: 32,
            child: Container(
              width: 192,
              height: 192,
              decoration: BoxDecoration(
                color: const Color(0x3387E4DB),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Container(
            width: 156,
            height: 156,
            decoration: const BoxDecoration(
              color: Color(0xFFEAF6F5),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  color: const Color(0xFF12A8AF),
                  borderRadius: BorderRadius.circular(56),
                ),
                child: const Icon(
                  Icons.shield_rounded,
                  size: 66,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Positioned(
            right: 28,
            bottom: 35,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x26000000),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.videocam_off_outlined,
                color: Color(0xFF0A6F74),
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.onConnectNow});

  final VoidCallback onConnectNow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(32, 30, 32, 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F161D1D),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            'Chưa có camera nào',
            textAlign: TextAlign.center,
            style: GoogleFonts.beVietnamPro(
              color: _kPrimaryCta,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              height: 32 / 24,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Bắt đầu bảo vệ người thân bằng\ncách thêm camera trong nhà bạn.',
            textAlign: TextAlign.center,
            style: GoogleFonts.beVietnamPro(
              color: _kBodyText,
              fontSize: 16,
              fontWeight: FontWeight.w400,
              height: 26 / 16,
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onConnectNow,
              style: ElevatedButton.styleFrom(
                backgroundColor: _kPrimaryCta,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                shadowColor: const Color(0x3300ACB1),
              ),
              child: Text(
                'Kết nối ngay',
                style: GoogleFonts.beVietnamPro(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 20 / 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackgroundOrb extends StatelessWidget {
  const _BackgroundOrb({
    required this.size,
    required this.color,
    required this.opacity,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: opacity),
        shape: BoxShape.circle,
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _SupportChip extends StatelessWidget {
  const _SupportChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF5F5),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 14,
            color: Color(0xFF0F7D80),
          ),
          const SizedBox(width: 10),
          Text(
            'HỖ TRỢ KỸ THUẬT 24/7',
            style: GoogleFonts.beVietnamPro(
              color: _kBodyText,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.6,
              height: 16 / 12,
            ),
          ),
        ],
      ),
    );
  }
}

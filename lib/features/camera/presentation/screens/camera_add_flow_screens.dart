import 'package:family_guard/core/constants/app_routes.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/features/camera/data/saved_camera.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CameraAddConnectScreen extends StatefulWidget {
  const CameraAddConnectScreen({super.key});

  @override
  State<CameraAddConnectScreen> createState() => _CameraAddConnectScreenState();
}

class _CameraAddConnectScreenState extends State<CameraAddConnectScreen> {
  final _url = TextEditingController();
  bool _isChecking = false;
  String? _message;
  bool _canSkipCheck = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  void _openSetup() {
    Navigator.pushNamed(
      context,
      AppRoutes.cameraAddSetup,
      arguments: _url.text.trim(),
    );
  }

  Future<void> _check() async {
    final url = _url.text.trim();
    if (!SavedCamera.isValidUrl(url)) {
      setState(() {
        _message = 'Đường dẫn phải có dạng rtsp://địa-chỉ-camera/...';
        _canSkipCheck = false;
      });
      return;
    }
    setState(() {
      _isChecking = true;
      _message = null;
    });
    final reachable = await SavedCamera.isReachable(url);
    if (!mounted) {
      return;
    }
    setState(() {
      _isChecking = false;
      _canSkipCheck = !reachable;
      _message = reachable
          ? null
          : 'Camera không trả lời. Hãy kiểm tra địa chỉ, và nối điện thoại '
                'cùng Wi-Fi với camera.';
    });
    if (reachable) {
      _openSetup();
    }
  }

  @override
  Widget build(BuildContext context) {
    return _CameraFlowScaffold(
      title: 'Thêm camera',
      stepIndicator: const _CameraStepIndicator(
        activeStep: 1,
        completedStep: 0,
      ),
      body: Column(
        children: [
          Text(
            'Nhập địa chỉ camera trong nhà bạn',
            textAlign: TextAlign.center,
            style: GoogleFonts.beVietnamPro(
              color: const Color(0xFF3C4949),
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 22.75 / 14,
            ),
          ),
          const SizedBox(height: 18),
          _RtspCard(
            controller: _url,
            message: _message,
            buttonLabel: _isChecking ? 'Đang kiểm tra...' : 'Kiểm tra kết nối',
            onPressed: _isChecking ? null : _check,
          ),
          if (_canSkipCheck)
            TextButton(
              onPressed: _openSetup,
              child: const Text('Vẫn lưu camera này'),
            ),
        ],
      ),
    );
  }
}

class CameraAddSetupScreen extends StatefulWidget {
  const CameraAddSetupScreen({super.key, required this.url});

  final String url;

  @override
  State<CameraAddSetupScreen> createState() => _CameraAddSetupScreenState();
}

class _CameraAddSetupScreenState extends State<CameraAddSetupScreen> {
  final _name = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    final name = _name.text.trim();
    final cameras = await CameraStore.load();
    final saved = await CameraStore.save([
      ...cameras,
      SavedCamera(
        name: name.isEmpty ? 'Camera ${cameras.length + 1}' : name,
        url: widget.url,
      ),
    ]);
    if (!mounted) {
      return;
    }
    setState(() => _isSaving = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa lưu được. Vui lòng thử lại.')),
      );
      return;
    }
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.cameraList,
      (route) =>
          route.settings.name == AppRoutes.home ||
          route.settings.name == AppRoutes.seniorHome,
      arguments: const {'showSuccessPopup': true},
    );
  }

  @override
  Widget build(BuildContext context) {
    return _CameraFlowScaffold(
      title: 'Thêm camera',
      stepIndicator: const _CameraStepIndicator(
        activeStep: 2,
        completedStep: 1,
      ),
      body: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Đặt tên cho camera',
              style: GoogleFonts.beVietnamPro(
                color: const Color(0xFF334155),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            _RoundedField(controller: _name, hintText: 'Ví dụ: Phòng khách'),
            const SizedBox(height: 22),
            _PrimaryCta(
              label: _isSaving ? 'Đang lưu...' : 'Lưu camera',
              onPressed: _isSaving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraFlowScaffold extends StatelessWidget {
  const _CameraFlowScaffold({
    required this.title,
    required this.stepIndicator,
    required this.body,
  });

  final String title;
  final Widget stepIndicator;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F8F7),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Stack(
              children: [
                const Positioned(top: 56, right: -102, child: _BlurOrb()),
                Column(
                  children: [
                    AppBackHeaderBar(title: title),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(30, 18, 30, 28),
                        child: Column(
                          children: [
                            stepIndicator,
                            const SizedBox(height: 22),
                            body,
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraStepIndicator extends StatelessWidget {
  const _CameraStepIndicator({
    required this.activeStep,
    required this.completedStep,
  });

  final int activeStep;
  final int completedStep;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepItem(
          index: 1,
          label: 'KẾT NỐI',
          activeStep: activeStep,
          completedStep: completedStep,
        ),
        _StepLine(done: completedStep >= 1),
        _StepItem(
          index: 2,
          label: 'THIẾT LẬP',
          activeStep: activeStep,
          completedStep: completedStep,
        ),
      ],
    );
  }
}

class _StepLine extends StatelessWidget {
  const _StepLine({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(top: 15),
        height: 2,
        decoration: BoxDecoration(
          color: done ? const Color(0xFF00ACB2) : const Color(0xFFDDE4E4),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

class _StepItem extends StatelessWidget {
  const _StepItem({
    required this.index,
    required this.label,
    required this.activeStep,
    required this.completedStep,
  });

  final int index;
  final String label;
  final int activeStep;
  final int completedStep;

  @override
  Widget build(BuildContext context) {
    final isCompleted = index <= completedStep;
    final isActive = index == activeStep;

    return SizedBox(
      width: 64,
      child: Column(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isCompleted
                  ? const Color(0xFF00ACB2)
                  : const Color(0xFFDDE4E4),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: isCompleted
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : Text(
                      '$index',
                      style: GoogleFonts.beVietnamPro(
                        color: const Color(0xFF3C4949),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.beVietnamPro(
              color: (isCompleted || isActive)
                  ? const Color(0xFF00ACB2)
                  : const Color(0xFF3C4949),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              height: 15 / 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _RtspCard extends StatelessWidget {
  const _RtspCard({
    required this.controller,
    required this.buttonLabel,
    required this.onPressed,
    this.message,
  });

  final TextEditingController controller;
  final String buttonLabel;
  final VoidCallback? onPressed;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A161D1D),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '! Chắc chắn rằng camera của bạn có hỗ trợ RTSP và đã bật nó',
            textAlign: TextAlign.center,
            style: GoogleFonts.beVietnamPro(
              color: const Color(0xFF00ACB2),
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 20 / 14,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Đường dẫn RTSP',
            style: GoogleFonts.beVietnamPro(
              color: const Color(0xFF334155),
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 20 / 14,
            ),
          ),
          const SizedBox(height: 12),
          _RoundedField(
            controller: controller,
            hintText: 'Dạng rtsp://admin:password@ip:port/stream',
            keyboardType: TextInputType.url,
          ),
          if (message != null) ...[
            const SizedBox(height: 10),
            Text(
              message!,
              style: GoogleFonts.beVietnamPro(
                color: const Color(0xFFB91C1C),
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 22),
          _PrimaryCta(label: buttonLabel, onPressed: onPressed),
        ],
      ),
    );
  }
}

class _RoundedField extends StatelessWidget {
  const _RoundedField({
    required this.controller,
    required this.hintText,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String hintText;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
    );
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      autocorrect: false,
      style: GoogleFonts.beVietnamPro(
        color: const Color(0xFF161D1D),
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: GoogleFonts.beVietnamPro(
          color: const Color(0xFF6C7A7A),
          fontSize: 12,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 18,
        ),
        border: border,
        enabledBorder: border,
      ),
    );
  }
}

class _PrimaryCta extends StatelessWidget {
  const _PrimaryCta({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF00ACB2),
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          shadowColor: const Color(0x3300ACB1),
        ),
        child: Text(
          label,
          style: GoogleFonts.beVietnamPro(
            fontSize: 24 / 1.71,
            fontWeight: FontWeight.w600,
            height: 20 / 14,
          ),
        ),
      ),
    );
  }
}

class _BlurOrb extends StatelessWidget {
  const _BlurOrb();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 256,
      height: 256,
      decoration: BoxDecoration(
        color: const Color(0xFF93F0E7).withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
    );
  }
}

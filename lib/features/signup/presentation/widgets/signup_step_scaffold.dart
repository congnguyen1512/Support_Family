import 'package:flutter/material.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:google_fonts/google_fonts.dart';

class SignupStepScaffold extends StatelessWidget {
  const SignupStepScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.stepIndex,
    required this.buttonText,
    required this.child,
    this.onPrimaryPressed,
    this.isLoading = false,
  });

  final String title;
  final String subtitle;
  final int stepIndex;
  final String buttonText;
  final Widget child;
  final VoidCallback? onPrimaryPressed;
  final bool isLoading;

  static const _bg = Color(0xFFF0F8F7);
  static const _titleColor = Color(0xFF0F172A);
  static const _subColor = Color(0xFF475569);
  static const _accent = Color(0xFF00ACB2);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeaderBar(title: 'Đăng ký'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Text(
                        title,
                        style: GoogleFonts.beVietnamPro(
                          color: _titleColor,
                          fontSize: 48 / 2,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: SizedBox(
                        width: 320,
                        child: Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.beVietnamPro(
                            color: _subColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    child,
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: _StepIndicator(current: stepIndex),
            ),
            Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF0F8F7),
                border: Border(top: BorderSide(color: Color(0xFFD6E7EA))),
              ),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: isLoading ? null : onPrimaryPressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _accent.withValues(alpha: 0.6),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          buttonText,
                          style: GoogleFonts.beVietnamPro(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (index) {
        final active = current == index;
        return Container(
          width: 9,
          height: 9,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF00ACB2) : const Color(0xFFA8DEE3),
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}

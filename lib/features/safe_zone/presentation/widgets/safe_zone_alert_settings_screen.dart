import 'package:flutter/material.dart';
import 'package:family_guard/core/utils/responsive/responsive.dart';
import 'package:family_guard/core/routes/app_routes.dart';
import 'package:family_guard/core/storage/user_preferences.dart';
import 'package:family_guard/core/theme/app_colors.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/features/safe_zone/data/datasources/safe_zone_service.dart';

/// ============================================================
/// SAFE ZONE ALERT SETTINGS SCREEN - Cài đặt cảnh báo vùng an toàn
/// Được dịch và sửa lỗi từ Figma Dev Mode export (class CITCNhBO)
///
/// Lỗi Figma đã sửa:
/// - `Expanded` trong `Stack` → loại bỏ, dùng CustomPainter cho avatar
/// - `BoxShadow(...)BoxShadow(...)` thiếu dấu `,` → thêm dấu `,`
/// - `children: [,]` rỗng → thêm `Icon(...)` thực tế
/// - `child: Stack()` rỗng → loại bỏ, thay bằng Icon
/// - `class CITCNhBO` xung đột tên → đổi thành SafeZoneAlertSettingsScreen
/// - `NetworkImage("https://placehold.co/44x44")` → dùng CustomPainter avatar
/// - `spacing:` property không hợp lệ trong Column/Row (chỉ Flutter 3.7+)
/// ============================================================

class SafeZoneAlertSettingsScreen extends StatefulWidget {
  const SafeZoneAlertSettingsScreen({super.key});

  @override
  State<SafeZoneAlertSettingsScreen> createState() =>
      _SafeZoneAlertSettingsScreenState();
}

class _SafeZoneAlertSettingsScreenState
    extends State<SafeZoneAlertSettingsScreen> {
  bool _leaveZoneEnabled = true;
  bool _enterZoneEnabled = true;

  // 0 = Ngay lập tức, 1 = Sau 5 phút
  int _urgencyLevel = 0;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = UserPreferences.instance;
    await prefs.load();
    if (!mounted) return;
    setState(() {
      _leaveZoneEnabled = prefs.flag(PrefKeys.safeZoneAlerts, fallback: true);
      _enterZoneEnabled = prefs.flag(PrefKeys.zoneEnterAlerts, fallback: true);
      _urgencyLevel = prefs.text(PrefKeys.zoneUrgency, fallback: '0') == '1'
          ? 1
          : 0;
    });
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    final prefs = UserPreferences.instance;
    var saved = await prefs.set(PrefKeys.safeZoneAlerts, _leaveZoneEnabled);
    saved =
        await prefs.set(PrefKeys.zoneEnterAlerts, _enterZoneEnabled) && saved;
    saved = await prefs.set(PrefKeys.zoneUrgency, '$_urgencyLevel') && saved;
    if (!mounted) return;
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved ? 'Đã lưu cài đặt cảnh báo' : 'Chưa lưu được. Vui lòng thử lại.',
        ),
        backgroundColor: saved ? AppColors.primary : Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (saved) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          _buildAppBar(context),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),

                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: ResponsiveHelper.horizontalPadding(context)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Card: Khi rời vùng ──────────────────────
                        _buildLeaveZoneCard(),

                        const SizedBox(height: 16),

                        // ── Card: Khi vào vùng (dimmed) ─────────────
                        _buildEnterZoneCard(),

                        const SizedBox(height: 24),

                        // ── Section: Người nhận cảnh báo ────────────
                        _buildRecipientsSection(),

                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Bottom action bar cố định ──────────────────────────────
          _buildBottomBar(context),
        ],
      ),
    );
  }

  // ── AppBar ────────────────────────────────────────────────────────
  Widget _buildAppBar(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: AppBackHeaderBar(
        title: 'Cài đặt cảnh báo',
        onBack: () => Navigator.of(context).maybePop(),
      ),
    );
  }

  // ── Card: Khi rời vùng (active) ───────────────────────────────────
  Widget _buildLeaveZoneCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: ShapeDecoration(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(width: 1, color: Color(0x3300ACB2)),
          borderRadius: BorderRadius.circular(20),
        ),
        shadows: const [
          BoxShadow(
            color: Color(0x1400ACB2),
            blurRadius: 20,
            offset: Offset(0, 4),
            spreadRadius: -2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Toggle header
          _buildAlertHeader(
            icon: Icons.logout_rounded,
            iconBgColor: const Color(0xFFFEF9C3),
            iconColor: const Color(0xFFD97706),
            title: 'Khi rời vùng',
            isEnabled: _leaveZoneEnabled,
            onToggle: (v) => setState(() => _leaveZoneEnabled = v),
          ),

          // Nội dung cài đặt (chỉ hiện khi enabled)
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState: _leaveZoneEnabled
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                const Divider(color: Color(0xFFF8FAFC), thickness: 1),
                const SizedBox(height: 16),

                // Hình thức thông báo
                _buildSectionLabel('HÌNH THỨC THÔNG BÁO'),
                const SizedBox(height: 12),
                _buildCheckOption(
                  label: 'Thông báo Push',
                  value: true,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 4),
                _buildCheckOption(
                  label: 'Gửi SMS (chưa hỗ trợ)',
                  value: false,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 4),
                _buildCheckOption(
                  label: 'Gọi điện (chưa hỗ trợ)',
                  value: false,
                  onChanged: (_) {},
                ),

                const SizedBox(height: 20),

                // Độ khẩn cấp
                _buildSectionLabel('ĐỘ KHẨN CẤP'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildRadioOption(
                      label: 'Ngay lập tức',
                      value: 0,
                      groupValue: _urgencyLevel,
                      onChanged: (v) => setState(() => _urgencyLevel = v!),
                    ),
                    const SizedBox(width: 20),
                    _buildRadioOption(
                      label: 'Sau 5 phút (sắp có)',
                      value: 1,
                      groupValue: _urgencyLevel,
                      onChanged: (v) => setState(() => _urgencyLevel = v!),
                    ),
                  ],
                ),
              ],
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  // ── Card: Khi vào vùng (dimmed/inactive) ─────────────────────────
  Widget _buildEnterZoneCard() {
    return Opacity(
      opacity: _enterZoneEnabled ? 1.0 : 0.80,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(20),
        decoration: ShapeDecoration(
          color: _enterZoneEnabled
              ? Colors.white
              : Colors.white.withValues(alpha: 0.60),
          shape: RoundedRectangleBorder(
            side: const BorderSide(width: 1, color: Color(0x1900ACB2)),
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        child: _buildAlertHeader(
          icon: Icons.login_rounded,
          iconBgColor: const Color(0xFFDBEAFE),
          iconColor: const Color(0xFF3B82F6),
          title: 'Khi vào vùng',
          isEnabled: _enterZoneEnabled,
          onToggle: (v) => setState(() => _enterZoneEnabled = v),
        ),
      ),
    );
  }

  // ── Shared: Alert header với toggle ──────────────────────────────
  Widget _buildAlertHeader({
    required IconData icon,
    required Color iconBgColor,
    required Color iconColor,
    required String title,
    required bool isEnabled,
    required ValueChanged<bool> onToggle,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Text(
              title,
              style: TextStyle(
                color: Color(0xFF004D40),
                fontSize: ResponsiveHelper.sp(context, 18),
                fontFamily: 'BeVietnamPro',
                fontWeight: FontWeight.w700,
                height: 1.56,
              ),
            ),
          ],
        ),
        // Toggle switch
        GestureDetector(
          onTap: () => onToggle(!isEnabled),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 44,
            height: 24,
            decoration: BoxDecoration(
              color: isEnabled
                  ? const Color(0xFF00ACB2)
                  : const Color(0xFFCBD5E1),
              borderRadius: BorderRadius.circular(9999),
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              alignment:
                  isEnabled ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 16,
                height: 16,
                margin: EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(9999),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Label section tiêu đề nhỏ ────────────────────────────────────
  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: TextStyle(
        color: Color(0xFF004D40),
        fontSize: ResponsiveHelper.sp(context, 14),
        fontFamily: 'BeVietnamPro',
        fontWeight: FontWeight.w400,
        height: 1.43,
        letterSpacing: 0.70,
      ),
    );
  }

  // ── Checkbox option ───────────────────────────────────────────────
  Widget _buildCheckOption({
    required String label,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            // Custom checkbox
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 22,
              height: 22,
              decoration: ShapeDecoration(
                color: value ? const Color(0xFF00ACB2) : Colors.white,
                shape: RoundedRectangleBorder(
                  side: BorderSide(
                    width: 1,
                    color: value
                        ? const Color(0xFF00ACB2)
                        : const Color(0x4C00ACB2),
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: value
                  ? const Icon(Icons.check_rounded,
                      color: Colors.white, size: 14)
                  : null,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: Color(0xFF475569),
                fontSize: ResponsiveHelper.sp(context, 16),
                fontFamily: 'BeVietnamPro',
                fontWeight: FontWeight.w400,
                height: 1.50,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Radio option ─────────────────────────────────────────────────
  Widget _buildRadioOption({
    required String label,
    required int value,
    required int groupValue,
    required ValueChanged<int?> onChanged,
  }) {
    final isSelected = value == groupValue;
    return GestureDetector(
      onTap: () => onChanged(value),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 22,
            height: 22,
            decoration: ShapeDecoration(
              color: isSelected ? const Color(0xFF00ACB2) : Colors.white,
              shape: RoundedRectangleBorder(
                side: BorderSide(
                  width: 1,
                  color: isSelected
                      ? const Color(0xFF00ACB2)
                      : const Color(0x4C00ACB2),
                ),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: isSelected
                ? const Icon(Icons.check_rounded,
                    color: Colors.white, size: 14)
                : null,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: Color(0xFF475569),
              fontSize: ResponsiveHelper.sp(context, 14),
              fontFamily: 'BeVietnamPro',
              fontWeight: FontWeight.w400,
              height: 1.43,
            ),
          ),
        ],
      ),
    );
  }

  // ── Section: Người nhận cảnh báo ─────────────────────────────────
  Widget _buildRecipientsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tiêu đề section
        Text(
          'Người thân',
          style: TextStyle(
            color: Color(0xFF004D40),
            fontSize: ResponsiveHelper.sp(context, 18),
            fontFamily: 'BeVietnamPro',
            fontWeight: FontWeight.w700,
            height: 1.56,
          ),
        ),

        const SizedBox(height: 16),

        // Card danh sách người nhận
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(16),
          decoration: ShapeDecoration(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              side: const BorderSide(width: 1, color: Color(0x1900ACB2)),
              borderRadius: BorderRadius.circular(20),
            ),
            shadows: const [
              BoxShadow(
                color: Color(0x1400ACB2),
                blurRadius: 20,
                offset: Offset(0, 4),
                spreadRadius: -2,
              ),
            ],
          ),
          child: Column(
            children: [
              Text(
                'Máy chủ gửi cảnh báo cho người đặt vùng và những người chăm sóc '
                'trong gia đình. Hai công tắc ở trên áp dụng khi app đang mở; '
                'khi app đã đóng, cảnh báo luôn được gửi.',
                style: TextStyle(
                  color: const Color(0xFF64748B),
                  fontSize: ResponsiveHelper.sp(context, 13),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              for (final member in SafeZoneProvider.of(context).members)
                if (member.role == 'nguoichamsoc')
                  _buildRecipientRow(
                    _AlertRecipient(
                      name: member.name,
                      role: 'Người chăm sóc',
                      initials: member.name.characters.first.toUpperCase(),
                      color: member.badgeTextColor,
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Row người nhận ────────────────────────────────────────────────
  Widget _buildRecipientRow(_AlertRecipient recipient) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Row(
        children: [
          // Avatar (dùng CustomPainter thay NetworkImage)
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(width: 2, color: const Color(0x3300ACB2)),
            ),
            child: ClipOval(
              child: CustomPaint(
                painter: _AvatarPainter(
                  initials: recipient.initials,
                  color: recipient.color,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Tên + vai trò
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  recipient.name,
                  style: TextStyle(
                    color: const Color(0xFF1E293B),
                    fontSize: ResponsiveHelper.sp(context, 16),
                    fontFamily: 'BeVietnamPro',
                    fontWeight: FontWeight.w400,
                    height: 1.50,
                  ),
                ),
                Text(
                  recipient.role,
                  style: TextStyle(
                    color: const Color(0xFF64748B),
                    fontSize: ResponsiveHelper.sp(context, 12),
                    fontFamily: 'BeVietnamPro',
                    fontWeight: FontWeight.w400,
                    height: 1.33,
                  ),
                ),
              ],
            ),
          ),

          const Icon(
            Icons.check_circle_rounded,
            color: Color(0xFF00ACB2),
            size: 24,
          ),
        ],
      ),
    );
  }

  // ── Bottom bar ────────────────────────────────────────────────────
  Widget _buildBottomBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: 8,
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(width: 1, color: Color(0xFFF1F5F9)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Link "Xem trước thông báo"
          TextButton(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.notificationPreview),
            child: Text(
              'Xem trước thông báo',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: const Color(0xFF00ACB2),
                fontSize: ResponsiveHelper.sp(context, 14),
                fontFamily: 'BeVietnamPro',
                fontWeight: FontWeight.w600,
                height: 1.43,
              ),
            ),
          ),

          // Nút "Lưu cài đặt"
          ElevatedButton(
            onPressed: _isSaving ? null : _save,
            child: const Text('Lưu cài đặt'),
          ),
        ],
      ),
    );
  }
}

// ── Data model ────────────────────────────────────────────────────────
class _AlertRecipient {
  final String name;
  final String role;
  final String initials;
  final Color color;
  const _AlertRecipient({
    required this.name,
    required this.role,
    required this.initials,
    required this.color,
  });
}

// ── CustomPainter vẽ avatar với initials ──────────────────────────────
class _AvatarPainter extends CustomPainter {
  final String initials;
  final Color color;

  const _AvatarPainter({required this.initials, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    // Background circle
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 2,
      Paint()..color = color.withValues(alpha: 0.15),
    );

    // Text initials
    final tp = TextPainter(
      text: TextSpan(
        text: initials,
        style: TextStyle(
          color: color,
          fontSize: size.width * 0.35,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    tp.paint(
      canvas,
      Offset(
        (size.width - tp.width) / 2,
        (size.height - tp.height) / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _AvatarPainter old) =>
      old.initials != initials || old.color != color;
}



import 'package:family_guard/core/constants/app_colors.dart';
import 'package:family_guard/core/widgets/buttons/app_back_button.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

export 'buttons/app_back_button.dart';

class AppHeaderTheme {
  const AppHeaderTheme._();

  static const background = Colors.transparent;
  static const title = AppColors.primary;
  static const backIcon = Color(0xFF1E293B);
  static const border = Color(0x14000000);
  static const height = 72.0;
  static const titleFontSize = 18.0;

  static TextStyle titleStyle() => GoogleFonts.lexend(
    color: title,
    fontSize: titleFontSize,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
}

/// Thanh header dùng chung cho mọi màn hình: nút quay lại tròn bên trái, tiêu
/// đề ở giữa, đường kẻ mảnh bên dưới. Cỡ chữ, màu và chiều cao cố định trong
/// [AppHeaderTheme] để các màn hình luôn giống nhau.
///
/// Đặt thanh này ngoài vùng có padding để đường kẻ chạy hết chiều ngang.
class AppBackHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  const AppBackHeaderBar({
    super.key,
    required this.title,
    this.onBack,
    this.showLeading = true,
    this.trailing,
  });

  final String title;
  final VoidCallback? onBack;
  final bool showLeading;
  final Widget? trailing;

  @override
  Size get preferredSize => const Size.fromHeight(AppHeaderTheme.height);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppHeaderTheme.background,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: AppHeaderTheme.height,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppHeaderTheme.border)),
          ),
          // Tiêu đề nằm giữa màn hình; chỉ lệch đi khi nút bên phải quá rộng.
          child: NavigationToolbar(
            middleSpacing: 8,
            leading: showLeading
                ? Center(
                    widthFactor: 1,
                    child: AppBackButton(onPressed: onBack),
                  )
                : null,
            middle: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppHeaderTheme.titleStyle(),
            ),
            trailing: trailing,
          ),
        ),
      ),
    );
  }
}

/// Nút tròn bên phải header, cùng cỡ với nút quay lại.
class AppHeaderAction extends StatelessWidget {
  const AppHeaderAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppHeaderTheme.title,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: 40,
            child: Icon(icon, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

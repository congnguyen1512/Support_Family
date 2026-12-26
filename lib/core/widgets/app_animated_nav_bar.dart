import 'dart:ui' show lerpDouble;

import 'package:family_guard/core/routes/app_router.dart';
import 'package:flutter/material.dart';

class AppNavBarItem {
  const AppNavBarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.onTap,
    this.showBadge = false,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final VoidCallback onTap;
  final bool showBadge;
}

class AppNavBarStyle {
  const AppNavBarStyle({
    required this.margin,
    required this.padding,
    required this.radius,
    required this.itemSize,
    required this.iconSize,
    this.shadows = const [],
  });

  final EdgeInsets margin;
  final EdgeInsets padding;
  final double radius;
  final double itemSize;
  final double iconSize;
  final List<BoxShadow> shadows;
}

/// Thanh điều hướng dưới có vòng tròn chọn chạy qua lại giữa các ô.
///
/// Mỗi tab là một route riêng, nên vòng tròn được chạy bằng [Hero]: khi chuyển
/// màn hình, thanh đứng yên phía trên còn vòng tròn trượt từ ô cũ sang ô mới.
class AppAnimatedNavBar extends StatelessWidget {
  const AppAnimatedNavBar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.style,
  });

  static const heroTag = 'app-bottom-nav';

  final int currentIndex;
  final List<AppNavBarItem> items;
  final AppNavBarStyle style;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: heroTag,
      flightShuttleBuilder: _buildShuttle,
      child: _NavBarBody(
        position: currentIndex.toDouble(),
        items: items,
        style: style,
      ),
    );
  }

  static Widget _buildShuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final from = (fromHeroContext.widget as Hero).child as _NavBarBody;
    final to = (toHeroContext.widget as Hero).child as _NavBarBody;

    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        // Khi quay lại, animation chạy từ 1 về 0.
        final progress = direction == HeroFlightDirection.push
            ? animation.value
            : 1 - animation.value;
        return _NavBarBody(
          position: lerpDouble(from.position, to.position, progress)!,
          items: to.items,
          style: to.style,
        );
      },
    );
  }
}

/// Mở một tab: nội dung mờ dần vào, còn thanh điều hướng đứng yên.
void openAppNavTab(BuildContext context, String routeName) {
  final builder = AppRouter.routes[routeName];
  if (builder == null) {
    Navigator.pushNamed(context, routeName);
    return;
  }

  Navigator.of(context).push(
    PageRouteBuilder<void>(
      settings: RouteSettings(name: routeName),
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
        child: child,
      ),
    ),
  );
}

class _NavBarBody extends StatelessWidget {
  const _NavBarBody({
    required this.position,
    required this.items,
    required this.style,
  });

  static const _activeColor = Color(0xFF0FAEB3);
  static const _inactiveColor = Color(0xFF8E96A3);

  /// Vị trí vòng tròn, tính theo ô; số lẻ khi đang chạy giữa hai ô.
  final double position;
  final List<AppNavBarItem> items;
  final AppNavBarStyle style;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: style.margin,
      padding: style.padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(style.radius),
        boxShadow: style.shadows,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          height: style.itemSize,
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment(
                    -1 + 2 * position / (items.length - 1),
                    0,
                  ),
                  child: FractionallySizedBox(
                    widthFactor: 1 / items.length,
                    child: Center(
                      child: Container(
                        width: style.itemSize,
                        height: style.itemSize,
                        decoration: const BoxDecoration(
                          color: _activeColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x330FAEB3),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(child: _buildItem(i)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItem(int index) {
    final item = items[index];
    // 1 khi vòng tròn nằm đúng ô này, giảm dần về 0 khi rời đi.
    final activeness = (1 - (position - index).abs()).clamp(0.0, 1.0);

    return Semantics(
      button: true,
      selected: activeness == 1,
      label: item.label,
      child: InkResponse(
        onTap: item.onTap,
        radius: style.itemSize / 2,
        child: Center(
          child: SizedBox.square(
            dimension: style.itemSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  activeness > 0.5 ? item.activeIcon : item.icon,
                  size: style.iconSize,
                  color: Color.lerp(_inactiveColor, Colors.white, activeness),
                ),
                if (item.showBadge)
                  const Positioned(top: 9, right: 9, child: _BadgeDot()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgeDot extends StatelessWidget {
  const _BadgeDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
    );
  }
}

import 'package:family_guard/core/constants/app_routes.dart';
import 'package:family_guard/core/widgets/app_animated_nav_bar.dart';
import 'package:family_guard/core/widgets/app_bottom_menu.dart';
import 'package:flutter/material.dart';

export 'package:family_guard/core/widgets/app_bottom_menu.dart'
    show AppBottomMenuThirdTab, AppNavTab;

class AppFlowBottomNav extends StatelessWidget {
  const AppFlowBottomNav({
    super.key,
    required this.current,
    this.homeRouteName = AppRoutes.home,
    this.trackingRouteName = AppRoutes.tracking,
    this.settingsRouteName = AppRoutes.settings,
    this.thirdTab = AppBottomMenuThirdTab.notifications,
    this.thirdTabRouteName,
  });

  static const _seniorStyle = AppNavBarStyle(
    margin: EdgeInsets.fromLTRB(6, 0, 6, 12),
    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 10),
    radius: 22,
    itemSize: 42,
    iconSize: 20,
    shadows: [
      BoxShadow(
        color: Color(0x12000000),
        blurRadius: 18,
        offset: Offset(0, 8),
        spreadRadius: -8,
      ),
    ],
  );

  final AppNavTab current;
  final String homeRouteName;
  final String trackingRouteName;
  final String settingsRouteName;
  final AppBottomMenuThirdTab thirdTab;
  final String? thirdTabRouteName;

  @override
  Widget build(BuildContext context) {
    final isSeniorFlow = homeRouteName == AppRoutes.seniorHome;

    return AppBottomMenu(
      current: current,
      homeRouteName: homeRouteName,
      trackingRouteName: trackingRouteName,
      settingsRouteName: settingsRouteName,
      thirdTab: isSeniorFlow ? AppBottomMenuThirdTab.chat : thirdTab,
      thirdTabRouteName: thirdTabRouteName,
      style: isSeniorFlow ? _seniorStyle : AppBottomMenu.defaultStyle,
    );
  }
}

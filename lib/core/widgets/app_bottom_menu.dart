import 'package:family_guard/core/constants/app_routes.dart';
import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/widgets/app_animated_nav_bar.dart';
import 'package:flutter/material.dart';

enum AppNavTab { home, tracking, notifications, settings }

enum AppBottomMenuThirdTab { notifications, chat }

class AppBottomMenu extends StatelessWidget {
  const AppBottomMenu({
    super.key,
    required this.current,
    this.homeRouteName = AppRoutes.home,
    this.trackingRouteName = AppRoutes.tracking,
    this.settingsRouteName = AppRoutes.settings,
    this.thirdTab = AppBottomMenuThirdTab.notifications,
    this.thirdTabRouteName,
    this.style = defaultStyle,
  });

  static const defaultStyle = AppNavBarStyle(
    margin: EdgeInsets.fromLTRB(16, 0, 16, 16),
    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    radius: 24,
    itemSize: 48,
    iconSize: 21,
  );

  final AppNavTab current;
  final String homeRouteName;
  final String trackingRouteName;
  final String settingsRouteName;
  final AppBottomMenuThirdTab thirdTab;
  final String? thirdTabRouteName;
  final AppNavBarStyle style;

  @override
  Widget build(BuildContext context) {
    final badgeController = AppDependencies.instance.notificationBadgeController
      ..start();
    final isChat = thirdTab == AppBottomMenuThirdTab.chat;

    return AnimatedBuilder(
      animation: badgeController,
      builder: (context, _) => AppAnimatedNavBar(
        currentIndex: current.index,
        style: style,
        items: [
          AppNavBarItem(
            icon: Icons.dashboard_outlined,
            activeIcon: Icons.dashboard,
            label: 'Trang chủ',
            onTap: () => _goTo(context, AppNavTab.home),
          ),
          AppNavBarItem(
            icon: Icons.map_outlined,
            activeIcon: Icons.map,
            label: 'Bản đồ',
            onTap: () => _goTo(context, AppNavTab.tracking),
          ),
          AppNavBarItem(
            icon: isChat
                ? Icons.chat_bubble_outline_rounded
                : Icons.notifications_none_rounded,
            activeIcon: isChat
                ? Icons.chat_bubble_rounded
                : Icons.notifications_rounded,
            label: isChat ? 'Tin nhắn' : 'Thông báo',
            showBadge: !isChat && badgeController.hasPendingNotifications,
            onTap: () => _goTo(context, AppNavTab.notifications),
          ),
          AppNavBarItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Cá nhân',
            onTap: () => _goTo(context, AppNavTab.settings),
          ),
        ],
      ),
    );
  }

  void _goTo(BuildContext context, AppNavTab tab) {
    if (tab == current) return;

    openAppNavTab(context, switch (tab) {
      AppNavTab.home => homeRouteName,
      AppNavTab.tracking => trackingRouteName,
      AppNavTab.notifications =>
        thirdTabRouteName ??
            (thirdTab == AppBottomMenuThirdTab.chat
                ? AppRoutes.chatList
                : AppRoutes.notifications),
      AppNavTab.settings => settingsRouteName,
    });
  }
}

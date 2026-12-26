import 'package:family_guard/core/constants/app_routes.dart';
import 'package:family_guard/features/calling/presentation/screens/call_flow_models.dart';
import 'package:family_guard/features/chat/presentation/screens/chat_models.dart';
import 'package:family_guard/features/tracking/presentation/screens/family_map_screen.dart';
import 'package:family_guard/features/tracking/presentation/screens/member_tracking/member_tracking_models.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';

const kidName = 'Xôi';
const kidStatus = 'Đang ở trường';
const kidAvatarUrl =
    'https://images.unsplash.com/photo-1596870230751-ebdfce98ec42?w=400&q=80';
const kidMapCenter = LatLng(16.0544, 108.2022);
const safeZoneCenter = LatLng(16.0544, 108.2022);

TextStyle kidTextStyle({
  required double size,
  required FontWeight weight,
  required Color color,
  double? height,
  double? letterSpacing,
}) {
  return GoogleFonts.beVietnamPro(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

void pushKidScreen(BuildContext context, Widget screen) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
}

void openKidCall(BuildContext context) {
  Navigator.pushNamed(
    context,
    AppRoutes.inAppCall,
    arguments: const InAppCallArgs(
      name: kidName,
      avatarUrl: kidAvatarUrl,
      role: MemberRole.child,
    ),
  );
}

void openKidChat(BuildContext context) {
  Navigator.pushNamed(
    context,
    AppRoutes.chatConversation,
    arguments: ChatThreadArgs.fallback,
  );
}

void openChatList(BuildContext context) {
  Navigator.pushNamed(context, AppRoutes.chatList);
}

void openFamilyMap(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const FamilyMapScreen(
        homeRouteName: AppRoutes.kidHome,
        notificationsRouteName: AppRoutes.notifications,
        settingsRouteName: AppRoutes.settings,
        showBottomNav: false,
      ),
    ),
  );
}

void openRoutePlayback(BuildContext context) {
  Navigator.pushNamed(context, AppRoutes.routePlayback);
}

void openSafeZone(BuildContext context) {
  Navigator.pushNamed(context, AppRoutes.safeZone);
}

void openCheckinReminder(BuildContext context) {
  Navigator.pushNamed(context, AppRoutes.checkinReminder);
}

void openNotifications(BuildContext context) {
  Navigator.pushNamed(context, AppRoutes.notifications);
}

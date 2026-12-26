import 'package:family_guard/features/tracking/presentation/screens/member_tracking/adult_member_detail_screen.dart';
import 'package:flutter/material.dart';

class ChildMemberDetailScreen extends StatelessWidget {
  const ChildMemberDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdultMemberDetailScreen(
      args: AdultMemberDetailScreen.fromRoute(context),
    );
  }
}

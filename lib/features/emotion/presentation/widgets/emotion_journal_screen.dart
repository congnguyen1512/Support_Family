import 'package:family_guard/core/routes/app_routes.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/features/emotion/data/mood_repository.dart';
import 'package:family_guard/features/emotion/presentation/screens/emotion_pulse_screen.dart';
import 'package:flutter/material.dart';

/// Cảm xúc gần nhất của từng người thân.
class EmotionJournalScreen extends StatefulWidget {
  const EmotionJournalScreen({super.key});

  @override
  State<EmotionJournalScreen> createState() => _EmotionJournalScreenState();
}

class _EmotionJournalScreenState extends State<EmotionJournalScreen> {
  late Future<List<MemberMood>> _members = const MoodRepository().family();

  Future<void> _reload() async {
    setState(() {
      _members = const MoodRepository().family();
    });
    await _members.then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F8F7),
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeaderBar(title: 'Nhật ký cảm xúc'),
            Expanded(
              child: FutureBuilder<List<MemberMood>>(
                future: _members,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final members = snapshot.data ?? const <MemberMood>[];
                  return RefreshIndicator(
                    onRefresh: _reload,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (snapshot.hasError)
                          _message(
                            'Không tải được cảm xúc. Kéo xuống để thử lại.',
                          )
                        else if (members.isEmpty)
                          _message('Chưa có người thân nào được liên kết.'),
                        for (final member in members) ...[
                          _MemberMoodCard(member: member),
                          const SizedBox(height: 14),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _message(String text) => Padding(
    padding: const EdgeInsets.only(top: 80),
    child: Text(text, textAlign: TextAlign.center),
  );
}

class _MemberMoodCard extends StatelessWidget {
  const _MemberMoodCard({required this.member});

  final MemberMood member;

  @override
  Widget build(BuildContext context) {
    final latest = member.latest;
    final today = latest?.isToday ?? false;
    final attention = today && latest!.mood.needsAttention;
    final (badge, color) = attention
        ? ('Cần chú ý', const Color(0xFFCA8A04))
        : today
        ? ('Đã cập nhật', const Color(0xFF16A34A))
        : ('Chờ cập nhật', const Color(0xFF6B7280));

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              MoodAvatar(name: member.name, avatarUrl: member.avatarUrl),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF1A3C40),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (latest != null) ...[
                          Icon(
                            latest.mood.icon,
                            color: latest.mood.color,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            latest == null
                                ? 'Chưa ghi trong 30 ngày qua'
                                : today
                                ? 'Hôm nay: ${latest.mood.label}'
                                : 'Ngày ${latest.date.day}/${latest.date.month}: ${latest.mood.label}',
                            style: const TextStyle(
                              color: Color(0xFF5D7A7D),
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.pushNamed(
                context,
                AppRoutes.emotionPulse,
                arguments: member,
              ),
              icon: const Icon(Icons.show_chart_rounded, size: 18),
              label: const Text('Xem nhịp cảm xúc'),
            ),
          ),
        ],
      ),
    );
  }
}

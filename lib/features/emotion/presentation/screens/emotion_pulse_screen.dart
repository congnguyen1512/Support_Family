import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/features/emotion/data/mood_repository.dart';
import 'package:flutter/material.dart';

/// Biểu đồ cảm xúc 7 hoặc 30 ngày. Không truyền [member] thì xem của chính mình.
class EmotionPulseScreen extends StatefulWidget {
  const EmotionPulseScreen({super.key, this.member});

  final MemberMood? member;

  @override
  State<EmotionPulseScreen> createState() => _EmotionPulseScreenState();
}

class _EmotionPulseScreenState extends State<EmotionPulseScreen> {
  static const _repository = MoodRepository();

  int _days = 7;
  late Future<List<MoodEntry>> _entries = _load();

  String get _name => widget.member?.name ?? 'Bạn';

  Future<List<MoodEntry>> _load() =>
      _repository.history(memberUid: widget.member?.uid, days: _days);

  void _select(int days) => setState(() {
    _days = days;
    _entries = _load();
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F8F7),
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeaderBar(title: 'Nhịp cảm xúc'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  children: [
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 7, label: Text('7 ngày')),
                        ButtonSegment(value: 30, label: Text('30 ngày')),
                      ],
                      selected: {_days},
                      showSelectedIcon: false,
                      onSelectionChanged: (value) => _select(value.first),
                    ),
                    const SizedBox(height: 20),
                    MoodAvatar(
                      name: _name,
                      avatarUrl: widget.member?.avatarUrl,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _name,
                      style: const TextStyle(
                        color: Color(0xFF1A3C40),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FutureBuilder<List<MoodEntry>>(
                      future: _entries,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Padding(
                            padding: EdgeInsets.all(60),
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (snapshot.hasError) {
                          return Column(
                            children: [
                              const Text('Không tải được cảm xúc.'),
                              TextButton(
                                onPressed: () => _select(_days),
                                child: const Text('Thử lại'),
                              ),
                            ],
                          );
                        }
                        return _content(snapshot.data!);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(List<MoodEntry> entries) {
    final good = entries.where((entry) => entry.mood.score >= 4).length;
    final bad = entries.where((entry) => entry.mood.needsAttention).length;
    return Column(
      children: [
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardTitle('Biểu đồ cảm xúc'),
              const SizedBox(height: 16),
              SizedBox(
                height: 200,
                child: Row(
                  children: [
                    Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final mood in Mood.values)
                          Icon(mood.icon, color: mood.color, size: 20),
                        const SizedBox(height: 8),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _MoodChartPainter(entries, _days),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardTitle('Nhận xét'),
              const SizedBox(height: 8),
              Text(
                moodSummary(entries, _days),
                style: const TextStyle(
                  color: Color(0xFF5D7A7D),
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _stat(
                Icons.thumb_up_alt,
                const Color(0xFF16A34A),
                good,
                'Ngày vui vẻ',
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _stat(
                Icons.priority_high,
                const Color(0xFFEA580C),
                bad,
                'Ngày cần quan tâm',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _card(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
    ),
    child: child,
  );

  Widget _stat(IconData icon, Color color, int value, String label) => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 10),
        Text(
          '$value',
          style: const TextStyle(
            color: Color(0xFF1A3C40),
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Color(0xFF5D7A7D), fontSize: 12),
        ),
      ],
    ),
  );
}

/// Chỉ mô tả đúng những gì đã ghi, không suy đoán nguyên nhân.
String moodSummary(List<MoodEntry> entries, int days) {
  if (entries.isEmpty) {
    return 'Chưa có ngày nào được ghi trong $days ngày qua.';
  }
  final average =
      entries.fold(0, (sum, entry) => sum + entry.mood.score) / entries.length;
  final level = average >= 3.5
      ? 'tích cực'
      : average >= 2.5
      ? 'bình thường'
      : 'cần quan tâm';
  return 'Đã ghi ${entries.length}/$days ngày. Cảm xúc chung: $level, '
      'trung bình ${average.toStringAsFixed(1).replaceAll('.', ',')}/5.';
}

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: Color(0xFF1A3C40),
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
  );
}

class MoodAvatar extends StatelessWidget {
  const MoodAvatar({super.key, required this.name, this.avatarUrl});

  final String name;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl?.trim() ?? '';
    return CircleAvatar(
      radius: 30,
      backgroundColor: const Color(0xFFDDF3F3),
      foregroundImage: url.startsWith('http') ? NetworkImage(url) : null,
      onForegroundImageError: url.startsWith('http') ? (_, _) {} : null,
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: const TextStyle(
          color: Color(0xFF007A80),
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MoodChartPainter extends CustomPainter {
  _MoodChartPainter(this.entries, this.days);

  static const _labelHeight = 24.0;
  static const _weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  final List<MoodEntry> entries;
  final int days;

  @override
  void paint(Canvas canvas, Size size) {
    final bottom = size.height - _labelHeight - 10;
    double yOf(int score) => 10 + (bottom - 10) * (5 - score) / 4;
    double xOf(int index) => 12 + (size.width - 24) * index / (days - 1);

    final grid = Paint()..color = const Color(0xFFF1F5F9);
    for (var score = 1; score <= 5; score++) {
      canvas.drawLine(
        Offset(0, yOf(score)),
        Offset(size.width, yOf(score)),
        grid,
      );
    }

    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day - days + 1);
    final step = days == 7 ? 1 : 7;
    for (var index = days - 1; index >= 0; index -= step) {
      final day = DateTime(first.year, first.month, first.day + index);
      final text = TextPainter(
        text: TextSpan(
          text: days == 7
              ? _weekdays[day.weekday - 1]
              : '${day.day}/${day.month}',
          style: const TextStyle(
            color: Color(0xFF5D7A7D),
            fontSize: 11,
            fontFamily: 'BeVietnamPro',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
        canvas,
        Offset(
          (xOf(index) - text.width / 2).clamp(0, size.width - text.width),
          size.height - _labelHeight + 6,
        ),
      );
    }

    // Ngày không ghi thì bỏ trống, đường chỉ nối hai ngày liền nhau.
    final line = Paint()
      ..color = const Color(0xFF00ACB2)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    int? previousIndex;
    Offset? previous;
    for (final entry in entries) {
      final index = DateTime.utc(
        entry.date.year,
        entry.date.month,
        entry.date.day,
      ).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
      if (index < 0 || index >= days) {
        continue;
      }
      final point = Offset(xOf(index), yOf(entry.mood.score));
      if (previous != null && previousIndex == index - 1) {
        canvas.drawLine(previous, point, line);
      }
      previous = point;
      previousIndex = index;
    }
    for (final entry in entries) {
      final index = DateTime.utc(
        entry.date.year,
        entry.date.month,
        entry.date.day,
      ).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
      if (index >= 0 && index < days) {
        canvas.drawCircle(
          Offset(xOf(index), yOf(entry.mood.score)),
          days == 7 ? 6 : 4,
          Paint()..color = entry.mood.color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MoodChartPainter old) =>
      old.entries != entries || old.days != days;
}

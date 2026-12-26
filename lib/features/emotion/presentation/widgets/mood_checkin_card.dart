import 'package:family_guard/features/emotion/data/mood_repository.dart';
import 'package:flutter/material.dart';

/// Thẻ "Hôm nay bạn thấy thế nào?" trên trang chính của trẻ và người lớn tuổi.
class MoodCheckinCard extends StatefulWidget {
  const MoodCheckinCard({super.key});

  @override
  State<MoodCheckinCard> createState() => _MoodCheckinCardState();
}

class _MoodCheckinCardState extends State<MoodCheckinCard> {
  static const _repository = MoodRepository();
  Mood? _today;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final entries = await _repository.history(days: 1);
      if (mounted && !_saving && entries.isNotEmpty) {
        setState(() => _today = entries.last.mood);
      }
    } catch (error) {
      debugPrint('Không tải được cảm xúc hôm nay: $error');
    }
  }

  Future<void> _save(Mood mood) async {
    if (_saving) {
      return;
    }
    final previous = _today;
    setState(() {
      _saving = true;
      _today = mood;
    });
    var saved = true;
    try {
      await _repository.saveToday(mood);
    } catch (error) {
      debugPrint('Không lưu được cảm xúc: $error');
      saved = false;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _saving = false;
      if (!saved) {
        _today = previous;
      }
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'Đã lưu: ${mood.label}. Người chăm sóc sẽ thấy cảm xúc này.'
                : 'Chưa lưu được cảm xúc. Vui lòng thử lại.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE6F2F2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Hôm nay bạn thấy thế nào?',
            style: TextStyle(
              color: Color(0xFF17233D),
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final mood in Mood.values)
                Expanded(child: _option(mood, mood == _today)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _option(Mood mood, bool selected) {
    return Semantics(
      button: true,
      selected: selected,
      label: mood.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _save(mood),
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: mood.color.withValues(alpha: selected ? 1 : 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                mood.icon,
                size: 28,
                color: selected ? Colors.white : mood.color,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              mood.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                color: const Color(0xFF475569),
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:family_guard/core/network/api_exception.dart';
import 'package:family_guard/features/tracking/data/datasources/health_tracking_remote_data_source.dart';
import 'package:flutter/material.dart';

/// Nút tròn để người được nhắc đánh dấu đã làm xong lần nhắc hôm nay.
class ReminderDoneButton extends StatefulWidget {
  const ReminderDoneButton({
    super.key,
    required this.source,
    required this.reminderId,
  });

  /// `reminder` hoặc `kid_reminder`.
  final String source;
  final int reminderId;

  @override
  State<ReminderDoneButton> createState() => _ReminderDoneButtonState();
}

class _ReminderDoneButtonState extends State<ReminderDoneButton> {
  bool _saving = false;
  bool _done = false;

  Future<void> _complete() async {
    setState(() => _saving = true);
    var message = 'Đã ghi nhận hoàn thành!';
    try {
      await HealthTrackingRemoteDataSourceImpl().completeReminder(
        source: widget.source,
        id: widget.reminderId,
      );
      _done = true;
    } catch (error) {
      debugPrint('Không lưu được hoàn thành: $error');
      message = error is ApiException
          ? 'Chưa lưu được: ${error.message}'
          : 'Chưa lưu được. Vui lòng thử lại.';
    }
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: _done ? 'Đã hoàn thành' : 'Đánh dấu hoàn thành',
      onPressed: _saving || _done ? null : _complete,
      icon: Icon(
        _done ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
        color: const Color(0xFF1D9C63),
      ),
    );
  }
}

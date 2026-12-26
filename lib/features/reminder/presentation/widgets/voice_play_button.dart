import 'package:family_guard/core/services/voice_service.dart';
import 'package:flutter/material.dart';

/// Nút nghe lời nhắc bằng giọng nói của một lịch nhắc.
class VoicePlayButton extends StatefulWidget {
  const VoicePlayButton({super.key, required this.reminderId});

  final int reminderId;

  @override
  State<VoicePlayButton> createState() => _VoicePlayButtonState();
}

class _VoicePlayButtonState extends State<VoicePlayButton> {
  final _voice = VoiceService.instance;
  bool _loading = false;

  @override
  void dispose() {
    if (_voice.playingReminderId.value == widget.reminderId) {
      _voice.stopPlayback();
    }
    super.dispose();
  }

  Future<void> _toggle(bool playing) async {
    if (playing) {
      await _voice.stopPlayback();
      return;
    }
    setState(() => _loading = true);
    try {
      await _voice.play(widget.reminderId);
    } catch (error) {
      debugPrint('Không phát được ghi âm: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không phát được bản ghi âm.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!VoiceService.isSupported) {
      return const Text('Máy này chưa phát được ghi âm.');
    }
    return ValueListenableBuilder<int?>(
      valueListenable: _voice.playingReminderId,
      builder: (context, playingId, _) {
        final playing = playingId == widget.reminderId;
        return OutlinedButton.icon(
          onPressed: _loading ? null : () => _toggle(playing),
          icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded),
          label: Text(
            _loading
                ? 'Đang tải...'
                : playing
                ? 'Dừng'
                : 'Nghe lời nhắc',
          ),
        );
      },
    );
  }
}

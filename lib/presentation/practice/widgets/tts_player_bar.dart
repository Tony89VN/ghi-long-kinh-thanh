import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/youversion_links.dart';
import '../../../domain/models/memory_verse.dart';
import '../../../providers/app_providers.dart';

class TtsPlayerBar extends ConsumerStatefulWidget {
  const TtsPlayerBar({
    super.key,
    required this.verse,
    this.compact = false,
  });

  final MemoryVerse verse;
  final bool compact;

  @override
  ConsumerState<TtsPlayerBar> createState() => _TtsPlayerBarState();
}

class _TtsPlayerBarState extends ConsumerState<TtsPlayerBar> {
  StreamSubscription<bool>? _sub;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    final tts = ref.read(ttsServiceProvider);
    _isPlaying = tts.isPlaying;
    _sub = tts.playingStream.listen((playing) {
      if (mounted) {
        setState(() => _isPlaying = playing);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    final tts = ref.read(ttsServiceProvider);
    if (_isPlaying) {
      await tts.stop();
      return;
    }
    final settings = ref.read(appSettingsProvider);
    await tts.speakVerse(
      widget.verse,
      rate: settings.ttsRate,
      readReference: settings.ttsReadReference,
      repeatCount: settings.ttsRepeatCount,
    );
    if (mounted && !tts.vietnameseAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Thiết bị chưa có giọng đọc tiếng Việt (vi-VN). Hãy cài gói giọng nói trong Cài đặt hệ thống.',
          ),
        ),
      );
    }
  }

  Future<void> _openExternal(Uri uri, String fallbackMessage) async {
    await ref.read(ttsServiceProvider).stop();
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(fallbackMessage)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(fallbackMessage)),
        );
      }
    }
  }

  Future<void> _cycleRate() async {
    final settings = ref.read(appSettingsProvider);
    const rates = [0.65, 0.85, 1.0, 1.2];
    final idx = rates.indexWhere((r) => (r - settings.ttsRate).abs() < 0.08);
    final nextRate = rates[(idx + 1) % rates.length];
    await ref
        .read(appSettingsProvider.notifier)
        .update(settings.copyWith(ttsRate: nextRate));
  }

  Future<void> _cycleRepeat() async {
    final settings = ref.read(appSettingsProvider);
    const repeats = [1, 3, 5, 0];
    final idx = repeats.indexOf(settings.ttsRepeatCount);
    final nextRepeat = repeats[(idx + 1) % repeats.length];
    await ref
        .read(appSettingsProvider.notifier)
        .update(settings.copyWith(ttsRepeatCount: nextRepeat));
  }

  String _repeatLabel(int count) => count == 0 ? 'Lặp ∞' : '${count}x';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 10 : 12,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                button: true,
                excludeSemantics: true,
                label: _isPlaying
                    ? 'Dừng đọc câu Kinh Thánh offline'
                    : 'Nghe đọc câu Kinh Thánh offline bằng giọng thiết bị',
                child: FilledButton.icon(
                  onPressed: _togglePlay,
                  style: FilledButton.styleFrom(
                    backgroundColor: _isPlaying ? palette.error : palette.accent,
                    foregroundColor: _isPlaying
                        ? Theme.of(context).colorScheme.onError
                        : palette.onAccent,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: Icon(
                    _isPlaying ? Icons.stop_rounded : Icons.volume_up_rounded,
                    size: 20,
                  ),
                  label: Text(_isPlaying ? 'Dừng' : 'Đọc offline'),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    button: true,
                    excludeSemantics: true,
                    label:
                        'Tốc độ đọc ${settings.ttsRate.toStringAsFixed(1)} lần, chạm để đổi',
                    child: TextButton(
                      onPressed: _cycleRate,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: Text(
                        '${settings.ttsRate.toStringAsFixed(1)}x',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Semantics(
                    button: true,
                    excludeSemantics: true,
                    label:
                        'Chế độ lặp lại: ${settings.ttsRepeatCount == 0 ? "vô hạn" : "${settings.ttsRepeatCount} lần"}, chạm để đổi',
                    child: TextButton.icon(
                      onPressed: _cycleRepeat,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      icon: Icon(
                        Icons.repeat_rounded,
                        size: 18,
                        color: settings.ttsRepeatCount == 1
                            ? palette.textSecondary
                            : palette.accent,
                      ),
                      label: Text(
                        _repeatLabel(settings.ttsRepeatCount),
                        style: TextStyle(
                          color: settings.ttsRepeatCount == 1
                              ? palette.textSecondary
                              : palette.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Divider(height: 1, color: palette.border),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.start,
            children: [
              Semantics(
                button: true,
                excludeSemantics: true,
                label:
                    'Nghe bản thu âm VIE2010 chương ${widget.verse.chapter} của sách ${widget.verse.bookName} trên ứng dụng Holy Bible hoặc bible.com',
                child: TextButton.icon(
                  onPressed: () => _openExternal(
                    YouVersionLinks.audioChapterUri(widget.verse),
                    'Không thể mở âm thanh VIE2010 trên Holy Bible.',
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: Icon(
                    Icons.headphones_rounded,
                    size: 18,
                    color: palette.accent,
                  ),
                  label: Text(
                    'Nghe Holy Bible (VIE2010)',
                    style: TextStyle(
                      color: palette.accent,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                excludeSemantics: true,
                label:
                    'Mở ${widget.verse.reference} bản VIE2010 trong ứng dụng Holy Bible',
                child: TextButton.icon(
                  onPressed: () => _openExternal(
                    YouVersionLinks.verseUri(widget.verse),
                    'Không thể mở câu gốc trên Holy Bible.',
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: Icon(
                    Icons.open_in_new_rounded,
                    size: 17,
                    color: palette.info,
                  ),
                  label: Text(
                    'Mở trong Holy Bible',
                    style: TextStyle(
                      color: palette.info,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

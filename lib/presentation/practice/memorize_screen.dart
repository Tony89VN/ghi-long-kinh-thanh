import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/services/tts_service.dart';
import '../../domain/models/memory_verse.dart';
import '../../domain/models/srs_progress.dart';
import '../../domain/models/study_session.dart';
import '../../providers/app_providers.dart';
import 'widgets/fill_blank_practice_view.dart';
import 'widgets/first_letter_practice_view.dart';
import 'widgets/masking_practice_view.dart';
import 'widgets/phrase_scramble_practice_view.dart';
import 'widgets/srs_rating_sheet.dart';
import 'widgets/tts_player_bar.dart';

class MemorizeScreen extends ConsumerStatefulWidget {
  const MemorizeScreen({
    super.key,
    required this.queue,
    this.initialIndex = 0,
    this.initialMode = PracticeMode.masking,
  });

  final List<VerseWithProgress> queue;
  final int initialIndex;
  final PracticeMode initialMode;

  @override
  ConsumerState<MemorizeScreen> createState() => _MemorizeScreenState();
}

class _MemorizeScreenState extends ConsumerState<MemorizeScreen> {
  late int _currentIndex;
  late PracticeMode _mode;
  late DateTime _sessionStart;
  late final TtsService _ttsService;

  VerseWithProgress get _currentItem => widget.queue[_currentIndex];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.queue.length - 1);
    _mode = widget.initialMode;
    _sessionStart = DateTime.now();
    _ttsService = ref.read(ttsServiceProvider);
  }

  @override
  void dispose() {
    _ttsService.stop();
    super.dispose();
  }

  void _openRatingSheet(double accuracy) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SrsRatingSheet(
        currentProgress: _currentItem.progress,
        accuracy: accuracy,
        onRate: (rating) => _saveAndAdvance(rating, accuracy),
      ),
    );
  }

  Future<void> _saveAndAdvance(ReviewRating rating, double accuracy) async {
    final duration = DateTime.now().difference(_sessionStart).inSeconds;
    final updated = await ref
        .read(versesProvider.notifier)
        .recordReview(
          item: _currentItem,
          rating: rating,
          mode: _mode,
          accuracy: accuracy,
          durationSeconds: duration,
        );

    if (!mounted) return;
    final daysText = updated.intervalDays <= 1
        ? 'ngày mai'
        : '${updated.intervalDays} ngày nữa';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã lưu "${_currentItem.verse.reference}" • Hẹn ôn lại sau $daysText.',
        ),
      ),
    );

    if (_currentIndex + 1 < widget.queue.length) {
      await ref.read(ttsServiceProvider).stop();
      setState(() {
        _currentIndex++;
        _sessionStart = DateTime.now();
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    final verse = _currentItem.verse;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(verse.reference),
            Text(
              widget.queue.length > 1
                  ? 'Câu ${_currentIndex + 1}/${widget.queue.length} • ${verse.topic}'
                  : verse.topic,
              style: TextStyle(
                fontSize: 12,
                color: palette.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: verse.isFavorite ? 'Bỏ yêu thích' : 'Thêm yêu thích',
            icon: Icon(
              verse.isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: verse.isFavorite ? palette.error : palette.textSecondary,
            ),
            onPressed: () {
              ref.read(versesProvider.notifier).toggleFavorite(_currentItem);
              setState(() {
                widget.queue[_currentIndex] = VerseWithProgress(
                  verse: verse.copyWith(isFavorite: !verse.isFavorite),
                  progress: _currentItem.progress,
                );
              });
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Thanh chuyển đổi nhanh 4 chế độ học
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final m in PracticeMode.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(_shortModeLabel(m)),
                              selected: _mode == m,
                              onSelected: (_) => setState(() {
                                _mode = m;
                                _sessionStart = DateTime.now();
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TtsPlayerBar(verse: verse, compact: true),
                  const SizedBox(height: 16),
                  switch (_mode) {
                    PracticeMode.masking => MaskingPracticeView(
                      verse: verse,
                      fontScale: settings.fontScale,
                      onComplete: _openRatingSheet,
                    ),
                    PracticeMode.firstLetter => FirstLetterPracticeView(
                      verse: verse,
                      fontScale: settings.fontScale,
                      strictMode: settings.strictFirstLetter,
                      onComplete: _openRatingSheet,
                    ),
                    PracticeMode.fillBlank => FillBlankPracticeView(
                      verse: verse,
                      fontScale: settings.fontScale,
                      onComplete: _openRatingSheet,
                    ),
                    PracticeMode.scramble => PhraseScramblePracticeView(
                      verse: verse,
                      fontScale: settings.fontScale,
                      onComplete: _openRatingSheet,
                    ),
                  },
                  const SizedBox(height: 16),
                  Text(
                    'Bản Truyền Thống Hiệu Đính 2010 (RVV11)',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _shortModeLabel(PracticeMode mode) => switch (mode) {
    PracticeMode.masking => 'Ẩn chữ',
    PracticeMode.firstLetter => 'Gõ chữ đầu',
    PracticeMode.fillBlank => 'Điền từ',
    PracticeMode.scramble => 'Ghép cụm',
  };
}

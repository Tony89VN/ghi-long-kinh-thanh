import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/models/memory_verse.dart';
import '../../domain/models/srs_progress.dart';
import '../../domain/models/study_session.dart';
import '../../providers/app_providers.dart';
import '../practice/memorize_screen.dart';
import '../practice/widgets/tts_player_bar.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final versesAsync = ref.watch(versesProvider);
    final dueVerses = ref.watch(dueVersesProvider);
    final verseOfDay = ref.watch(verseOfTheDayProvider);
    final streakAsync = ref.watch(streakSummaryProvider);
    final settings = ref.watch(appSettingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ghi Lòng'),
            Text(
              'Kinh Thánh Bản Truyền Thống Hiệu Đính 2010',
              style: TextStyle(
                fontSize: 12,
                color: palette.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
      body: versesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Không thể tải dữ liệu: $err'),
          ),
        ),
        data: (verses) {
          final masteredCount = verses
              .where((v) => v.progress.status == MasteryStatus.mastered)
              .length;
          final learningCount = verses
              .where((v) => v.progress.status == MasteryStatus.learning)
              .length;
          final newCount = verses
              .where((v) => v.progress.status == MasteryStatus.newVerse)
              .length;

          final streak = streakAsync.value;
          final reviewsToday = streak?.reviewsToday ?? 0;
          final goalProgress = (reviewsToday / settings.dailyGoal).clamp(
            0.0,
            1.0,
          );

          return RefreshIndicator(
            onRefresh: () => ref.read(versesProvider.notifier).refresh(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Thẻ Chuỗi ngày học & mục tiêu hôm nay
                      Card(
                        color: palette.surface,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: palette.accentSoft,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      Icons.local_fire_department_rounded,
                                      color: palette.accent,
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${streak?.currentStreak ?? 0} ngày liên tiếp',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        Text(
                                          'Kỷ lục: ${streak?.longestStreak ?? 0} ngày • Hôm nay: $reviewsToday/${settings.dailyGoal} lượt ôn',
                                          style: TextStyle(
                                            color: palette.textSecondary,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              LinearProgressIndicator(
                                value: goalProgress,
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(8),
                                backgroundColor: palette.surfaceMuted,
                                color: goalProgress >= 1.0
                                    ? palette.success
                                    : palette.accent,
                                semanticsLabel:
                                    'Mục tiêu ôn tập hôm nay: $reviewsToday trên ${settings.dailyGoal} lượt',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Thẻ SRS cần ôn hôm nay
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dueVerses.isEmpty
                                  ? 'Tuyệt vời! Bạn đã ôn xong hôm nay'
                                  : '${dueVerses.length} câu cần ôn hôm nay',
                              style: TextStyle(
                                color: palette.onAccent,
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              dueVerses.isEmpty
                                  ? 'Bạn vẫn có thể chọn thêm câu mới để luyện tập.'
                                  : 'Ôn theo lịch lặp lại ngắt quãng SM-2 giúp nhớ lâu từng chữ.',
                              style: TextStyle(
                                color: palette.onAccent.withValues(alpha: 0.9),
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.onAccent,
                                foregroundColor: palette.accent,
                              ),
                              onPressed: () {
                                final queue = dueVerses.isNotEmpty
                                    ? dueVerses.take(10).toList()
                                    : verses.take(5).toList();
                                if (queue.isEmpty) return;
                                _openPractice(context, queue);
                              },
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: Text(
                                dueVerses.isNotEmpty
                                    ? 'Ôn tập ngay'
                                    : 'Luyện thêm',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Câu gốc hôm nay
                      if (verseOfDay != null) ...[
                        Text(
                          'Câu gốc hôm nay',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.accentSoft,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        verseOfDay.verse.topic,
                                        style: TextStyle(
                                          color: palette.accent,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      'RVV11',
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  '“${verseOfDay.verse.text}”',
                                  style: TextStyle(
                                    fontSize: 18 * settings.fontScale,
                                    height: 1.5,
                                    fontWeight: FontWeight.w500,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  '— ${verseOfDay.verse.reference}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: palette.accent,
                                  ),
                                  textAlign: TextAlign.right,
                                ),
                                const SizedBox(height: 16),
                                TtsPlayerBar(
                                  verse: verseOfDay.verse,
                                  compact: true,
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () => _openPractice(
                                          context,
                                          [verseOfDay],
                                          mode: PracticeMode.firstLetter,
                                        ),
                                        icon: const Icon(
                                          Icons.keyboard_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Gõ chữ đầu'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FilledButton.icon(
                                        onPressed: () => _openPractice(
                                          context,
                                          [verseOfDay],
                                          mode: PracticeMode.masking,
                                        ),
                                        icon: const Icon(
                                          Icons.auto_stories_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Học thuộc'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],

                      // Tổng quan tiến độ
                      Text(
                        'Tiến độ kho câu gốc (${verses.length} câu)',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _StatTile(
                              label: 'Mới',
                              value: '$newCount',
                              fg: palette.info,
                              bg: palette.infoSoft,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatTile(
                              label: 'Đang học',
                              value: '$learningCount',
                              fg: palette.warning,
                              bg: palette.warningSoft,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _StatTile(
                              label: 'Đã thuộc',
                              value: '$masteredCount',
                              fg: palette.success,
                              bg: palette.successSoft,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _openPractice(
    BuildContext context,
    List<VerseWithProgress> queue, {
    PracticeMode mode = PracticeMode.masking,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MemorizeScreen(
          queue: List<VerseWithProgress>.from(queue),
          initialMode: mode,
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.fg,
    required this.bg,
  });

  final String label;
  final String value;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: fg,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

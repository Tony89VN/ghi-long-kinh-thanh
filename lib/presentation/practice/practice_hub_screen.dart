import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/models/memory_verse.dart';
import '../../domain/models/study_session.dart';
import '../../providers/app_providers.dart';
import 'memorize_screen.dart';

class PracticeHubScreen extends ConsumerWidget {
  const PracticeHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final verses = ref.watch(versesProvider).value ?? const [];
    final dueVerses = ref.watch(dueVersesProvider);
    final topics = ref.watch(topicsProvider);

    final modes = [
      (
        mode: PracticeMode.masking,
        title: 'Ẩn chữ tăng dần',
        subtitle: 'Che mờ 25% → 50% → 75% → 100%, chạm để hé xem từng từ.',
        icon: Icons.visibility_off_rounded,
        fg: palette.accent,
        bg: palette.accentSoft,
      ),
      (
        mode: PracticeMode.firstLetter,
        title: 'Gõ chữ cái đầu',
        subtitle: 'Gõ nhanh chữ đầu mỗi từ, hỗ trợ không dấu linh hoạt cho tiếng Việt.',
        icon: Icons.keyboard_rounded,
        fg: palette.info,
        bg: palette.infoSoft,
      ),
      (
        mode: PracticeMode.fillBlank,
        title: 'Điền từ còn thiếu',
        subtitle: 'Chọn đúng từ từ ngân hàng gợi ý để hoàn thiện câu gốc.',
        icon: Icons.edit_note_rounded,
        fg: palette.warning,
        bg: palette.warningSoft,
      ),
      (
        mode: PracticeMode.scramble,
        title: 'Sắp xếp cụm từ',
        subtitle: 'Chạm ghép lại các cụm từ đã xáo trộn theo đúng thứ tự.',
        icon: Icons.view_module_rounded,
        fg: palette.success,
        bg: palette.successSoft,
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Luyện tập')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Chọn phương pháp luyện tập',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                for (final item in modes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: verses.isEmpty
                            ? null
                            : () {
                                final queue = dueVerses.isNotEmpty
                                    ? dueVerses.take(10).toList()
                                    : verses.take(10).toList();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => MemorizeScreen(
                                      queue: List<VerseWithProgress>.from(
                                        queue,
                                      ),
                                      initialMode: item.mode,
                                    ),
                                  ),
                                );
                              },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: item.bg,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(item.icon, color: item.fg),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.subtitle,
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontSize: 13,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: palette.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                Text(
                  'Luyện theo chủ đề',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final topic in topics)
                      ActionChip(
                        label: Text(topic),
                        onPressed: () {
                          final queue = verses
                              .where((v) => v.verse.topic == topic)
                              .toList();
                          if (queue.isEmpty) return;
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => MemorizeScreen(
                                queue: queue,
                                initialMode: PracticeMode.masking,
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

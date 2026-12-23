import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/youversion_links.dart';
import '../../domain/engines/streak_calculator.dart';
import '../../domain/models/srs_progress.dart';
import '../../providers/app_providers.dart';
import 'import_guide_dialog.dart';

class StatsSettingsScreen extends ConsumerStatefulWidget {
  const StatsSettingsScreen({super.key});

  @override
  ConsumerState<StatsSettingsScreen> createState() =>
      _StatsSettingsScreenState();
}

class _StatsSettingsScreenState extends ConsumerState<StatsSettingsScreen> {
  bool _busy = false;

  Future<void> _importBibleCatalog() async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Chọn file Kinh Thánh 66 sách (JSON hoặc CSV)',
        type: FileType.custom,
        allowedExtensions: const ['json', 'csv'],
      );
      if (picked == null) return;

      setState(() => _busy = true);
      final bytes = await picked.readAsBytes();
      final content = utf8.decode(bytes);
      final service = ref.read(importExportServiceProvider);

      final result = picked.name.toLowerCase().endsWith('.csv')
          ? await service.importCatalogFromCsvString(content)
          : await service.importCatalogFromJsonString(content);

      ref.invalidate(catalogVerseCountProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã nhập ${result.importedVerses} câu thuộc ${result.bookCount} sách'
            '${result.skippedRows > 0 ? ' (bỏ qua ${result.skippedRows} dòng)' : ''}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không thể nhập file: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportBackup() async {
    try {
      setState(() => _busy = true);
      final verseRepo = ref.read(verseRepositoryProvider);
      final settings = ref.read(appSettingsProvider);
      final service = ref.read(importExportServiceProvider);

      final verses = await verseRepo.getAllVersesRaw();
      final progresses = await verseRepo.getAllProgress();
      final sessions = await verseRepo.getAllSessions();

      final jsonContent = service.buildBackupJson(
        verses: verses,
        progresses: progresses,
        sessions: sessions,
        settings: settings,
      );

      final fileName = service.buildBackupFileName();
      final bytes = Uint8List.fromList(utf8.encode(jsonContent));
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: 'application/json', name: fileName),
          ],
          text: 'Bản sao lưu học thuộc Kinh Thánh — Ghi Lòng (RVV11 2010)',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không thể xuất sao lưu: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Chọn file sao lưu JSON',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final content = utf8.decode(bytes);
      final payload = ref
          .read(importExportServiceProvider)
          .parseBackupJson(content);

      if (!mounted) return;
      final mode = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Khôi phục bản sao lưu'),
          content: Text(
            'Tìm thấy ${payload.verses.length} câu gốc và ${payload.sessions.length} phiên học.\nBạn muốn hợp nhất hay ghi đè dữ liệu hiện tại?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('Hủy'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Hợp nhất'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Ghi đè'),
            ),
          ],
        ),
      );
      if (mode == null) return;

      setState(() => _busy = true);
      await ref
          .read(verseRepositoryProvider)
          .restoreBackupData(
            verses: payload.verses,
            progresses: payload.progresses,
            sessions: payload.sessions,
            overwriteExisting: mode,
          );
      if (payload.settings != null) {
        await ref.read(appSettingsProvider.notifier).update(payload.settings!);
      }
      await ref.read(versesProvider.notifier).refresh();
      ref.invalidate(studySessionsProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Khôi phục dữ liệu thành công!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không thể khôi phục: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    final verses = ref.watch(versesProvider).value ?? const [];
    final sessions = ref.watch(studySessionsProvider).value ?? const [];
    final streak = ref.watch(streakSummaryProvider).value;
    final catalogCount = ref.watch(catalogVerseCountProvider).value ?? 0;

    final mastered = verses
        .where((v) => v.progress.status == MasteryStatus.mastered)
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('Thống kê & Cài đặt')),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Biểu đồ 7 ngày
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hoạt động 7 ngày gần nhất',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tổng: ${sessions.length} lượt ôn • Đã thuộc: $mastered/${verses.length} câu',
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 18),
                            _SevenDayBarChart(
                              days: streak?.lastSevenDays ?? const [],
                              palette: palette,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Cài đặt giao diện & học thuộc
                    Text(
                      'Giao diện & Học thuộc',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Chủ đề màu sắc',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 10),
                            SegmentedButton<AppThemeChoice>(
                              segments: [
                                for (final c in AppThemeChoice.values)
                                  ButtonSegment(value: c, label: Text(c.label)),
                              ],
                              selected: {settings.themeChoice},
                              onSelectionChanged: (s) {
                                ref
                                    .read(appSettingsProvider.notifier)
                                    .update(
                                      settings.copyWith(themeChoice: s.first),
                                    );
                              },
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Cỡ chữ câu Kinh Thánh',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${(settings.fontScale * 100).round()}%',
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            Semantics(
                              label: 'Cỡ chữ câu Kinh Thánh',
                              child: Slider(
                                value: settings.fontScale,
                                min: 0.85,
                                max: 1.4,
                                divisions: 11,
                                label: '${(settings.fontScale * 100).round()}%',
                                onChanged: (v) {
                                  ref
                                      .read(appSettingsProvider.notifier)
                                      .update(settings.copyWith(fontScale: v));
                                },
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Mục tiêu ôn mỗi ngày',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${settings.dailyGoal} lượt',
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            Semantics(
                              label: 'Mục tiêu ôn mỗi ngày',
                              child: Slider(
                                value: settings.dailyGoal.toDouble(),
                                min: 1,
                                max: 15,
                                divisions: 14,
                                label: '${settings.dailyGoal} lượt',
                                onChanged: (v) {
                                  ref
                                      .read(appSettingsProvider.notifier)
                                      .update(
                                        settings.copyWith(dailyGoal: v.round()),
                                      );
                                },
                              ),
                            ),
                            const Divider(),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Gõ chữ cái đầu chính xác dấu mũ',
                              ),
                              subtitle: const Text(
                                'Tắt: gõ "d" khớp "đ", "a" khớp "ă/â" (khuyên dùng).',
                              ),
                              value: settings.strictFirstLetter,
                              onChanged: (v) {
                                ref
                                    .read(appSettingsProvider.notifier)
                                    .update(
                                      settings.copyWith(strictFirstLetter: v),
                                    );
                              },
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Đọc kèm địa chỉ câu (TTS)'),
                              subtitle: const Text(
                                'VD: "Giăng, chương 3, câu 16..." trước khi đọc nội dung.',
                              ),
                              value: settings.ttsReadReference,
                              onChanged: (v) {
                                ref
                                    .read(appSettingsProvider.notifier)
                                    .update(
                                      settings.copyWith(ttsReadReference: v),
                                    );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Dữ liệu & Sao lưu
                    Text(
                      'Dữ liệu & Sao lưu offline',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(
                              Icons.upload_file_rounded,
                              color: palette.accent,
                            ),
                            title: const Text(
                              'Nhập Kinh Thánh 66 sách (JSON/CSV)',
                            ),
                            subtitle: Text(
                              catalogCount > 0
                                  ? 'Hiện đã lưu $catalogCount câu trong kho tra cứu.'
                                  : 'Chưa nạp file trọn bộ 66 sách.',
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: _importBibleCatalog,
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(
                              Icons.help_outline_rounded,
                              color: palette.textSecondary,
                            ),
                            title: const Text('Xem mẫu định dạng JSON / CSV'),
                            onTap: () => showDialog<void>(
                              context: context,
                              builder: (_) => const ImportGuideDialog(),
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(
                              Icons.backup_outlined,
                              color: palette.success,
                            ),
                            title: const Text(
                              'Xuất file sao lưu tiến độ (JSON)',
                            ),
                            subtitle: const Text(
                              'Lưu câu tự thêm, yêu thích, lịch sử SRS & Streak.',
                            ),
                            onTap: _exportBackup,
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(
                              Icons.restore_rounded,
                              color: palette.info,
                            ),
                            title: const Text('Khôi phục từ file sao lưu JSON'),
                            onTap: _restoreBackup,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Liên kết Holy Bible & mẹo giọng đọc
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(
                              Icons.headphones_rounded,
                              color: palette.accent,
                            ),
                            title: const Text(
                              'Kho âm thanh VIE2010 trên Holy Bible',
                            ),
                            subtitle: const Text(
                              'Mở trực tiếp bản thu âm chuẩn YouVersion / Holy Bible (VIE2010).',
                            ),
                            trailing: const Icon(Icons.open_in_new_rounded),
                            onTap: () => launchUrl(
                              YouVersionLinks.audioCatalogUri(),
                              mode: LaunchMode.externalApplication,
                            ),
                          ),
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              'Mẹo giọng đọc tự nhiên trên iPhone/iPad (cho chế độ Đọc offline): vào Cài đặt → Trợ năng → Nội dung được đọc → Giọng nói → Tiếng Việt → tải giọng Linh (Nâng cao). '
                              'Để phát trực tiếp audio của YouVersion bên trong app, cần API App Key và giấy phép bản quyền VIE2010 từ YouVersion Platform.',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.45,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Bản quyền & thông tin
                    Card(
                      color: palette.surfaceMuted,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ghi Lòng — Kinh Thánh 2010 (RVV11)',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Bộ câu gốc khởi đầu trích từ Kinh Thánh Tiếng Việt Bản Truyền Thống Hiệu Đính 2010 (RVV11 / VIE2010). Bản quyền văn bản Kinh Thánh thuộc về Liên Hiệp Thánh Kinh Hội (United Bible Societies).',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.45,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_busy)
            Positioned.fill(
              child: Stack(
                children: [
                  const ModalBarrier(
                    dismissible: false,
                    color: Color(0x55000000),
                  ),
                  BlockSemantics(
                    child: Center(
                      child: Semantics(
                        container: true,
                        liveRegion: true,
                        label: 'Đang xử lý dữ liệu',
                        child: const CircularProgressIndicator(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SevenDayBarChart extends StatelessWidget {
  const _SevenDayBarChart({required this.days, required this.palette});

  final List<DayActivity> days;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 110),
        child: Center(
          child: Text(
            'Bắt đầu ôn tập để xem biểu đồ 7 ngày của bạn!',
            style: TextStyle(color: palette.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final maxCount = days.fold<int>(
      1,
      (maxVal, d) => d.count > maxVal ? d.count : maxVal,
    );
    final labelFmt = DateFormat('E', 'vi_VN');

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 132),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final day in days)
            Expanded(
              child: MergeSemantics(
                child: Semantics(
                  label: '${labelFmt.format(day.date)}: ${day.count} lượt ôn',
                  excludeSemantics: true,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        day.count > 0 ? '${day.count}' : '0',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: day.count > 0
                              ? palette.accent
                              : palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 24,
                        height: day.count == 0
                            ? 8
                            : (day.count / maxCount * 78).clamp(14.0, 78.0),
                        decoration: BoxDecoration(
                          color: day.count == 0
                              ? palette.surfaceMuted
                              : palette.accent,
                          borderRadius: BorderRadius.circular(8),
                          border: day.count == 0
                              ? Border.all(color: palette.borderControl)
                              : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        labelFmt.format(day.date),
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

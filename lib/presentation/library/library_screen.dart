import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/vietnamese_text_utils.dart';
import '../../core/widgets/adaptive_two_pane.dart';
import '../../domain/models/memory_verse.dart';
import '../../domain/models/srs_progress.dart';
import '../../domain/models/study_session.dart';
import '../../providers/app_providers.dart';
import '../practice/memorize_screen.dart';
import '../practice/widgets/tts_player_bar.dart';
import 'add_edit_verse_sheet.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String _selectedTopic = 'Tất cả';
  bool _favoritesOnly = false;
  MasteryStatus? _statusFilter;
  String? _selectedVerseId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VerseWithProgress> _filter(List<VerseWithProgress> items) {
    return items.where((item) {
      if (_favoritesOnly && !item.verse.isFavorite) return false;
      if (_selectedTopic != 'Tất cả' && item.verse.topic != _selectedTopic) {
        return false;
      }
      if (_statusFilter != null && item.progress.status != _statusFilter) {
        return false;
      }
      if (_query.isNotEmpty) {
        final haystack =
            '${item.verse.reference} ${item.verse.text} ${item.verse.topic}';
        if (!VietnameseTextUtils.matchesSearch(haystack, _query)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  void _openAddSheet(List<String> topics, {MemoryVerse? existing}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: kAdaptiveSheetConstraints,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          AddEditVerseSheet(existing: existing, availableTopics: topics),
    );
  }

  void _openPractice(
    List<VerseWithProgress> queue,
    int initialIndex, {
    PracticeMode mode = PracticeMode.masking,
  }) {
    ref.read(ttsServiceProvider).stop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MemorizeScreen(
          queue: List<VerseWithProgress>.from(queue),
          initialIndex: initialIndex,
          initialMode: mode,
        ),
      ),
    );
  }

  Widget _buildMasterList({
    required AppPalette palette,
    required List<VerseWithProgress> allVerses,
    required List<VerseWithProgress> filtered,
    required List<String> topics,
    required bool isTwoPane,
    required VerseWithProgress? selectedItem,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Tìm câu gốc (hỗ trợ gõ không dấu)...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Xóa từ khóa tìm kiếm',
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(
                      _favoritesOnly
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 16,
                      color: _favoritesOnly
                          ? palette.error
                          : palette.textSecondary,
                    ),
                    label: const Text('Yêu thích'),
                    selected: _favoritesOnly,
                    onSelected: (v) => setState(() => _favoritesOnly = v),
                  ),
                ),
                for (final status in MasteryStatus.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(status.label),
                      selected: _statusFilter == status,
                      onSelected: (selected) => setState(() {
                        _statusFilter = selected ? status : null;
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(
              children: [
                for (final topic in ['Tất cả', ...topics])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(topic),
                      selected: _selectedTopic == topic,
                      onSelected: (_) => setState(() => _selectedTopic = topic),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Hiển thị ${filtered.length}/${allVerses.length} câu',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => openBibleCatalogBrowser(context),
                child: const Text('Duyệt 66 sách'),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Không tìm thấy câu nào khớp bộ lọc hiện tại.',
                      style: TextStyle(color: palette.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final item = filtered[idx];
                    final isSelected =
                        isTwoPane && selectedItem?.verse.id == item.verse.id;
                    return _VerseCard(
                      item: item,
                      isSelected: isSelected,
                      onTap: () {
                        if (isTwoPane) {
                          if (_selectedVerseId != item.verse.id) {
                            ref.read(ttsServiceProvider).stop();
                            setState(() => _selectedVerseId = item.verse.id);
                          }
                        } else {
                          _openPractice(filtered, idx);
                        }
                      },
                      onFavorite: () => ref
                          .read(versesProvider.notifier)
                          .toggleFavorite(item),
                      onEdit: () => _openAddSheet(topics, existing: item.verse),
                      onDelete: () => _confirmDelete(item),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final versesAsync = ref.watch(versesProvider);
    final topics = ref.watch(topicsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thư viện câu gốc'),
        actions: [
          IconButton(
            tooltip: 'Tra cứu 66 sách Kinh Thánh',
            icon: const Icon(Icons.auto_stories_outlined),
            onPressed: () => openBibleCatalogBrowser(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddSheet(topics),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm câu'),
      ),
      body: versesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi tải thư viện: $e')),
        data: (allVerses) {
          final filtered = _filter(allVerses);
          final selectedIndex = filtered.indexWhere(
            (v) => v.verse.id == _selectedVerseId,
          );
          final resolvedIndex = selectedIndex >= 0
              ? selectedIndex
              : (filtered.isNotEmpty ? 0 : -1);
          final selectedItem = resolvedIndex >= 0
              ? filtered[resolvedIndex]
              : null;

          return AdaptiveTwoPane(
            breakpoint: 820,
            startFlex: 5,
            endFlex: 6,
            fallback: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: _buildMasterList(
                  palette: palette,
                  allVerses: allVerses,
                  filtered: filtered,
                  topics: topics,
                  isTwoPane: false,
                  selectedItem: null,
                ),
              ),
            ),
            startPane: _buildMasterList(
              palette: palette,
              allVerses: allVerses,
              filtered: filtered,
              topics: topics,
              isTwoPane: true,
              selectedItem: selectedItem,
            ),
            endPane: selectedItem == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.menu_book_outlined,
                            size: 52,
                            color: palette.textSecondary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Chọn một câu gốc ở bên trái để xem chi tiết và luyện tập.',
                            style: TextStyle(
                              color: palette.textSecondary,
                              height: 1.45,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : _VerseDetailPane(
                    key: ValueKey('verse_detail_${selectedItem.verse.id}'),
                    item: selectedItem,
                    fontScale: ref.watch(appSettingsProvider).fontScale,
                    onPractice: (mode) =>
                        _openPractice(filtered, resolvedIndex, mode: mode),
                    onFavorite: () => ref
                        .read(versesProvider.notifier)
                        .toggleFavorite(selectedItem),
                    onEdit: () =>
                        _openAddSheet(topics, existing: selectedItem.verse),
                    onDelete: () => _confirmDelete(selectedItem),
                  ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(VerseWithProgress item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa câu gốc?'),
        content: Text(
          'Bạn có chắc muốn xóa "${item.verse.reference}" khỏi danh sách học?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      if (_selectedVerseId == item.verse.id) {
        _selectedVerseId = null;
      }
      await ref.read(versesProvider.notifier).deleteVerse(item.verse.id);
    }
  }
}

class _VerseCard extends StatelessWidget {
  const _VerseCard({
    required this.item,
    required this.onTap,
    required this.onFavorite,
    required this.onEdit,
    required this.onDelete,
    this.isSelected = false,
  });

  final VerseWithProgress item;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (statusFg, statusBg) = switch (item.progress.status) {
      MasteryStatus.newVerse => (palette.info, palette.infoSoft),
      MasteryStatus.learning => (palette.warning, palette.warningSoft),
      MasteryStatus.mastered => (palette.success, palette.successSoft),
    };

    return Semantics(
      selected: isSelected,
      child: Card(
        color: isSelected ? palette.accentSoft : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isSelected ? palette.accent : palette.border,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (isSelected) ...[
                      Icon(
                        Icons.arrow_right_rounded,
                        size: 20,
                        color: palette.accent,
                      ),
                      const SizedBox(width: 2),
                    ],
                    Expanded(
                      child: Text(
                        item.verse.reference,
                        style: TextStyle(
                          color: palette.accent,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        item.progress.status.label,
                        style: TextStyle(
                          color: statusFg,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: item.verse.isFavorite
                          ? 'Bỏ yêu thích'
                          : 'Đánh dấu yêu thích',
                      onPressed: onFavorite,
                      icon: Icon(
                        item.verse.isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 20,
                        color: item.verse.isFavorite
                            ? palette.error
                            : palette.textSecondary,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Tùy chọn câu gốc',
                      onSelected: (value) {
                        if (value == 'edit') onEdit();
                        if (value == 'delete') onDelete();
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),
                        PopupMenuItem(value: 'delete', child: Text('Xóa')),
                      ],
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    item.verse.text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.verse.topic,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VerseDetailPane extends StatelessWidget {
  const _VerseDetailPane({
    super.key,
    required this.item,
    required this.fontScale,
    required this.onPractice,
    required this.onFavorite,
    required this.onEdit,
    required this.onDelete,
  });

  final VerseWithProgress item;
  final double fontScale;
  final ValueChanged<PracticeMode> onPractice;
  final VoidCallback onFavorite;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (statusFg, statusBg) = switch (item.progress.status) {
      MasteryStatus.newVerse => (palette.info, palette.infoSoft),
      MasteryStatus.learning => (palette.warning, palette.warningSoft),
      MasteryStatus.mastered => (palette.success, palette.successSoft),
    };

    final intervalLabel = item.progress.intervalDays <= 1
        ? '1 ngày'
        : '${item.progress.intervalDays} ngày';

    return SingleChildScrollView(
      key: const ValueKey('library_detail_pane'),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.verse.reference,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: palette.accent,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.progress.status.label,
                            style: TextStyle(
                              color: statusFg,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.verse.topic,
                            style: TextStyle(
                              color: palette.accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: item.verse.isFavorite
                    ? 'Bỏ yêu thích'
                    : 'Đánh dấu yêu thích',
                onPressed: onFavorite,
                icon: Icon(
                  item.verse.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: item.verse.isFavorite
                      ? palette.error
                      : palette.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Chỉnh sửa câu gốc',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Xóa câu gốc',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '“${item.verse.text}”',
                    style: TextStyle(
                      fontSize: 20 * fontScale,
                      height: 1.55,
                      fontWeight: FontWeight.w500,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Bản Truyền Thống Hiệu Đính 2010 (RVV11)',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          TtsPlayerBar(verse: item.verse, compact: true),
          const SizedBox(height: 18),
          Text(
            'Luyện tập ngay câu này',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () => onPractice(PracticeMode.masking),
                icon: const Icon(Icons.visibility_off_rounded, size: 18),
                label: const Text('Ẩn chữ'),
              ),
              OutlinedButton.icon(
                onPressed: () => onPractice(PracticeMode.firstLetter),
                icon: const Icon(Icons.keyboard_rounded, size: 18),
                label: const Text('Gõ chữ đầu'),
              ),
              OutlinedButton.icon(
                onPressed: () => onPractice(PracticeMode.fillBlank),
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text('Điền từ'),
              ),
              OutlinedButton.icon(
                onPressed: () => onPractice(PracticeMode.scramble),
                icon: const Icon(Icons.view_module_rounded, size: 18),
                label: const Text('Ghép cụm'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Card(
            color: palette.surfaceMuted,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: _SrsMetaCell(
                      label: 'Lượt ôn',
                      value: '${item.progress.totalReviews}',
                    ),
                  ),
                  Expanded(
                    child: _SrsMetaCell(
                      label: 'Chu kỳ SRS',
                      value: intervalLabel,
                    ),
                  ),
                  Expanded(
                    child: _SrsMetaCell(
                      label: 'Độ dễ',
                      value: item.progress.easeFactor.toStringAsFixed(2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SrsMetaCell extends StatelessWidget {
  const _SrsMetaCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return MergeSemantics(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

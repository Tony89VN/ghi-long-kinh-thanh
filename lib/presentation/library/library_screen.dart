import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/vietnamese_text_utils.dart';
import '../../domain/models/memory_verse.dart';
import '../../domain/models/srs_progress.dart';
import '../../providers/app_providers.dart';
import '../practice/memorize_screen.dart';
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          AddEditVerseSheet(existing: existing, availableTopics: topics),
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

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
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
                              onSelected: (v) =>
                                  setState(() => _favoritesOnly = v),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
                      child: Row(
                        children: [
                          for (final topic in ['Tất cả', ...topics])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(topic),
                                selected: _selectedTopic == topic,
                                onSelected: (_) =>
                                    setState(() => _selectedTopic = topic),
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
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final item = filtered[idx];
                              return _VerseCard(
                                item: item,
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => MemorizeScreen(
                                        queue: List<VerseWithProgress>.from(
                                          filtered,
                                        ),
                                        initialIndex: idx,
                                      ),
                                    ),
                                  );
                                },
                                onFavorite: () => ref
                                    .read(versesProvider.notifier)
                                    .toggleFavorite(item),
                                onEdit: () =>
                                    _openAddSheet(topics, existing: item.verse),
                                onDelete: () => _confirmDelete(item),
                              );
                            },
                          ),
                  ),
                ],
              ),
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
  });

  final VerseWithProgress item;
  final VoidCallback onTap;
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

    return Card(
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
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/adaptive_two_pane.dart';
import '../../domain/models/bible_book.dart';
import '../../domain/models/catalog_verse.dart';
import '../../domain/models/memory_verse.dart';
import '../../providers/app_providers.dart';

class BibleCatalogBrowserScreen extends ConsumerStatefulWidget {
  const BibleCatalogBrowserScreen({super.key});

  @override
  ConsumerState<BibleCatalogBrowserScreen> createState() =>
      _BibleCatalogBrowserScreenState();
}

class _BibleCatalogBrowserScreenState
    extends ConsumerState<BibleCatalogBrowserScreen> {
  static const double _twoPaneBreakpoint = 800;

  BibleBook? _selectedBook;
  int? _selectedChapter;
  List<int> _chapters = [];
  List<CatalogVerse> _chapterVerses = [];
  final Set<int> _pickedVerses = {};
  bool _loadingChapter = false;

  Future<void> _selectBook(BibleBook book) async {
    final repo = ref.read(catalogRepositoryProvider);
    final chapters = await repo.getChaptersForBook(book.code);
    if (!mounted) return;
    setState(() {
      _selectedBook = book;
      _chapters = chapters;
      _selectedChapter = chapters.isNotEmpty ? chapters.first : null;
      _chapterVerses = [];
      _pickedVerses.clear();
    });
    if (chapters.isNotEmpty) {
      await _loadChapter(book.code, chapters.first);
    }
  }

  Future<void> _loadChapter(String bookCode, int chapter) async {
    setState(() {
      _loadingChapter = true;
      _selectedChapter = chapter;
      _pickedVerses.clear();
    });
    final verses = await ref
        .read(catalogRepositoryProvider)
        .getVerses(bookCode, chapter);
    if (!mounted) return;
    setState(() {
      _chapterVerses = verses;
      _loadingChapter = false;
    });
  }

  Future<void> _addPickedToLibrary() async {
    final book = _selectedBook;
    final chapter = _selectedChapter;
    if (book == null || chapter == null || _pickedVerses.isEmpty) return;

    final sortedNums = _pickedVerses.toList()..sort();
    final selectedItems = _chapterVerses
        .where((v) => sortedNums.contains(v.verse))
        .toList();
    if (selectedItems.isEmpty) return;

    final verseLabel = sortedNums.length == 1
        ? '${sortedNums.first}'
        : '${sortedNums.first}-${sortedNums.last}';
    final combinedText = selectedItems.map((e) => e.text).join(' ');

    final memoryVerse = MemoryVerse(
      id: 'catalog_${book.code.toLowerCase()}_${chapter}_${verseLabel.replaceAll('-', '_')}_${DateTime.now().millisecondsSinceEpoch}',
      bookCode: book.code,
      bookName: book.name,
      chapter: chapter,
      verse: verseLabel,
      text: combinedText,
      topic: 'Từ kho 66 sách',
      testament: book.testament,
      isCustom: true,
      createdAt: DateTime.now(),
    );

    await ref.read(versesProvider.notifier).saveVerse(memoryVerse);
    if (!mounted) return;
    setState(() => _pickedVerses.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã thêm "${memoryVerse.reference}" vào danh sách học thuộc!',
        ),
      ),
    );
  }

  Widget _buildBooksList({
    required AppPalette palette,
    required AsyncValue<List<BibleBook>> booksAsync,
    required int totalCount,
    required BibleBook? selectedBook,
  }) {
    return booksAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Lỗi: $e')),
      data: (books) {
        final ot = books.where((b) => b.testament == Testament.ot).toList();
        final nt = books.where((b) => b.testament == Testament.nt).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
          children: [
            Text(
              'Đã nhập $totalCount câu offline. Chọn sách để xem từng chương:',
              style: TextStyle(color: palette.textSecondary),
            ),
            const SizedBox(height: 14),
            _BookSection(
              title: 'Cựu Ước (39 sách)',
              books: ot,
              selectedBookCode: selectedBook?.code,
              onTap: _selectBook,
            ),
            const SizedBox(height: 18),
            _BookSection(
              title: 'Tân Ước (27 sách)',
              books: nt,
              selectedBookCode: selectedBook?.code,
              onTap: _selectBook,
            ),
          ],
        );
      },
    );
  }

  Widget _buildChapterPane(AppPalette palette) {
    final book = _selectedBook;
    if (book == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.auto_stories_outlined,
                size: 52,
                color: palette.textSecondary,
              ),
              const SizedBox(height: 12),
              Text(
                'Chọn một sách ở bên trái để xem danh sách chương và câu.',
                style: TextStyle(color: palette.textSecondary, height: 1.45),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (_chapters.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'File đã nhập chưa có dữ liệu cho sách "${book.name}".',
            style: TextStyle(color: palette.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      key: const ValueKey('catalog_chapter_pane'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                for (final ch in _chapters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Semantics(
                      button: true,
                      selected: ch == _selectedChapter,
                      excludeSemantics: true,
                      label: 'Chương $ch',
                      child: ChoiceChip(
                        label: Text('Ch. $ch'),
                        selected: ch == _selectedChapter,
                        onSelected: (_) => _loadChapter(book.code, ch),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _loadingChapter
              ? const Center(child: CircularProgressIndicator())
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                  itemCount: _chapterVerses.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final v = _chapterVerses[idx];
                    final selected = _pickedVerses.contains(v.verse);
                    return Semantics(
                      button: true,
                      selected: selected,
                      child: Card(
                        color: selected ? palette.accentSoft : palette.surface,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            setState(() {
                              if (selected) {
                                _pickedVerses.remove(v.verse);
                              } else {
                                _pickedVerses.add(v.verse);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 4,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? palette.accent
                                          : palette.surfaceMuted,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: selected
                                        ? Icon(
                                            Icons.check_rounded,
                                            size: 18,
                                            color: palette.onAccent,
                                          )
                                        : Text(
                                            '${v.verse}',
                                            style: TextStyle(
                                              color: palette.textPrimary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    v.text,
                                    style: TextStyle(
                                      fontSize: 16,
                                      height: 1.45,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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
    final countAsync = ref.watch(catalogVerseCountProvider);
    final booksAsync = ref.watch(booksProvider);
    final isTwoPane =
        MediaQuery.sizeOf(context).width >= _twoPaneBreakpoint ||
        hasVerticalHinge(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedBook == null
              ? 'Tra cứu 66 sách Kinh Thánh'
              : _selectedBook!.name,
        ),
        leading: (!isTwoPane && _selectedBook != null)
            ? IconButton(
                tooltip: 'Quay lại danh sách sách',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => setState(() {
                  _selectedBook = null;
                  _chapters = [];
                  _chapterVerses = [];
                  _pickedVerses.clear();
                }),
              )
            : null,
      ),
      floatingActionButton: _pickedVerses.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _addPickedToLibrary,
              icon: const Icon(Icons.bookmark_add_rounded),
              label: Text('Thêm ${_pickedVerses.length} câu'),
            )
          : null,
      body: countAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi: $e')),
        data: (totalCount) {
          if (totalCount == 0) {
            return AdaptiveSinglePane(
              maxWidth: 640,
              alignment: Alignment.center,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.library_books_outlined,
                        size: 64,
                        color: palette.accent,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Chưa nhập file Kinh Thánh 66 sách',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Vào tab "Thống kê → Nhập Kinh Thánh 66 sách (JSON/CSV)" để nạp dữ liệu RVV11 2010 của bạn vào máy và tra cứu hoàn toàn offline.',
                        style: TextStyle(
                          color: palette.textSecondary,
                          height: 1.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          ref.read(selectedTabProvider.notifier).select(3);
                        },
                        icon: const Icon(Icons.upload_file_rounded),
                        label: const Text('Đi tới Nhập dữ liệu'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return AdaptiveTwoPane(
            breakpoint: _twoPaneBreakpoint,
            startFlex: 5,
            endFlex: 6,
            fallback: AdaptiveSinglePane(
              maxWidth: 860,
              child: _selectedBook == null
                  ? _buildBooksList(
                      palette: palette,
                      booksAsync: booksAsync,
                      totalCount: totalCount,
                      selectedBook: null,
                    )
                  : _buildChapterPane(palette),
            ),
            startPane: _buildBooksList(
              palette: palette,
              booksAsync: booksAsync,
              totalCount: totalCount,
              selectedBook: _selectedBook,
            ),
            endPane: _buildChapterPane(palette),
          );
        },
      ),
    );
  }
}

class _BookSection extends StatelessWidget {
  const _BookSection({
    required this.title,
    required this.books,
    required this.onTap,
    this.selectedBookCode,
  });

  final String title;
  final List<BibleBook> books;
  final String? selectedBookCode;
  final ValueChanged<BibleBook> onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700, color: palette.accent),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final book in books)
              ChoiceChip(
                label: Text(book.name),
                selected: book.code == selectedBookCode,
                onSelected: (_) => onTap(book),
              ),
          ],
        ),
      ],
    );
  }
}

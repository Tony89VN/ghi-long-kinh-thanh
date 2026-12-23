import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/models/bible_book.dart';
import '../../domain/models/memory_verse.dart';
import '../../providers/app_providers.dart';
import 'bible_catalog_browser_screen.dart';

class AddEditVerseSheet extends ConsumerStatefulWidget {
  const AddEditVerseSheet({
    super.key,
    this.existing,
    this.availableTopics = const [],
  });

  final MemoryVerse? existing;
  final List<String> availableTopics;

  @override
  ConsumerState<AddEditVerseSheet> createState() => _AddEditVerseSheetState();
}

class _AddEditVerseSheetState extends ConsumerState<AddEditVerseSheet> {
  final _formKey = GlobalKey<FormState>();
  String? _selectedBookCode;
  late final TextEditingController _chapterController;
  late final TextEditingController _verseController;
  late final TextEditingController _textController;
  late final TextEditingController _topicController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _selectedBookCode = e?.bookCode ?? 'JHN';
    _chapterController =
        TextEditingController(text: e != null ? '${e.chapter}' : '');
    _verseController = TextEditingController(text: e?.verse ?? '');
    _textController = TextEditingController(text: e?.text ?? '');
    _topicController = TextEditingController(
      text: e?.topic ??
          (widget.availableTopics.isNotEmpty
              ? widget.availableTopics.first
              : 'Câu gốc tự thêm'),
    );
    _notesController = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _chapterController.dispose();
    _verseController.dispose();
    _textController.dispose();
    _topicController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save(List<BibleBook> books) async {
    if (!_formKey.currentState!.validate()) return;
    final book = books.firstWhere(
      (b) => b.code == _selectedBookCode,
      orElse: () => books.first,
    );
    final chapter = int.parse(_chapterController.text.trim());
    final verseStr = _verseController.text.trim();
    final text = _textController.text.trim();
    final topic = _topicController.text.trim().isEmpty
        ? 'Câu gốc tự thêm'
        : _topicController.text.trim();
    final notes = _notesController.text.trim();

    final id = widget.existing?.id ??
        'custom_${book.code.toLowerCase()}_${chapter}_${verseStr.replaceAll(RegExp(r'[^0-9a-zA-Z]'), '_')}_${DateTime.now().millisecondsSinceEpoch}';

    final verse = MemoryVerse(
      id: id,
      bookCode: book.code,
      bookName: book.name,
      chapter: chapter,
      verse: verseStr,
      text: text,
      topic: topic,
      testament: book.testament,
      isCustom: widget.existing?.isCustom ?? true,
      isFavorite: widget.existing?.isFavorite ?? false,
      notes: notes.isEmpty ? null : notes,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
    );

    await ref.read(versesProvider.notifier).saveVerse(verse);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final booksAsync = ref.watch(booksProvider);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: booksAsync.when(
          loading: () => const SizedBox(
            height: 200,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text('Lỗi tải danh mục sách: $e'),
          data: (books) {
            final selectedBook = books.any((b) => b.code == _selectedBookCode)
                ? _selectedBookCode
                : books.first.code;

            return SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: palette.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      widget.existing == null
                          ? 'Thêm câu gốc mới'
                          : 'Chỉnh sửa câu gốc',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: selectedBook,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Sách (66 sách Kinh Thánh)',
                      ),
                      items: [
                        for (final b in books)
                          DropdownMenuItem(
                            value: b.code,
                            child: Text(
                              '${b.order}. ${b.name} (${b.testament.label})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _selectedBookCode = v),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _chapterController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Chương / Thi Thiên',
                              hintText: 'VD: 3',
                            ),
                            validator: (v) {
                              final n = int.tryParse(v?.trim() ?? '');
                              if (n == null || n < 1) {
                                return 'Nhập số >= 1';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _verseController,
                            decoration: const InputDecoration(
                              labelText: 'Câu',
                              hintText: 'VD: 16 hoặc 5-6',
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Nhập số câu'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _textController,
                      minLines: 3,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        labelText: 'Nội dung (bản Hiệu đính 2010)',
                        hintText: 'Nhập hoặc dán nguyên văn câu Kinh Thánh...',
                      ),
                      validator: (v) => (v == null || v.trim().length < 5)
                          ? 'Vui lòng nhập nội dung câu Kinh Thánh'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _topicController,
                      decoration: const InputDecoration(
                        labelText: 'Chủ đề',
                      ),
                    ),
                    if (widget.availableTopics.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final t in widget.availableTopics.take(6))
                            ActionChip(
                              label: Text(
                                t,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onPressed: () =>
                                  setState(() => _topicController.text = t),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú suy ngẫm (không bắt buộc)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Hủy'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _save(books),
                            icon: const Icon(Icons.save_rounded),
                            label: const Text('Lưu câu gốc'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Tiện ích mở màn hình tra cứu 66 sách từ thư viện.
void openBibleCatalogBrowser(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const BibleCatalogBrowserScreen(),
    ),
  );
}

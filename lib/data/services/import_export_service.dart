import 'dart:convert';

import 'package:csv/csv.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/catalog_verse.dart';
import '../../domain/models/memory_verse.dart';
import '../../domain/models/srs_progress.dart';
import '../../domain/models/study_session.dart';
import '../repositories/catalog_store.dart';

class ImportResult {
  const ImportResult({
    required this.importedVerses,
    required this.skippedRows,
    required this.bookCount,
    required this.unknownBooks,
  });

  final int importedVerses;
  final int skippedRows;
  final int bookCount;
  final List<String> unknownBooks;
}

class BackupPayload {
  const BackupPayload({
    required this.verses,
    required this.progresses,
    required this.sessions,
    required this.settings,
    required this.exportedAt,
  });

  final List<MemoryVerse> verses;
  final List<SrsProgress> progresses;
  final List<StudySession> sessions;
  final AppSettings? settings;
  final DateTime exportedAt;
}

class ImportExportService {
  ImportExportService(this._catalogRepo);

  final CatalogStore _catalogRepo;

  /// Phân tích dữ liệu JSON trọn bộ 66 sách.
  /// Hỗ trợ 2 cấu trúc phổ biến:
  /// 1. Mảng phẳng: `[{"book":"Giăng","chapter":3,"verse":16,"text":"..."}]`
  /// 2. Dạng cây: `{"books":[{"book":"Giăng","chapters":[{"chapter":3,"verses":[{"verse":16,"text":"..."}]}]}]}`
  Future<ImportResult> importCatalogFromJsonString(
    String rawJson, {
    String? booksJsonOverride,
  }) async {
    final decoded = jsonDecode(rawJson);
    final entries = <({String book, int chapter, int verse, String text})>[];

    if (decoded is List) {
      for (final row in decoded) {
        if (row is! Map) continue;
        final book = (row['book'] ?? row['bookCode'] ?? row['book_code'] ?? row['name'] ?? '').toString();
        final chapter = int.tryParse((row['chapter'] ?? '').toString());
        final verse = int.tryParse((row['verse'] ?? '').toString());
        final text = (row['text'] ?? '').toString().trim();
        if (book.isNotEmpty && chapter != null && verse != null && text.isNotEmpty) {
          entries.add((book: book, chapter: chapter, verse: verse, text: text));
        }
      }
    } else if (decoded is Map && decoded['books'] is List) {
      for (final b in decoded['books'] as List) {
        if (b is! Map) continue;
        final book = (b['code'] ?? b['book'] ?? b['name'] ?? '').toString();
        final chapters = b['chapters'];
        if (chapters is List) {
          for (final ch in chapters) {
            if (ch is! Map) continue;
            final chapterNum = int.tryParse((ch['chapter'] ?? '').toString());
            final verses = ch['verses'];
            if (chapterNum == null || verses is! List) continue;
            for (final v in verses) {
              if (v is! Map) continue;
              final verseNum = int.tryParse((v['verse'] ?? '').toString());
              final text = (v['text'] ?? '').toString().trim();
              if (verseNum != null && text.isNotEmpty) {
                entries.add((book: book, chapter: chapterNum, verse: verseNum, text: text));
              }
            }
          }
        }
      }
    } else {
      throw const FormatException(
        'Định dạng JSON chưa đúng. Vui lòng dùng mảng [{"book","chapter","verse","text"}] hoặc {"books":[...]}.',
      );
    }

    return _persistCatalogEntries(entries, booksJsonOverride: booksJsonOverride);
  }

  /// Phân tích file CSV định dạng `book,chapter,verse,text` (có hoặc không có dòng tiêu đề).
  Future<ImportResult> importCatalogFromCsvString(
    String rawCsv, {
    String? booksJsonOverride,
  }) async {
    final rows = csv.decode(rawCsv);
    final entries = <({String book, int chapter, int verse, String text})>[];
    var skipped = 0;

    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.length < 4) {
        skipped++;
        continue;
      }
      final col0 = row[0].toString().trim();
      final col1 = row[1].toString().trim();
      final col2 = row[2].toString().trim();
      final col3 = row.sublist(3).map((e) => e.toString()).join(',').trim();

      final chapter = int.tryParse(col1);
      final verse = int.tryParse(col2);
      if (i == 0 && (chapter == null || verse == null)) {
        // Bỏ qua dòng tiêu đề (header)
        continue;
      }
      if (col0.isEmpty || chapter == null || verse == null || col3.isEmpty) {
        skipped++;
        continue;
      }
      entries.add((book: col0, chapter: chapter, verse: verse, text: col3));
    }

    final result = await _persistCatalogEntries(
      entries,
      booksJsonOverride: booksJsonOverride,
    );
    return ImportResult(
      importedVerses: result.importedVerses,
      skippedRows: result.skippedRows + skipped,
      bookCount: result.bookCount,
      unknownBooks: result.unknownBooks,
    );
  }

  Future<ImportResult> _persistCatalogEntries(
    List<({String book, int chapter, int verse, String text})> entries, {
    String? booksJsonOverride,
  }) async {
    final mapped = <CatalogVerse>[];
    final seenBooks = <String>{};
    final unknownBooks = <String>{};
    var skipped = 0;

    for (final entry in entries) {
      final book = await _catalogRepo.resolveBook(
        entry.book,
        booksJsonOverride: booksJsonOverride,
      );
      if (book == null) {
        skipped++;
        unknownBooks.add(entry.book);
        continue;
      }
      seenBooks.add(book.code);
      mapped.add(
        CatalogVerse(
          bookCode: book.code,
          chapter: entry.chapter,
          verse: entry.verse,
          text: entry.text,
        ),
      );
    }

    if (mapped.isNotEmpty) {
      await _catalogRepo.replaceCatalog(mapped);
    }

    return ImportResult(
      importedVerses: mapped.length,
      skippedRows: skipped,
      bookCount: seenBooks.length,
      unknownBooks: unknownBooks.toList()..sort(),
    );
  }

  /// Tạo chuỗi JSON sao lưu toàn bộ câu gốc, tiến độ SRS, lịch sử học & cài đặt.
  String buildBackupJson({
    required List<MemoryVerse> verses,
    required List<SrsProgress> progresses,
    required List<StudySession> sessions,
    required AppSettings settings,
    DateTime? now,
  }) {
    final payload = {
      'app': 'ghi_long_kinh_thanh',
      'version': 1,
      'translation': 'RVV11-2010',
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      'settings': settings.toJson(),
      'verses': verses.map((v) => v.toBackupJson()).toList(),
      'srsProgress': progresses.map((p) => p.toBackupJson()).toList(),
      'studySessions': sessions.map((s) => s.toBackupJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  BackupPayload parseBackupJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic> ||
        decoded['app'] != 'ghi_long_kinh_thanh' ||
        decoded['verses'] is! List) {
      throw const FormatException(
        'File sao lưu không hợp lệ hoặc không thuộc ứng dụng Ghi Lòng.',
      );
    }

    final verses = (decoded['verses'] as List)
        .whereType<Map<String, dynamic>>()
        .map(MemoryVerse.fromBackupJson)
        .toList();

    final progresses = (decoded['srsProgress'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(SrsProgress.fromBackupJson)
        .toList();

    final sessions = (decoded['studySessions'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(StudySession.fromBackupJson)
        .toList();

    final settingsJson = decoded['settings'];
    final settings = settingsJson is Map<String, dynamic>
        ? AppSettings.fromJson(settingsJson)
        : null;

    return BackupPayload(
      verses: verses,
      progresses: progresses,
      sessions: sessions,
      settings: settings,
      exportedAt: DateTime.tryParse(decoded['exportedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  String buildBackupFileName({DateTime? now}) {
    final dt = now ?? DateTime.now();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return 'ghi_long_backup_$y$m$d.json';
  }
}

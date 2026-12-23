import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/utils/vietnamese_text_utils.dart';
import '../../domain/models/bible_book.dart';
import '../../domain/models/catalog_verse.dart';
import 'catalog_store.dart';

class CatalogRepository implements CatalogStore {
  CatalogRepository(this._db);

  final Database _db;
  List<BibleBook>? _booksCache;
  Map<String, BibleBook>? _codeLookupCache;
  Map<String, BibleBook>? _exactLookupCache;
  Map<String, BibleBook>? _bookLookupCache;

  @override
  Future<List<BibleBook>> loadBooks({String? booksJsonOverride}) async {
    if (_booksCache != null) return _booksCache!;
    final jsonString = booksJsonOverride ??
        await rootBundle.loadString('assets/data/books_66_vi.json');
    final decoded = jsonDecode(jsonString) as List<dynamic>;
    _booksCache = decoded
        .map((e) => BibleBook.fromJson(e as Map<String, dynamic>))
        .toList();
    _codeLookupCache = null;
    _exactLookupCache = null;
    _bookLookupCache = null;
    return _booksCache!;
  }

  @override
  Future<BibleBook?> resolveBook(
    String rawNameOrCode, {
    String? booksJsonOverride,
  }) async {
    if (_codeLookupCache == null ||
        _exactLookupCache == null ||
        _bookLookupCache == null) {
      final books = await loadBooks(booksJsonOverride: booksJsonOverride);
      final codeMap = <String, BibleBook>{};
      final exactMap = <String, BibleBook>{};
      final normalizedMap = <String, BibleBook>{};
      for (final book in books) {
        codeMap[book.code.toLowerCase()] = book;
        final names = [book.name, book.shortName, ...book.aliases];
        for (final entry in names) {
          exactMap[entry.trim().toLowerCase()] = book;
          normalizedMap[VietnameseTextUtils.normalizeBookKey(entry)] = book;
        }
      }
      _codeLookupCache = codeMap;
      _exactLookupCache = exactMap;
      _bookLookupCache = normalizedMap;
    }

    final trimmed = rawNameOrCode.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    final byCode = _codeLookupCache![lower];
    if (byCode != null) return byCode;
    final byExact = _exactLookupCache![lower];
    if (byExact != null) return byExact;
    return _bookLookupCache![VietnameseTextUtils.normalizeBookKey(trimmed)];
  }

  @override
  Future<int> getCatalogVerseCount() async {
    final result =
        await _db.rawQuery('SELECT COUNT(*) AS cnt FROM bible_catalog');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  @override
  Future<List<int>> getChaptersForBook(String bookCode) async {
    final rows = await _db.rawQuery(
      'SELECT DISTINCT chapter FROM bible_catalog WHERE book_code = ? ORDER BY chapter ASC',
      [bookCode],
    );
    return rows.map((r) => (r['chapter'] as num).toInt()).toList();
  }

  @override
  Future<List<CatalogVerse>> getVerses(String bookCode, int chapter) async {
    final rows = await _db.query(
      'bible_catalog',
      where: 'book_code = ? AND chapter = ?',
      whereArgs: [bookCode, chapter],
      orderBy: 'verse ASC',
    );
    return rows.map(CatalogVerse.fromDb).toList();
  }

  @override
  Future<int> getBookVerseCount(String bookCode) async {
    final result = await _db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM bible_catalog WHERE book_code = ?',
      [bookCode],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  @override
  Future<void> replaceCatalog(List<CatalogVerse> verses) async {
    await _db.transaction((txn) async {
      await txn.delete('bible_catalog');
      const chunkSize = 500;
      for (int i = 0; i < verses.length; i += chunkSize) {
        final end =
            (i + chunkSize < verses.length) ? i + chunkSize : verses.length;
        final batch = txn.batch();
        for (int j = i; j < end; j++) {
          batch.insert(
            'bible_catalog',
            verses[j].toDb(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      }
    });
  }
}

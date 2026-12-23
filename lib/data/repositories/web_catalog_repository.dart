import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/vietnamese_text_utils.dart';
import '../../domain/models/bible_book.dart';
import '../../domain/models/catalog_verse.dart';
import 'catalog_store.dart';

/// Lưu trữ kho 66 sách trên Web/PWA (trong bộ nhớ + SharedPreferences nếu nhỏ gọn).
class WebCatalogRepository implements CatalogStore {
  WebCatalogRepository(this._prefs);

  static const _catalogKey = 'ghi_long_web_catalog_v1';
  static const _maxLocalStorageChars = 2 * 1024 * 1024; // ~2MB an toàn cho Safari

  final SharedPreferences _prefs;
  List<BibleBook>? _booksCache;
  Map<String, BibleBook>? _bookLookupCache;
  List<CatalogVerse>? _memoryCatalog;

  List<CatalogVerse> _readCatalog() {
    if (_memoryCatalog != null) return _memoryCatalog!;
    final raw = _prefs.getString(_catalogKey);
    if (raw == null || raw.isEmpty) {
      _memoryCatalog = [];
      return _memoryCatalog!;
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      _memoryCatalog = list
          .whereType<Map<String, dynamic>>()
          .map(CatalogVerse.fromDb)
          .toList();
    } catch (_) {
      _memoryCatalog = [];
    }
    return _memoryCatalog!;
  }

  @override
  Future<List<BibleBook>> loadBooks({String? booksJsonOverride}) async {
    if (_booksCache != null) return _booksCache!;
    final jsonString = booksJsonOverride ??
        await rootBundle.loadString('assets/data/books_66_vi.json');
    final decoded = jsonDecode(jsonString) as List<dynamic>;
    _booksCache = decoded
        .map((e) => BibleBook.fromJson(e as Map<String, dynamic>))
        .toList();
    return _booksCache!;
  }

  @override
  Future<BibleBook?> resolveBook(
    String rawNameOrCode, {
    String? booksJsonOverride,
  }) async {
    if (_bookLookupCache == null) {
      final books = await loadBooks(booksJsonOverride: booksJsonOverride);
      final map = <String, BibleBook>{};
      for (final book in books) {
        map[book.code.toLowerCase()] = book;
        map[VietnameseTextUtils.normalizeBookKey(book.name)] = book;
        map[VietnameseTextUtils.normalizeBookKey(book.shortName)] = book;
        for (final alias in book.aliases) {
          map[VietnameseTextUtils.normalizeBookKey(alias)] = book;
        }
      }
      _bookLookupCache = map;
    }

    final trimmed = rawNameOrCode.trim();
    if (trimmed.isEmpty) return null;
    final byCode = _bookLookupCache![trimmed.toLowerCase()];
    if (byCode != null) return byCode;
    return _bookLookupCache![VietnameseTextUtils.normalizeBookKey(trimmed)];
  }

  @override
  Future<int> getCatalogVerseCount() async => _readCatalog().length;

  @override
  Future<List<int>> getChaptersForBook(String bookCode) async {
    final chapters = _readCatalog()
        .where((v) => v.bookCode == bookCode)
        .map((v) => v.chapter)
        .toSet()
        .toList()
      ..sort();
    return chapters;
  }

  @override
  Future<List<CatalogVerse>> getVerses(String bookCode, int chapter) async {
    final verses = _readCatalog()
        .where((v) => v.bookCode == bookCode && v.chapter == chapter)
        .toList()
      ..sort((a, b) => a.verse.compareTo(b.verse));
    return verses;
  }

  @override
  Future<int> getBookVerseCount(String bookCode) async {
    return _readCatalog().where((v) => v.bookCode == bookCode).length;
  }

  @override
  Future<void> replaceCatalog(List<CatalogVerse> verses) async {
    _memoryCatalog = List<CatalogVerse>.from(verses);
    final encoded = jsonEncode(verses.map((v) => v.toDb()).toList());
    // Safari giới hạn localStorage ~5MB: chỉ lưu bền nếu vừa ngưỡng, nếu lớn hơn vẫn dùng tốt trong phiên.
    if (encoded.length <= _maxLocalStorageChars) {
      await _prefs.setString(_catalogKey, encoded);
    }
  }
}

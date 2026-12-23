import '../../domain/models/bible_book.dart';
import '../../domain/models/catalog_verse.dart';

abstract class CatalogStore {
  Future<List<BibleBook>> loadBooks({String? booksJsonOverride});
  Future<BibleBook?> resolveBook(
    String rawNameOrCode, {
    String? booksJsonOverride,
  });
  Future<int> getCatalogVerseCount();
  Future<List<int>> getChaptersForBook(String bookCode);
  Future<List<CatalogVerse>> getVerses(String bookCode, int chapter);
  Future<int> getBookVerseCount(String bookCode);
  Future<void> replaceCatalog(List<CatalogVerse> verses);
}

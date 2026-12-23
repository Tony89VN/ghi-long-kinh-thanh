import 'package:shared_preferences/shared_preferences.dart';

import '../repositories/catalog_store.dart';
import '../repositories/verse_store.dart';
import '../repositories/web_catalog_repository.dart';
import '../repositories/web_verse_repository.dart';

Future<({VerseStore verseStore, CatalogStore catalogStore})>
    createStores(SharedPreferences prefs) async {
  return (
    verseStore: WebVerseRepository(prefs),
    catalogStore: WebCatalogRepository(prefs),
  );
}

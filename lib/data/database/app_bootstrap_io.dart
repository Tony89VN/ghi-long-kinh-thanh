import 'package:shared_preferences/shared_preferences.dart';

import '../repositories/catalog_repository.dart';
import '../repositories/catalog_store.dart';
import '../repositories/verse_repository.dart';
import '../repositories/verse_store.dart';
import 'app_database.dart';

Future<({VerseStore verseStore, CatalogStore catalogStore})>
    createStores(SharedPreferences prefs) async {
  final db = await AppDatabase.open();
  return (
    verseStore: VerseRepository(db),
    catalogStore: CatalogRepository(db),
  );
}

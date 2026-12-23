import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghi_long_kinh_thanh/data/database/app_database.dart';
import 'package:ghi_long_kinh_thanh/data/repositories/catalog_repository.dart';
import 'package:ghi_long_kinh_thanh/data/repositories/verse_repository.dart';
import 'package:ghi_long_kinh_thanh/data/services/import_export_service.dart';
import 'package:ghi_long_kinh_thanh/domain/engines/srs_sm2_engine.dart';
import 'package:ghi_long_kinh_thanh/domain/models/app_settings.dart';
import 'package:ghi_long_kinh_thanh/domain/models/bible_book.dart';
import 'package:ghi_long_kinh_thanh/domain/models/memory_verse.dart';
import 'package:ghi_long_kinh_thanh/domain/models/srs_progress.dart';
import 'package:ghi_long_kinh_thanh/domain/models/study_session.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late String booksJson;
  late String starterJson;

  setUpAll(() async {
    sqfliteFfiInit();
    booksJson = await File('assets/data/books_66_vi.json').readAsString();
    starterJson =
        await File('assets/data/rvv11_starter_verses.json').readAsString();
  });

  test('AppDatabase seeds 66 RVV11 verses and supports CRUD & SRS review',
      () async {
    final db = await AppDatabase.open(
      dbPath: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
      seedJsonOverride: starterJson,
    );
    final repo = VerseRepository(db);

    final seeded = await repo.getAllVersesWithProgress();
    expect(seeded.length, 66);

    // Thêm câu mới
    final customVerse = MemoryVerse(
      id: 'custom_test_1',
      bookCode: 'PSA',
      bookName: 'Thi Thiên',
      chapter: 1,
      verse: '1',
      text: 'Phước cho người chẳng theo mưu kế của kẻ ác.',
      topic: 'Tự thêm',
      testament: Testament.ot,
      isCustom: true,
      createdAt: DateTime.now(),
    );
    await repo.upsertVerse(customVerse);
    final afterAdd = await repo.getAllVersesWithProgress();
    expect(afterAdd.length, 67);

    // Đánh giá SRS
    final target = afterAdd.firstWhere((v) => v.verse.id == 'custom_test_1');
    final next = SrsSm2Engine.review(target.progress, ReviewRating.easy);
    await repo.saveReview(
      updatedProgress: next,
      session: StudySession(
        id: 'sess_1',
        verseId: customVerse.id,
        mode: PracticeMode.firstLetter,
        accuracy: 1.0,
        durationSeconds: 45,
        ratingQuality: ReviewRating.easy.quality,
        completedAt: DateTime.now(),
      ),
    );
    final sessions = await repo.getAllSessions();
    expect(sessions.length, 1);

    await repo.deleteVerse('custom_test_1');
    final afterDelete = await repo.getAllVersesWithProgress();
    expect(afterDelete.length, 66);
    await db.close();
  });

  test('ImportExportService imports JSON/CSV 66-book catalog and roundtrips backup',
      () async {
    final db = await AppDatabase.open(
      dbPath: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
      seedJsonOverride: starterJson,
    );
    final catalogRepo = CatalogRepository(db);
    final verseRepo = VerseRepository(db);
    final service = ImportExportService(catalogRepo);

    // Nhập JSON phẳng
    const sampleJson = '''[
      {"book": "Thi-thiên", "chapter": 23, "verse": 1, "text": "Đức Giê-hô-va là Đấng chăn giữ tôi,"},
      {"book": "JHN", "chapter": 3, "verse": 16, "text": "Vì Đức Chúa Trời yêu thương thế gian"}
    ]''';
    final jsonResult = await service.importCatalogFromJsonString(
      sampleJson,
      booksJsonOverride: booksJson,
    );
    expect(jsonResult.importedVerses, 2);
    expect(jsonResult.bookCount, 2);
    expect(jsonResult.skippedRows, 0);

    final johnVerses = await catalogRepo.getVerses('JHN', 3);
    expect(johnVerses.single.verse, 16);

    // Nhập CSV có header
    const sampleCsv = '''book,chapter,verse,text
Giăng,14,6,"Đức Chúa Jêsus đáp: Ta là đường đi, chân lý và sự sống."
II Ti-mô-thê,3,16,"Cả Kinh Thánh đều được Đức Chúa Trời cảm thúc"
SáchKhôngTồnTại,1,1,"Bỏ qua"''';
    final csvResult = await service.importCatalogFromCsvString(
      sampleCsv,
      booksJsonOverride: booksJson,
    );
    expect(csvResult.importedVerses, 2);
    expect(csvResult.skippedRows, 1);
    expect(csvResult.unknownBooks, contains('SáchKhôngTồnTại'));

    // Xuất và parse lại file sao lưu JSON
    final verses = await verseRepo.getAllVersesRaw();
    final progresses = await verseRepo.getAllProgress();
    final backupStr = service.buildBackupJson(
      verses: verses,
      progresses: progresses,
      sessions: const [],
      settings: const AppSettings(dailyGoal: 5, strictFirstLetter: true),
    );
    final restored = service.parseBackupJson(backupStr);
    expect(restored.verses.length, 66);
    expect(restored.settings?.dailyGoal, 5);
    expect(restored.settings?.strictFirstLetter, isTrue);

    await db.close();
  });
}

import 'dart:convert';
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
      text:
          'Phước cho người nào Chẳng đi theo mưu kế của kẻ ác, Chẳng đứng trong đường tội nhân, Không ngồi chỗ của kẻ nhạo báng.',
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
Giăng,14,6,"Đức Chúa Jêsus đáp: “Ta là đường đi, chân lý và sự sống."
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

  test(
      'AppDatabase migrates v1 to v2 without losing progress, sessions, favorites, notes, custom, or deleted starter verses',
      () async {
    final decoded = jsonDecode(starterJson) as List<dynamic>;
    final starterVerses = decoded
        .map((e) => MemoryVerse.fromSeedJson(e as Map<String, dynamic>))
        .toList();
    final targetSeed =
        starterVerses.firstWhere((v) => v.id == 'rvv11_2co_12_9');
    final deletedSeedId = starterVerses.last.id;
    final originalCreatedAt = DateTime.utc(2025, 1, 15, 6, 0);

    final tempDir = await Directory.systemTemp.createTemp('ghi_long_mig_');
    final dbFile = '${tempDir.path}/ghi_long_v1.db';
    try {
      // Create a genuine v1 database with old starter text and user state.
      final v1Db = await databaseFactoryFfi.openDatabase(
        dbFile,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: (database) async {
            await database.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: (database, version) async {
            await database.execute('''
              CREATE TABLE verses (
                id TEXT PRIMARY KEY,
                book_code TEXT NOT NULL,
                book_name TEXT NOT NULL,
                chapter INTEGER NOT NULL,
                verse TEXT NOT NULL,
                text TEXT NOT NULL,
                topic TEXT NOT NULL,
                testament TEXT NOT NULL,
                is_custom INTEGER NOT NULL DEFAULT 0,
                is_favorite INTEGER NOT NULL DEFAULT 0,
                notes TEXT,
                created_at INTEGER NOT NULL
              )
            ''');
            await database.execute('''
              CREATE TABLE srs_progress (
                verse_id TEXT PRIMARY KEY,
                repetitions INTEGER NOT NULL DEFAULT 0,
                interval_days INTEGER NOT NULL DEFAULT 0,
                ease_factor REAL NOT NULL DEFAULT 2.5,
                next_review_at INTEGER NOT NULL,
                last_review_at INTEGER,
                lapses INTEGER NOT NULL DEFAULT 0,
                total_reviews INTEGER NOT NULL DEFAULT 0,
                status TEXT NOT NULL DEFAULT 'new',
                FOREIGN KEY (verse_id) REFERENCES verses (id) ON DELETE CASCADE
              )
            ''');
            await database.execute('''
              CREATE TABLE study_sessions (
                id TEXT PRIMARY KEY,
                verse_id TEXT NOT NULL,
                mode TEXT NOT NULL,
                accuracy REAL NOT NULL,
                duration_seconds INTEGER NOT NULL,
                rating_quality INTEGER NOT NULL,
                completed_at INTEGER NOT NULL,
                FOREIGN KEY (verse_id) REFERENCES verses (id) ON DELETE CASCADE
              )
            ''');
            await database.execute('''
              CREATE TABLE bible_catalog (
                book_code TEXT NOT NULL,
                chapter INTEGER NOT NULL,
                verse INTEGER NOT NULL,
                text TEXT NOT NULL,
                PRIMARY KEY (book_code, chapter, verse)
              )
            ''');
          },
        ),
      );

      for (final v in starterVerses) {
        if (v.id == deletedSeedId) continue;
        final row = v.id == targetSeed.id
            ? v.copyWith(
                text: 'Nhưng Chúa phán: “Ân điển Ta đủ cho con rồi.”',
                isFavorite: true,
                notes: 'ghi chú',
                createdAt: originalCreatedAt,
              )
            : v;
        await v1Db.insert('verses', row.toDb());
      }

      final customVerse = MemoryVerse(
        id: 'custom_keep_1',
        bookCode: 'PSA',
        bookName: 'Thi Thiên',
        chapter: 1,
        verse: '1',
        text:
            'Phước cho người nào Chẳng đi theo mưu kế của kẻ ác, Chẳng đứng trong đường tội nhân, Không ngồi chỗ của kẻ nhạo báng.',
        topic: 'Tự thêm',
        testament: Testament.ot,
        isCustom: true,
        isFavorite: true,
        notes: 'cá nhân',
        createdAt: DateTime.utc(2025, 2, 1),
      );
      await v1Db.insert('verses', customVerse.toDb());

      final savedProgress = SrsProgress(
        verseId: targetSeed.id,
        repetitions: 3,
        intervalDays: 14,
        easeFactor: 2.7,
        nextReviewAt: DateTime.utc(2026, 12, 31),
        lastReviewAt: DateTime.utc(2026, 12, 17),
        lapses: 1,
        totalReviews: 5,
        status: MasteryStatus.mastered,
      );
      await v1Db.insert('srs_progress', savedProgress.toDb());

      final savedSession = StudySession(
        id: 'sess_mig_1',
        verseId: targetSeed.id,
        mode: PracticeMode.firstLetter,
        accuracy: 0.9,
        durationSeconds: 38,
        ratingQuality: 4,
        completedAt: DateTime.utc(2026, 12, 17, 9, 0),
      );
      await v1Db.insert('study_sessions', savedSession.toDb());
      await v1Db.close();

      // Reopen via AppDatabase to trigger v1 -> v2 upgrade.
      final v2Db = await AppDatabase.open(
        dbPath: dbFile,
        factory: databaseFactoryFfi,
        seedJsonOverride: starterJson,
      );
      final repo = VerseRepository(v2Db);
      final items = await repo.getAllVersesWithProgress();

      expect(await v2Db.getVersion(), 2);
      expect(items.length, starterVerses.length); // -1 deleted, +1 custom
      expect(items.any((e) => e.verse.id == deletedSeedId), isFalse);

      final updated = items.firstWhere((e) => e.verse.id == targetSeed.id);
      expect(updated.verse.text, targetSeed.text);
      expect(updated.verse.isFavorite, isTrue);
      expect(updated.verse.notes, 'ghi chú');
      expect(
        updated.verse.createdAt.millisecondsSinceEpoch,
        originalCreatedAt.millisecondsSinceEpoch,
      );
      expect(updated.verse.isCustom, isFalse);

      expect(updated.progress.repetitions, 3);
      expect(updated.progress.intervalDays, 14);
      expect(updated.progress.easeFactor, 2.7);
      expect(updated.progress.lapses, 1);
      expect(updated.progress.totalReviews, 5);
      expect(updated.progress.status, MasteryStatus.mastered);

      final sessions = await repo.getAllSessions();
      expect(sessions.length, 1);
      expect(sessions.single.id, 'sess_mig_1');
      expect(sessions.single.verseId, targetSeed.id);

      final custom = items.firstWhere((e) => e.verse.id == 'custom_keep_1');
      expect(custom.verse.text, customVerse.text);
      expect(custom.verse.isCustom, isTrue);
      expect(custom.verse.notes, 'cá nhân');
      await v2Db.close();

      // Reopen again to confirm idempotency.
      final reopened = await AppDatabase.open(
        dbPath: dbFile,
        factory: databaseFactoryFfi,
        seedJsonOverride: starterJson,
      );
      final reopenedRepo = VerseRepository(reopened);
      final reopenedItems = await reopenedRepo.getAllVersesWithProgress();
      expect(reopenedItems.length, starterVerses.length);
      expect(
        reopenedItems.firstWhere((e) => e.verse.id == targetSeed.id).verse.text,
        targetSeed.text,
      );
      expect(await reopenedRepo.getAllSessions(), hasLength(1));
      await reopened.close();
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('VerseRepository.upsertVerse updates existing verse without cascading deletes',
      () async {
    final db = await AppDatabase.open(
      dbPath: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
      seedJsonOverride: starterJson,
    );
    final repo = VerseRepository(db);

    final initial = await repo.getAllVersesWithProgress();
    final target = initial.firstWhere((e) => e.verse.id == 'rvv11_jhn_3_16');

    final reviewed = SrsSm2Engine.review(target.progress, ReviewRating.good);
    await repo.saveReview(
      updatedProgress: reviewed,
      session: StudySession(
        id: 'sess_cascade_1',
        verseId: target.verse.id,
        mode: PracticeMode.fillBlank,
        accuracy: 1.0,
        durationSeconds: 25,
        ratingQuality: ReviewRating.good.quality,
        completedAt: DateTime.utc(2026, 12, 23, 8, 0),
      ),
    );

    final edited = target.verse.copyWith(
      notes: 'Đã cập nhật ghi chú',
      isFavorite: true,
    );
    await repo.upsertVerse(edited);

    final after = await repo.getAllVersesWithProgress();
    final updated = after.firstWhere((e) => e.verse.id == 'rvv11_jhn_3_16');
    expect(updated.verse.notes, 'Đã cập nhật ghi chú');
    expect(updated.verse.isFavorite, isTrue);
    expect(updated.progress.repetitions, reviewed.repetitions);
    expect(updated.progress.intervalDays, reviewed.intervalDays);
    expect(updated.progress.totalReviews, reviewed.totalReviews);

    final sessions = await repo.getAllSessions();
    expect(sessions.length, 1);
    expect(sessions.single.id, 'sess_cascade_1');

    await db.close();
  });

  test(
      'CatalogRepository.resolveBook prioritizes USFM codes and preserves diacritics over normalized collisions',
      () async {
    final db = await AppDatabase.open(
      dbPath: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
      seedJsonOverride: starterJson,
    );
    final catalogRepo = CatalogRepository(db);
    final service = ImportExportService(catalogRepo);

    Future<String?> codeFor(String input) async {
      final book =
          await catalogRepo.resolveBook(input, booksJsonOverride: booksJson);
      return book?.code;
    }

    expect(await codeFor('EXO'), 'EXO');
    expect(await codeFor('Exo'), 'EXO');
    expect(await codeFor('exo'), 'EXO');
    expect(await codeFor('Ê-xơ'), 'EZR');
    expect(await codeFor('E-xơ-ra'), 'EZR');
    expect(await codeFor('Xuất Ai Cập Ký'), 'EXO');
    expect(await codeFor('Xuất Ê-díp-tô Ký'), 'EXO');
    expect(await codeFor('DAN'), 'DAN');
    expect(await codeFor('Dân'), 'NUM');
    expect(await codeFor('ISA'), 'ISA');

    // CSV import with canonical EXO code must route to EXO, never EZR.
    const exoCsv = '''book,chapter,verse,text
EXO,20,7,"Noi dung test EXO"''';
    final result = await service.importCatalogFromCsvString(
      exoCsv,
      booksJsonOverride: booksJson,
    );
    expect(result.importedVerses, 1);
    expect(result.skippedRows, 0);
    final exoVerses = await catalogRepo.getVerses('EXO', 20);
    expect(exoVerses.length, 1);
    expect(exoVerses.single.bookCode, 'EXO');
    expect(exoVerses.single.verse, 7);
    expect(exoVerses.single.text, 'Noi dung test EXO');
    expect(await catalogRepo.getVerses('EZR', 20), isEmpty);

    await db.close();
  });
}

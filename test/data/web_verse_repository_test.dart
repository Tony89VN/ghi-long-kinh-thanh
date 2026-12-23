import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghi_long_kinh_thanh/data/repositories/web_catalog_repository.dart';
import 'package:ghi_long_kinh_thanh/data/repositories/web_verse_repository.dart';
import 'package:ghi_long_kinh_thanh/domain/models/bible_book.dart';
import 'package:ghi_long_kinh_thanh/domain/models/memory_verse.dart';
import 'package:ghi_long_kinh_thanh/domain/models/srs_progress.dart';
import 'package:ghi_long_kinh_thanh/domain/models/study_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String booksJson;
  late String starterJson;
  late List<MemoryVerse> starterVerses;

  setUpAll(() async {
    booksJson = await File('assets/data/books_66_vi.json').readAsString();
    starterJson =
        await File('assets/data/rvv11_starter_verses.json').readAsString();
    final decoded = jsonDecode(starterJson) as List<dynamic>;
    starterVerses = decoded
        .map((e) => MemoryVerse.fromSeedJson(e as Map<String, dynamic>))
        .toList();
  });

  test('WebVerseRepository seeds 66 RVV11 verses on fresh install', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = WebVerseRepository(prefs, seedJsonOverride: starterJson);

    final items = await repo.getAllVersesWithProgress();
    expect(items.length, 66);
    expect(await repo.getAllProgress(), hasLength(66));
    expect(await repo.getAllSessions(), isEmpty);
    expect(prefs.getBool('ghi_long_web_seeded_v1'), isTrue);
    expect(prefs.getInt('ghi_long_web_seed_version'), 2);

    final cor12_9 = items.firstWhere((e) => e.verse.id == 'rvv11_2co_12_9');
    expect(
      cor12_9.verse.text,
      starterVerses.firstWhere((v) => v.id == 'rvv11_2co_12_9').text,
    );
  });

  test(
      'WebVerseRepository migrates v1 starter verses while preserving user data',
      () async {
    final targetSeed =
        starterVerses.firstWhere((v) => v.id == 'rvv11_2co_12_9');
    final deletedSeedId = starterVerses.last.id;
    final originalCreatedAt = DateTime.utc(2025, 2, 1, 8, 30);

    final v1Verses = starterVerses
        .where((v) => v.id != deletedSeedId)
        .map((v) {
          if (v.id == targetSeed.id) {
            return v.copyWith(
              text: 'Bản cũ trước hiệu đính 2010.',
              isFavorite: true,
              notes: 'Ghi chú cá nhân',
              createdAt: originalCreatedAt,
            );
          }
          return v;
        })
        .toList();

    final customVerse = MemoryVerse(
      id: 'custom_web_1',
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
      notes: 'Câu tự thêm',
      createdAt: DateTime.utc(2025, 3, 10),
    );
    v1Verses.add(customVerse);

    final savedProgress = SrsProgress(
      verseId: targetSeed.id,
      repetitions: 4,
      intervalDays: 21,
      easeFactor: 2.6,
      nextReviewAt: DateTime.utc(2026, 12, 30),
      lastReviewAt: DateTime.utc(2026, 12, 9),
      lapses: 1,
      totalReviews: 7,
      status: MasteryStatus.mastered,
    );
    final savedSession = StudySession(
      id: 'sess_web_1',
      verseId: targetSeed.id,
      mode: PracticeMode.masking,
      accuracy: 0.95,
      durationSeconds: 42,
      ratingQuality: 4,
      completedAt: DateTime.utc(2026, 12, 9, 10, 0),
    );

    SharedPreferences.setMockInitialValues({
      'ghi_long_web_seeded_v1': true,
      'ghi_long_web_verses_v1':
          jsonEncode(v1Verses.map((v) => v.toBackupJson()).toList()),
      'ghi_long_web_progress_v1': jsonEncode([savedProgress.toBackupJson()]),
      'ghi_long_web_sessions_v1': jsonEncode([savedSession.toBackupJson()]),
    });

    final prefs = await SharedPreferences.getInstance();
    final repo = WebVerseRepository(prefs, seedJsonOverride: starterJson);

    final items = await repo.getAllVersesWithProgress();
    expect(items.length, v1Verses.length);
    expect(items.any((e) => e.verse.id == deletedSeedId), isFalse);
    expect(prefs.getInt('ghi_long_web_seed_version'), 2);

    final migrated = items.firstWhere((e) => e.verse.id == targetSeed.id);
    expect(migrated.verse.text, targetSeed.text);
    expect(migrated.verse.isFavorite, isTrue);
    expect(migrated.verse.notes, 'Ghi chú cá nhân');
    expect(migrated.verse.createdAt, originalCreatedAt);
    expect(migrated.verse.isCustom, isFalse);

    expect(migrated.progress.repetitions, 4);
    expect(migrated.progress.intervalDays, 21);
    expect(migrated.progress.easeFactor, 2.6);
    expect(migrated.progress.lapses, 1);
    expect(migrated.progress.totalReviews, 7);
    expect(migrated.progress.status, MasteryStatus.mastered);

    final sessions = await repo.getAllSessions();
    expect(sessions.length, 1);
    expect(sessions.single.id, 'sess_web_1');
    expect(sessions.single.verseId, targetSeed.id);

    final custom = items.firstWhere((e) => e.verse.id == 'custom_web_1');
    expect(custom.verse.text, customVerse.text);
    expect(custom.verse.isCustom, isTrue);
    expect(custom.verse.notes, 'Câu tự thêm');

    // Reopen repository to confirm idempotency.
    final reopened = WebVerseRepository(prefs, seedJsonOverride: starterJson);
    final reopenedItems = await reopened.getAllVersesWithProgress();
    expect(reopenedItems.length, v1Verses.length);
    expect(
      reopenedItems.firstWhere((e) => e.verse.id == targetSeed.id).verse.text,
      targetSeed.text,
    );
    expect(await reopened.getAllSessions(), hasLength(1));
  });

  test('WebVerseRepository handles concurrent _ensureSeeded calls safely',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = WebVerseRepository(prefs, seedJsonOverride: starterJson);

    final results = await Future.wait([
      repo.getAllVersesWithProgress(),
      repo.getAllVersesWithProgress(),
      repo.getAllProgress(),
      repo.getAllSessions(),
    ]);

    expect((results[0] as List<VerseWithProgress>).length, 66);
    expect((results[1] as List<VerseWithProgress>).length, 66);
    expect((results[2] as List<SrsProgress>).length, 66);
    expect((results[3] as List<StudySession>), isEmpty);
    expect(prefs.getBool('ghi_long_web_seeded_v1'), isTrue);
    expect(prefs.getInt('ghi_long_web_seed_version'), 2);
  });

  test(
      'WebCatalogRepository.resolveBook prioritizes USFM codes and preserves diacritics over normalized collisions',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final catalogRepo = WebCatalogRepository(prefs);

    Future<String?> codeFor(String input) async {
      final book =
          await catalogRepo.resolveBook(input, booksJsonOverride: booksJson);
      return book?.code;
    }

    expect(await codeFor('EXO'), 'EXO');
    expect(await codeFor('Exo'), 'EXO');
    expect(await codeFor('exo'), 'EXO');
    expect(await codeFor('Ê-xơ'), 'EZR');
    expect(await codeFor('DAN'), 'DAN');
    expect(await codeFor('Dân'), 'NUM');
    expect(await codeFor('ISA'), 'ISA');
  });

  test(
      'WebVerseRepository retries after transient rootBundle failure without calling rootBundle.evict',
      () async {
    const assetKey = 'assets/data/rvv11_starter_verses.json';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var assetCalls = 0;

    messenger.setMockMessageHandler('flutter/assets', (ByteData? message) async {
      final key = const StringCodec().decodeMessage(message);
      if (key == assetKey) {
        assetCalls++;
        if (assetCalls == 1) {
          // Simulate transient asset load failure on the first attempt.
          return null;
        }
        return const StringCodec().encodeMessage(starterJson);
      }
      return null;
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = WebVerseRepository(prefs);

    // Wave 1: concurrent callers share the failing load (1 asset call).
    final wave1Results = await Future.wait([
      repo.getAllVersesWithProgress().then<Object>((v) => v, onError: (e) => e),
      repo.getAllVersesWithProgress().then<Object>((v) => v, onError: (e) => e),
    ]);
    expect(assetCalls, 1);
    expect(wave1Results[0], isA<FlutterError>());
    expect(wave1Results[1], isA<FlutterError>());
    expect(prefs.getBool('ghi_long_web_seeded_v1'), isNot(true));

    // Wave 2: retry on the SAME repository instance WITHOUT rootBundle.evict.
    final wave2Results = await Future.wait([
      repo.getAllVersesWithProgress(),
      repo.getAllVersesWithProgress(),
    ]);
    expect(assetCalls, 2);
    expect(wave2Results[0], hasLength(66));
    expect(wave2Results[1], hasLength(66));
    expect(prefs.getBool('ghi_long_web_seeded_v1'), isTrue);
    expect(prefs.getInt('ghi_long_web_seed_version'), 2);
  });
}

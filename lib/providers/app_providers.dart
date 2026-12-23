import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/repositories/catalog_store.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/verse_store.dart';
import '../data/services/import_export_service.dart';
import '../data/services/tts_service.dart';
import '../domain/engines/srs_sm2_engine.dart';
import '../domain/engines/streak_calculator.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/bible_book.dart';
import '../domain/models/memory_verse.dart';
import '../domain/models/srs_progress.dart';
import '../domain/models/study_session.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
      'sharedPreferencesProvider chưa được khởi tạo trong main()');
});

final verseRepositoryProvider = Provider<VerseStore>((ref) {
  throw UnimplementedError(
      'verseRepositoryProvider chưa được khởi tạo trong main()');
});

final catalogRepositoryProvider = Provider<CatalogStore>((ref) {
  throw UnimplementedError(
      'catalogRepositoryProvider chưa được khởi tạo trong main()');
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(sharedPreferencesProvider));
});

final importExportServiceProvider = Provider<ImportExportService>((ref) {
  return ImportExportService(ref.watch(catalogRepositoryProvider));
});

final ttsServiceProvider = Provider<TtsService>((ref) {
  final service = TtsService();
  ref.onDispose(() {
    service.dispose();
  });
  return service;
});

final booksProvider = FutureProvider<List<BibleBook>>((ref) async {
  return ref.watch(catalogRepositoryProvider).loadBooks();
});

final catalogVerseCountProvider = FutureProvider<int>((ref) async {
  return ref.watch(catalogRepositoryProvider).getCatalogVerseCount();
});

class AppSettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    return ref.watch(settingsRepositoryProvider).load();
  }

  Future<void> update(AppSettings next) async {
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettings>(AppSettingsNotifier.new);

class VersesNotifier extends AsyncNotifier<List<VerseWithProgress>> {
  @override
  Future<List<VerseWithProgress>> build() async {
    return ref.watch(verseRepositoryProvider).getAllVersesWithProgress();
  }

  Future<void> refresh() async {
    state = AsyncData(
      await ref.read(verseRepositoryProvider).getAllVersesWithProgress(),
    );
  }

  Future<void> saveVerse(MemoryVerse verse) async {
    await ref.read(verseRepositoryProvider).upsertVerse(verse);
    await refresh();
  }

  Future<void> toggleFavorite(VerseWithProgress item) async {
    await ref
        .read(verseRepositoryProvider)
        .toggleFavorite(item.verse.id, !item.verse.isFavorite);
    await refresh();
  }

  Future<void> deleteVerse(String verseId) async {
    await ref.read(verseRepositoryProvider).deleteVerse(verseId);
    await refresh();
  }

  Future<void> resetProgress(String verseId) async {
    await ref.read(verseRepositoryProvider).resetProgress(verseId);
    await refresh();
  }

  Future<SrsProgress> recordReview({
    required VerseWithProgress item,
    required ReviewRating rating,
    required PracticeMode mode,
    required double accuracy,
    required int durationSeconds,
  }) async {
    final now = DateTime.now();
    final updated = SrsSm2Engine.review(item.progress, rating, now: now);
    final session = StudySession(
      id: '${item.verse.id}_${now.microsecondsSinceEpoch}',
      verseId: item.verse.id,
      mode: mode,
      accuracy: accuracy.clamp(0.0, 1.0),
      durationSeconds: durationSeconds.clamp(1, 3600),
      ratingQuality: rating.quality,
      completedAt: now,
    );
    await ref.read(verseRepositoryProvider).saveReview(
          updatedProgress: updated,
          session: session,
        );
    await refresh();
    ref.invalidate(studySessionsProvider);
    return updated;
  }
}

final versesProvider =
    AsyncNotifierProvider<VersesNotifier, List<VerseWithProgress>>(
        VersesNotifier.new);

final studySessionsProvider = FutureProvider<List<StudySession>>((ref) async {
  return ref.watch(verseRepositoryProvider).getAllSessions();
});

final streakSummaryProvider = Provider<AsyncValue<StreakSummary>>((ref) {
  final sessionsAsync = ref.watch(studySessionsProvider);
  return sessionsAsync.whenData(StreakCalculator.calculate);
});

final dueVersesProvider = Provider<List<VerseWithProgress>>((ref) {
  final verses = ref.watch(versesProvider).value ?? const [];
  final now = DateTime.now();
  final due = verses.where((v) => v.isDueAt(now)).toList();
  // Ưu tiên câu đang học đến hạn trước, sau đó đến câu mới.
  due.sort((a, b) {
    final rankA = a.progress.status == MasteryStatus.learning ? 0 : 1;
    final rankB = b.progress.status == MasteryStatus.learning ? 0 : 1;
    if (rankA != rankB) return rankA.compareTo(rankB);
    return a.progress.nextReviewAt.compareTo(b.progress.nextReviewAt);
  });
  return due;
});

final verseOfTheDayProvider = Provider<VerseWithProgress?>((ref) {
  final verses = ref.watch(versesProvider).value ?? const [];
  if (verses.isEmpty) return null;
  final now = DateTime.now();
  final dayOfYear =
      now.difference(DateTime(now.year, 1, 1)).inDays;
  return verses[dayOfYear % verses.length];
});

final topicsProvider = Provider<List<String>>((ref) {
  final verses = ref.watch(versesProvider).value ?? const [];
  final seen = <String>{};
  final topics = <String>[];
  for (final item in verses) {
    if (seen.add(item.verse.topic)) {
      topics.add(item.verse.topic);
    }
  }
  return topics;
});

/// Điều khiển tab đang chọn trong MainShell để các nút tắt có thể chuyển tab.
class SelectedTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}

final selectedTabProvider =
    NotifierProvider<SelectedTabNotifier, int>(SelectedTabNotifier.new);

import '../../domain/models/memory_verse.dart';
import '../../domain/models/srs_progress.dart';
import '../../domain/models/study_session.dart';

abstract class VerseStore {
  Future<List<VerseWithProgress>> getAllVersesWithProgress();
  Future<void> upsertVerse(MemoryVerse verse);
  Future<void> toggleFavorite(String verseId, bool isFavorite);
  Future<void> deleteVerse(String verseId);
  Future<void> saveReview({
    required SrsProgress updatedProgress,
    required StudySession session,
  });
  Future<void> resetProgress(String verseId);
  Future<List<StudySession>> getAllSessions();
  Future<List<SrsProgress>> getAllProgress();
  Future<List<MemoryVerse>> getAllVersesRaw();
  Future<void> restoreBackupData({
    required List<MemoryVerse> verses,
    required List<SrsProgress> progresses,
    required List<StudySession> sessions,
    required bool overwriteExisting,
  });
}

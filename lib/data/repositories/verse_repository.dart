import 'package:sqflite/sqflite.dart';

import '../../domain/models/memory_verse.dart';
import '../../domain/models/srs_progress.dart';
import '../../domain/models/study_session.dart';
import 'verse_store.dart';

class VerseRepository implements VerseStore {
  VerseRepository(this._db);

  final Database _db;

  @override
  Future<List<VerseWithProgress>> getAllVersesWithProgress() async {
    final rows = await _db.rawQuery('''
      SELECT
        v.id, v.book_code, v.book_name, v.chapter, v.verse, v.text,
        v.topic, v.testament, v.is_custom, v.is_favorite, v.notes, v.created_at,
        p.repetitions, p.interval_days, p.ease_factor, p.next_review_at,
        p.last_review_at, p.lapses, p.total_reviews, p.status
      FROM verses v
      LEFT JOIN srs_progress p ON p.verse_id = v.id
      ORDER BY v.is_custom DESC, v.created_at ASC, v.book_code ASC, v.chapter ASC
    ''');

    final now = DateTime.now();
    return rows.map((row) {
      final verse = MemoryVerse.fromDb(row);
      final progress = row['next_review_at'] != null
          ? SrsProgress.fromDb({...row, 'verse_id': verse.id})
          : SrsProgress.initial(verse.id, now: now);
      return VerseWithProgress(verse: verse, progress: progress);
    }).toList();
  }

  @override
  Future<void> upsertVerse(MemoryVerse verse) async {
    await _db.transaction((txn) async {
      final values = verse.toDb();
      final updateValues = Map<String, Object?>.of(values)..remove('id');
      final updatedCount = await txn.update(
        'verses',
        updateValues,
        where: 'id = ?',
        whereArgs: [verse.id],
      );
      if (updatedCount == 0) {
        await txn.insert(
          'verses',
          values,
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
      }
      await txn.insert(
        'srs_progress',
        SrsProgress.initial(verse.id).toDb(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    });
  }

  @override
  Future<void> toggleFavorite(String verseId, bool isFavorite) async {
    await _db.update(
      'verses',
      {'is_favorite': isFavorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [verseId],
    );
  }

  @override
  Future<void> deleteVerse(String verseId) async {
    await _db.delete(
      'verses',
      where: 'id = ?',
      whereArgs: [verseId],
    );
  }

  @override
  Future<void> saveReview({
    required SrsProgress updatedProgress,
    required StudySession session,
  }) async {
    await _db.transaction((txn) async {
      await txn.insert(
        'srs_progress',
        updatedProgress.toDb(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'study_sessions',
        session.toDb(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> resetProgress(String verseId) async {
    await _db.insert(
      'srs_progress',
      SrsProgress.initial(verseId).toDb(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<StudySession>> getAllSessions() async {
    final rows = await _db.query(
      'study_sessions',
      orderBy: 'completed_at DESC',
    );
    return rows.map(StudySession.fromDb).toList();
  }

  @override
  Future<List<SrsProgress>> getAllProgress() async {
    final rows = await _db.query('srs_progress');
    return rows.map(SrsProgress.fromDb).toList();
  }

  @override
  Future<List<MemoryVerse>> getAllVersesRaw() async {
    final rows = await _db.query('verses');
    return rows.map(MemoryVerse.fromDb).toList();
  }

  @override
  Future<void> restoreBackupData({
    required List<MemoryVerse> verses,
    required List<SrsProgress> progresses,
    required List<StudySession> sessions,
    required bool overwriteExisting,
  }) async {
    await _db.transaction((txn) async {
      if (overwriteExisting) {
        await txn.delete('study_sessions');
        await txn.delete('srs_progress');
        await txn.delete('verses');
      }

      final batch = txn.batch();
      for (final v in verses) {
        batch.insert(
          'verses',
          v.toDb(),
          conflictAlgorithm: overwriteExisting
              ? ConflictAlgorithm.replace
              : ConflictAlgorithm.ignore,
        );
      }
      final validIds = verses.map((v) => v.id).toSet();
      if (!overwriteExisting) {
        final existingRows = await txn.query('verses', columns: ['id']);
        for (final r in existingRows) {
          validIds.add(r['id'] as String);
        }
      }

      for (final p in progresses) {
        if (!validIds.contains(p.verseId)) continue;
        batch.insert(
          'srs_progress',
          p.toDb(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final s in sessions) {
        if (!validIds.contains(s.verseId)) continue;
        batch.insert(
          'study_sessions',
          s.toDb(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    });
  }
}

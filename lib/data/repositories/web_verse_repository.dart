import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/memory_verse.dart';
import '../../domain/models/srs_progress.dart';
import '../../domain/models/study_session.dart';
import 'verse_store.dart';

/// Lưu trữ offline trên trình duyệt (Safari iPhone/iPad & PWA) bằng SharedPreferences/localStorage.
class WebVerseRepository implements VerseStore {
  WebVerseRepository(this._prefs, {this.seedJsonOverride});

  static const _versesKey = 'ghi_long_web_verses_v1';
  static const _progressKey = 'ghi_long_web_progress_v1';
  static const _sessionsKey = 'ghi_long_web_sessions_v1';
  static const _seededKey = 'ghi_long_web_seeded_v1';
  static const _seedVersionKey = 'ghi_long_web_seed_version';
  static const _currentSeedVersion = 2;

  final SharedPreferences _prefs;
  final String? seedJsonOverride;

  Future<void>? _seedFuture;

  bool get _isSeedUpToDate =>
      _prefs.getBool(_seededKey) == true &&
      _prefs.containsKey(_versesKey) &&
      (_prefs.getInt(_seedVersionKey) ?? 1) >= _currentSeedVersion;

  Future<void> _ensureSeeded() {
    if (_isSeedUpToDate) {
      return Future.value();
    }
    final existing = _seedFuture;
    if (existing != null) {
      return existing;
    }
    late final Future<void> tracked;
    tracked = _runSeedOrMigrate().whenComplete(() {
      if (identical(_seedFuture, tracked)) {
        _seedFuture = null;
      }
    });
    _seedFuture = tracked;
    return tracked;
  }

  Future<List<MemoryVerse>> _loadStarterVerses() async {
    final jsonString = seedJsonOverride ??
        await rootBundle.loadString(
          'assets/data/rvv11_starter_verses.json',
          cache: false,
        );
    final decoded = jsonDecode(jsonString) as List<dynamic>;
    return decoded
        .map((e) => MemoryVerse.fromSeedJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> _runSeedOrMigrate() async {
    final hasSeeded =
        _prefs.getBool(_seededKey) == true && _prefs.containsKey(_versesKey);
    if (!hasSeeded) {
      final now = DateTime.now();
      final verses = await _loadStarterVerses();
      final progresses =
          verses.map((v) => SrsProgress.initial(v.id, now: now)).toList();

      await _saveVerses(verses);
      await _saveProgresses(progresses);
      await _saveSessions(const []);
      await _prefs.setBool(_seededKey, true);
      await _prefs.setInt(_seedVersionKey, _currentSeedVersion);
      return;
    }

    final currentVersion = _prefs.getInt(_seedVersionKey) ?? 1;
    if (currentVersion < _currentSeedVersion) {
      final starterVerses = await _loadStarterVerses();
      final seedMap = {for (final v in starterVerses) v.id: v};
      final existingVerses = _readVerses();
      var changed = false;

      final migrated = existingVerses.map((v) {
        if (v.isCustom) return v;
        final seed = seedMap[v.id];
        if (seed == null) return v;
        if (v.bookCode == seed.bookCode &&
            v.bookName == seed.bookName &&
            v.chapter == seed.chapter &&
            v.verse == seed.verse &&
            v.text == seed.text &&
            v.topic == seed.topic &&
            v.testament == seed.testament) {
          return v;
        }
        changed = true;
        return v.copyWith(
          bookCode: seed.bookCode,
          bookName: seed.bookName,
          chapter: seed.chapter,
          verse: seed.verse,
          text: seed.text,
          topic: seed.topic,
          testament: seed.testament,
        );
      }).toList();

      if (changed) {
        await _saveVerses(migrated);
      }
      await _prefs.setInt(_seedVersionKey, _currentSeedVersion);
    }
  }

  List<MemoryVerse> _readVerses() {
    final raw = _prefs.getString(_versesKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .whereType<Map<String, dynamic>>()
        .map(MemoryVerse.fromBackupJson)
        .toList();
  }

  List<SrsProgress> _readProgresses() {
    final raw = _prefs.getString(_progressKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .whereType<Map<String, dynamic>>()
        .map(SrsProgress.fromBackupJson)
        .toList();
  }

  List<StudySession> _readSessions() {
    final raw = _prefs.getString(_sessionsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .whereType<Map<String, dynamic>>()
        .map(StudySession.fromBackupJson)
        .toList();
  }

  Future<void> _saveVerses(List<MemoryVerse> items) async {
    await _prefs.setString(
      _versesKey,
      jsonEncode(items.map((v) => v.toBackupJson()).toList()),
    );
  }

  Future<void> _saveProgresses(List<SrsProgress> items) async {
    await _prefs.setString(
      _progressKey,
      jsonEncode(items.map((p) => p.toBackupJson()).toList()),
    );
  }

  Future<void> _saveSessions(List<StudySession> items) async {
    await _prefs.setString(
      _sessionsKey,
      jsonEncode(items.map((s) => s.toBackupJson()).toList()),
    );
  }

  @override
  Future<List<VerseWithProgress>> getAllVersesWithProgress() async {
    await _ensureSeeded();
    final verses = _readVerses();
    final progressMap = {for (final p in _readProgresses()) p.verseId: p};
    final now = DateTime.now();

    verses.sort((a, b) {
      if (a.isCustom != b.isCustom) return a.isCustom ? -1 : 1;
      final c = a.createdAt.compareTo(b.createdAt);
      if (c != 0) return c;
      final bCmp = a.bookCode.compareTo(b.bookCode);
      if (bCmp != 0) return bCmp;
      return a.chapter.compareTo(b.chapter);
    });

    return verses
        .map(
          (v) => VerseWithProgress(
            verse: v,
            progress: progressMap[v.id] ?? SrsProgress.initial(v.id, now: now),
          ),
        )
        .toList();
  }

  @override
  Future<void> upsertVerse(MemoryVerse verse) async {
    await _ensureSeeded();
    final verses = _readVerses();
    final idx = verses.indexWhere((v) => v.id == verse.id);
    if (idx >= 0) {
      verses[idx] = verse;
    } else {
      verses.add(verse);
    }
    await _saveVerses(verses);

    final progresses = _readProgresses();
    if (!progresses.any((p) => p.verseId == verse.id)) {
      progresses.add(SrsProgress.initial(verse.id));
      await _saveProgresses(progresses);
    }
  }

  @override
  Future<void> toggleFavorite(String verseId, bool isFavorite) async {
    await _ensureSeeded();
    final verses = _readVerses();
    final idx = verses.indexWhere((v) => v.id == verseId);
    if (idx < 0) return;
    verses[idx] = verses[idx].copyWith(isFavorite: isFavorite);
    await _saveVerses(verses);
  }

  @override
  Future<void> deleteVerse(String verseId) async {
    await _ensureSeeded();
    final verses = _readVerses()..removeWhere((v) => v.id == verseId);
    final progresses = _readProgresses()..removeWhere((p) => p.verseId == verseId);
    final sessions = _readSessions()..removeWhere((s) => s.verseId == verseId);
    await _saveVerses(verses);
    await _saveProgresses(progresses);
    await _saveSessions(sessions);
  }

  @override
  Future<void> saveReview({
    required SrsProgress updatedProgress,
    required StudySession session,
  }) async {
    await _ensureSeeded();
    final progresses = _readProgresses();
    final idx = progresses.indexWhere((p) => p.verseId == updatedProgress.verseId);
    if (idx >= 0) {
      progresses[idx] = updatedProgress;
    } else {
      progresses.add(updatedProgress);
    }
    await _saveProgresses(progresses);

    final sessions = _readSessions();
    sessions.removeWhere((s) => s.id == session.id);
    sessions.add(session);
    await _saveSessions(sessions);
  }

  @override
  Future<void> resetProgress(String verseId) async {
    await _ensureSeeded();
    final progresses = _readProgresses();
    final initial = SrsProgress.initial(verseId);
    final idx = progresses.indexWhere((p) => p.verseId == verseId);
    if (idx >= 0) {
      progresses[idx] = initial;
    } else {
      progresses.add(initial);
    }
    await _saveProgresses(progresses);
  }

  @override
  Future<List<StudySession>> getAllSessions() async {
    await _ensureSeeded();
    final sessions = _readSessions()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return sessions;
  }

  @override
  Future<List<SrsProgress>> getAllProgress() async {
    await _ensureSeeded();
    return _readProgresses();
  }

  @override
  Future<List<MemoryVerse>> getAllVersesRaw() async {
    await _ensureSeeded();
    return _readVerses();
  }

  @override
  Future<void> restoreBackupData({
    required List<MemoryVerse> verses,
    required List<SrsProgress> progresses,
    required List<StudySession> sessions,
    required bool overwriteExisting,
  }) async {
    await _ensureSeeded();
    final nextVerses = overwriteExisting
        ? List<MemoryVerse>.from(verses)
        : <MemoryVerse>[..._readVerses()];
    if (!overwriteExisting) {
      final existingIds = nextVerses.map((v) => v.id).toSet();
      for (final v in verses) {
        if (existingIds.add(v.id)) nextVerses.add(v);
      }
    }
    final validIds = nextVerses.map((v) => v.id).toSet();

    final progressMap = overwriteExisting
        ? <String, SrsProgress>{}
        : {for (final p in _readProgresses()) p.verseId: p};
    for (final p in progresses) {
      if (validIds.contains(p.verseId)) {
        progressMap[p.verseId] = p;
      }
    }

    final sessionMap = overwriteExisting
        ? <String, StudySession>{}
        : {for (final s in _readSessions()) s.id: s};
    for (final s in sessions) {
      if (validIds.contains(s.verseId)) {
        sessionMap.putIfAbsent(s.id, () => s);
      }
    }

    await _saveVerses(nextVerses);
    await _saveProgresses(progressMap.values.toList());
    await _saveSessions(sessionMap.values.toList());
    await _prefs.setBool(_seededKey, true);
  }
}

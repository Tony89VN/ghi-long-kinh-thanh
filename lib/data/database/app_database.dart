import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/memory_verse.dart';
import '../../domain/models/srs_progress.dart';

class AppDatabase {
  AppDatabase._();

  static const _dbName = 'ghi_long_rvv11.db';
  static const _dbVersion = 2;

  static Database? _instance;

  /// Khởi tạo database SQLite cho ứng dụng (dùng [dbPath] để test in-memory).
  static Future<Database> open({
    String? dbPath,
    String? seedJsonOverride,
    DatabaseFactory? factory,
  }) async {
    if (dbPath == null && _instance != null && _instance!.isOpen) {
      return _instance!;
    }

    final resolvedPath = dbPath ??
        p.join(await (factory ?? databaseFactory).getDatabasesPath(), _dbName);

    final effectiveFactory = factory ?? databaseFactory;
    final db = await effectiveFactory.openDatabase(
      resolvedPath,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        onConfigure: (database) async {
          await database.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (database, version) async {
          await _createSchema(database);
          await _seedStarterVerses(database, seedJsonOverride);
        },
        onUpgrade: (database, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _syncStarterVerses(database, seedJsonOverride);
          }
        },
      ),
    );

    if (dbPath == null) {
      _instance = db;
    }
    return db;
  }

  static Future<void> _createSchema(Database db) async {
    await db.execute('''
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

    await db.execute('''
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

    await db.execute('''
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

    await db.execute('''
      CREATE TABLE bible_catalog (
        book_code TEXT NOT NULL,
        chapter INTEGER NOT NULL,
        verse INTEGER NOT NULL,
        text TEXT NOT NULL,
        PRIMARY KEY (book_code, chapter, verse)
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_verses_topic ON verses (topic)',
    );
    await db.execute(
      'CREATE INDEX idx_srs_next_review ON srs_progress (next_review_at)',
    );
    await db.execute(
      'CREATE INDEX idx_sessions_completed ON study_sessions (completed_at)',
    );
    await db.execute(
      'CREATE INDEX idx_catalog_book_chapter ON bible_catalog (book_code, chapter)',
    );
  }

  static Future<List<MemoryVerse>> _loadStarterVerses(
    String? seedJsonOverride,
  ) async {
    final jsonString = seedJsonOverride ??
        await rootBundle.loadString('assets/data/rvv11_starter_verses.json');
    final decoded = jsonDecode(jsonString) as List<dynamic>;
    return decoded
        .map((item) => MemoryVerse.fromSeedJson(item as Map<String, dynamic>))
        .toList();
  }

  static Future<void> _seedStarterVerses(
    Database db,
    String? seedJsonOverride,
  ) async {
    final starterVerses = await _loadStarterVerses(seedJsonOverride);
    final now = DateTime.now();

    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final verse in starterVerses) {
        batch.insert(
          'verses',
          verse.toDb(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        batch.insert(
          'srs_progress',
          SrsProgress.initial(verse.id, now: now).toDb(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  static Future<void> _syncStarterVerses(
    Database db,
    String? seedJsonOverride,
  ) async {
    final starterVerses = await _loadStarterVerses(seedJsonOverride);

    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final verse in starterVerses) {
        batch.update(
          'verses',
          {
            'book_code': verse.bookCode,
            'book_name': verse.bookName,
            'chapter': verse.chapter,
            'verse': verse.verse,
            'text': verse.text,
            'topic': verse.topic,
            'testament': verse.testament.code,
          },
          where: 'id = ? AND is_custom = 0',
          whereArgs: [verse.id],
        );
      }
      await batch.commit(noResult: true);
    });
  }
}

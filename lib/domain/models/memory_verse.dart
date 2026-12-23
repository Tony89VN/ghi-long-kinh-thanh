import 'bible_book.dart';
import 'srs_progress.dart';

class MemoryVerse {
  const MemoryVerse({
    required this.id,
    required this.bookCode,
    required this.bookName,
    required this.chapter,
    required this.verse,
    required this.text,
    required this.topic,
    required this.testament,
    this.isCustom = false,
    this.isFavorite = false,
    this.notes,
    required this.createdAt,
  });

  final String id;
  final String bookCode;
  final String bookName;
  final int chapter;
  final String verse;
  final String text;
  final String topic;
  final Testament testament;
  final bool isCustom;
  final bool isFavorite;
  final String? notes;
  final DateTime createdAt;

  String get reference => '$bookName $chapter:$verse';

  MemoryVerse copyWith({
    String? id,
    String? bookCode,
    String? bookName,
    int? chapter,
    String? verse,
    String? text,
    String? topic,
    Testament? testament,
    bool? isCustom,
    bool? isFavorite,
    String? notes,
    DateTime? createdAt,
  }) {
    return MemoryVerse(
      id: id ?? this.id,
      bookCode: bookCode ?? this.bookCode,
      bookName: bookName ?? this.bookName,
      chapter: chapter ?? this.chapter,
      verse: verse ?? this.verse,
      text: text ?? this.text,
      topic: topic ?? this.topic,
      testament: testament ?? this.testament,
      isCustom: isCustom ?? this.isCustom,
      isFavorite: isFavorite ?? this.isFavorite,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory MemoryVerse.fromDb(Map<String, dynamic> map) {
    return MemoryVerse(
      id: map['id'] as String,
      bookCode: map['book_code'] as String,
      bookName: map['book_name'] as String,
      chapter: (map['chapter'] as num).toInt(),
      verse: map['verse'] as String,
      text: map['text'] as String,
      topic: map['topic'] as String,
      testament: Testament.fromCode(map['testament'] as String?),
      isCustom: ((map['is_custom'] as num?)?.toInt() ?? 0) == 1,
      isFavorite: ((map['is_favorite'] as num?)?.toInt() ?? 0) == 1,
      notes: map['notes'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'book_code': bookCode,
        'book_name': bookName,
        'chapter': chapter,
        'verse': verse,
        'text': text,
        'topic': topic,
        'testament': testament.code,
        'is_custom': isCustom ? 1 : 0,
        'is_favorite': isFavorite ? 1 : 0,
        'notes': notes,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory MemoryVerse.fromSeedJson(Map<String, dynamic> json) {
    return MemoryVerse(
      id: json['id'] as String,
      bookCode: json['bookCode'] as String,
      bookName: json['bookName'] as String,
      chapter: (json['chapter'] as num).toInt(),
      verse: json['verse'].toString(),
      text: json['text'] as String,
      topic: json['topic'] as String,
      testament: Testament.fromCode(json['testament'] as String?),
      isCustom: false,
      isFavorite: false,
      createdAt: DateTime.fromMillisecondsSinceEpoch(1735689600000),
    );
  }

  Map<String, dynamic> toBackupJson() => {
        'id': id,
        'bookCode': bookCode,
        'bookName': bookName,
        'chapter': chapter,
        'verse': verse,
        'text': text,
        'topic': topic,
        'testament': testament.code,
        'isCustom': isCustom,
        'isFavorite': isFavorite,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
      };

  factory MemoryVerse.fromBackupJson(Map<String, dynamic> json) {
    return MemoryVerse(
      id: json['id'] as String,
      bookCode: json['bookCode'] as String,
      bookName: json['bookName'] as String,
      chapter: (json['chapter'] as num).toInt(),
      verse: json['verse'].toString(),
      text: json['text'] as String,
      topic: json['topic'] as String,
      testament: Testament.fromCode(json['testament'] as String?),
      isCustom: json['isCustom'] == true,
      isFavorite: json['isFavorite'] == true,
      notes: json['notes'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class VerseWithProgress {
  const VerseWithProgress({
    required this.verse,
    required this.progress,
  });

  final MemoryVerse verse;
  final SrsProgress progress;

  bool isDueAt(DateTime now) => progress.isDueAt(now);
}

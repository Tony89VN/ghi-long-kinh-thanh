enum PracticeMode {
  masking('masking', 'Ẩn chữ tăng dần'),
  firstLetter('first_letter', 'Gõ chữ cái đầu'),
  fillBlank('fill_blank', 'Điền từ còn thiếu'),
  scramble('scramble', 'Sắp xếp cụm từ');

  const PracticeMode(this.code, this.label);
  final String code;
  final String label;

  static PracticeMode fromCode(String? code) {
    return PracticeMode.values.firstWhere(
      (e) => e.code == code,
      orElse: () => PracticeMode.masking,
    );
  }
}

class StudySession {
  const StudySession({
    required this.id,
    required this.verseId,
    required this.mode,
    required this.accuracy,
    required this.durationSeconds,
    required this.ratingQuality,
    required this.completedAt,
  });

  final String id;
  final String verseId;
  final PracticeMode mode;
  final double accuracy;
  final int durationSeconds;
  final int ratingQuality;
  final DateTime completedAt;

  factory StudySession.fromDb(Map<String, dynamic> map) {
    return StudySession(
      id: map['id'] as String,
      verseId: map['verse_id'] as String,
      mode: PracticeMode.fromCode(map['mode'] as String?),
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 1.0,
      durationSeconds: (map['duration_seconds'] as num?)?.toInt() ?? 0,
      ratingQuality: (map['rating_quality'] as num?)?.toInt() ?? 4,
      completedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['completed_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  Map<String, dynamic> toDb() => {
        'id': id,
        'verse_id': verseId,
        'mode': mode.code,
        'accuracy': accuracy,
        'duration_seconds': durationSeconds,
        'rating_quality': ratingQuality,
        'completed_at': completedAt.millisecondsSinceEpoch,
      };

  Map<String, dynamic> toBackupJson() => {
        'id': id,
        'verseId': verseId,
        'mode': mode.code,
        'accuracy': accuracy,
        'durationSeconds': durationSeconds,
        'ratingQuality': ratingQuality,
        'completedAt': completedAt.toIso8601String(),
      };

  factory StudySession.fromBackupJson(Map<String, dynamic> json) {
    return StudySession(
      id: json['id'] as String,
      verseId: json['verseId'] as String,
      mode: PracticeMode.fromCode(json['mode'] as String?),
      accuracy: (json['accuracy'] as num?)?.toDouble() ?? 1.0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      ratingQuality: (json['ratingQuality'] as num?)?.toInt() ?? 4,
      completedAt: DateTime.tryParse(json['completedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

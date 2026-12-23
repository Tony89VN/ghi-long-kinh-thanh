enum MasteryStatus {
  newVerse('new', 'Mới'),
  learning('learning', 'Đang học'),
  mastered('mastered', 'Đã thuộc');

  const MasteryStatus(this.code, this.label);
  final String code;
  final String label;

  static MasteryStatus fromCode(String? code) {
    return MasteryStatus.values.firstWhere(
      (e) => e.code == code,
      orElse: () => MasteryStatus.newVerse,
    );
  }
}

enum ReviewRating {
  again(1, 'Quên rồi'),
  hard(3, 'Khó'),
  good(4, 'Nhớ tốt'),
  easy(5, 'Thuộc lòng');

  const ReviewRating(this.quality, this.label);
  final int quality;
  final String label;
}

class SrsProgress {
  const SrsProgress({
    required this.verseId,
    this.repetitions = 0,
    this.intervalDays = 0,
    this.easeFactor = 2.5,
    required this.nextReviewAt,
    this.lastReviewAt,
    this.lapses = 0,
    this.totalReviews = 0,
    this.status = MasteryStatus.newVerse,
  });

  final String verseId;
  final int repetitions;
  final int intervalDays;
  final double easeFactor;
  final DateTime nextReviewAt;
  final DateTime? lastReviewAt;
  final int lapses;
  final int totalReviews;
  final MasteryStatus status;

  factory SrsProgress.initial(String verseId, {DateTime? now}) {
    final base = now ?? DateTime.now();
    return SrsProgress(
      verseId: verseId,
      repetitions: 0,
      intervalDays: 0,
      easeFactor: 2.5,
      nextReviewAt: DateTime(base.year, base.month, base.day),
      status: MasteryStatus.newVerse,
    );
  }

  /// Câu được coi là đến hạn ôn nếu đã bắt đầu học hoặc là câu chưa ôn lần nào.
  bool isDueAt(DateTime now) {
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    return !nextReviewAt.isAfter(endOfToday);
  }

  SrsProgress copyWith({
    String? verseId,
    int? repetitions,
    int? intervalDays,
    double? easeFactor,
    DateTime? nextReviewAt,
    DateTime? lastReviewAt,
    int? lapses,
    int? totalReviews,
    MasteryStatus? status,
  }) {
    return SrsProgress(
      verseId: verseId ?? this.verseId,
      repetitions: repetitions ?? this.repetitions,
      intervalDays: intervalDays ?? this.intervalDays,
      easeFactor: easeFactor ?? this.easeFactor,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      lastReviewAt: lastReviewAt ?? this.lastReviewAt,
      lapses: lapses ?? this.lapses,
      totalReviews: totalReviews ?? this.totalReviews,
      status: status ?? this.status,
    );
  }

  factory SrsProgress.fromDb(Map<String, dynamic> map) {
    return SrsProgress(
      verseId: map['verse_id'] as String,
      repetitions: (map['repetitions'] as num?)?.toInt() ?? 0,
      intervalDays: (map['interval_days'] as num?)?.toInt() ?? 0,
      easeFactor: (map['ease_factor'] as num?)?.toDouble() ?? 2.5,
      nextReviewAt: DateTime.fromMillisecondsSinceEpoch(
        (map['next_review_at'] as num?)?.toInt() ?? 0,
      ),
      lastReviewAt: map['last_review_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(
              (map['last_review_at'] as num).toInt(),
            )
          : null,
      lapses: (map['lapses'] as num?)?.toInt() ?? 0,
      totalReviews: (map['total_reviews'] as num?)?.toInt() ?? 0,
      status: MasteryStatus.fromCode(map['status'] as String?),
    );
  }

  Map<String, dynamic> toDb() => {
        'verse_id': verseId,
        'repetitions': repetitions,
        'interval_days': intervalDays,
        'ease_factor': easeFactor,
        'next_review_at': nextReviewAt.millisecondsSinceEpoch,
        'last_review_at': lastReviewAt?.millisecondsSinceEpoch,
        'lapses': lapses,
        'total_reviews': totalReviews,
        'status': status.code,
      };

  Map<String, dynamic> toBackupJson() => {
        'verseId': verseId,
        'repetitions': repetitions,
        'intervalDays': intervalDays,
        'easeFactor': easeFactor,
        'nextReviewAt': nextReviewAt.toIso8601String(),
        'lastReviewAt': lastReviewAt?.toIso8601String(),
        'lapses': lapses,
        'totalReviews': totalReviews,
        'status': status.code,
      };

  factory SrsProgress.fromBackupJson(Map<String, dynamic> json) {
    return SrsProgress(
      verseId: json['verseId'] as String,
      repetitions: (json['repetitions'] as num?)?.toInt() ?? 0,
      intervalDays: (json['intervalDays'] as num?)?.toInt() ?? 0,
      easeFactor: (json['easeFactor'] as num?)?.toDouble() ?? 2.5,
      nextReviewAt: DateTime.tryParse(json['nextReviewAt'] as String? ?? '') ??
          DateTime.now(),
      lastReviewAt: json['lastReviewAt'] != null
          ? DateTime.tryParse(json['lastReviewAt'] as String)
          : null,
      lapses: (json['lapses'] as num?)?.toInt() ?? 0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      status: MasteryStatus.fromCode(json['status'] as String?),
    );
  }
}

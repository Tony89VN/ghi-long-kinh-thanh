import '../models/srs_progress.dart';

/// Triển khai thuật toán lặp lại ngắt quãng SM-2 chuẩn cho học thuộc câu gốc Kinh Thánh.
class SrsSm2Engine {
  SrsSm2Engine._();

  static const double minEaseFactor = 1.3;
  static const int masteryIntervalDays = 21;

  /// Gợi ý mức đánh giá dựa trên độ chính xác của phiên học.
  static ReviewRating suggestRating(double accuracy) {
    if (accuracy >= 0.96) return ReviewRating.easy;
    if (accuracy >= 0.80) return ReviewRating.good;
    if (accuracy >= 0.55) return ReviewRating.hard;
    return ReviewRating.again;
  }

  /// Tính trạng thái SRS tiếp theo sau khi người dùng đánh giá [rating].
  static SrsProgress review(
    SrsProgress current,
    ReviewRating rating, {
    DateTime? now,
  }) {
    final reviewTime = now ?? DateTime.now();
    final today = DateTime(reviewTime.year, reviewTime.month, reviewTime.day);
    final q = rating.quality;

    var repetitions = current.repetitions;
    var intervalDays = current.intervalDays;
    var easeFactor = current.easeFactor;
    var lapses = current.lapses;

    if (rating == ReviewRating.again) {
      repetitions = 0;
      intervalDays = 1;
      lapses += 1;
      easeFactor = (easeFactor - 0.20).clamp(minEaseFactor, 4.0);
    } else if (rating == ReviewRating.hard) {
      if (repetitions == 0) {
        intervalDays = 1;
        repetitions = 1;
      } else {
        intervalDays = (intervalDays * 1.2).round().clamp(2, 3650);
        repetitions += 1;
      }
      easeFactor = (easeFactor - 0.14).clamp(minEaseFactor, 4.0);
    } else {
      // Good (q=4) hoặc Easy (q=5)
      if (repetitions == 0) {
        intervalDays = rating == ReviewRating.easy ? 4 : 1;
      } else if (repetitions == 1) {
        intervalDays = rating == ReviewRating.easy ? 10 : 6;
      } else {
        final bonus = rating == ReviewRating.easy ? 1.3 : 1.0;
        intervalDays = (intervalDays * easeFactor * bonus).round().clamp(1, 3650);
      }
      repetitions += 1;

      final delta = 0.1 - (5 - q) * (0.08 + (5 - q) * 0.02);
      easeFactor = (easeFactor + delta).clamp(minEaseFactor, 4.0);
    }

    final status = (intervalDays >= masteryIntervalDays || repetitions >= 4)
        ? MasteryStatus.mastered
        : MasteryStatus.learning;

    return SrsProgress(
      verseId: current.verseId,
      repetitions: repetitions,
      intervalDays: intervalDays,
      easeFactor: double.parse(easeFactor.toStringAsFixed(2)),
      nextReviewAt: today.add(Duration(days: intervalDays)),
      lastReviewAt: reviewTime,
      lapses: lapses,
      totalReviews: current.totalReviews + 1,
      status: status,
    );
  }

  /// Trả về nhãn ngắn mô tả khoảng cách ôn tiếp theo để hiển thị trên nút đánh giá.
  static String previewIntervalLabel(SrsProgress current, ReviewRating rating) {
    final preview = review(current, rating);
    final days = preview.intervalDays;
    if (days <= 1) return '1 ngày';
    if (days < 30) return '$days ngày';
    final months = (days / 30).round();
    return '$months tháng';
  }
}

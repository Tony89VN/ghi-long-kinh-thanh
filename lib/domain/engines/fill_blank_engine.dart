import 'dart:math';

import 'vietnamese_tokenizer.dart';

class FillBlankPuzzle {
  const FillBlankPuzzle({
    required this.tokens,
    required this.blankTokenIndices,
    required this.wordBank,
  });

  final List<VerseToken> tokens;

  /// Danh sách chỉ số token bị đục lỗ theo thứ tự xuất hiện trong câu.
  final List<int> blankTokenIndices;

  /// Ngân hàng từ gợi ý (gồm các từ cần điền + từ gây nhiễu nhẹ, đã xáo trộn).
  final List<String> wordBank;

  bool isAnswerCorrect(int tokenIndex, String chosenWord) {
    if (tokenIndex < 0 || tokenIndex >= tokens.length) return false;
    return tokens[tokenIndex].word.toLowerCase() == chosenWord.toLowerCase();
  }
}

class FillBlankEngine {
  FillBlankEngine._();

  static const _commonDistractors = <String>[
    'bình',
    'đức',
    'sáng',
    'trời',
    'lòng',
    'chân',
    'yêu',
    'thương',
    'tin',
    'sống',
    'ơn',
    'đường',
    'ngày',
    'tay',
    'lời',
  ];

  /// Tạo bài tập điền từ còn thiếu với tỷ lệ [blankRatio] (mặc định 30%).
  static FillBlankPuzzle generate(
    String verseText, {
    int? seed,
    double blankRatio = 0.30,
  }) {
    final tokens = VietnameseTokenizer.tokenize(verseText);
    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);

    final candidateIndices = tokens
        .where((t) => t.isWord && t.word.runes.length >= 3)
        .map((t) => t.index)
        .toList();

    final fallbackIndices =
        tokens.where((t) => t.isWord).map((t) => t.index).toList();

    final pool = candidateIndices.length >= 3 ? candidateIndices : fallbackIndices;
    final totalBlanks =
        (pool.length * blankRatio).round().clamp(1, min(6, pool.length)).toInt();

    final picked = List<int>.from(pool)..shuffle(rng);
    final blankIndices = picked.take(totalBlanks).toList()..sort();

    final correctWords = blankIndices.map((i) => tokens[i].word).toList();
    final existingLower = correctWords.map((w) => w.toLowerCase()).toSet();

    final distractorsPool = _commonDistractors
        .where((w) => !existingLower.contains(w.toLowerCase()))
        .toList()
      ..shuffle(rng);

    final distractorsCount = min(3, distractorsPool.length);
    final wordBank = [
      ...correctWords,
      ...distractorsPool.take(distractorsCount),
    ]..shuffle(rng);

    return FillBlankPuzzle(
      tokens: tokens,
      blankTokenIndices: blankIndices,
      wordBank: wordBank,
    );
  }
}

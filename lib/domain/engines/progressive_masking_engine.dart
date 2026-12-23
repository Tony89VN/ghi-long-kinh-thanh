import 'dart:math';

import 'vietnamese_tokenizer.dart';

/// Các cấp độ ẩn chữ tăng dần (0% → 25% → 50% → 75% → 100%).
enum MaskLevel {
  p0(0.0, '0%'),
  p25(0.25, '25%'),
  p50(0.50, '50%'),
  p75(0.75, '75%'),
  p100(1.0, '100%');

  const MaskLevel(this.ratio, this.label);
  final double ratio;
  final String label;
}

/// Engine ẩn chữ tăng dần sử dụng hoán vị tất định (deterministic shuffle)
/// sao cho khi tăng cấp độ ẩn, mọi từ đã ẩn ở cấp trước đều tiếp tục được ẩn.
class ProgressiveMaskingEngine {
  ProgressiveMaskingEngine({
    required String verseText,
    required int seed,
  }) : tokens = VietnameseTokenizer.tokenize(verseText) {
    final wordIndices = tokens
        .where((t) => t.isWord)
        .map((t) => t.index)
        .toList();
    final rng = Random(seed);
    wordIndices.shuffle(rng);
    _orderedMaskIndices = wordIndices;
  }

  final List<VerseToken> tokens;
  late final List<int> _orderedMaskIndices;

  int get totalWords => _orderedMaskIndices.length;

  /// Trả về tập chỉ số các từ bị ẩn tại cấp độ [level].
  Set<int> maskedIndicesFor(MaskLevel level) {
    if (level == MaskLevel.p0) return const {};
    if (level == MaskLevel.p100) return _orderedMaskIndices.toSet();
    final count = (totalWords * level.ratio).round().clamp(0, totalWords);
    return _orderedMaskIndices.take(count).toSet();
  }

  /// Trả về chuỗi gạch dưới tương ứng độ dài từ (giữ dấu gạch nối với tên riêng).
  static String placeholderForWord(String word) {
    return word.split('-').map((part) {
      final length = part.runes.length.clamp(2, 8);
      return '_' * length;
    }).join('-');
  }
}

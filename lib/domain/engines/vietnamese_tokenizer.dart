/// Đại diện cho một từ trong câu Kinh Thánh kèm tiền tố và hậu tố dấu câu.
class VerseToken {
  const VerseToken({
    required this.index,
    required this.raw,
    required this.leadingPunct,
    required this.word,
    required this.trailingPunct,
  });

  final int index;
  final String raw;
  final String leadingPunct;
  final String word;
  final String trailingPunct;

  bool get isWord => word.isNotEmpty;
}

/// Bộ tách từ chuyên biệt cho tiếng Việt và tên riêng Kinh Thánh có gạch nối
/// (ví dụ: `Giê-hô-va`, `Môi-se`, `Đức Chúa Jêsus`, dấu ngoặc kép `“...”`).
class VietnameseTokenizer {
  VietnameseTokenizer._();

  static final RegExp _tokenPattern = RegExp(
    r'^([^\p{L}\p{N}]*)([\p{L}\p{N}]+(?:-[\p{L}\p{N}]+)*)([^\p{L}\p{N}]*)$',
    unicode: true,
  );

  static List<VerseToken> tokenize(String text) {
    final parts = text.trim().split(RegExp(r'\s+'));
    final tokens = <VerseToken>[];

    for (final raw in parts) {
      if (raw.isEmpty) continue;
      final match = _tokenPattern.firstMatch(raw);
      if (match != null) {
        tokens.add(
          VerseToken(
            index: tokens.length,
            raw: raw,
            leadingPunct: match.group(1) ?? '',
            word: match.group(2) ?? '',
            trailingPunct: match.group(3) ?? '',
          ),
        );
      } else {
        tokens.add(
          VerseToken(
            index: tokens.length,
            raw: raw,
            leadingPunct: raw,
            word: '',
            trailingPunct: '',
          ),
        );
      }
    }
    return tokens;
  }
}

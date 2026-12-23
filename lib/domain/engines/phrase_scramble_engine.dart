import 'dart:math';

class PhraseChunk {
  const PhraseChunk({
    required this.id,
    required this.text,
  });

  final int id;
  final String text;
}

class PhraseScramblePuzzle {
  const PhraseScramblePuzzle({
    required this.correctOrder,
    required this.shuffledChoices,
  });

  final List<PhraseChunk> correctOrder;
  final List<PhraseChunk> shuffledChoices;

  /// Kiểm tra danh sách cụm người dùng sắp xếp có khớp chính xác nội dung thứ tự gốc.
  /// So sánh theo văn bản chuẩn hóa để nếu câu có 2 cụm giống hệt nhau vẫn chấm đúng.
  bool isCorrect(List<PhraseChunk> userOrder) {
    if (userOrder.length != correctOrder.length) return false;
    for (int i = 0; i < correctOrder.length; i++) {
      if (userOrder[i].text != correctOrder[i].text) return false;
    }
    return true;
  }
}

class PhraseScrambleEngine {
  PhraseScrambleEngine._();

  /// Chia câu Kinh Thánh thành 4–8 cụm từ tự nhiên theo dấu câu và cân bằng độ dài,
  /// sau đó xáo trộn đảm bảo khác thứ tự gốc (nếu có >= 2 cụm khác nhau).
  static PhraseScramblePuzzle generate(String verseText, {int? seed}) {
    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    final rawText = verseText.trim();

    // Bước 1: tách thô theo ranh giới dấu phẩy, chấm phẩy, hai chấm, chấm, chấm than, hỏi.
    final clauseRegex =
        RegExp(r'[^,.;:!?]+[,.;:!?]*["”’\x27]*(?:\s+[”’])*');
    final initialClauses = clauseRegex
        .allMatches(rawText)
        .map((m) => m.group(0)?.trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();

    final segments = <String>[];
    for (final clause in initialClauses) {
      final words = clause.split(RegExp(r'\s+'));
      if (words.length <= 6) {
        segments.add(clause);
      } else {
        // Cắt cụm quá dài thành các mảnh 3–5 từ cân đối.
        var idx = 0;
        while (idx < words.length) {
          final remaining = words.length - idx;
          final takeCount = remaining <= 6
              ? remaining
              : remaining <= 8
                  ? (remaining / 2).ceil()
                  : 4;
          segments.add(words.sublist(idx, idx + takeCount).join(' '));
          idx += takeCount;
        }
      }
    }

    // Bước 2: gộp cụm quá ngắn (1–2 từ) vào cụm liền kề nếu cần.
    final merged = <String>[];
    for (final seg in segments) {
      final wordCount = seg.split(RegExp(r'\s+')).length;
      if (wordCount <= 2 && merged.isNotEmpty) {
        merged[merged.length - 1] = '${merged.last} $seg';
      } else {
        merged.add(seg);
      }
    }

    // Nếu cả câu quá ngắn thành <= 2 cụm thì tách theo từ để đủ thách thức.
    final finalStrings = merged.length >= 3
        ? merged
        : _splitEvenlyByWords(rawText, targetChunks: 4);

    final correctOrder = [
      for (int i = 0; i < finalStrings.length; i++)
        PhraseChunk(id: i, text: finalStrings[i]),
    ];

    final shuffled = List<PhraseChunk>.from(correctOrder);
    if (shuffled.length > 1) {
      for (int attempt = 0; attempt < 8; attempt++) {
        shuffled.shuffle(rng);
        final sameOrder = [
          for (int i = 0; i < shuffled.length; i++)
            shuffled[i].text == correctOrder[i].text,
        ].every((b) => b);
        if (!sameOrder) break;
      }
    }

    return PhraseScramblePuzzle(
      correctOrder: correctOrder,
      shuffledChoices: shuffled,
    );
  }

  static List<String> _splitEvenlyByWords(
    String text, {
    required int targetChunks,
  }) {
    final words =
        text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length <= 2) return words;
    final chunkCount = min(targetChunks, max(2, (words.length / 2).floor()));
    final result = <String>[];
    final baseSize = words.length ~/ chunkCount;
    var remainder = words.length % chunkCount;
    var offset = 0;
    for (int i = 0; i < chunkCount; i++) {
      final size = baseSize + (remainder > 0 ? 1 : 0);
      if (remainder > 0) remainder--;
      result.add(words.sublist(offset, offset + size).join(' '));
      offset += size;
    }
    return result;
  }
}

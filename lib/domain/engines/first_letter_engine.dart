import '../../core/utils/vietnamese_text_utils.dart';
import 'vietnamese_tokenizer.dart';

enum FirstLetterResult {
  correct,
  incorrect,
  ignored,
  alreadyComplete,
}

class FirstLetterState {
  const FirstLetterState({
    required this.tokens,
    required this.wordPositions,
    required this.currentWordPointer,
    required this.correctAttempts,
    required this.wrongAttempts,
    required this.hintsUsed,
    required this.lastWrong,
    required this.startedAt,
    this.completedAt,
  });

  final List<VerseToken> tokens;
  final List<int> wordPositions;
  final int currentWordPointer;
  final int correctAttempts;
  final int wrongAttempts;
  final int hintsUsed;
  final bool lastWrong;
  final DateTime startedAt;
  final DateTime? completedAt;

  bool get isComplete => currentWordPointer >= wordPositions.length;

  int get totalWords => wordPositions.length;

  int? get currentTokenIndex =>
      isComplete ? null : wordPositions[currentWordPointer];

  VerseToken? get currentToken =>
      currentTokenIndex != null ? tokens[currentTokenIndex!] : null;

  double get progress =>
      totalWords == 0 ? 1.0 : currentWordPointer / totalWords;

  /// Tỷ lệ chính xác dựa trên số lần gõ đúng so với tổng số lần thử (trừ điểm nhẹ khi dùng gợi ý).
  double get accuracy {
    final total = correctAttempts + wrongAttempts + hintsUsed;
    if (total == 0) return isComplete ? 1.0 : 0.0;
    return (correctAttempts / total).clamp(0.0, 1.0);
  }

  int get elapsedSeconds {
    final end = completedAt ?? DateTime.now();
    return end.difference(startedAt).inSeconds.clamp(1, 3600);
  }

  FirstLetterState copyWith({
    int? currentWordPointer,
    int? correctAttempts,
    int? wrongAttempts,
    int? hintsUsed,
    bool? lastWrong,
    DateTime? completedAt,
  }) {
    return FirstLetterState(
      tokens: tokens,
      wordPositions: wordPositions,
      currentWordPointer: currentWordPointer ?? this.currentWordPointer,
      correctAttempts: correctAttempts ?? this.correctAttempts,
      wrongAttempts: wrongAttempts ?? this.wrongAttempts,
      hintsUsed: hintsUsed ?? this.hintsUsed,
      lastWrong: lastWrong ?? this.lastWrong,
      startedAt: startedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}

class FirstLetterEngine {
  FirstLetterEngine._();

  static FirstLetterState create(String verseText, {DateTime? now}) {
    final tokens = VietnameseTokenizer.tokenize(verseText);
    final wordPositions =
        tokens.where((t) => t.isWord).map((t) => t.index).toList();
    return FirstLetterState(
      tokens: tokens,
      wordPositions: wordPositions,
      currentWordPointer: 0,
      correctAttempts: 0,
      wrongAttempts: 0,
      hintsUsed: 0,
      lastWrong: false,
      startedAt: now ?? DateTime.now(),
    );
  }

  static (FirstLetterState, FirstLetterResult) submitChar(
    FirstLetterState state,
    String typedChar, {
    bool strictMode = false,
    DateTime? now,
  }) {
    if (state.isComplete) {
      return (state, FirstLetterResult.alreadyComplete);
    }

    final clean = typedChar.trim();
    if (clean.isEmpty) {
      return (state, FirstLetterResult.ignored);
    }

    final target = state.currentToken!;
    final matched = VietnameseTextUtils.matchesFirstLetter(
      clean,
      target.word,
      strictMode: strictMode,
    );

    if (matched) {
      final nextPointer = state.currentWordPointer + 1;
      final done = nextPointer >= state.wordPositions.length;
      return (
        state.copyWith(
          currentWordPointer: nextPointer,
          correctAttempts: state.correctAttempts + 1,
          lastWrong: false,
          completedAt: done ? (now ?? DateTime.now()) : null,
        ),
        FirstLetterResult.correct,
      );
    }

    return (
      state.copyWith(
        wrongAttempts: state.wrongAttempts + 1,
        lastWrong: true,
      ),
      FirstLetterResult.incorrect,
    );
  }

  static FirstLetterState revealHint(FirstLetterState state, {DateTime? now}) {
    if (state.isComplete) return state;
    final nextPointer = state.currentWordPointer + 1;
    final done = nextPointer >= state.wordPositions.length;
    return state.copyWith(
      currentWordPointer: nextPointer,
      hintsUsed: state.hintsUsed + 1,
      lastWrong: false,
      completedAt: done ? (now ?? DateTime.now()) : null,
    );
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghi_long_kinh_thanh/domain/engines/fill_blank_engine.dart';
import 'package:ghi_long_kinh_thanh/domain/engines/first_letter_engine.dart';
import 'package:ghi_long_kinh_thanh/domain/engines/phrase_scramble_engine.dart';
import 'package:ghi_long_kinh_thanh/domain/engines/progressive_masking_engine.dart';
import 'package:ghi_long_kinh_thanh/domain/engines/srs_sm2_engine.dart';
import 'package:ghi_long_kinh_thanh/domain/engines/streak_calculator.dart';
import 'package:ghi_long_kinh_thanh/domain/models/srs_progress.dart';
import 'package:ghi_long_kinh_thanh/domain/models/study_session.dart';

void main() {
  group('ProgressiveMaskingEngine', () {
    const text = 'Đức Giê-hô-va là Đấng chăn giữ tôi, Tôi sẽ chẳng thiếu thốn gì.';

    test('higher mask level strictly contains previously masked indices', () {
      final engine = ProgressiveMaskingEngine(verseText: text, seed: 42);
      final p0 = engine.maskedIndicesFor(MaskLevel.p0);
      final p25 = engine.maskedIndicesFor(MaskLevel.p25);
      final p50 = engine.maskedIndicesFor(MaskLevel.p50);
      final p75 = engine.maskedIndicesFor(MaskLevel.p75);
      final p100 = engine.maskedIndicesFor(MaskLevel.p100);

      expect(p0, isEmpty);
      expect(p50.containsAll(p25), isTrue);
      expect(p75.containsAll(p50), isTrue);
      expect(p100.containsAll(p75), isTrue);
      expect(p100.length, engine.totalWords);
    });
  });

  group('FirstLetterEngine', () {
    test('completes verse and tracks accuracy with wrong attempts and hints', () {
      var state = FirstLetterEngine.create('Hãy xin, sẽ được; hãy tìm, sẽ gặp.');
      expect(state.totalWords, 8);

      // Gõ sai 1 lần
      final (sWrong, resWrong) = FirstLetterEngine.submitChar(state, 'z');
      expect(resWrong, FirstLetterResult.incorrect);
      expect(sWrong.wrongAttempts, 1);

      // Gõ đúng từ đầu
      state = sWrong;
      final (s1, res1) = FirstLetterEngine.submitChar(state, 'h');
      expect(res1, FirstLetterResult.correct);
      expect(s1.currentWordPointer, 1);

      // Dùng gợi ý 1 từ
      state = FirstLetterEngine.revealHint(s1);
      expect(state.hintsUsed, 1);
      expect(state.currentWordPointer, 2);

      // Gõ hết các từ còn lại ('s', 'd', 'h', 't', 's', 'g')
      for (final ch in ['s', 'd', 'h', 't', 's', 'g']) {
        final (next, res) = FirstLetterEngine.submitChar(state, ch);
        expect(res, FirstLetterResult.correct);
        state = next;
      }

      expect(state.isComplete, isTrue);
      expect(state.accuracy, closeTo(7 / 9, 0.01));
    });
  });

  group('FillBlankEngine & PhraseScrambleEngine', () {
    const verse =
        'Vì Đức Chúa Trời yêu thương thế gian đến nỗi đã ban Con Một của Ngài, hầu cho hễ ai tin Con ấy không bị hư mất mà được sự sống đời đời.';

    test('FillBlankEngine generates valid blanks and matching word bank', () {
      final puzzle = FillBlankEngine.generate(verse, seed: 7);
      expect(puzzle.blankTokenIndices, isNotEmpty);
      for (final idx in puzzle.blankTokenIndices) {
        final word = puzzle.tokens[idx].word;
        expect(puzzle.wordBank, contains(word));
        expect(puzzle.isAnswerCorrect(idx, word), isTrue);
      }
    });

    test('PhraseScrambleEngine splits and validates ordered chunks', () {
      final puzzle = PhraseScrambleEngine.generate(verse, seed: 9);
      expect(puzzle.correctOrder.length, greaterThanOrEqualTo(3));
      expect(puzzle.isCorrect(puzzle.correctOrder), isTrue);
      expect(puzzle.isCorrect(puzzle.shuffledChoices), isFalse);
    });

    test(
        'PhraseScrambleEngine roundtrips all 66 RVV11 starter verses without detaching quotes',
        () async {
      final rawJson =
          await File('assets/data/rvv11_starter_verses.json').readAsString();
      final items = jsonDecode(rawJson) as List<dynamic>;
      expect(items.length, 66);

      final byId = <String, String>{};
      final punctOnlyRegex = RegExp(r'^[,.;:!?"“”‘’\x27\s-]+$');

      for (final item in items) {
        final map = item as Map<String, dynamic>;
        final id = map['id'] as String;
        final text = map['text'] as String;
        byId[id] = text;

        final puzzle = PhraseScrambleEngine.generate(text, seed: 13);
        final chunks = puzzle.correctOrder;
        expect(
          chunks.map((c) => c.text).join(' '),
          text,
          reason: 'Roundtrip mismatch on $id',
        );
        expect(
          puzzle.isCorrect(chunks),
          isTrue,
          reason: 'isCorrect(correctOrder) failed on $id',
        );
        for (final chunk in chunks) {
          expect(
            chunk.text.startsWith('’') || chunk.text.startsWith('”'),
            isFalse,
            reason: 'Chunk starts with closing quote on $id: "${chunk.text}"',
          );
          expect(
            punctOnlyRegex.hasMatch(chunk.text),
            isFalse,
            reason: 'Punctuation-only chunk on $id: "${chunk.text}"',
          );
        }
      }

      // Check the three nested curly-quote RVV11 verses specifically.
      final mat22Chunks = PhraseScrambleEngine.generate(
        byId['rvv11_mat_22_37_39']!,
        seed: 13,
      ).correctOrder.map((c) => c.text).toList();
      expect(mat22Chunks.any((c) => c.endsWith('ngươi.’')), isTrue);
      expect(mat22Chunks.any((c) => c.startsWith('’')), isFalse);
      expect(mat22Chunks.last.endsWith('mình.’'), isTrue);

      final mat4Chunks = PhraseScrambleEngine.generate(
        byId['rvv11_mat_4_4']!,
        seed: 13,
      ).correctOrder.map((c) => c.text).toList();
      expect(mat4Chunks.last.endsWith('Trời.’ ”'), isTrue);

      final jer33Chunks = PhraseScrambleEngine.generate(
        byId['rvv11_jer_33_3']!,
        seed: 13,
      ).correctOrder.map((c) => c.text).toList();
      expect(jer33Chunks.last.endsWith('biết.’'), isTrue);

      // Opening straight quotes after whitespace must stay with next clause.
      const straightQuoteText = 'A b c d e f. "G h i j k l."';
      final straightChunks = PhraseScrambleEngine.generate(
        straightQuoteText,
        seed: 13,
      ).correctOrder.map((c) => c.text).toList();
      expect(straightChunks.join(' '), straightQuoteText);
      expect(straightChunks.any((c) => c.endsWith('"')), isTrue);
      expect(straightChunks.any((c) => c.endsWith('. "')), isFalse);
    });
  });

  group('SrsSm2Engine', () {
    final now = DateTime(2026, 12, 23, 9, 0);

    test('Good progression increases interval 1 -> 6 -> >14 and masters', () {
      var p = SrsProgress.initial('v1', now: now);
      p = SrsSm2Engine.review(p, ReviewRating.good, now: now);
      expect(p.repetitions, 1);
      expect(p.intervalDays, 1);
      expect(p.status, MasteryStatus.learning);

      p = SrsSm2Engine.review(p, ReviewRating.good, now: now);
      expect(p.repetitions, 2);
      expect(p.intervalDays, 6);

      p = SrsSm2Engine.review(p, ReviewRating.good, now: now);
      expect(p.repetitions, 3);
      expect(p.intervalDays, greaterThanOrEqualTo(14));

      p = SrsSm2Engine.review(p, ReviewRating.good, now: now);
      expect(p.status, MasteryStatus.mastered);
    });

    test('Again resets repetitions and clamps easeFactor >= 1.3', () {
      var p = SrsProgress(
        verseId: 'v1',
        repetitions: 5,
        intervalDays: 30,
        easeFactor: 1.35,
        nextReviewAt: now,
        status: MasteryStatus.mastered,
      );
      p = SrsSm2Engine.review(p, ReviewRating.again, now: now);
      expect(p.repetitions, 0);
      expect(p.intervalDays, 1);
      expect(p.lapses, 1);
      expect(p.easeFactor, greaterThanOrEqualTo(SrsSm2Engine.minEaseFactor));
      expect(p.status, MasteryStatus.learning);
    });
  });

  group('StreakCalculator', () {
    test('calculates current streak, longest streak, and 7-day chart', () {
      final today = DateTime(2026, 12, 23, 10, 0);
      StudySession s(String id, int daysAgo) => StudySession(
            id: id,
            verseId: 'v1',
            mode: PracticeMode.masking,
            accuracy: 1.0,
            durationSeconds: 30,
            ratingQuality: 4,
            completedAt: today.subtract(Duration(days: daysAgo)),
          );

      final summary = StreakCalculator.calculate(
        [
          s('1', 0),
          s('2', 0),
          s('3', 1),
          s('4', 2),
          s('5', 5),
          s('6', 6),
          s('7', 7),
          s('8', 8),
        ],
        now: today,
      );

      expect(summary.reviewsToday, 2);
      expect(summary.currentStreak, 3);
      expect(summary.longestStreak, 4);
      expect(summary.lastSevenDays.length, 7);
      expect(summary.lastSevenDays.last.count, 2);
    });
  });
}

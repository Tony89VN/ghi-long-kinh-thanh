import 'package:flutter_test/flutter_test.dart';
import 'package:ghi_long_kinh_thanh/core/utils/vietnamese_text_utils.dart';

void main() {
  group('VietnameseTextUtils', () {
    test('removeDiacritics handles vowels, tone marks, and đ/Đ', () {
      expect(
        VietnameseTextUtils.removeDiacritics('Đức Chúa Trời yêu thương'),
        'Duc Chua Troi yeu thuong',
      );
      expect(
        VietnameseTextUtils.removeDiacritics('Đấng Giê-hô-va'),
        'Dang Gie-ho-va',
      );
    });

    test('matchesSearch finds Vietnamese verses without diacritics', () {
      const verse = 'Vì Đức Chúa Trời yêu thương thế gian';
      expect(VietnameseTextUtils.matchesSearch(verse, 'duc chua troi'), isTrue);
      expect(VietnameseTextUtils.matchesSearch(verse, 'yeu thuong'), isTrue);
      expect(VietnameseTextUtils.matchesSearch(verse, 'binh an'), isFalse);
    });

    test('matchesFirstLetter flexible mode accepts unaccented typing', () {
      expect(VietnameseTextUtils.matchesFirstLetter('d', 'Đức'), isTrue);
      expect(VietnameseTextUtils.matchesFirstLetter('d', 'đến'), isTrue);
      expect(VietnameseTextUtils.matchesFirstLetter('a', 'Ân'), isTrue);
      expect(VietnameseTextUtils.matchesFirstLetter('e', 'Ê-sai'), isTrue);
      expect(VietnameseTextUtils.matchesFirstLetter('j', 'Jêsus'), isTrue);
      expect(VietnameseTextUtils.matchesFirstLetter('x', 'Đức'), isFalse);
    });

    test('matchesFirstLetter strict mode distinguishes đ/d and â/a', () {
      expect(
        VietnameseTextUtils.matchesFirstLetter('d', 'Đức', strictMode: true),
        isFalse,
      );
      expect(
        VietnameseTextUtils.matchesFirstLetter('đ', 'Đức', strictMode: true),
        isTrue,
      );
      expect(
        VietnameseTextUtils.matchesFirstLetter('a', 'Ân', strictMode: true),
        isFalse,
      );
      expect(
        VietnameseTextUtils.matchesFirstLetter('â', 'Ân', strictMode: true),
        isTrue,
      );
      expect(
        VietnameseTextUtils.matchesFirstLetter('á', 'a', strictMode: true),
        isTrue,
      );
    });

    test('normalizeBookKey resolves hyphenated and Roman numeral books', () {
      expect(
        VietnameseTextUtils.normalizeBookKey('Thi-thiên'),
        VietnameseTextUtils.normalizeBookKey('Thi Thiên'),
      );
      expect(
        VietnameseTextUtils.normalizeBookKey('II Ti-mô-thê'),
        VietnameseTextUtils.normalizeBookKey('2 Ti-mô-thê'),
      );
      expect(
        VietnameseTextUtils.normalizeBookKey('I Cô-rinh-tô'),
        VietnameseTextUtils.normalizeBookKey('1 Cô-rinh-tô'),
      );
    });

    test('formatReferenceForTts formats Roman numerals and ranges naturally', () {
      expect(
        VietnameseTextUtils.formatReferenceForTts('Giăng', 3, '16'),
        'Giăng, chương 3, câu 16',
      );
      expect(
        VietnameseTextUtils.formatReferenceForTts('I Cô-rinh-tô', 13, '4-5'),
        'Một Cô-rinh-tô, chương 13, câu 4 đến 5',
      );
    });
  });
}

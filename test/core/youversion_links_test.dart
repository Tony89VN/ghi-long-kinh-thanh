import 'package:flutter_test/flutter_test.dart';
import 'package:ghi_long_kinh_thanh/core/utils/youversion_links.dart';
import 'package:ghi_long_kinh_thanh/domain/models/bible_book.dart';
import 'package:ghi_long_kinh_thanh/domain/models/memory_verse.dart';

void main() {
  group('YouVersionLinks', () {
    MemoryVerse makeVerse(String code, int chapter, String verse) => MemoryVerse(
          id: 't_${code}_${chapter}_$verse',
          bookCode: code,
          bookName: code,
          chapter: chapter,
          verse: verse,
          text: 'text',
          topic: 'topic',
          testament: Testament.nt,
          createdAt: DateTime(2026),
        );

    test('builds exact VIE2010 Universal Link for single verse and range', () {
      expect(
        YouVersionLinks.verseUri(makeVerse('JHN', 3, '16')).toString(),
        'https://www.bible.com/vi/bible/151/JHN.3.16.VIE2010',
      );
      expect(
        YouVersionLinks.verseUri(makeVerse('EPH', 2, '8-9')).toString(),
        'https://www.bible.com/vi/bible/151/EPH.2.8-9.VIE2010',
      );
      expect(
        YouVersionLinks.verseUri(makeVerse('psa', 23, ' 1 ')).toString(),
        'https://www.bible.com/vi/bible/151/PSA.23.1.VIE2010',
      );
    });

    test('builds exact VIE2010 audio chapter URL and catalog URL', () {
      expect(
        YouVersionLinks.audioChapterUri(makeVerse('JHN', 3, '16')).toString(),
        'https://www.bible.com/vi/audio-bible/151/JHN.3.VIE2010',
      );
      expect(
        YouVersionLinks.audioChapterUri(makeVerse('PSA', 23, '1')).toString(),
        'https://www.bible.com/vi/audio-bible/151/PSA.23.VIE2010',
      );
      expect(
        YouVersionLinks.audioCatalogUri().toString(),
        'https://www.bible.com/vi/audio-bible-app-versions/151-vie2010-the-revised-vietnamese-bible-2010',
      );
    });
  });
}

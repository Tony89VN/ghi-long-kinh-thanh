import '../../domain/models/memory_verse.dart';

/// Tạo đường dẫn chính thức tới bản **Kinh Thánh Tiếng Việt Bản Hiệu Đính 2010 (VIE2010)**
/// trên **YouVersion / Holy Bible App** (id `151`).
///
/// Trên iPhone & iPad đã cài ứng dụng **Holy Bible (YouVersion)**, mở các đường dẫn HTTPS
/// này bằng `LaunchMode.externalApplication` sẽ kích hoạt iOS Universal Link và mở thẳng
/// đúng sách/chương/câu (hoặc chương âm thanh) trong ứng dụng Holy Bible.
class YouVersionLinks {
  YouVersionLinks._();

  static const int vie2010VersionId = 151;
  static const String vie2010Abbr = 'VIE2010';
  static const String _host = 'https://www.bible.com';

  /// Chuẩn hóa chuỗi câu (ví dụ `"16"`, `"8-9"`, `"1, 3-4"`) cho URL YouVersion.
  static String _normalizeVerseSegment(String rawVerse) {
    final cleaned = rawVerse.trim().replaceAll(RegExp(r'\s+'), '');
    return cleaned;
  }

  /// Đường dẫn mở đúng câu bản **VIE2010** trong Holy Bible / bible.com.
  /// Ví dụ: `https://www.bible.com/vi/bible/151/JHN.3.16.VIE2010`
  static Uri verseUri(MemoryVerse verse) {
    final book = verse.bookCode.trim().toUpperCase();
    final versePart = _normalizeVerseSegment(verse.verse);
    if (versePart.isEmpty) {
      return Uri.parse(
        '$_host/vi/bible/$vie2010VersionId/$book.${verse.chapter}.$vie2010Abbr',
      );
    }
    return Uri.parse(
      '$_host/vi/bible/$vie2010VersionId/$book.${verse.chapter}.$versePart.$vie2010Abbr',
    );
  }

  /// Đường dẫn mở đúng chương **Âm thanh (Audio Bible) VIE2010** trong Holy Bible / bible.com.
  /// Ví dụ: `https://www.bible.com/vi/audio-bible/151/JHN.3.VIE2010`
  static Uri audioChapterUri(MemoryVerse verse) {
    final book = verse.bookCode.trim().toUpperCase();
    return Uri.parse(
      '$_host/vi/audio-bible/$vie2010VersionId/$book.${verse.chapter}.$vie2010Abbr',
    );
  }

  /// Trang danh sách toàn bộ sách có audio VIE2010.
  static Uri audioCatalogUri() {
    return Uri.parse(
      '$_host/vi/audio-bible-app-versions/151-vie2010-the-revised-vietnamese-bible-2010',
    );
  }
}

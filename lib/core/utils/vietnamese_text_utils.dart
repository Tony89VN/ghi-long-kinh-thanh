/// Tiện ích xử lý văn bản tiếng Việt cho tìm kiếm không dấu,
/// chuẩn hóa tên sách và so khớp chữ cái đầu khi gõ nhanh.
class VietnameseTextUtils {
  VietnameseTextUtils._();

  static const String _diacriticMapSource =
      'àáạảãâầấậẩẫăằắặẳẵ'
      'èéẹẻẽêềếệểễ'
      'ìíịỉĩ'
      'òóọỏõôồốộổỗơờớợởỡ'
      'ùúụủũưừứựửữ'
      'ỳýỵỷỹ'
      'đ'
      'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴ'
      'ÈÉẸẺẼÊỀẾỆỂỄ'
      'ÌÍỊỈĨ'
      'ÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠ'
      'ÙÚỤỦŨƯỪỨỰỬỮ'
      'ỲÝỴỶỸ'
      'Đ';

  static const String _diacriticMapTarget =
      'aaaaaaaaaaaaaaaaa'
      'eeeeeeeeeee'
      'iiiii'
      'ooooooooooooooooo'
      'uuuuuuuuuuu'
      'yyyyy'
      'd'
      'AAAAAAAAAAAAAAAAA'
      'EEEEEEEEEEE'
      'IIIII'
      'OOOOOOOOOOOOOOOOO'
      'UUUUUUUUUUU'
      'YYYYY'
      'D';

  static final Map<String, String> _charMap = {
    for (int i = 0; i < _diacriticMapSource.length; i++)
      _diacriticMapSource[i]: _diacriticMapTarget[i],
  };

  /// Loại bỏ toàn bộ dấu thanh và dấu mũ tiếng Việt (kể cả đ/Đ → d/D).
  static String removeDiacritics(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(_charMap[ch] ?? ch);
    }
    return buffer.toString();
  }

  /// Chuẩn hóa chuỗi để tìm kiếm không phân biệt hoa/thường, dấu và khoảng trắng dư.
  static String normalizeForSearch(String input) {
    return removeDiacritics(input)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Kiểm tra một từ/cụm có khớp với truy vấn tìm kiếm (có hoặc không dấu).
  static bool matchesSearch(String haystack, String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return true;
    final normHaystack = normalizeForSearch(haystack);
    final normQuery = normalizeForSearch(trimmed);
    if (normQuery.isEmpty) return true;
    return normHaystack.contains(normQuery);
  }

  /// Chuẩn hóa mã/tên sách để ánh xạ khi nhập JSON/CSV.
  static String normalizeBookKey(String input) {
    var normalized = removeDiacritics(input).toLowerCase().trim();
    normalized = normalized.replaceAll(RegExp(r'[-_.\s]+'), '');
    // Chuyển số La Mã đầu tên sách (i, ii, iii) sang 1, 2, 3 để đồng nhất bí danh.
    if (normalized.startsWith('iii')) {
      normalized = '3${normalized.substring(3)}';
    } else if (normalized.startsWith('ii')) {
      normalized = '2${normalized.substring(2)}';
    } else if (normalized.startsWith('i') &&
        normalized.length > 1 &&
        RegExp(r'^(isamu|isuk|icacv|icor|ites|itim|iphi|igian)').hasMatch(normalized)) {
      normalized = '1${normalized.substring(1)}';
    }
    return normalized;
  }

  /// Lấy chữ cái đầu tiên của một từ (bỏ qua dấu ngoặc/dấu câu đầu từ nếu có).
  static String firstLetterOfWord(String word) {
    for (final rune in word.runes) {
      final ch = String.fromCharCode(rune);
      if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(ch)) {
        return ch;
      }
    }
    return word.isNotEmpty ? word[0] : '';
  }

  /// Chuyển ký tự về dạng cơ bản không dấu thanh (giữ nguyên đ, ă, â, ê, ô, ơ, ư nếu strictMode).
  static String _stripToneOnly(String input) {
    const tonePairs = {
      'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
      'ằ': 'ă', 'ắ': 'ă', 'ẳ': 'ă', 'ẵ': 'ă', 'ặ': 'ă',
      'ầ': 'â', 'ấ': 'â', 'ẩ': 'â', 'ẫ': 'â', 'ậ': 'â',
      'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
      'ề': 'ê', 'ế': 'ê', 'ể': 'ê', 'ễ': 'ê', 'ệ': 'ê',
      'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
      'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
      'ồ': 'ô', 'ố': 'ô', 'ổ': 'ô', 'ỗ': 'ô', 'ộ': 'ô',
      'ờ': 'ơ', 'ớ': 'ơ', 'ở': 'ơ', 'ỡ': 'ơ', 'ợ': 'ơ',
      'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
      'ừ': 'ư', 'ứ': 'ư', 'ử': 'ư', 'ữ': 'ư', 'ự': 'ư',
      'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y',
    };
    final lower = input.toLowerCase();
    return tonePairs[lower] ?? lower;
  }

  /// Kiểm tra ký tự người dùng gõ có khớp chữ cái đầu của từ mục tiêu không.
  ///
  /// - [strictMode] = false (mặc định - Linh hoạt): bỏ qua dấu thanh & dấu mũ,
  ///   ví dụ `d` khớp `Đức`/`đến`, `a` khớp `Ân`/`Ánh`, `e` khớp `Ê-sai`, `j` khớp `Jêsus`.
  /// - [strictMode] = true (Chính xác): bỏ dấu thanh nhưng vẫn phân biệt `d`/`đ`, `a`/`ă`/`â`, `e`/`ê`, `o`/`ô`/`ơ`, `u`/`ư`.
  static bool matchesFirstLetter(
    String typedChar,
    String targetWord, {
    bool strictMode = false,
  }) {
    final cleanInput = typedChar.trim();
    if (cleanInput.isEmpty) return false;
    final inputChar = cleanInput.charactersOrFirst();
    final targetFirst = firstLetterOfWord(targetWord);
    if (targetFirst.isEmpty) return false;

    if (strictMode) {
      return _stripToneOnly(inputChar) == _stripToneOnly(targetFirst);
    }

    return removeDiacritics(inputChar).toLowerCase() ==
        removeDiacritics(targetFirst).toLowerCase();
  }

  /// Chuyển địa chỉ câu gốc sang dạng đọc TTS tự nhiên hơn.
  /// Ví dụ: `"Giăng 3:16"` → `"Giăng, chương 3, câu 16"`.
  /// `"I Cô-rinh-tô 13:4-5"` → `"Một Cô-rinh-tô, chương 13, câu 4 đến 5"`.
  static String formatReferenceForTts(String bookName, int chapter, String verse) {
    var spokenBook = bookName;
    if (spokenBook.startsWith('III ')) {
      spokenBook = 'Ba ${spokenBook.substring(4)}';
    } else if (spokenBook.startsWith('II ')) {
      spokenBook = 'Hai ${spokenBook.substring(3)}';
    } else if (spokenBook.startsWith('I ')) {
      spokenBook = 'Một ${spokenBook.substring(2)}';
    }

    final spokenVerse = verse.contains('-')
        ? 'câu ${verse.replaceAll('-', ' đến ')}'
        : 'câu $verse';
    return '$spokenBook, chương $chapter, $spokenVerse';
  }
}

extension _FirstCharExt on String {
  String charactersOrFirst() {
    if (isEmpty) return '';
    return String.fromCharCode(runes.first);
  }
}

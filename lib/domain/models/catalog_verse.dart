class CatalogVerse {
  const CatalogVerse({
    required this.bookCode,
    required this.chapter,
    required this.verse,
    required this.text,
  });

  final String bookCode;
  final int chapter;
  final int verse;
  final String text;

  factory CatalogVerse.fromDb(Map<String, dynamic> map) {
    return CatalogVerse(
      bookCode: map['book_code'] as String,
      chapter: (map['chapter'] as num).toInt(),
      verse: (map['verse'] as num).toInt(),
      text: map['text'] as String,
    );
  }

  Map<String, dynamic> toDb() => {
        'book_code': bookCode,
        'chapter': chapter,
        'verse': verse,
        'text': text,
      };
}

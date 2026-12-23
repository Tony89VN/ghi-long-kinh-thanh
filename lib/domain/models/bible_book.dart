enum Testament {
  ot('OT', 'Cựu Ước'),
  nt('NT', 'Tân Ước');

  const Testament(this.code, this.label);
  final String code;
  final String label;

  static Testament fromCode(String? code) {
    return code?.toUpperCase() == 'NT' ? Testament.nt : Testament.ot;
  }
}

class BibleBook {
  const BibleBook({
    required this.order,
    required this.code,
    required this.name,
    required this.shortName,
    required this.aliases,
    required this.testament,
    required this.chapterCount,
  });

  final int order;
  final String code;
  final String name;
  final String shortName;
  final List<String> aliases;
  final Testament testament;
  final int chapterCount;

  factory BibleBook.fromJson(Map<String, dynamic> json) {
    return BibleBook(
      order: (json['order'] as num).toInt(),
      code: json['code'] as String,
      name: json['name'] as String,
      shortName: json['shortName'] as String? ?? json['name'] as String,
      aliases: (json['aliases'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      testament: Testament.fromCode(json['testament'] as String?),
      chapterCount: (json['chapterCount'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'order': order,
        'code': code,
        'name': name,
        'shortName': shortName,
        'aliases': aliases,
        'testament': testament.code,
        'chapterCount': chapterCount,
      };
}

import '../../core/theme/app_theme.dart';

class AppSettings {
  const AppSettings({
    this.themeChoice = AppThemeChoice.light,
    this.fontScale = 1.0,
    this.strictFirstLetter = false,
    this.dailyGoal = 3,
    this.ttsRate = 0.85,
    this.ttsReadReference = true,
    this.ttsRepeatCount = 1,
  });

  final AppThemeChoice themeChoice;
  final double fontScale;
  final bool strictFirstLetter;
  final int dailyGoal;
  final double ttsRate;
  final bool ttsReadReference;
  final int ttsRepeatCount; // 0 = lặp vô hạn

  AppSettings copyWith({
    AppThemeChoice? themeChoice,
    double? fontScale,
    bool? strictFirstLetter,
    int? dailyGoal,
    double? ttsRate,
    bool? ttsReadReference,
    int? ttsRepeatCount,
  }) {
    return AppSettings(
      themeChoice: themeChoice ?? this.themeChoice,
      fontScale: fontScale ?? this.fontScale,
      strictFirstLetter: strictFirstLetter ?? this.strictFirstLetter,
      dailyGoal: dailyGoal ?? this.dailyGoal,
      ttsRate: ttsRate ?? this.ttsRate,
      ttsReadReference: ttsReadReference ?? this.ttsReadReference,
      ttsRepeatCount: ttsRepeatCount ?? this.ttsRepeatCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeChoice': themeChoice.name,
        'fontScale': fontScale,
        'strictFirstLetter': strictFirstLetter,
        'dailyGoal': dailyGoal,
        'ttsRate': ttsRate,
        'ttsReadReference': ttsReadReference,
        'ttsRepeatCount': ttsRepeatCount,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      themeChoice: AppThemeChoice.fromName(json['themeChoice'] as String?),
      fontScale: ((json['fontScale'] as num?)?.toDouble() ?? 1.0)
          .clamp(0.85, 1.45),
      strictFirstLetter: json['strictFirstLetter'] == true,
      dailyGoal: ((json['dailyGoal'] as num?)?.toInt() ?? 3).clamp(1, 20),
      ttsRate: ((json['ttsRate'] as num?)?.toDouble() ?? 0.85).clamp(0.5, 1.3),
      ttsReadReference: json['ttsReadReference'] != false,
      ttsRepeatCount: (json['ttsRepeatCount'] as num?)?.toInt() ?? 1,
    );
  }
}

import 'package:material_ui/material_ui.dart';

/// Bảng màu Warm Scripture Editorial hỗ trợ 3 chủ đề: Sáng, Giấy kem (Sepia) và Tối.
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.borderControl,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.error,
    required this.errorSoft,
    required this.info,
    required this.infoSoft,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color borderControl;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color error;
  final Color errorSoft;
  final Color info;
  final Color infoSoft;

  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFFAF7F2),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFF2ECE2),
    border: Color(0xFFE4DACB),
    borderControl: Color(0xFF8E8172),
    textPrimary: Color(0xFF1F1B16),
    textSecondary: Color(0xFF5D5348),
    accent: Color(0xFF8C5A2B),
    accentSoft: Color(0xFFF4E6D6),
    onAccent: Color(0xFFFFFFFF),
    success: Color(0xFF246041),
    successSoft: Color(0xFFE2F1E8),
    warning: Color(0xFF9A5B13),
    warningSoft: Color(0xFFFBF0DE),
    error: Color(0xFFA63232),
    errorSoft: Color(0xFFFBE7E7),
    info: Color(0xFF29587A),
    infoSoft: Color(0xFFE5EFF6),
  );

  static const sepia = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFF3EBD8),
    surface: Color(0xFFFAF4E6),
    surfaceMuted: Color(0xFFE9DFC6),
    border: Color(0xFFD6C8A8),
    borderControl: Color(0xFF83735B),
    textPrimary: Color(0xFF2B2118),
    textSecondary: Color(0xFF5F4E3C),
    accent: Color(0xFF7B4A1E),
    accentSoft: Color(0xFFEBD9C0),
    onAccent: Color(0xFFFFFFFF),
    success: Color(0xFF215A3C),
    successSoft: Color(0xFFDCEBE1),
    warning: Color(0xFF8E520E),
    warningSoft: Color(0xFFF4E5C8),
    error: Color(0xFF9B2C2C),
    errorSoft: Color(0xFFF4DCD9),
    info: Color(0xFF244F6E),
    infoSoft: Color(0xFFDDE8EE),
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF141210),
    surface: Color(0xFF1F1C18),
    surfaceMuted: Color(0xFF2B2620),
    border: Color(0xFF3C352C),
    borderControl: Color(0xFF85796A),
    textPrimary: Color(0xFFF2ECE1),
    textSecondary: Color(0xFFC1B5A4),
    accent: Color(0xFFD4A15E),
    accentSoft: Color(0xFF3B2E1E),
    onAccent: Color(0xFF1A140D),
    success: Color(0xFF6CC08E),
    successSoft: Color(0xFF1C3527),
    warning: Color(0xFFE5AE5C),
    warningSoft: Color(0xFF3A2C17),
    error: Color(0xFFEB7D7D),
    errorSoft: Color(0xFF3C2020),
    info: Color(0xFF7CB7E0),
    infoSoft: Color(0xFF1A2D3B),
  );
}

class AppPaletteExtension extends ThemeExtension<AppPaletteExtension> {
  const AppPaletteExtension(this.palette);

  final AppPalette palette;

  @override
  ThemeExtension<AppPaletteExtension> copyWith({AppPalette? palette}) {
    return AppPaletteExtension(palette ?? this.palette);
  }

  @override
  ThemeExtension<AppPaletteExtension> lerp(
    covariant ThemeExtension<AppPaletteExtension>? other,
    double t,
  ) {
    if (other is! AppPaletteExtension) return this;
    return t < 0.5 ? this : other;
  }
}

extension AppPaletteBuildContext on BuildContext {
  AppPalette get palette {
    final ext = Theme.of(this).extension<AppPaletteExtension>();
    return ext?.palette ?? AppPalette.light;
  }
}

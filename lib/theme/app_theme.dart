import 'package:flutter/material.dart';

/// Soft, light palette shared by the pet rail and the settings window.
class AppColors {
  AppColors._();

  static const Color canvas = Color(0xFFF7F4EE);
  static const Color canvasDeep = Color(0xFFF0EAE0);
  static const Color panel = Color(0xFFFFFEFC);
  static const Color card = Color(0xFFFCFAF6);
  static const Color border = Color(0xFFEFE9E1);
  static const Color borderSoft = Color(0xFFF4F0EA);
  static const Color borderStrong = Color(0xFFE4DCEB);

  static const Color ink = Color(0xFF352C47);
  static const Color inkSoft = Color(0xFF6F6680);
  static const Color inkFaint = Color(0xFF9C93AA);

  static const Color lavender = Color(0xFF75609E);
  static const Color lavenderDeep = Color(0xFF5B477F);
  static const Color lavenderMid = Color(0xFF8B76B4);
  static const Color lavenderSoft = Color(0xFFEDE7F6);
  static const Color lavenderMist = Color(0xFFF5F1FA);

  static const Color gold = Color(0xFFD2A24C);
  static const Color goldDeep = Color(0xFFB78633);
  static const Color goldSoft = Color(0xFFF8EFDC);

  static const Color rose = Color(0xFFC25B70);
  static const Color roseSoft = Color(0xFFFBEDF0);
  static const Color success = Color(0xFF4C9870);
  static const Color successSoft = Color(0xFFEAF5EE);
  static const Color amber = Color(0xFFC2873A);
  static const Color amberSoft = Color(0xFFFAF1E1);
}

const List<String> kAppFontFallback = <String>[
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'Segoe UI',
];

ThemeData buildSettingsTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.lavender,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.lavender,
      onPrimary: Colors.white,
      secondary: AppColors.gold,
      surface: AppColors.panel,
      onSurface: AppColors.ink,
      error: AppColors.rose,
    ),
    scaffoldBackgroundColor: AppColors.canvas,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
      fontFamily: 'Microsoft YaHei UI',
      fontFamilyFallback: kAppFontFallback,
    ),
    splashFactory: InkRipple.splashFactory,
    hoverColor: AppColors.lavenderMist.withValues(alpha: 0.7),
    dividerColor: AppColors.border,
  );
}

ThemeData buildPetTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
}

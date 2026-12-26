import 'package:material_ui/material_ui.dart';

class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  static const double minTouchTarget = 48;
  static const double primaryButtonHeight = 56;
}

class AppRadius {
  AppRadius._();

  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double pill = 999;
}

class AppPalette {
  AppPalette._();

  // Light theme neutrals (warm-white surfaces, off-black ink)
  static const Color lightBackground = Color(0xFFF6F6F3);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceTonal = Color(0xFFEDEDEA);
  static const Color lightInk = Color(0xFF141619);
  static const Color lightInkMuted = Color(0xFF5A606A);
  static const Color lightBorder = Color(0xFFE0E2DC);

  // Dark theme neutrals
  static const Color darkBackground = Color(0xFF101214);
  static const Color darkSurface = Color(0xFF181B1F);
  static const Color darkSurfaceTonal = Color(0xFF23272E);
  static const Color darkInk = Color(0xFFF2F3F0);
  static const Color darkInkMuted = Color(0xFF9AA1AC);
  static const Color darkBorder = Color(0xFF2B3038);

  // Single primary accent (emerald)
  static const Color accentLight = Color(0xFF0D7A5F);
  static const Color onAccentLight = Color(0xFFFFFFFF);
  static const Color accentContainerLight = Color(0xFFD8F3EA);
  static const Color onAccentContainerLight = Color(0xFF063B2D);

  static const Color accentDark = Color(0xFF34C79B);
  static const Color onAccentDark = Color(0xFF06261D);
  static const Color accentContainerDark = Color(0xFF0E3D30);
  static const Color onAccentContainerDark = Color(0xFFB5F2DF);

  // Semantic warning (pending / 80% budget)
  static const Color warningLight = Color(0xFF9A4D06);
  static const Color warningBgLight = Color(0xFFFEF3DC);
  static const Color warningDark = Color(0xFFF6B756);
  static const Color warningBgDark = Color(0xFF33250F);

  // Semantic destructive (delete / failed / 100% budget)
  static const Color dangerLight = Color(0xFFB91C1C);
  static const Color dangerBgLight = Color(0xFFFEE2E2);
  static const Color dangerDark = Color(0xFFF87171);
  static const Color dangerBgDark = Color(0xFF3B1517);

  // Curated category colors
  static const List<int> categoryColorValues = <int>[
    0xFF0D7A5F, // Emerald
    0xFF2563EB, // Cobalt
    0xFFD97706, // Amber
    0xFFDC2626, // Crimson
    0xFF7C3AED, // Violet
    0xFF0891B2, // Teal
    0xFFDB2777, // Rose
    0xFF4B5563, // Slate
  ];
}

@immutable
class SpendTrackColors extends ThemeExtension<SpendTrackColors> {
  const SpendTrackColors({
    required this.surfaceTonal,
    required this.inkMuted,
    required this.border,
    required this.warning,
    required this.warningBg,
    required this.danger,
    required this.dangerBg,
  });

  final Color surfaceTonal;
  final Color inkMuted;
  final Color border;
  final Color warning;
  final Color warningBg;
  final Color danger;
  final Color dangerBg;

  static const SpendTrackColors light = SpendTrackColors(
    surfaceTonal: AppPalette.lightSurfaceTonal,
    inkMuted: AppPalette.lightInkMuted,
    border: AppPalette.lightBorder,
    warning: AppPalette.warningLight,
    warningBg: AppPalette.warningBgLight,
    danger: AppPalette.dangerLight,
    dangerBg: AppPalette.dangerBgLight,
  );

  static const SpendTrackColors dark = SpendTrackColors(
    surfaceTonal: AppPalette.darkSurfaceTonal,
    inkMuted: AppPalette.darkInkMuted,
    border: AppPalette.darkBorder,
    warning: AppPalette.warningDark,
    warningBg: AppPalette.warningBgDark,
    danger: AppPalette.dangerDark,
    dangerBg: AppPalette.dangerBgDark,
  );

  @override
  SpendTrackColors copyWith({
    Color? surfaceTonal,
    Color? inkMuted,
    Color? border,
    Color? warning,
    Color? warningBg,
    Color? danger,
    Color? dangerBg,
  }) {
    return SpendTrackColors(
      surfaceTonal: surfaceTonal ?? this.surfaceTonal,
      inkMuted: inkMuted ?? this.inkMuted,
      border: border ?? this.border,
      warning: warning ?? this.warning,
      warningBg: warningBg ?? this.warningBg,
      danger: danger ?? this.danger,
      dangerBg: dangerBg ?? this.dangerBg,
    );
  }

  @override
  SpendTrackColors lerp(ThemeExtension<SpendTrackColors>? other, double t) {
    if (other is! SpendTrackColors) return this;
    return SpendTrackColors(
      surfaceTonal: Color.lerp(surfaceTonal, other.surfaceTonal, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
    );
  }
}

extension SpendTrackThemeX on BuildContext {
  SpendTrackColors get stColors =>
      Theme.of(this).extension<SpendTrackColors>() ?? SpendTrackColors.light;
}

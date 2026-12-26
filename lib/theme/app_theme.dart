import 'package:material_ui/material_ui.dart';
import 'package:spendtrack/theme/app_tokens.dart';

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppPalette.accentLight,
      onPrimary: AppPalette.onAccentLight,
      primaryContainer: AppPalette.accentContainerLight,
      onPrimaryContainer: AppPalette.onAccentContainerLight,
      secondary: AppPalette.lightInk,
      onSecondary: AppPalette.lightSurface,
      secondaryContainer: AppPalette.lightSurfaceTonal,
      onSecondaryContainer: AppPalette.lightInk,
      tertiary: AppPalette.warningLight,
      onTertiary: Colors.white,
      tertiaryContainer: AppPalette.warningBgLight,
      onTertiaryContainer: AppPalette.warningLight,
      error: AppPalette.dangerLight,
      onError: Colors.white,
      errorContainer: AppPalette.dangerBgLight,
      onErrorContainer: AppPalette.dangerLight,
      surface: AppPalette.lightSurface,
      onSurface: AppPalette.lightInk,
      surfaceContainerHighest: AppPalette.lightSurfaceTonal,
      onSurfaceVariant: AppPalette.lightInkMuted,
      outline: AppPalette.lightBorder,
      outlineVariant: AppPalette.lightBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: AppPalette.lightBackground,
      tokens: SpendTrackColors.light,
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppPalette.accentDark,
      onPrimary: AppPalette.onAccentDark,
      primaryContainer: AppPalette.accentContainerDark,
      onPrimaryContainer: AppPalette.onAccentContainerDark,
      secondary: AppPalette.darkInk,
      onSecondary: AppPalette.darkSurface,
      secondaryContainer: AppPalette.darkSurfaceTonal,
      onSecondaryContainer: AppPalette.darkInk,
      tertiary: AppPalette.warningDark,
      onTertiary: AppPalette.darkBackground,
      tertiaryContainer: AppPalette.warningBgDark,
      onTertiaryContainer: AppPalette.warningDark,
      error: AppPalette.dangerDark,
      onError: AppPalette.darkBackground,
      errorContainer: AppPalette.dangerBgDark,
      onErrorContainer: AppPalette.dangerDark,
      surface: AppPalette.darkSurface,
      onSurface: AppPalette.darkInk,
      surfaceContainerHighest: AppPalette.darkSurfaceTonal,
      onSurfaceVariant: AppPalette.darkInkMuted,
      outline: AppPalette.darkBorder,
      outlineVariant: AppPalette.darkBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBg: AppPalette.darkBackground,
      tokens: SpendTrackColors.dark,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBg,
    required SpendTrackColors tokens,
  }) {
    const tabular = <FontFeature>[FontFeature.tabularFigures()];

    final baseText = ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
    ).textTheme;

    final textTheme = baseText.copyWith(
      displaySmall: baseText.displaySmall?.copyWith(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.0,
        height: 1.1,
        fontFeatures: tabular,
        color: colorScheme.onSurface,
      ),
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        fontFeatures: tabular,
        color: colorScheme.onSurface,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        fontFeatures: tabular,
        color: colorScheme.onSurface,
      ),
      titleSmall: baseText.titleSmall?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      bodyMedium: baseText.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.4,
        color: colorScheme.onSurface,
      ),
      bodySmall: baseText.bodySmall?.copyWith(
        fontSize: 12,
        height: 1.35,
        color: tokens.inkMuted,
      ),
      labelLarge: baseText.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[tokens],
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: tokens.border, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.primaryButtonHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.minTouchTarget),
          side: BorderSide(color: tokens.border, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceTonal,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primaryContainer,
        surfaceTintColor: Colors.transparent,
        height: 70,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? colorScheme.primary : tokens.inkMuted,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.lg),
          ),
        ),
      ),
    );
  }
}

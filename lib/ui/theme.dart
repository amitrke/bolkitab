import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Quiet paper-and-ink palette with one teal accent, the same as the sibling
/// app Voice Notes (its `lib/ui/theme.dart`).
ColorScheme _scheme(Brightness b) => b == Brightness.light
    ? const ColorScheme(
        brightness: Brightness.light,
        primary: Color(0xFF0E6B66),
        onPrimary: Colors.white,
        primaryContainer: Color(0xFFDDEFEC),
        onPrimaryContainer: Color(0xFF123B39),
        secondary: Color(0xFF16191D),
        onSecondary: Colors.white,
        secondaryContainer: Color(0xFFE8EAEC),
        onSecondaryContainer: Color(0xFF16191D),
        error: Color(0xFFB3261E),
        onError: Colors.white,
        errorContainer: Color(0xFFFCE4E1),
        onErrorContainer: Color(0xFF5C1510),
        surface: Color(0xFFF5F6F4),
        onSurface: Color(0xFF16191D),
        onSurfaceVariant: Color(0xFF5B6370),
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: Colors.white,
        surfaceContainer: Color(0xFFEEF0F2),
        surfaceContainerHigh: Color(0xFFE8EAEC),
        surfaceContainerHighest: Color(0xFFE3E6EA),
        outline: Color(0xFF9AA1AB),
        outlineVariant: Color(0xFFE3E6EA),
        inverseSurface: Color(0xFF16191D),
        onInverseSurface: Color(0xFFF2F3F1),
      )
    : const ColorScheme(
        brightness: Brightness.dark,
        primary: Color(0xFF5CC8BE),
        onPrimary: Color(0xFF00201E),
        primaryContainer: Color(0xFF12302E),
        onPrimaryContainer: Color(0xFFBFE8E3),
        secondary: Color(0xFFEEF0EE),
        onSecondary: Color(0xFF16191D),
        secondaryContainer: Color(0xFF2A3038),
        onSecondaryContainer: Color(0xFFEEF0EE),
        error: Color(0xFFFF8A7E),
        onError: Color(0xFF3B0905),
        errorContainer: Color(0xFF4A1D19),
        onErrorContainer: Color(0xFFFFDAD5),
        surface: Color(0xFF111417),
        onSurface: Color(0xFFEEF0EE),
        onSurfaceVariant: Color(0xFFA3AAB4),
        surfaceContainerLowest: Color(0xFF0C0E10),
        surfaceContainerLow: Color(0xFF1A1E23),
        surfaceContainer: Color(0xFF1F242A),
        surfaceContainerHigh: Color(0xFF252B32),
        surfaceContainerHighest: Color(0xFF2A3038),
        outline: Color(0xFF6B737E),
        outlineVariant: Color(0xFF2A3038),
        inverseSurface: Color(0xFFEEF0EE),
        onInverseSurface: Color(0xFF16191D),
      );

ThemeData buildTheme(Brightness brightness) {
  final scheme = _scheme(brightness);
  // Button labels replace labelLarge rather than merging with it, so build
  // them from it to keep the font family.
  final label = ThemeData(colorScheme: scheme).textTheme.labelLarge
      ?.copyWith(fontSize: 15, fontWeight: FontWeight.w600);
  final base = ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(64, 48),
        textStyle: label,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
  // Material 3's letter spacing is tuned for Roboto and looks loose in
  // Apple's system font.
  if (defaultTargetPlatform != TargetPlatform.iOS) return base;
  TextStyle? tight(TextStyle? s) => s?.copyWith(letterSpacing: 0);
  final t = base.textTheme;
  return base.copyWith(
    textTheme: t.copyWith(
      headlineSmall: tight(t.headlineSmall),
      titleLarge: tight(t.titleLarge),
      titleMedium: tight(t.titleMedium),
      bodyLarge: tight(t.bodyLarge),
      bodyMedium: tight(t.bodyMedium),
      bodySmall: tight(t.bodySmall),
      labelLarge: tight(t.labelLarge),
    ),
  );
}

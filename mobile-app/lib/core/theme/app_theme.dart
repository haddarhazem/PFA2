import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Material 3 theme for the Bab Sidi Bou world, light and dark.
///
/// The world only contributes palette, type weight and density; every
/// component stays the standard Material one.
class AppTheme {
  static ThemeData get lightTheme => _build(Brightness.light, AppPalette.light);
  static ThemeData get darkTheme => _build(Brightness.dark, AppPalette.dark);

  static const double radius = 12;

  static ThemeData _build(Brightness brightness, AppPalette p) {
    final isDark = brightness == Brightness.dark;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppPalette.light.cobalt,
          brightness: brightness,
        ).copyWith(
          primary: isDark ? p.cobaltText : p.cobalt,
          onPrimary: isDark ? const Color(0xFF0F2D57) : p.onCobalt,
          primaryContainer: isDark
              ? const Color(0xFF2A5A9A)
              : const Color(0xFFDCE6F5),
          onPrimaryContainer: isDark ? p.ink : const Color(0xFF0F2D57),
          secondary: p.inkMuted,
          onSecondary: p.surface,
          error: p.attention,
          onError: isDark ? p.ground : Colors.white,
          surface: p.surface,
          onSurface: p.ink,
          onSurfaceVariant: p.inkMuted,
          surfaceContainerLowest: p.surface,
          surfaceContainerLow: p.surface,
          surfaceContainer: p.surface,
          surfaceContainerHigh: p.surfaceSunk,
          surfaceContainerHighest: p.surfaceSunk,
          outline: isDark ? const Color(0xFF5A7BA8) : const Color(0xFFB4BEC9),
          outlineVariant: p.hairline,
          surfaceTint: Colors.transparent,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );

    final text = base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink);

    final textTheme = text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
      ),
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
      ),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.4),
      bodySmall: text.bodySmall?.copyWith(color: p.inkMuted, height: 1.35),
    );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    const buttonSize = Size(64, 52);
    final buttonText = textTheme.labelLarge?.copyWith(fontSize: 16);

    final filledStyle = FilledButton.styleFrom(
      backgroundColor: p.cobalt,
      foregroundColor: p.onCobalt,
      disabledBackgroundColor: p.hairline,
      disabledForegroundColor: p.inkMuted,
      minimumSize: buttonSize,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      shape: shape,
      textStyle: buttonText,
      elevation: 0,
    );

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: c, width: w),
    );

    return base.copyWith(
      scaffoldBackgroundColor: p.ground,
      textTheme: textTheme,
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.ground,
        foregroundColor: p.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(color: p.ink),
      ),
      filledButtonTheme: FilledButtonThemeData(style: filledStyle),
      // Legacy screens still use ElevatedButton: render it as the filled one.
      elevatedButtonTheme: ElevatedButtonThemeData(style: filledStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: isDark ? p.ink : p.cobalt,
          minimumSize: buttonSize,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          side: BorderSide(color: isDark ? scheme.outline : p.hairline),
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.cobaltText,
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(color: p.inkMuted),
        hintStyle: TextStyle(color: p.inkMuted),
        prefixIconColor: p.inkMuted,
        suffixIconColor: p.inkMuted,
        border: border(isDark ? scheme.outline : p.hairline),
        enabledBorder: border(isDark ? scheme.outline : p.hairline),
        focusedBorder: border(p.cobaltText, 2),
        errorBorder: border(p.attention),
        focusedErrorBorder: border(p.attention, 2),
        errorStyle: TextStyle(color: p.attention),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: p.hairline),
        shape: const StadiumBorder(),
        labelStyle: textTheme.labelLarge?.copyWith(color: p.ink),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        height: 72,
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : p.inkMuted,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.cobalt,
        foregroundColor: p.onCobalt,
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        extendedTextStyle: buttonText,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: p.inkMuted),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFFE8EDF3) : p.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? p.ground : Colors.white,
        ),
        actionTextColor: isDark ? p.cobalt : const Color(0xFF9CC0F0),
        shape: shape,
      ),
      dividerTheme: DividerThemeData(color: p.hairline, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: p.hairline),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.inkMuted,
        textColor: p.ink,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.cobaltText,
        linearTrackColor: p.hairline,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.cobalt : null,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.cobaltText,
        selectionColor: p.cobaltText.withValues(alpha: 0.25),
        selectionHandleColor: p.cobaltText,
      ),
    );
  }
}

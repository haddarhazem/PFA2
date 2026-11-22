import 'package:flutter/material.dart';

/// Bab Sidi Bou palette: whitewash for the paperwork, cobalt for what matters,
/// black iron for the studs, bougainvillea only for what needs the owner.
///
/// Prefer [AppPalette] (theme-aware, light and dark) in new code:
/// `AppPalette.of(context).cobalt`. [AppColors] keeps the light values for
/// screens that have not moved to the theme yet.
class AppColors {
  static const Color primary = Color(0xFF1E5AA8); // cobalt door paint
  static const Color primaryDark = Color(0xFF0F2D57); // night cobalt
  static const Color accent = Color(0xFF0F2D57);

  static const Color background = Color(0xFFF7F8F9); // whitewash
  static const Color surface = Colors.white;

  static const Color textPrimary = Color(0xFF101820); // black iron
  static const Color textSecondary = Color(0xFF55606E);

  static const Color success = Color(0xFF2E7D4F); // verified
  static const Color warning = Color(0xFFA35F00); // amber, AA on white
  static const Color error = Color(0xFFC2185B); // bougainvillea

  static const Color border = Color(0xFFE1E5EA); // hairline
}

/// Theme-aware design tokens. Read with `AppPalette.of(context)`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.ground,
    required this.surface,
    required this.surfaceSunk,
    required this.ink,
    required this.inkMuted,
    required this.hairline,
    required this.cobalt,
    required this.cobaltText,
    required this.onCobalt,
    required this.onCobaltMuted,
    required this.iron,
    required this.studEmpty,
    required this.attention,
    required this.verified,
  });

  /// Page background (whitewash / night).
  final Color ground;

  /// Lists, sheets and inputs.
  final Color surface;

  /// Recessed areas: icon tiles, skeletons, the document frame.
  final Color surfaceSunk;
  final Color ink;
  final Color inkMuted;
  final Color hairline;

  /// The region that matters: header band, primary action, links.
  final Color cobalt;
  final Color cobaltText;
  final Color onCobalt;
  final Color onCobaltMuted;

  /// Filled stud.
  final Color iron;

  /// Stud not reached yet.
  final Color studEmpty;

  /// Bougainvillea: failed, to review, destructive. Nothing else.
  final Color attention;
  final Color verified;

  static const light = AppPalette(
    ground: Color(0xFFF7F8F9),
    surface: Color(0xFFFFFFFF),
    surfaceSunk: Color(0xFFEEF1F4),
    ink: Color(0xFF101820),
    inkMuted: Color(0xFF55606E),
    hairline: Color(0xFFE1E5EA),
    cobalt: Color(0xFF1E5AA8),
    cobaltText: Color(0xFF1E5AA8),
    onCobalt: Color(0xFFFFFFFF),
    onCobaltMuted: Color(0xFFC9D8EE),
    iron: Color(0xFF101820),
    studEmpty: Color(0xFFC5CCD5),
    attention: Color(0xFFC2185B),
    verified: Color(0xFF2E7D4F),
  );

  /// Night cobalt: the dark scheme keeps the door's blue instead of
  /// drifting to slate. Every text token clears 4.5:1 on surfaceSunk.
  static const dark = AppPalette(
    ground: Color(0xFF0F2D57),
    surface: Color(0xFF163A6B),
    surfaceSunk: Color(0xFF1B4377),
    ink: Color(0xFFE8EDF3),
    inkMuted: Color(0xFFA9B8CC),
    hairline: Color(0xFF2A4F82),
    cobalt: Color(0xFF1E5AA8),
    cobaltText: Color(0xFFA4C4EE),
    onCobalt: Color(0xFFFFFFFF),
    onCobaltMuted: Color(0xFFC9D8EE),
    iron: Color(0xFFE8EDF3),
    studEmpty: Color(0xFF4A6A96),
    attention: Color(0xFFF48FB1),
    verified: Color(0xFF6CC08F),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? light;

  @override
  AppPalette copyWith({
    Color? ground,
    Color? surface,
    Color? surfaceSunk,
    Color? ink,
    Color? inkMuted,
    Color? hairline,
    Color? cobalt,
    Color? cobaltText,
    Color? onCobalt,
    Color? onCobaltMuted,
    Color? iron,
    Color? studEmpty,
    Color? attention,
    Color? verified,
  }) {
    return AppPalette(
      ground: ground ?? this.ground,
      surface: surface ?? this.surface,
      surfaceSunk: surfaceSunk ?? this.surfaceSunk,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      hairline: hairline ?? this.hairline,
      cobalt: cobalt ?? this.cobalt,
      cobaltText: cobaltText ?? this.cobaltText,
      onCobalt: onCobalt ?? this.onCobalt,
      onCobaltMuted: onCobaltMuted ?? this.onCobaltMuted,
      iron: iron ?? this.iron,
      studEmpty: studEmpty ?? this.studEmpty,
      attention: attention ?? this.attention,
      verified: verified ?? this.verified,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      ground: l(ground, other.ground),
      surface: l(surface, other.surface),
      surfaceSunk: l(surfaceSunk, other.surfaceSunk),
      ink: l(ink, other.ink),
      inkMuted: l(inkMuted, other.inkMuted),
      hairline: l(hairline, other.hairline),
      cobalt: l(cobalt, other.cobalt),
      cobaltText: l(cobaltText, other.cobaltText),
      onCobalt: l(onCobalt, other.onCobalt),
      onCobaltMuted: l(onCobaltMuted, other.onCobaltMuted),
      iron: l(iron, other.iron),
      studEmpty: l(studEmpty, other.studEmpty),
      attention: l(attention, other.attention),
      verified: l(verified, other.verified),
    );
  }
}

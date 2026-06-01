// lib/theme/app_colors.dart
//
// ─────────────────────────────────────────────────────────────────────────────
// AppColors — central theme extension for consistent dark/light mode colors.
//
// USAGE IN ANY SCREEN:
//   import '../theme/app_colors.dart';
//
//   final c = AppColors.of(context);
//   color: c.cardBg
//   color: c.textPrimary
//   color: c.textSecondary
//   color: c.textHint
//   color: c.surface
//   color: c.divider
//   color: c.iconMuted
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

class AppColors extends ThemeExtension<AppColors> {
  final Color pageBg;
  final Color cardBg;
  final Color surface;
  final Color inputFill;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;
  final Color textHint;
  final Color iconMuted;

  const AppColors({
    required this.pageBg,
    required this.cardBg,
    required this.surface,
    required this.inputFill,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
    required this.textHint,
    required this.iconMuted,
  });

  // ── Quick access ──
  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  // ── Light palette ──
  static const light = AppColors(
    pageBg:        Color(0xFFF6F7FB),
    cardBg:        Colors.white,
    surface:       Colors.white,
    inputFill:     Colors.white,
    divider:       Color(0xFFE8ECF0),
    textPrimary:   Color(0xFF0D1424),
    textSecondary: Color(0xFF5A6478),
    textHint:      Color(0xFF9BA8BB),
    iconMuted:     Color(0xFFAEB8C8),
  );

  // ── Dark palette — Facebook-style deep navy ──
  static const dark = AppColors(
    pageBg:        Color(0xFF0B0F14),
    cardBg:        Color(0xFF121824),
    surface:       Color(0xFF161E2C),
    inputFill:     Color(0xFF161E2C),
    divider:       Color(0xFF1E2A3B),
    textPrimary:   Colors.white,
    textSecondary: Color(0xFF8FA0BA),
    textHint:      Color(0xFF4A5A70),
    iconMuted:     Color(0xFF4A5A70),
  );

  @override
  AppColors copyWith({
    Color? pageBg, Color? cardBg, Color? surface, Color? inputFill,
    Color? divider, Color? textPrimary, Color? textSecondary,
    Color? textHint, Color? iconMuted,
  }) =>
      AppColors(
        pageBg:        pageBg        ?? this.pageBg,
        cardBg:        cardBg        ?? this.cardBg,
        surface:       surface       ?? this.surface,
        inputFill:     inputFill     ?? this.inputFill,
        divider:       divider       ?? this.divider,
        textPrimary:   textPrimary   ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        textHint:      textHint      ?? this.textHint,
        iconMuted:     iconMuted     ?? this.iconMuted,
      );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      pageBg:        Color.lerp(pageBg,        other.pageBg,        t)!,
      cardBg:        Color.lerp(cardBg,        other.cardBg,        t)!,
      surface:       Color.lerp(surface,       other.surface,       t)!,
      inputFill:     Color.lerp(inputFill,     other.inputFill,     t)!,
      divider:       Color.lerp(divider,       other.divider,       t)!,
      textPrimary:   Color.lerp(textPrimary,   other.textPrimary,   t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textHint:      Color.lerp(textHint,      other.textHint,      t)!,
      iconMuted:     Color.lerp(iconMuted,     other.iconMuted,     t)!,
    );
  }
}
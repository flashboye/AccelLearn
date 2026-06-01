// lib/widgets/themed_widgets.dart
//
// ─────────────────────────────────────────────────────────────────────────────
// THEME-AWARE REPLACEMENTS
//
// The dark mode issues across your app are caused by hardcoded colors like
// Colors.white, Colors.grey.shade600, Color(0xFF...) in widget backgrounds
// and text styles. These never change when dark mode is toggled.
//
// This file provides drop-in replacements. Import this wherever you see
// hardcoded colors in cards, list tiles, or containers.
//
// HOW TO FIX ANY SCREEN:
//
//  STEP 1 — Add these imports at the top of the screen:
//    import '../main.dart' show AppColors;
//    import '../widgets/themed_widgets.dart';
//
//  STEP 2 — Replace common patterns:
//
//  BEFORE (broken in dark mode):
//    Container(color: Colors.white, ...)
//  AFTER:
//    Container(color: AppColors.of(context).cardBg, ...)
//
//  BEFORE:
//    Text('hello', style: TextStyle(color: Colors.grey.shade600))
//  AFTER:
//    Text('hello', style: TextStyle(color: AppColors.of(context).textSecondary))
//
//  BEFORE:
//    Card(child: ...)   ← picks up Theme.cardColor automatically ✅
//
//  BEFORE:
//    Container(color: Color(0xFF1C1C1E), ...)  ← hardcoded dark, broken in light
//  AFTER:
//    Container(color: AppColors.of(context).surface, ...)
//
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import '../main.dart' show AppColors;

// ── Themed Card Container ──
// Use this instead of Container(color: Colors.white/hardcoded)
// when you want a card-style surface that respects dark mode.
class ThemedCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? borderRadius;
  final Border? border;
  final List<BoxShadow>? boxShadow;

  const ThemedCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius,
    this.border,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(borderRadius ?? 14),
        border: border ?? Border.all(color: c.divider),
        boxShadow: isDark
            ? null
            : boxShadow ?? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: child,
    );
  }
}

// ── Themed Section Divider ──
class ThemedDivider extends StatelessWidget {
  const ThemedDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      color: AppColors.of(context).divider,
    );
  }
}

// ── Helper extensions for quick access ──
// Usage: context.appColors.cardBg
extension AppColorsContext on BuildContext {
  AppColors get appColors => AppColors.of(this);
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get cardBg => AppColors.of(this).cardBg;
  Color get pageBg => AppColors.of(this).pageBg;
  Color get surface => AppColors.of(this).surface;
  Color get textPrimary => AppColors.of(this).textPrimary;
  Color get textSecondary => AppColors.of(this).textSecondary;
  Color get textHint => AppColors.of(this).textHint;
  Color get dividerColor => AppColors.of(this).divider;
}
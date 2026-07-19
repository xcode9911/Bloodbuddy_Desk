import 'package:flutter/material.dart';

/// Design tokens extracted from Web/src/styles.css :root block.
/// The web default theme is a dark background with RED accents.
class WebTheme {
  // ── Core colors ──────────────────────────────────────────────
  static const Color background    = Color(0xFF1E1616); // oklch(0.13 0.02 20) – dark warm
  static const Color foreground    = Color(0xFFFAF7F7); // oklch(0.98 0.005 20) – near white
  static const Color card          = Color(0xFF2B2020); // oklch(0.17 0.025 20) – dark card
  static const Color cardForeground = Color(0xFFFAF7F7);

  // ── Brand red ────────────────────────────────────────────────
  static const Color primary           = Color(0xFFD11B31); // oklch(0.62 0.24 22) – vivid red
  static const Color primaryLight      = Color(0xFFE8475A); // lighter variant
  static const Color primaryDark       = Color(0xFFAA1527); // darker variant
  static const Color primaryForeground = Color(0xFFFFFFFF);
  static const Color primaryGlow       = Color(0xFFEC5C6E); // oklch(0.72 0.22 15)

  // ── Secondary / muted ────────────────────────────────────────
  static const Color secondary          = Color(0xFF382929); // oklch(0.22 0.03 20)
  static const Color secondaryForeground = Color(0xFFFAF7F7);
  static const Color muted              = Color(0xFF382929);
  static const Color mutedForeground    = Color(0xFFAA9494); // oklch(0.7 0.02 20)

  // ── Accent (warm amber) ──────────────────────────────────────
  static const Color accent             = Color(0xFFD4944A); // oklch(0.75 0.18 55)
  static const Color accentForeground   = Color(0xFF1E1616);

  // ── Status ───────────────────────────────────────────────────
  static const Color error              = Color(0xFFB52020); // oklch(0.55 0.25 25)
  static const Color errorForeground    = Color(0xFFFAF7F7);
  static const Color success            = Color(0xFF16A34A);

  // ── Borders & inputs ─────────────────────────────────────────
  static const Color border             = Color(0xFF453535); // oklch(0.28 0.03 20)
  static const Color inputBackground    = Color(0xFF453535);

  // ── Gradients & effects ──────────────────────────────────────
  static const LinearGradient gradientPrimary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD11B31), Color(0xFF8C1018)],
  );

  static BoxShadow get glowShadow => BoxShadow(
    color: primary.withValues(alpha: 0.45),
    blurRadius: 60,
    spreadRadius: -10,
    offset: const Offset(0, 20),
  );

  // ── Dark theme properties (from .dark block) ─────────────────
  static const Color darkBackground = Color(0xFF181E24); // oklch(0.129 0.042 264.695)
  static const Color darkForeground = Color(0xFFFAFBFB); // oklch(0.984 0.003 247.858)
  static const Color darkPrimary    = Color(0xFFEEF2F6); // oklch(0.929 0.013 255.508)
}


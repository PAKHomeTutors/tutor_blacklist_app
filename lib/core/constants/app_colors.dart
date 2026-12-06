import 'package:flutter/material.dart';

/// Central color palette for the entire app.
///
/// Designed for a premium, eye-friendly experience:
///   - Soft Light Theme  → cool light-grey/blue backgrounds
///   - Deep Dark Theme   → rich, low-glare dark surfaces
///   - Status colors     → vibrant but not neon, readable in both themes
class AppColors {
  AppColors._();

  // ===========================================================================
  // BRAND
  // ===========================================================================
  static const Color primary = Color(0xFF1E3A8A);          // Deep royal blue
  static const Color primaryLight = Color(0xFF3B5BDB);     // Lighter for dark theme
  static const Color primaryDark = Color(0xFF152C6B);      // Darker pressed state
  static const Color accent = Color(0xFF6366F1);           // Indigo accent

  // ===========================================================================
  // STATUS COLORS (vibrant, professional)
  // ===========================================================================
  static const Color blacklisted = Color(0xFFDC2626);      // Rich red
  static const Color greylisted = Color(0xFFF59E0B);       // Warm amber
  static const Color greenlisted = Color(0xFF10B981);      // Emerald green
  static const Color unverified = Color(0xFF64748B);       // Slate grey

  // Status tints (backgrounds for chips/badges)
  static const Color blacklistedTint = Color(0xFFFEE2E2);
  static const Color greylistedTint = Color(0xFFFEF3C7);
  static const Color greenlistedTint = Color(0xFFD1FAE5);
  static const Color unverifiedTint = Color(0xFFF1F5F9);

  // Status tints for dark mode
  static const Color blacklistedTintDark = Color(0xFF3F1D1D);
  static const Color greylistedTintDark = Color(0xFF3F2E10);
  static const Color greenlistedTintDark = Color(0xFF0F3F2C);
  static const Color unverifiedTintDark = Color(0xFF2A2F3A);

  // ===========================================================================
  // LIGHT THEME SURFACES (Soft Light)
  // ===========================================================================
  static const Color lightBackground = Color(0xFFF4F6FB);   // Cool off-white
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFEEF1F8);   // Section headers
  static const Color lightBorder = Color(0xFFE2E6EF);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);

  // ===========================================================================
  // DARK THEME SURFACES (Deep Dark)
  // ===========================================================================
  static const Color darkBackground = Color(0xFF0F141B);    // Deep charcoal-blue
  static const Color darkSurface = Color(0xFF1A202C);       // Card surface
  static const Color darkSurfaceAlt = Color(0xFF252D3A);    // Section headers
  static const Color darkBorder = Color(0xFF2D3748);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
}

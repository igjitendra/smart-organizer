import 'package:flutter/material.dart';

/// Lebar-matched "Industrial Clarity" color palette for Smart Organizer.
abstract final class AppPalette {
  // User-selectable accent options
  static const Color emerald = Color(0xFF16A34A);
  static const Color blue = Color(0xFF2563EB);
  static const Color violet = Color(0xFF7C3AED);
  static const Color amber = Color(0xFFD97706);
  static const Color crimson = Color(0xFFDC2626);

  static const List<Color> accentOptions = <Color>[
    emerald,
    blue,
    violet,
    amber,
    crimson,
  ];

  // Semantic inventory & workflow colors
  static const Color inStockGreen = Color(0xFF22C55E);
  static const Color lowStockAmber = Color(0xFFF59E0B);
  static const Color outOfStockRed = Color(0xFFEF4444);
  static const Color proofBlue = Color(0xFF3B82F6);
  static const Color transferCyan = Color(0xFF06B6D4);

  // Dark theme surfaces
  static const Color darkBackground = Color(0xFF0D0D0D);
  static const Color darkCard = Color(0xFF1A1A1A);
  static const Color darkElevated = Color(0xFF242428);
  static const Color darkBorder = Color(0xFF2C2C30);
  static const Color darkMuted = Color(0xFF9CA3AF);
  static const Color darkText = Color(0xFFF9FAFB);

  // Light theme surfaces
  static const Color lightBackground = Color(0xFFF5F6FA);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightElevated = Color(0xFFEDEDF3);
  static const Color lightBorder = Color(0xFFE2E2EC);
  static const Color lightMuted = Color(0xFF6B7280);
  static const Color lightText = Color(0xFF111827);
}

import 'package:flutter/material.dart';

// 1. YOUR EXACT CSS NAMES
class DipstickColors extends ThemeExtension<DipstickColors> {
  // Backgrounds
  final Color bgPrimary;
  final Color bgSecondary;
  final Color bgTertiary;

  // Text
  final Color textPrimary;
  final Color textSecondary;
  final Color textPlaceholder;
  final Color textInverse;

  // Cards / Inputs
  final Color surface;
  final Color border;

  // Brand
  final Color brand1;
  final Color brand2;
  final Color brand3;

  // Semantic
  final Color success;
  final Color danger;
  final Color warning;
  final Color info;

  // Glows
  final Color focus;
  final Color brandGlow;

  const DipstickColors({
    required this.bgPrimary,
    required this.bgSecondary,
    required this.bgTertiary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textPlaceholder,
    required this.textInverse,
    required this.surface,
    required this.border,
    required this.brand1,
    required this.brand2,
    required this.brand3,
    required this.success,
    required this.danger,
    required this.warning,
    required this.info,
    required this.focus,
    required this.brandGlow,
  });

  @override
  ThemeExtension<DipstickColors> copyWith() => this;

  @override
  ThemeExtension<DipstickColors> lerp(ThemeExtension<DipstickColors>? other, double t) {
    if (other is! DipstickColors) return this;
    
    // t goes from 0.0 to 1.0 over 200ms. 
    // This tells Flutter: "Snap to the new color instantly, do not fade."
    return t < 0.5 ? this : other; 
  }
}

class AppTheme {
  // =========================
  // LIGHT MODE EXACT COLORS
  // =========================
  static final ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: const Color(0xFFCCD7DF), // bgPrimary

    // ADDED: The Hybrid mapping so default widgets use your brand color automatically
    colorScheme: const ColorScheme.light(
      primary: Color(0xFF147A83),       // brand1
      onPrimary: Color(0xFFFFFFFF),     // textInverse
      surface: Color(0xFFFFFFFF),       // surface
      onSurface: Color(0xFF111827),     // textPrimary
    ),

    extensions: const [
      DipstickColors(
        bgPrimary: Color(0xFFCCD7DF),
        bgSecondary: Color(0xFFF3F4F6),
        bgTertiary: Color(0xFFE5E7EB),
        
        textPrimary: Color(0xFF111827),
        textSecondary: Color(0xFF374151),
        textPlaceholder: Color(0xFF9CA3AF),
        textInverse: Color(0xFFFFFFFF),
        
        surface: Color(0xFFFFFFFF),
        border: Color(0xFFBBC4D3),
        
        brand1: Color(0xFF147A83),
        brand2: Color(0xFF147A83),
        brand3: Color(0xFF147A83),
        
        success: Color(0xFF10B981),
        danger: Color(0xFFE07A5F), // TWEAKED: Softer, non-irritating danger tone
        warning: Color(0xFFF59E0B),
        info: Color(0xFF3B82F6),
        
        focus: Color.fromRGBO(245, 158, 11, 0.25),
        brandGlow: Color.fromRGBO(255, 107, 53, 0.05),
      ),
    ],
  );

  // =========================
  // DARK MODE EXACT COLORS
  // =========================
  static final ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF111827), // bgPrimary

    // ADDED: The Hybrid mapping for Dark Mode
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF147A83),       // brand1
      onPrimary: Color(0xFF000000),     // textInverse
      surface: Color(0xFF1F2937),       // surface
      onSurface: Color(0xFFFFFFFF),     // textPrimary
    ),

    extensions: const [
      DipstickColors(
        bgPrimary: Color(0xFF111827),
        bgSecondary: Color(0xFF1F2937),
        bgTertiary: Color(0xFF000000),
        
        textPrimary: Color(0xFFFFFFFF),
        textSecondary: Color(0xFFD1D5DB),
        textPlaceholder: Color(0xFF9AA3B2),
        textInverse: Color(0xFF000000),
        
        surface: Color(0xFF1F2937),
        border: Color(0xFF4B5563),
        
        brand1: Color(0xFF147A83),
        brand2: Color(0xFF147A83),
        brand3: Color(0xFF147A83),
        
        success: Color(0xFF34D399),
        danger: Color(0xFFE28A5D), // TWEAKED: Softer dark-mode danger tone
        warning: Color(0xFFFBBF24),
        info: Color(0xFF60A5FA),
        
        focus: Color.fromRGBO(251, 146, 40, 0.35),
        brandGlow: Color.fromRGBO(255, 107, 53, 0.15),
      ),
    ],
  );
}

// 4. THE SHORTCUT (Paste this at the bottom to make coding easier)
extension DipstickThemeX on BuildContext {
  DipstickColors get dipColors => Theme.of(this).extension<DipstickColors>()!;
}
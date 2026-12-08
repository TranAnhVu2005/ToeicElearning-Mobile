import 'package:flutter/material.dart';

import 'editorial_colors.dart';
import 'editorial_typography.dart';

/// Chủ đề Light Editorial dùng chung cho toàn bộ ứng dụng Flutter.
abstract final class EditorialTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: EditorialColors.accent,
      brightness: Brightness.light,
      surface: EditorialColors.surface,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme.copyWith(
        primary: EditorialColors.accent,
        onPrimary: Colors.white,
        surface: EditorialColors.surface,
        error: EditorialColors.danger,
      ),
      scaffoldBackgroundColor: EditorialColors.canvas,
      textTheme: EditorialTypography.textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: EditorialColors.navBg,
        foregroundColor: EditorialColors.primary,
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: EditorialColors.accent.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? EditorialColors.accent
                : EditorialColors.muted,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w400,
          ),
        ),
      ),
      dividerColor: EditorialColors.line,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: EditorialColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: const BorderSide(color: EditorialColors.lineLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: const BorderSide(color: EditorialColors.lineLight),
        ),
      ),
    );
  }
}

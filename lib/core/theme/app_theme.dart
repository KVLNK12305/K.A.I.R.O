import 'package:flutter/material.dart';
import 'kairo_design_system.dart';

class AppTheme {
  static const Color background = KairoTheme.background;
  static const Color surface = KairoTheme.surface;
  static const Color primary = KairoTheme.textPrimary;
  static const Color secondary = KairoTheme.textSecondary;
  static const Color warning = KairoTheme.warning;
  static const Color success = KairoTheme.success;
  static const Color accent = KairoTheme.observed;
  static const Color border = KairoTheme.border;

  static ThemeData get brutalist => kairo;

  /// Unified shadcn/Radix-inspired dark theme aligned with [KairoTheme] tokens.
  static ThemeData get kairo => ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: KairoTheme.background,
        primaryColor: KairoTheme.textPrimary,
        splashFactory: InkRipple.splashFactory,
        colorScheme: const ColorScheme.dark(
          primary: KairoTheme.textPrimary,
          onPrimary: Colors.black,
          secondary: KairoTheme.observed,
          onSecondary: Colors.black,
          surface: KairoTheme.surface,
          onSurface: KairoTheme.textPrimary,
          error: KairoTheme.warning,
          onError: Colors.black,
          outline: KairoTheme.border,
          outlineVariant: KairoTheme.borderActive,
        ),
        textTheme: const TextTheme(
          displayLarge: KairoTheme.display,
          displayMedium: KairoTheme.title,
          titleLarge: KairoTheme.title,
          bodyLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: KairoTheme.textPrimary),
          bodyMedium: KairoTheme.body,
          labelSmall: KairoTheme.sectionHeader,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: KairoTheme.background,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.4,
            fontFamily: 'monospace',
            color: KairoTheme.textPrimary,
          ),
          iconTheme: IconThemeData(color: KairoTheme.textSecondary, size: 20),
        ),
        cardTheme: CardThemeData(
          color: KairoTheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KairoTheme.radiusMd),
            side: const BorderSide(color: KairoTheme.border, width: 1),
          ),
          margin: EdgeInsets.zero,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: KairoTheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KairoTheme.radiusLg),
            side: const BorderSide(color: KairoTheme.borderActive, width: 1),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: KairoTheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(KairoTheme.radiusLg)),
            side: BorderSide(color: KairoTheme.border, width: 1),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: KairoTheme.textPrimary,
            foregroundColor: Colors.black,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm)),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 11,
              letterSpacing: 1.0,
              fontFamily: 'monospace',
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: KairoTheme.textPrimary,
            side: const BorderSide(color: KairoTheme.border, width: 1),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm)),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 11,
              letterSpacing: 1.0,
              fontFamily: 'monospace',
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: KairoTheme.textSecondary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm)),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 11,
              letterSpacing: 0.8,
              fontFamily: 'monospace',
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: KairoTheme.surfaceElevated,
          contentPadding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
            borderSide: const BorderSide(color: KairoTheme.border, width: 1),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
            borderSide: const BorderSide(color: KairoTheme.border, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
            borderSide: const BorderSide(color: KairoTheme.borderActive, width: 1),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(KairoTheme.radiusSm),
            borderSide: const BorderSide(color: KairoTheme.warning, width: 1),
          ),
          hintStyle: const TextStyle(color: KairoTheme.textFaint, fontSize: 12),
          labelStyle: const TextStyle(
            color: KairoTheme.textMuted,
            fontSize: 10,
            fontFamily: 'monospace',
            fontWeight: FontWeight.w700,
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: KairoTheme.surfaceElevated,
          selectedColor: KairoTheme.textPrimary,
          disabledColor: KairoTheme.surface,
          side: const BorderSide(color: KairoTheme.border, width: 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KairoTheme.radiusSm)),
          labelStyle: const TextStyle(
            color: KairoTheme.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace',
          ),
          secondaryLabelStyle: const TextStyle(
            color: Colors.black,
            fontSize: 11,
            fontWeight: FontWeight.w900,
            fontFamily: 'monospace',
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          showCheckmark: false,
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: KairoTheme.surfaceElevated,
          contentTextStyle: const TextStyle(color: KairoTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w500),
          actionTextColor: KairoTheme.recommended,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KairoTheme.radiusMd),
            side: const BorderSide(color: KairoTheme.borderActive, width: 1),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: KairoTheme.border,
          thickness: 1,
          space: 1,
        ),
        tabBarTheme: const TabBarThemeData(
          labelColor: KairoTheme.textPrimary,
          unselectedLabelColor: KairoTheme.textMuted,
          indicatorColor: KairoTheme.textPrimary,
          dividerColor: KairoTheme.border,
          labelStyle: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, fontFamily: 'monospace', letterSpacing: 1.1),
          unselectedLabelStyle: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, fontFamily: 'monospace', letterSpacing: 1.1),
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: KairoTheme.background,
          selectedItemColor: KairoTheme.textPrimary,
          unselectedItemColor: KairoTheme.textMuted,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
        ),
      );
}

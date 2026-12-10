import 'package:flutter/material.dart';

import 'agrovida_motion.dart';

abstract final class AgroVidaColors {
  static const primary = Color(0xFF14452F);
  static const dark = Color(0xFF033823);
  static const sage = Color(0xFFCBEAD7);
  static const lightGreen = Color(0xFFF1F3EE);
  static const background = Color(0xFFF7F8F5);
  static const ink = Color(0xFF191C1A);
  static const muted = Color(0xFF414943);
  static const line = Color(0xFFC0C9C1);
  static const lineSoft = Color(0xFFE5E7E2);
  static const success = Color(0xFF1E6B45);
  static const successBackground = Color(0xFFD6F2E1);
  static const warning = Color(0xFF8C5A00);
  static const warningBackground = Color(0xFFFDECC8);
  static const offline = Color(0xFF4A5550);
  static const offlineBackground = Color(0xFFE3E7E4);
  static const error = Color(0xFFBA1A1A);
  static const errorBackground = Color(0xFFFFDAD6);
}

abstract final class AgroVidaTheme {
  static const radius = 12.0;
  static const cardRadius = 16.0;
  static const largeRadius = 24.0;
  static const pageMargin = 16.0;
  static const headingFont = 'Geist';
  static const bodyFont = 'Source Sans 3';
  static const codeFont = 'Source Code Pro';
  static const _buttonText = TextStyle(
    fontFamily: bodyFont,
    fontSize: 14,
    fontWeight: FontWeight.w700,
  );

  static ThemeData get light {
    const colors = ColorScheme(
      brightness: Brightness.light,
      primary: AgroVidaColors.primary,
      onPrimary: Colors.white,
      primaryContainer: AgroVidaColors.sage,
      onPrimaryContainer: AgroVidaColors.dark,
      secondary: AgroVidaColors.success,
      onSecondary: Colors.white,
      secondaryContainer: AgroVidaColors.successBackground,
      onSecondaryContainer: AgroVidaColors.dark,
      tertiary: AgroVidaColors.warning,
      onTertiary: Colors.white,
      tertiaryContainer: AgroVidaColors.warningBackground,
      onTertiaryContainer: Color(0xFF4C2C00),
      error: AgroVidaColors.error,
      onError: Colors.white,
      errorContainer: AgroVidaColors.errorBackground,
      onErrorContainer: Color(0xFF6F160F),
      surface: Colors.white,
      surfaceContainerLow: AgroVidaColors.lightGreen,
      surfaceContainer: Color(0xFFEBEDE8),
      surfaceContainerHigh: Color(0xFFE5E7E2),
      surfaceContainerHighest: Color(0xFFDFE1DC),
      onSurface: AgroVidaColors.ink,
      onSurfaceVariant: AgroVidaColors.muted,
      outline: AgroVidaColors.line,
      outlineVariant: AgroVidaColors.lineSoft,
      shadow: Color(0x260E3322),
      scrim: Color(0x660E3322),
      inverseSurface: AgroVidaColors.dark,
      onInverseSurface: Colors.white,
      inversePrimary: Color(0xFFA8D4B7),
      surfaceTint: Colors.transparent,
    );

    const baseTextTheme = TextTheme(
      displaySmall: TextStyle(
        fontFamily: headingFont,
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      headlineSmall: TextStyle(
        fontFamily: headingFont,
        fontSize: 24,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
      ),
      titleLarge: TextStyle(
        fontFamily: headingFont,
        fontSize: 20,
        height: 1.3,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleMedium: TextStyle(
        fontFamily: headingFont,
        fontSize: 16,
        height: 1.25,
        fontWeight: FontWeight.w800,
      ),
      titleSmall: TextStyle(
        fontFamily: headingFont,
        fontSize: 15,
        height: 1.25,
        fontWeight: FontWeight.w800,
      ),
      bodyLarge: TextStyle(fontSize: 16, height: 1.5),
      bodyMedium: TextStyle(fontSize: 14, height: 1.4),
      bodySmall: TextStyle(
        fontSize: 13,
        height: 1.35,
        fontWeight: FontWeight.w500,
      ),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
      labelMedium: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      labelSmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: bodyFont,
      scaffoldBackgroundColor: AgroVidaColors.background,
      textTheme: baseTextTheme.apply(
        bodyColor: AgroVidaColors.ink,
        displayColor: AgroVidaColors.ink,
      ),
      visualDensity: VisualDensity.standard,
    );

    final roundedRectangle = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    final outlinedRectangle = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(cardRadius),
      side: const BorderSide(color: AgroVidaColors.line),
    );

    return base.copyWith(
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          ...base.pageTransitionsTheme.builders,
          TargetPlatform.android: const AgroVidaPageTransitions(),
          TargetPlatform.windows: const AgroVidaPageTransitions(),
          TargetPlatform.linux: const AgroVidaPageTransitions(),
        },
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: AgroVidaColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: headingFont,
          color: AgroVidaColors.ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: Colors.white,
        elevation: 0,
        indicatorColor: AgroVidaColors.sage,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: bodyFont,
            color: states.contains(WidgetState.selected)
                ? AgroVidaColors.primary
                : AgroVidaColors.muted,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AgroVidaColors.primary
                : AgroVidaColors.muted,
            size: 24,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          backgroundColor: AgroVidaColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFA8BCAF),
          disabledForegroundColor: Colors.white,
          shape: roundedRectangle,
          textStyle: _buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          foregroundColor: AgroVidaColors.primary,
          side: const BorderSide(color: AgroVidaColors.primary, width: 1.2),
          shape: roundedRectangle,
          textStyle: _buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: AgroVidaColors.primary,
          textStyle: _buttonText,
          shape: roundedRectangle,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: AgroVidaColors.primary,
          shape: roundedRectangle,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AgroVidaColors.lightGreen,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        labelStyle: const TextStyle(
          color: AgroVidaColors.muted,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        hintStyle: const TextStyle(
          color: Color(0xFF7A877F),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        prefixIconColor: AgroVidaColors.muted,
        suffixIconColor: AgroVidaColors.muted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: const BorderSide(color: AgroVidaColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: const BorderSide(color: AgroVidaColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: const BorderSide(
            color: AgroVidaColors.primary,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: const BorderSide(color: AgroVidaColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: const BorderSide(color: AgroVidaColors.error, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: outlinedRectangle,
      ),
      dividerTheme: const DividerThemeData(
        color: AgroVidaColors.line,
        thickness: 1,
        space: 1,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          shape: WidgetStatePropertyAll(roundedRectangle),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AgroVidaColors.line),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AgroVidaColors.sage
                : Colors.white,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AgroVidaColors.primary
                : AgroVidaColors.muted,
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AgroVidaColors.primary,
        linearTrackColor: AgroVidaColors.sage,
        circularTrackColor: AgroVidaColors.sage,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AgroVidaColors.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(radius)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AgroVidaColors.dark,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: roundedRectangle,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(largeRadius),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(largeRadius),
          ),
        ),
      ),
    );
  }
}

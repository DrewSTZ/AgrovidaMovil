import 'package:flutter/material.dart';

abstract final class AgroVidaColors {
  static const primary = Color(0xFF14452F);
  static const dark = Color(0xFF0E3322);
  static const sage = Color(0xFFDCE8DF);
  static const lightGreen = Color(0xFFEAF1EB);
  static const background = Color(0xFFF6F7F5);
  static const ink = Color(0xFF14231B);
  static const muted = Color(0xFF55655B);
  static const line = Color(0xFFD7DFD9);
  static const lineSoft = Color(0xFFE5EAE6);
  static const success = Color(0xFF1E7B4B);
  static const successBackground = Color(0xFFE8F4EB);
  static const warning = Color(0xFF9A5B00);
  static const warningBackground = Color(0xFFFFF1D6);
  static const error = Color(0xFFB3261E);
  static const errorBackground = Color(0xFFFDE7E5);
}

abstract final class AgroVidaTheme {
  static const radius = 12.0;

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
      headlineSmall: TextStyle(
        fontSize: 22,
        height: 1.18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.35,
      ),
      titleLarge: TextStyle(
        fontSize: 22,
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        height: 1.25,
        fontWeight: FontWeight.w800,
      ),
      titleSmall: TextStyle(
        fontSize: 15,
        height: 1.25,
        fontWeight: FontWeight.w800,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        height: 1.4,
        fontWeight: FontWeight.w500,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.4,
        fontWeight: FontWeight.w500,
      ),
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
    final outlinedRectangle = roundedRectangle.copyWith(
      side: const BorderSide(color: AgroVidaColors.line),
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: AgroVidaColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AgroVidaColors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: Colors.white,
        elevation: 0,
        indicatorColor: Colors.transparent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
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
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          foregroundColor: AgroVidaColors.primary,
          side: const BorderSide(color: AgroVidaColors.primary, width: 1.2),
          shape: roundedRectangle,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: AgroVidaColors.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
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
        fillColor: Colors.white,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
    );
  }
}

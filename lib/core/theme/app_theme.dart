import 'package:flutter/material.dart';

class AppTheme {
  // Brand & Clinical Accent Palette
  static const Color primaryColor = Color(0xFF145BD9);
  static const Color primaryDarkColor = Color(0xFF3B82F6);
  static const Color secondaryColor = Color(0xFF06BDFF);
  static const Color tealAccent = Color(0xFF0D9488);
  static const Color secondaryContainerColor = Color(0xFF06A8E6);
  static const Color tertiaryColor = Color(0xFF8B35EB);
  static const Color errorColor = Color(0xFFD32F2F);
  static const Color darkErrorColor = Color(0xFFF87171);
  static const Color successColor = Color(0xFF16A34A);
  static const Color warningColor = Color(0xFFD97706);
  static const Color buttonColor = Color(0xFF16A34A);

  // Light Theme Surfaces & Ink
  static const Color lightThemeBackgroundColor = Color(0xFFF4F7FB);
  static const Color lightThemeSurfaceColor = Color(0xFFFFFFFF);
  static const Color lightThemeContainerHigh = Color(0xFFEAF0F7);
  static const Color lightThemeBorderColor = Color(0xFFE2E8F0);
  static const Color lightThemePrimaryText = Color(0xFF0F172A);
  static const Color lightThemeSecondaryText = Color(0xFF64748B);

  // Dark Theme Surfaces & Ink (Deep Hospital Slate-Navy)
  static const Color darkThemeBackgroundColor = Color(0xFF0B1220);
  static const Color darkThemeSurfaceColor = Color(0xFF111A2C);
  static const Color darkThemeContainerHigh = Color(0xFF18243A);
  static const Color darkThemeBorderColor = Color(0xFF23324D);
  static const Color darkThemePrimaryText = Color(0xFFF8FAFC);
  static const Color darkThemeSecondaryText = Color(0xFF94A3B8);

  // Pure Dark (OLED Pitch Black #000000) Surfaces
  static const Color pureDarkBackgroundColor = Color(0xFF000000);
  static const Color pureDarkSurfaceColor = Color(0xFF000000);
  static const Color pureDarkContainerHigh = Color(0xFF101010);
  static const Color pureDarkBorderColor = Color(0xFF242424);

  static Color statusColor(String status) {
    switch (status.trim().toLowerCase()) {
      case 'completed':
      case 'appointment completed':
      case 'active':
      case 'passed':
      case 'paid':
      case 'processed':
      case 'received':
      case 'in stock':
        return successColor;
      case 'in progress':
      case 'inprogress':
      case 'in lab':
      case 'next':
      case 'open':
      case 'scheduled':
      case 'booked':
        return primaryColor;
      case 'pending':
      case 'partial':
      case 'waiting':
      case 'rescheduled':
      case 'low stock':
        return warningColor;
      case 'due':
      case 'unpaid':
      case 'cancelled':
      case 'cancel':
      case 'suspended':
      case 'inactive':
      case 'failed':
      case 'out of stock':
        return errorColor;
      default:
        return lightThemeSecondaryText;
    }
  }

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: lightThemeBackgroundColor,
    dividerColor: lightThemeBorderColor,
    colorScheme: const ColorScheme.light(
      primary: primaryColor,
      primaryContainer: Color(0xFFDBEAFE),
      onPrimaryContainer: Color(0xFF0F2D6B),
      secondary: tealAccent,
      onSecondary: lightThemeSecondaryText,
      secondaryContainer: Color(0xFFCCFBF1),
      onSecondaryContainer: Color(0xFF134E4A),
      tertiary: tertiaryColor,
      onTertiary: Colors.white,
      onSurface: lightThemePrimaryText,
      surfaceContainerHighest: lightThemeContainerHigh,
      onSurfaceVariant: lightThemeSecondaryText,
      outline: Color(0xFFCBD5E1),
      outlineVariant: lightThemeBorderColor,
      error: errorColor,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: lightThemeSurfaceColor,
      foregroundColor: lightThemePrimaryText,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 1,
      centerTitle: false,
      titleSpacing: 0,
      titleTextStyle: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      iconTheme: IconThemeData(color: lightThemePrimaryText),
    ),
    cardTheme: CardThemeData(
      color: lightThemeSurfaceColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: lightThemeBorderColor, width: 1),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: lightThemeBorderColor,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: lightThemeSurfaceColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: lightThemeBorderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: lightThemeBorderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: primaryColor, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: lightThemeSurfaceColor,
      selectedColor: primaryColor.withValues(alpha: 0.14),
      side: const BorderSide(color: lightThemeBorderColor),
      labelStyle: const TextStyle(
        color: lightThemePrimaryText,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: const TextStyle(
        color: primaryColor,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: lightThemeSurfaceColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: lightThemeSurfaceColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primaryColor,
        side: const BorderSide(color: lightThemeBorderColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 24,
        fontWeight: FontWeight.w700,
      ),
      headlineMedium: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
      displayLarge: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      displayMedium: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      displaySmall: TextStyle(
        color: lightThemeSecondaryText,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      titleLarge: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 16,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: TextStyle(
        color: lightThemePrimaryText,
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: TextStyle(
        color: lightThemeSecondaryText,
        fontSize: 12,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: TextStyle(
        color: lightThemeSecondaryText,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: TextStyle(
        color: lightThemeSecondaryText,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: TextStyle(
        color: lightThemeSecondaryText,
        fontSize: 11,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  static final ThemeData darkTheme = _buildDarkTheme(
    background: darkThemeBackgroundColor,
    surface: darkThemeSurfaceColor,
    containerHigh: darkThemeContainerHigh,
    border: darkThemeBorderColor,
  );

  static final ThemeData pureDarkTheme = _buildDarkTheme(
    background: pureDarkBackgroundColor,
    surface: pureDarkSurfaceColor,
    containerHigh: pureDarkContainerHigh,
    border: pureDarkBorderColor,
  );

  static ThemeData _buildDarkTheme({
    required Color background,
    required Color surface,
    required Color containerHigh,
    required Color border,
  }) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      dividerColor: border,
      colorScheme: ColorScheme.dark(
        primary: primaryDarkColor,
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFF1E3A5F),
        onPrimaryContainer: const Color(0xFFDBEAFE),
        secondary: secondaryColor,
        onSecondary: darkThemeSecondaryText,
        secondaryContainer: const Color(0xFF134E4A),
        onSecondaryContainer: const Color(0xFFCCFBF1),
        tertiary: const Color(0xFFA855F7),
        onTertiary: Colors.white,
        surface: surface,
        onSurface: darkThemePrimaryText,
        surfaceContainerHighest: containerHigh,
        onSurfaceVariant: darkThemeSecondaryText,
        outline: border,
        outlineVariant: border,
        error: darkErrorColor,
        onError: const Color(0xFF450A0A),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: darkThemePrimaryText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleSpacing: 0,
        titleTextStyle: const TextStyle(
          color: darkThemePrimaryText,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        iconTheme: const IconThemeData(color: darkThemePrimaryText),
      ),
      drawerTheme: DrawerThemeData(backgroundColor: surface),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primaryDarkColor.withValues(alpha: 0.16),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: containerHigh,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: containerHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryDarkColor, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: containerHigh,
        selectedColor: primaryDarkColor.withValues(alpha: 0.24),
        side: BorderSide(color: border),
        labelStyle: const TextStyle(
          color: darkThemePrimaryText,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Color(0xFF93C5FD),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryDarkColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryDarkColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF93C5FD),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
        headlineMedium: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
        headlineSmall: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        displayLarge: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        displayMedium: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        displaySmall: TextStyle(
          color: darkThemeSecondaryText,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        titleLarge: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        titleSmall: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 16,
          fontWeight: FontWeight.w400,
        ),
        bodyMedium: TextStyle(
          color: darkThemePrimaryText,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        bodySmall: TextStyle(
          color: darkThemeSecondaryText,
          fontSize: 12,
          fontWeight: FontWeight.w400,
        ),
        labelLarge: TextStyle(
          color: darkThemeSecondaryText,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        labelMedium: TextStyle(
          color: darkThemeSecondaryText,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        labelSmall: TextStyle(
          color: darkThemeSecondaryText,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

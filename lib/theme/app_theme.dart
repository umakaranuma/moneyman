import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/theme_service.dart';

/// Finzo palette, led by the tangerine of the app icon.
///
/// Orange marks brand and actions only. Income, expense and transfer keep their
/// own hues so a button is never mistaken for a spend alert.
class AppColors {
  // Brand accent. Light mode uses the deeper shade of the icon orange.
  static const Color primaryOnLight = Color(0xFFEA580C);
  static const Color primaryOnDark = Color(0xFFF97316);
  static const Color brandSoftLight = Color(0xFFFFEDD5);
  static const Color brandSoftDark = Color(0xFF431407);
  static const Color onBrandSoftLight = Color(0xFF7C2D12);
  static const Color onBrandSoftDark = Color(0xFFFFEDD5);

  // Money semantics
  static const Color incomeLight = Color(0xFF059669);
  static const Color incomeDark = Color(0xFF34D399);
  static const Color expenseLight = Color(0xFFDC2626);
  static const Color expenseDark = Color(0xFFFB7185);
  static const Color transferLight = Color(0xFF2563EB);
  static const Color transferDark = Color(0xFF60A5FA);
  static const Color incomeContainerLight = Color(0xFFD1FAE5);
  static const Color incomeContainerDark = Color(0xFF064E3B);
  static const Color expenseContainerLight = Color(0xFFFEE2E2);
  static const Color expenseContainerDark = Color(0xFF4C0519);

  // Dark Theme - Backgrounds
  static const Color backgroundDark = Color(0xFF090D16);
  static const Color surfaceDark = Color(0xFF121826);
  static const Color surfaceVariantDark = Color(0xFF263248); // Outlines
  static const Color fillDark = Color(0xFF1B2438); // Tracks, inputs, chips
  static const Color cardBackgroundDark = surfaceDark;

  // Light Theme - Backgrounds
  static const Color backgroundLight = Color(0xFFF8FAFC);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceVariantLight = Color(0xFFE2E8F0); // Outlines
  static const Color fillLight = Color(0xFFF1F5F9); // Tracks, inputs, chips
  static const Color cardBackgroundLight = surfaceLight;

  // Text colors - Dark
  static const Color textPrimaryDark = Color(0xFFF8FAFC);
  static const Color textSecondaryDark = Color(0xFF94A3B8);
  static const Color textMutedDark = Color(0xFF94A3B8);

  // Text colors - Light
  static const Color textPrimaryLight = Color(0xFF0F172A);
  static const Color textSecondaryLight = Color(0xFF64748B);
  static const Color textMutedLight = Color(0xFF64748B);

  static const Color balanceDark = textPrimaryDark;
  static const Color balanceLight = textPrimaryLight;
  static const Color warning = Color(0xFFF59E0B);

  // Category colors - Vibrant multi-color palette for graphs & charts
  static const List<Color> categoryColors = [
    Color(0xFFF97316), // Tangerine
    Color(0xFF2563EB), // Royal Blue
    Color(0xFF059669), // Emerald
    Color(0xFF8B5CF6), // Purple/Violet
    Color(0xFFF59E0B), // Amber/Gold
    Color(0xFF06B6D4), // Cyan/Teal
    Color(0xFFDC2626), // Crimson
    Color(0xFF6366F1), // Indigo
    Color(0xFFD946EF), // Fuchsia
    Color(0xFF0EA5E9), // Sky Blue
    Color(0xFF14B8A6), // Teal
    Color(0xFFEC4899), // Pink
  ];

  // Additional chart colors for more variety
  static const List<Color> chartColors = [
    Color(0xFF3B82F6), // Blue
    Color(0xFFF43F5E), // Rose
    Color(0xFFF59E0B), // Amber
    Color(0xFF8B5CF6), // Violet
    Color(0xFF10B981), // Emerald
    Color(0xFF06B6D4), // Cyan
    Color(0xFFF97316), // Orange
    Color(0xFF6366F1), // Indigo
    Color(0xFFD946EF), // Fuchsia
    Color(0xFF0EA5E9), // Sky Blue
    Color(0xFFEC4899), // Pink
    Color(0xFF14B8A6), // Teal
  ];

  static bool get _isDark => ThemeService().isDarkMode;

  // Brightness-aware accents
  static Color get primary => _isDark ? primaryOnDark : primaryOnLight;
  static Color get primaryLight =>
      _isDark ? const Color(0xFFFB923C) : const Color(0xFFF97316);
  static Color get primaryDark =>
      _isDark ? const Color(0xFFEA580C) : const Color(0xFFC2410C);

  /// Content drawn on top of a [primary] fill.
  static Color get onPrimary => Colors.white;

  /// Warm tint behind selected chips and dates, with its text colour.
  static Color get brandSoft => _isDark ? brandSoftDark : brandSoftLight;
  static Color get onBrandSoft => _isDark ? onBrandSoftDark : onBrandSoftLight;

  static Color get income => _isDark ? incomeDark : incomeLight;
  static Color get expense => _isDark ? expenseDark : expenseLight;
  static Color get incomeContainer =>
      _isDark ? incomeContainerDark : incomeContainerLight;
  static Color get expenseContainer =>
      _isDark ? expenseContainerDark : expenseContainerLight;
  static Color get transfer => _isDark ? transferDark : transferLight;
  static Color get success => income;

  /// Blue accent that the screens no longer reachable from the app still use.
  static Color get secondary => transfer;
  static Color get secondaryLight => const Color(0xFF93C5FD);
  static Color get error => expense;

  /// Content drawn on top of a solid [income], [expense] or [transfer] fill.
  static Color get onAccent => _isDark ? backgroundDark : Colors.white;

  // Surfaces
  static Color get background => _isDark ? backgroundDark : backgroundLight;
  static Color get surface => _isDark ? surfaceDark : surfaceLight;
  static Color get surfaceVariant =>
      _isDark ? surfaceVariantDark : surfaceVariantLight;
  static Color get outline => surfaceVariant;
  static Color get fill => _isDark ? fillDark : fillLight;
  static Color get cardBackground => surface;
  static Color get textPrimary => _isDark ? textPrimaryDark : textPrimaryLight;
  static Color get textSecondary =>
      _isDark ? textSecondaryDark : textSecondaryLight;
  static Color get textMuted => _isDark ? textMutedDark : textMutedLight;
  static Color get balance => textPrimary;
  static Color get navUnselected => textMuted;

  static Color get shimmerBase => _isDark ? surfaceDark : surfaceVariantLight;
  static Color get shimmerHighlight => _isDark ? surfaceVariantDark : fillLight;

  static Color get fab => primary;
  static Color get incomeColor => income;
  static Color get expenseColor => expense;
  static Color get errorColor => error;

  // Static Getters for functional use
  static Color getBackground(Brightness brightness) =>
      brightness == Brightness.dark ? backgroundDark : backgroundLight;
  static Color getSurface(Brightness brightness) =>
      brightness == Brightness.dark ? surfaceDark : surfaceLight;
  static Color getSurfaceVariant(Brightness brightness) =>
      brightness == Brightness.dark ? surfaceVariantDark : surfaceVariantLight;
  static Color getFill(Brightness brightness) =>
      brightness == Brightness.dark ? fillDark : fillLight;
  static Color getTextPrimary(Brightness brightness) =>
      brightness == Brightness.dark ? textPrimaryDark : textPrimaryLight;
  static Color getTextSecondary(Brightness brightness) =>
      brightness == Brightness.dark ? textSecondaryDark : textSecondaryLight;
  static Color getTextMuted(Brightness brightness) =>
      brightness == Brightness.dark ? textMutedDark : textMutedLight;
}

/// Finance roles that [ColorScheme] has no slot for.
@immutable
class FinanceColors extends ThemeExtension<FinanceColors> {
  const FinanceColors({
    required this.income,
    required this.incomeSoft,
    required this.expense,
    required this.expenseSoft,
    required this.brandSoft,
    required this.border,
  });

  final Color income;
  final Color incomeSoft;
  final Color expense;
  final Color expenseSoft;
  final Color brandSoft;
  final Color border;

  static const light = FinanceColors(
    income: AppColors.incomeLight,
    incomeSoft: AppColors.incomeContainerLight,
    expense: AppColors.expenseLight,
    expenseSoft: AppColors.expenseContainerLight,
    brandSoft: AppColors.brandSoftLight,
    border: AppColors.surfaceVariantLight,
  );

  static const dark = FinanceColors(
    income: AppColors.incomeDark,
    incomeSoft: AppColors.incomeContainerDark,
    expense: AppColors.expenseDark,
    expenseSoft: AppColors.expenseContainerDark,
    brandSoft: AppColors.brandSoftDark,
    border: AppColors.surfaceVariantDark,
  );

  @override
  FinanceColors copyWith({
    Color? income,
    Color? incomeSoft,
    Color? expense,
    Color? expenseSoft,
    Color? brandSoft,
    Color? border,
  }) {
    return FinanceColors(
      income: income ?? this.income,
      incomeSoft: incomeSoft ?? this.incomeSoft,
      expense: expense ?? this.expense,
      expenseSoft: expenseSoft ?? this.expenseSoft,
      brandSoft: brandSoft ?? this.brandSoft,
      border: border ?? this.border,
    );
  }

  @override
  FinanceColors lerp(ThemeExtension<FinanceColors>? other, double t) {
    if (other is! FinanceColors) return this;
    return FinanceColors(
      income: Color.lerp(income, other.income, t)!,
      incomeSoft: Color.lerp(incomeSoft, other.incomeSoft, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      expenseSoft: Color.lerp(expenseSoft, other.expenseSoft, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

/// Typography: Red Hat Display for headings, Inter for body copy and numbers.
class AppFonts {
  static TextStyle display({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? letterSpacing,
    double? height,
  }) => GoogleFonts.redHatDisplay(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
    height: height,
  );

  static TextStyle body({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? letterSpacing,
    double? height,
  }) => GoogleFonts.inter(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
    height: height,
  );

  static TextStyle money({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double letterSpacing = 0,
    double? height,
    bool tabular = false,
  }) => GoogleFonts.inter(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
    height: height,
    // Equal-width digits are only for tables: elsewhere the padding around a
    // "1" looks like a gap inside the number.
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  );
}

/// Corner radii shared across the app.
class AppRadius {
  static const double card = 14.0;
  static const double button = 12.0;
  static const double input = 10.0;
  static const double sheet = 20.0;
  static const double chip = 8.0;
}

/// Control sizes shared across the app.
class AppSizes {
  /// Every labelled button. The touch target stays 48 through Material's
  /// padding around it.
  static const double button = 44.0;
  static const double fab = 52.0;
}

class AppTheme {
  static TextTheme _getTextTheme(Brightness brightness) {
    final color = AppColors.getTextPrimary(brightness);
    final secondaryColor = AppColors.getTextSecondary(brightness);
    final mutedColor = AppColors.getTextMuted(brightness);

    TextStyle display(double size, FontWeight weight, [double spacing = 0]) =>
        AppFonts.display(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: spacing,
        );
    TextStyle body(double size, FontWeight weight, Color textColor) =>
        AppFonts.body(fontSize: size, fontWeight: weight, color: textColor);

    return TextTheme(
      displayLarge: display(32, FontWeight.w700, -0.8),
      displayMedium: display(28, FontWeight.w700, -0.5),
      displaySmall: display(24, FontWeight.w700, -0.3),
      headlineLarge: display(22, FontWeight.w700, -0.3),
      headlineMedium: display(20, FontWeight.w700, -0.2),
      headlineSmall: display(18, FontWeight.w700),
      titleLarge: display(18, FontWeight.w700),
      titleMedium: body(16, FontWeight.w600, color),
      titleSmall: body(14, FontWeight.w600, color),
      bodyLarge: body(16, FontWeight.w400, color),
      bodyMedium: body(14, FontWeight.w400, secondaryColor),
      bodySmall: body(12, FontWeight.w400, mutedColor),
      labelLarge: body(14, FontWeight.w600, color),
      labelMedium: body(12, FontWeight.w500, secondaryColor),
      labelSmall: body(11, FontWeight.w500, mutedColor),
    );
  }

  static ThemeData get lightTheme => _buildTheme(Brightness.light);
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final background = AppColors.getBackground(brightness);
    final surface = AppColors.getSurface(brightness);
    final outline = AppColors.getSurfaceVariant(brightness);
    final fill = AppColors.getFill(brightness);
    final textPrimary = AppColors.getTextPrimary(brightness);
    final textSecondary = AppColors.getTextSecondary(brightness);
    final textMuted = AppColors.getTextMuted(brightness);
    final primary = isDark ? AppColors.primaryOnDark : AppColors.primaryOnLight;
    const onPrimary = Colors.white;
    final brandSoft = isDark
        ? AppColors.brandSoftDark
        : AppColors.brandSoftLight;
    final onBrandSoft = isDark
        ? AppColors.onBrandSoftDark
        : AppColors.onBrandSoftLight;
    final income = isDark ? AppColors.incomeDark : AppColors.incomeLight;
    final transfer = isDark ? AppColors.transferDark : AppColors.transferLight;
    final error = isDark ? AppColors.expenseDark : AppColors.expenseLight;

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: color, width: width),
        );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
    );
    final buttonText = AppFonts.body(fontSize: 14, fontWeight: FontWeight.w600);
    const buttonSize = Size(64, AppSizes.button);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 18);

    final scheme =
        (isDark ? const ColorScheme.dark() : const ColorScheme.light())
            .copyWith(
              primary: primary,
              onPrimary: onPrimary,
              primaryContainer: brandSoft,
              onPrimaryContainer: onBrandSoft,
              secondary: income,
              onSecondary: isDark ? const Color(0xFF022C22) : Colors.white,
              secondaryContainer: brandSoft,
              onSecondaryContainer: onBrandSoft,
              tertiary: transfer,
              error: error,
              onError: isDark ? AppColors.expenseContainerDark : Colors.white,
              surface: surface,
              onSurface: textPrimary,
              onSurfaceVariant: textSecondary,
              outline: outline,
              outlineVariant: outline,
              surfaceTint: Colors.transparent,
              surfaceContainerLowest: surface,
              surfaceContainerLow: surface,
              surfaceContainer: surface,
              surfaceContainerHigh: surface,
              surfaceContainerHighest: fill,
            );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: background,
      textTheme: _getTextTheme(brightness),
      colorScheme: scheme,
      extensions: [isDark ? FinanceColors.dark : FinanceColors.light],
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 4,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: textPrimary,
        shape: Border(bottom: BorderSide(color: outline)),
        titleTextStyle: AppFonts.display(color: textPrimary, fontSize: 18),
        iconTheme: IconThemeData(color: textPrimary, size: 22),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: outline),
        ),
      ),
      dividerTheme: DividerThemeData(color: outline, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        border: inputBorder(outline),
        enabledBorder: inputBorder(outline),
        focusedBorder: inputBorder(primary, 1.5),
        errorBorder: inputBorder(error),
        focusedErrorBorder: inputBorder(error, 1.5),
        filled: true,
        fillColor: fill,
        labelStyle: AppFonts.body(color: textSecondary),
        hintStyle: AppFonts.body(color: textMuted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        shape: const StadiumBorder(),
        elevation: 3,
        highlightElevation: 4,
        extendedTextStyle: buttonText,
        sizeConstraints: const BoxConstraints.tightFor(
          width: AppSizes.fab,
          height: AppSizes.fab,
        ),
        extendedSizeConstraints: const BoxConstraints.tightFor(
          height: AppSizes.button,
        ),
        extendedPadding: buttonPadding,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: primary,
        unselectedItemColor: textMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: AppFonts.body(
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: AppFonts.body(fontSize: 11),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: brandSoft,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppFonts.body(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(color: selected ? primary : textMuted, size: 22);
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: outline),
        ),
        elevation: 6,
        titleTextStyle: AppFonts.display(fontSize: 18, color: textPrimary),
        contentTextStyle: AppFonts.body(
          fontSize: 14,
          color: textSecondary,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
        elevation: 8,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(color: outline),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        iconColor: textSecondary,
        titleTextStyle: AppFonts.body(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        subtitleTextStyle: AppFonts.body(fontSize: 12, color: textMuted),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: fill,
        selectedColor: brandSoft,
        checkmarkColor: primary,
        side: BorderSide(color: outline),
        labelStyle: AppFonts.body(color: textPrimary, fontSize: 12),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        // Surface + on-surface text in both modes. (Avoids white-on-white when
        // SnackBar overrides backgroundColor to AppColors.surface in light mode.)
        backgroundColor: surface,
        contentTextStyle: AppFonts.body(
          color: textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: primary,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(color: outline),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: primary,
        unselectedLabelColor: textMuted,
        indicatorColor: primary,
        dividerColor: outline,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: AppFonts.body(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: AppFonts.body(
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: BorderSide(color: outline),
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: buttonText,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? onPrimary : textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? primary : fill,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? primary : outline,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        circularTrackColor: outline,
        linearTrackColor: fill,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shuk visual language based on brand palette:
/// #1B1B1B (Obsidian Dark), #323232 (Charcoal), #FFE7D0 (Warm Cream), #FC6E20 (Vibrant Tangerine Orange)
abstract final class ShukColors {
  // Reference palette from Image 1
  static const dark = Color(0xFF1B1B1B); // #1B1B1B - Deep Obsidian Dark
  static const charcoal = Color(0xFF323232); // #323232 - Secondary Charcoal
  static const cream = Color(0xFFFFE7D0); // #FFE7D0 - Soft Peach Ivory
  static const orange = Color(0xFFFC6E20); // #FC6E20 - Vibrant Tangerine Brand

  // Primary brand mappings
  static const brand = Color(0xFFFC6E20); // Orange brand primary
  static const brandDark = Color(0xFFD6520E);
  static const brandSoft = Color(0xFFFFF1E6); // Soft orange tint
  static const brandGlow = Color(0x33FC6E20);

  // Typography & contrast
  static const ink = Color(0xFF1B1B1B);
  static const inkMuted = Color(0xFF6B7280);
  static const inkFaint = Color(0xFF9CA3AF);
  static const inkCream = Color(0xFFFFE7D0);

  /// App canvas & surfaces
  static const canvas = Color(0xFFFAF7F4);
  static const surface = Colors.white;
  static const surfaceDark = Color(0xFF1B1B1B);
  static const surfaceCharcoal = Color(0xFF323232);
  static const line = Color(0xFFEBE5DF);
  static const lineSoft = Color(0xFFF5EFE9);
  static const field = Color(0xFFF6F3EF);
  static const fieldDark = Color(0xFF2A2A2A);

  static const positive = Color(0xFF059669);
  static const positiveSoft = Color(0xFFF0FDF4);
  static const warning = Color(0xFFF59E0B);
  static const warningSoft = Color(0xFFFFFBEB);
  static const negative = Color(0xFFDC2626);
  static const negativeSoft = Color(0xFFFEF2F2);
  static const negativeBorder = Color(0xFFFECACA);
  static const negativeInk = Color(0xFF991B1B);
}

abstract final class ShukRadius {
  static const field = BorderRadius.all(Radius.circular(14));
  static const card = BorderRadius.all(Radius.circular(20));
  static const pill = BorderRadius.all(Radius.circular(999));
}

/// Hairline-bordered surface used for grouped lists and panels.
class ShukPanel extends StatelessWidget {
  const ShukPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: ShukColors.surface,
        borderRadius: ShukRadius.card,
        border: Border.all(color: ShukColors.line),
      ),
      child: ClipRRect(borderRadius: ShukRadius.card, child: child),
    );
  }
}

ThemeData buildTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: ShukColors.brand,
        brightness: Brightness.light,
      ).copyWith(
        surface: ShukColors.surface,
        onSurface: ShukColors.ink,
        primary: ShukColors.brand,
        onPrimary: Colors.white,
        secondary: ShukColors.charcoal,
        outlineVariant: ShukColors.line,
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Manrope',
  );

  return base.copyWith(
    scaffoldBackgroundColor: ShukColors.canvas,
    canvasColor: ShukColors.canvas,
    splashFactory: InkSparkle.splashFactory,

    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      foregroundColor: ShukColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Manrope',
        color: ShukColors.ink,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      shape: Border(bottom: BorderSide(color: ShukColors.line)),
    ),

    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: const BorderSide(color: ShukColors.line),
      ),
    ),

    dividerTheme: const DividerThemeData(
      color: ShukColors.lineSoft,
      thickness: 1,
      space: 1,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ShukColors.field,
      hintStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: ShukColors.inkFaint,
      ),
      labelStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: ShukColors.inkMuted,
      ),
      floatingLabelStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: ShukColors.brand,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: ShukColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: ShukColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: ShukColors.brand, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: ShukColors.negative),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: ShukColors.negative, width: 1.6),
      ),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ShukColors.brand,
        foregroundColor: Colors.white,
        disabledBackgroundColor: ShukColors.line,
        disabledForegroundColor: ShukColors.inkFaint,
        minimumSize: const Size.fromHeight(50),
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
        ),
        shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ShukColors.ink,
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: ShukColors.line),
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
        ),
        shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ShukColors.brand,
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: ShukColors.brandSoft,
      elevation: 0,
      height: 66,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Manrope',
          fontSize: 11.5,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? ShukColors.brand
              : ShukColors.inkMuted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? ShukColors.brand
              : ShukColors.inkMuted,
        ),
      ),
    ),

    listTileTheme: ListTileThemeData(
      iconColor: ShukColors.inkFaint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      titleTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        color: ShukColors.ink,
        letterSpacing: -0.1,
      ),
      subtitleTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 13,
        color: ShukColors.inkMuted,
      ),
    ),

    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: ShukColors.brand,
      linearTrackColor: ShukColors.lineSoft,
    ),

    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: ShukColors.brand,
      foregroundColor: Colors.white,
      elevation: 2,
    ),

    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.white
            : ShukColors.inkFaint,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? ShukColors.brand
            : ShukColors.line,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),

    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? ShukColors.brand
            : Colors.transparent,
      ),
      side: const BorderSide(color: ShukColors.inkFaint),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),

    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: ShukRadius.card),
    ),

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ShukColors.ink,
      contentTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: Colors.white,
        fontSize: 14.5,
      ),
      shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
    ),

    chipTheme: ChipThemeData(
      backgroundColor: ShukColors.brandSoft,
      side: BorderSide.none,
      labelStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: ShukColors.brand,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      shape: const RoundedRectangleBorder(borderRadius: ShukRadius.pill),
    ),

    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        textStyle: WidgetStateProperty.all(
          const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        side: WidgetStateProperty.all(const BorderSide(color: ShukColors.line)),
      ),
    ),

    textTheme: base.textTheme
        .apply(bodyColor: ShukColors.ink, displayColor: ShukColors.ink)
        .copyWith(
          headlineMedium: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 27,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.2,
          ),
          headlineSmall: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 23,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            height: 1.25,
          ),
          titleLarge: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          titleMedium: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
          titleSmall: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          bodyLarge: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 16,
            height: 1.5,
          ),
          bodyMedium: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 15,
            height: 1.45,
          ),
          bodySmall: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 13,
            height: 1.4,
            color: base.colorScheme.onSurface.withValues(alpha: 0.62),
          ),
          labelLarge: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
          labelSmall: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ShukColors.inkMuted,
          ),
        ),
  );
}

ThemeData buildDarkTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: ShukColors.brand,
        brightness: Brightness.dark,
      ).copyWith(
        surface: const Color(0xFF151515),
        onSurface: const Color(0xFFEDEDED),
        primary: ShukColors.brand,
        onPrimary: Colors.white,
        secondary: ShukColors.cream,
        outlineVariant: const Color(0xFF2C2C2C),
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Manrope',
  );

  return base.copyWith(
    scaffoldBackgroundColor: const Color(0xFF101010),
    canvasColor: const Color(0xFF101010),
    splashFactory: InkSparkle.splashFactory,

    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF151515),
      surfaceTintColor: Colors.transparent,
      foregroundColor: Color(0xFFEDEDED),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Manrope',
        color: Color(0xFFEDEDED),
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      shape: Border(bottom: BorderSide(color: Color(0xFF2C2C2C))),
    ),

    cardTheme: CardThemeData(
      color: const Color(0xFF151515),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: const BorderSide(color: Color(0xFF2C2C2C)),
      ),
    ),

    dividerTheme: const DividerThemeData(
      color: Color(0xFF262626),
      thickness: 1,
      space: 1,
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF1F1F1F),
      hintStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: Color(0xFF6F6F6F),
      ),
      labelStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: Color(0xFFB9B9B9),
      ),
      floatingLabelStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: ShukColors.brand,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: Color(0xFF2C2C2C)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: Color(0xFF2C2C2C)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: ShukColors.brand, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: ShukColors.negative),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: const BorderSide(color: ShukColors.negative, width: 1.6),
      ),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ShukColors.brand,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFF2C2C2C),
        disabledForegroundColor: const Color(0xFF6F6F6F),
        minimumSize: const Size.fromHeight(50),
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
        ),
        shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFEDEDED),
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: Color(0xFF2C2C2C)),
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
        ),
        shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ShukColors.brand,
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),

    listTileTheme: ListTileThemeData(
      iconColor: const Color(0xFF9B9B9B),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      titleTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        color: Color(0xFFEDEDED),
        letterSpacing: -0.1,
      ),
      subtitleTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 13,
        color: Color(0xFF9B9B9B),
      ),
    ),

    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xFF151515),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF151515),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: ShukRadius.card),
    ),

    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFFEDEDED),
      contentTextStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: Color(0xFF101010),
        fontSize: 14.5,
      ),
      shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
    ),

    chipTheme: ChipThemeData(
      backgroundColor: const Color(0xFF2A1A12),
      side: BorderSide.none,
      labelStyle: const TextStyle(
        fontFamily: 'Manrope',
        color: ShukColors.brand,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      shape: const RoundedRectangleBorder(borderRadius: ShukRadius.pill),
    ),

    textTheme: base.textTheme
        .apply(
          bodyColor: const Color(0xFFEDEDED),
          displayColor: const Color(0xFFEDEDED),
        )
        .copyWith(
          headlineMedium: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 27,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.2,
          ),
          headlineSmall: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 23,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            height: 1.25,
          ),
          titleLarge: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          titleMedium: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
          titleSmall: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          bodyLarge: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 16,
            height: 1.5,
          ),
          bodyMedium: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 15,
            height: 1.45,
          ),
          bodySmall: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 13,
            height: 1.4,
            color: base.colorScheme.onSurface.withValues(alpha: 0.62),
          ),
          labelLarge: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
          labelSmall: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF9B9B9B),
          ),
        ),
  );
}

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(this._prefs) : super(ThemeMode.light) {
    _load();
  }

  final SharedPreferences _prefs;
  static const _key = 'theme_mode';

  Future<void> _load() async {
    final value = _prefs.getString(_key);
    if (value == 'dark') {
      state = ThemeMode.dark;
    } else if (value == 'system') {
      state = ThemeMode.system;
    } else {
      state = ThemeMode.light;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    if (mode == ThemeMode.dark) {
      await _prefs.setString(_key, 'dark');
    } else if (mode == ThemeMode.system) {
      await _prefs.setString(_key, 'system');
    } else {
      await _prefs.setString(_key, 'light');
    }
  }

  Future<void> toggle() async {
    if (state == ThemeMode.dark) {
      await setThemeMode(ThemeMode.light);
    } else {
      await setThemeMode(ThemeMode.dark);
    }
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be initialized in main');
});

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((
  ref,
) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ThemeModeNotifier(prefs);
});

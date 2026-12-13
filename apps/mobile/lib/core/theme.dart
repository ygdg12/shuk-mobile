import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class ShukPaletteStore {
  static ShukPalette current = appPalettes.first;

  static ShukPalette apply(String name) {
    current = paletteByName(name) ?? appPalettes.first;
    return current;
  }
}

@immutable
class ShukPalette {
  const ShukPalette({
    required this.name,
    required this.label,
    required this.seed,
    this.brightness = Brightness.light,
    this.canvasColor,
    this.surfaceColor,
    this.inkColor,
    this.brandColor,
    this.accentColor,
  });

  final String name;
  final String label;
  final Color seed;
  final Brightness brightness;
  final Color? canvasColor;
  final Color? surfaceColor;
  final Color? inkColor;
  final Color? brandColor;
  final Color? accentColor;

  bool get isDark => brightness == Brightness.dark;

  ShukPalette withBrightness(Brightness value) {
    if (value == brightness) return this;
    return ShukPalette(
      name: name,
      label: label,
      seed: seed,
      brightness: value,
      brandColor: brandColor,
      accentColor: accentColor,
    );
  }

  Color _shade(Color color, double amount) =>
      Color.lerp(color, Colors.black, amount)!;
  Color _tint(Color color, double amount) =>
      Color.lerp(color, Colors.white, amount)!;

  Color get primary => brandColor ?? seed;
  Color get onPrimary => Colors.white;
  Color get secondary => accentColor ?? (isDark ? _tint(seed, 0.3) : _shade(seed, 0.2));
  Color get tertiary => _shade(seed, 0.15);
  Color get surface =>
      surfaceColor ?? (isDark ? const Color(0xFF35333A) : Colors.white);
  Color get canvas =>
      canvasColor ?? (isDark ? const Color(0xFF29272B) : const Color(0xFFF8F6F2));
  Color get line => isDark
      ? Color.lerp(surface, Colors.white, 0.11)!
      : const Color(0xFFE9E5E0);
  Color get lineSoft => isDark
      ? Color.lerp(surface, Colors.white, 0.06)!
      : const Color(0xFFF2EFEB);
  Color get field => isDark
      ? Color.lerp(canvas, surface, 0.65)!
      : const Color(0xFFF3F1ED);
  Color get ink =>
      inkColor ?? (isDark ? const Color(0xFFF8F6F2) : const Color(0xFF29272B));
  Color get inkMuted => ink.withValues(alpha: isDark ? 0.72 : 0.68);
  Color get inkFaint => ink.withValues(alpha: isDark ? 0.50 : 0.46);
  Color get brand => primary;
  Color get brandDark => isDark ? _tint(primary, 0.34) : _shade(primary, 0.24);
  Color get brandSoft => primary.withValues(alpha: isDark ? 0.24 : 0.14);
  Color get brandGlow => primary.withValues(alpha: 0.25);
  Color get positive =>
      isDark ? const Color(0xFF6EE7B7) : const Color(0xFF059669);
  Color get positiveSoft => positive.withValues(alpha: 0.12);
  Color get warning =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFF2B632);
  Color get warningSoft => warning.withValues(alpha: 0.14);
  Color get negative =>
      isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
  Color get negativeSoft => negative.withValues(alpha: 0.1);
  Color get negativeBorder => negative.withValues(alpha: 0.28);
  Color get negativeInk =>
      isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B);
}

const appPalettes = <ShukPalette>[
  // 5 Light Themes
  ShukPalette(
    name: 'light',
    label: 'Light',
    seed: Color(0xFF8B6FA8),
    brightness: Brightness.light,
    canvasColor: Color(0xFFF8F6F2),
    surfaceColor: Colors.white,
    inkColor: Color(0xFF29272B),
    brandColor: Color(0xFF8B6FA8),
    accentColor: Color(0xFFB9A7D5),
  ),
  ShukPalette(
    name: 'garden',
    label: 'Garden',
    seed: Color(0xFF5C7F67),
    brightness: Brightness.light,
    canvasColor: Color(0xFFF4F6F4),
    surfaceColor: Colors.white,
    inkColor: Color(0xFF1C2820),
    brandColor: Color(0xFF5C7F67),
    accentColor: Color(0xFF8DA995),
  ),
  ShukPalette(
    name: 'silk',
    label: 'Silk',
    seed: Color(0xFF6366F1),
    brightness: Brightness.light,
    canvasColor: Color(0xFFFAFAFA),
    surfaceColor: Colors.white,
    inkColor: Color(0xFF1E1B4B),
    brandColor: Color(0xFF6366F1),
    accentColor: Color(0xFFA855F7),
  ),
  ShukPalette(
    name: 'winter',
    label: 'Winter',
    seed: Color(0xFF2563EB),
    brightness: Brightness.light,
    canvasColor: Color(0xFFF0F7FF),
    surfaceColor: Colors.white,
    inkColor: Color(0xFF0F172A),
    brandColor: Color(0xFF2563EB),
    accentColor: Color(0xFF463AA2),
  ),
  ShukPalette(
    name: 'caramellatte',
    label: 'Caramel Latte',
    seed: Color(0xFF9C6B49),
    brightness: Brightness.light,
    canvasColor: Color(0xFFF7F3EE),
    surfaceColor: Colors.white,
    inkColor: Color(0xFF3C2415),
    brandColor: Color(0xFF9C6B49),
    accentColor: Color(0xFFE28D76),
  ),
  // 5 Dark Themes
  ShukPalette(
    name: 'dark',
    label: 'Dark',
    seed: Color(0xFF8B6FA8),
    brightness: Brightness.dark,
    canvasColor: Color(0xFF29272B),
    surfaceColor: Color(0xFF35333A),
    inkColor: Colors.white,
    brandColor: Color(0xFF8B6FA8),
    accentColor: Color(0xFFB9A7D5),
  ),
  ShukPalette(
    name: 'coffee',
    label: 'Coffee',
    seed: Color(0xFFC47D3B),
    brightness: Brightness.dark,
    canvasColor: Color(0xFF20161F),
    surfaceColor: Color(0xFF2E1F2C),
    inkColor: Color(0xFFF5EDE0),
    brandColor: Color(0xFFC47D3B),
    accentColor: Color(0xFFDB924B),
  ),
  ShukPalette(
    name: 'nord',
    label: 'Nord',
    seed: Color(0xFF5E81AC),
    brightness: Brightness.dark,
    canvasColor: Color(0xFF2E3440),
    surfaceColor: Color(0xFF3B4252),
    inkColor: Color(0xFFECEFF4),
    brandColor: Color(0xFF5E81AC),
    accentColor: Color(0xFF88C0D0),
  ),
  ShukPalette(
    name: 'forest',
    label: 'Forest',
    seed: Color(0xFF16A34A),
    brightness: Brightness.dark,
    canvasColor: Color(0xFF141916),
    surfaceColor: Color(0xFF1F2823),
    inkColor: Color(0xFFE6F4ED),
    brandColor: Color(0xFF16A34A),
    accentColor: Color(0xFF34D399),
  ),
  ShukPalette(
    name: 'dracula',
    label: 'Dracula',
    seed: Color(0xFF9D6FE8),
    brightness: Brightness.dark,
    canvasColor: Color(0xFF282A36),
    surfaceColor: Color(0xFF343746),
    inkColor: Color(0xFFF8F8F2),
    brandColor: Color(0xFF9D6FE8),
    accentColor: Color(0xFFFF79C6),
  ),
];

ShukPalette? paletteByName(String name) {
  for (final palette in appPalettes) {
    if (palette.name == name) return palette;
  }
  return null;
}

abstract final class ShukColors {
  // Brand invariants
  static const dark = Color(0xFF29272B);
  static const charcoal = Color(0xFF3A383D);
  static const cream = Color(0xFFE9DDE3);
  static const orange = Color(0xFFB9A7D5);
  static const lavender = Color(0xFFB9A7D5);
  static const gold = Color(0xFFF2B632);
  static const sage = Color(0xFFDCE8DF);
  static const dustyRose = Color(0xFFE9DDE3);
  static const ivory = Color(0xFFF8F6F2);

  // Dynamic theme-aware palette colors
  static Color get brand => ShukPaletteStore.current.brand;
  static Color get brandDark => ShukPaletteStore.current.brandDark;
  static Color get brandSoft => ShukPaletteStore.current.brandSoft;
  static Color get brandGlow => ShukPaletteStore.current.brandGlow;
  static Color get ink => ShukPaletteStore.current.ink;
  static Color get inkMuted => ShukPaletteStore.current.inkMuted;
  static Color get inkFaint => ShukPaletteStore.current.inkFaint;
  static Color get inkCream => const Color(0xFFF8F6F2);
  static Color get canvas => ShukPaletteStore.current.canvas;
  static Color get surface => ShukPaletteStore.current.surface;
  static Color get surfaceDark => const Color(0xFF29272B);
  static Color get surfaceCharcoal => const Color(0xFF3A383D);
  static Color get line => ShukPaletteStore.current.line;
  static Color get lineSoft => ShukPaletteStore.current.lineSoft;
  static Color get field => ShukPaletteStore.current.field;
  static Color get fieldDark => const Color(0xFF35333A);

  static Color get positive => ShukPaletteStore.current.positive;
  static Color get positiveSoft => ShukPaletteStore.current.positiveSoft;
  static Color get warning => ShukPaletteStore.current.warning;
  static Color get warningSoft => ShukPaletteStore.current.warningSoft;
  static Color get negative => ShukPaletteStore.current.negative;
  static Color get negativeSoft => ShukPaletteStore.current.negativeSoft;
  static Color get negativeBorder => ShukPaletteStore.current.negativeBorder;
  static Color get negativeInk => ShukPaletteStore.current.negativeInk;
}

abstract final class ShukRadius {
  static const field = BorderRadius.all(Radius.circular(14));
  static const card = BorderRadius.all(Radius.circular(20));
  static const pill = BorderRadius.all(Radius.circular(999));
}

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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: ShukRadius.card,
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: ShukRadius.card, child: child),
    );
  }
}

ThemeData buildTheme([ShukPalette? palette]) {
  final active = palette ?? ShukPaletteStore.current;
  ShukPaletteStore.current = active;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: active.primary,
        brightness: active.brightness,
      ).copyWith(
        surface: ShukColors.surface,
        onSurface: ShukColors.ink,
        primary: ShukColors.brand,
        onPrimary: active.onPrimary,
        secondary: ShukColors.brandDark,
        tertiary: ShukColors.lavender,
        outlineVariant: ShukColors.line,
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Space Grotesk',
  );

  return base.copyWith(
    scaffoldBackgroundColor: ShukColors.canvas,
    canvasColor: ShukColors.canvas,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: ShukColors.canvas,
      surfaceTintColor: Colors.transparent,
      foregroundColor: ShukColors.brandDark,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Space Grotesk',
        color: ShukColors.brandDark,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      shape: Border(bottom: BorderSide(color: ShukColors.line)),
    ),
    cardTheme: CardThemeData(
      color: ShukColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shadowColor: Colors.black.withValues(alpha: 0.04),
      shape: RoundedRectangleBorder(
        borderRadius: ShukRadius.card,
        side: BorderSide(color: ShukColors.line),
      ),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: ShukColors.brand,
      textColor: Colors.white,
    ),
    dividerTheme: DividerThemeData(
      color: ShukColors.lineSoft,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ShukColors.field,
      hintStyle: TextStyle(
        fontFamily: 'Space Grotesk',
        color: ShukColors.inkFaint,
      ),
      labelStyle: TextStyle(
        fontFamily: 'Space Grotesk',
        color: ShukColors.inkMuted,
      ),
      floatingLabelStyle: TextStyle(
        fontFamily: 'Space Grotesk',
        color: ShukColors.brandDark,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: BorderSide(color: ShukColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: BorderSide(color: ShukColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: BorderSide(color: ShukColors.brand, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: BorderSide(color: ShukColors.negative),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: ShukRadius.field,
        borderSide: BorderSide(color: ShukColors.negative, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ShukColors.brand,
        foregroundColor: active.onPrimary,
        disabledBackgroundColor: ShukColors.line,
        disabledForegroundColor: ShukColors.inkFaint,
        minimumSize: const Size.fromHeight(50),
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: 'Space Grotesk',
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
        ),
        shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ShukColors.brandDark,
        minimumSize: const Size.fromHeight(50),
        side: BorderSide(color: ShukColors.line),
        textStyle: const TextStyle(
          fontFamily: 'Space Grotesk',
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
        ),
        shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ShukColors.brandDark,
        textStyle: const TextStyle(
          fontFamily: 'Space Grotesk',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: ShukColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: ShukColors.brandSoft,
      elevation: 0,
      height: 66,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Space Grotesk',
          fontSize: 11.5,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? ShukColors.brandDark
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
      iconColor: ShukColors.inkMuted,
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      titleTextStyle: TextStyle(
        fontFamily: 'Space Grotesk',
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        color: ShukColors.brandDark,
        letterSpacing: -0.1,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'Space Grotesk',
        fontSize: 13,
        color: ShukColors.inkMuted,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: ShukColors.brand,
      linearTrackColor: ShukColors.lineSoft,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: ShukColors.brand,
      foregroundColor: active.onPrimary,
      elevation: 2,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? active.onPrimary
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
      side: BorderSide(color: ShukColors.inkFaint),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: ShukColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ShukColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: ShukRadius.card),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: active.isDark
          ? Color.lerp(active.surface, active.primary, 0.22)!
          : ShukColors.dark,
      contentTextStyle: const TextStyle(
        fontFamily: 'Space Grotesk',
        color: Colors.white,
        fontSize: 14.5,
      ),
      actionTextColor: active.accentColor ?? active.primary,
      shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: ShukColors.brandSoft,
      side: BorderSide(color: ShukColors.brand.withValues(alpha: 0.18)),
      labelStyle: TextStyle(
        fontFamily: 'Space Grotesk',
        color: ShukColors.brandDark,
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
            fontFamily: 'Space Grotesk',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        side: WidgetStateProperty.all(BorderSide(color: ShukColors.line)),
      ),
    ),
    textTheme: base.textTheme
        .apply(bodyColor: ShukColors.ink, displayColor: ShukColors.brandDark)
        .copyWith(
          headlineMedium: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 27,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.2,
            color: ShukColors.brandDark,
          ),
          headlineSmall: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 23,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            height: 1.25,
            color: ShukColors.brandDark,
          ),
          titleLarge: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: ShukColors.brandDark,
          ),
          titleMedium: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
            color: ShukColors.brandDark,
          ),
          titleSmall: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            color: ShukColors.brandDark,
          ),
          bodyLarge: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 16,
            height: 1.5,
            color: ShukColors.ink,
          ),
          bodyMedium: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 15,
            height: 1.45,
            color: ShukColors.ink,
          ),
          bodySmall: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 13,
            height: 1.4,
            color: ShukColors.inkMuted,
          ),
          labelLarge: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: ShukColors.ink,
          ),
          labelSmall: TextStyle(
            inherit: true,
            fontFamily: 'Space Grotesk',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ShukColors.inkMuted,
          ),
        ),
  );
}

ThemeData buildDarkTheme([ShukPalette? palette]) {
  final previous = ShukPaletteStore.current;
  final active = (palette ?? previous).withBrightness(Brightness.dark);
  final theme = buildTheme(active);
  ShukPaletteStore.current = previous;
  return theme;
}

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier([this._prefs]) : super(ThemeMode.light) {
    _load();
  }

  SharedPreferences? _prefs;
  static const _key = 'theme_mode';

  Future<void> _load() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final value = _prefs?.getString(_key);
      if (value == 'dark') {
        state = ThemeMode.dark;
      } else if (value == 'system') {
        state = ThemeMode.system;
      } else {
        state = ThemeMode.light;
      }
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    try {
      _prefs ??= await SharedPreferences.getInstance();
      if (mode == ThemeMode.dark) {
        await _prefs?.setString(_key, 'dark');
      } else if (mode == ThemeMode.system) {
        await _prefs?.setString(_key, 'system');
      } else {
        await _prefs?.setString(_key, 'light');
      }
    } catch (_) {}
  }

  Future<void> toggle() async {
    if (state == ThemeMode.dark) {
      await setThemeMode(ThemeMode.light);
    } else {
      await setThemeMode(ThemeMode.dark);
    }
  }
}

class SelectedThemeNotifier extends StateNotifier<String> {
  SelectedThemeNotifier([this._prefs]) : super(_readSync(_prefs)) {
    _load();
  }

  SharedPreferences? _prefs;
  static const _key = 'theme_name';

  static String _readSync(SharedPreferences? prefs) {
    final saved = prefs?.getString(_key);
    if (saved == null) return appPalettes.first.name;
    return paletteByName(saved)?.name ?? appPalettes.first.name;
  }

  Future<void> _load() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final loaded = _readSync(_prefs);
      state = loaded;
      ShukPaletteStore.apply(loaded);
    } catch (_) {}
  }

  Future<void> setTheme(String name) async {
    final pal = paletteByName(name);
    if (pal == null) return;
    state = name;
    ShukPaletteStore.apply(name);
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs?.setString(_key, name);
    } catch (_) {}
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((
  ref,
) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ThemeModeNotifier(prefs);
});

final selectedThemeProvider =
    StateNotifierProvider<SelectedThemeNotifier, String>((ref) {
      final prefs = ref.watch(sharedPreferencesProvider);
      return SelectedThemeNotifier(prefs);
    });

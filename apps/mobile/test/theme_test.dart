import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shuk_mobile/core/theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ShukPaletteStore.current = appPalettes.first;
  });

  test('all 10 curated palettes (5 light, 5 dark) are available', () {
    expect(appPalettes, hasLength(10));
    expect(appPalettes.where((p) => !p.isDark), hasLength(5));
    expect(appPalettes.where((p) => p.isDark), hasLength(5));
    expect(
      appPalettes.map((palette) => palette.name).toSet(),
      containsAll(<String>[
        'light',
        'garden',
        'silk',
        'winter',
        'caramellatte',
        'dark',
        'coffee',
        'nord',
        'forest',
        'dracula',
      ]),
    );
  });

  test('paletteByName resolves known names and rejects unknown names', () {
    expect(paletteByName('dracula')?.name, 'dracula');
    expect(paletteByName('Dracula'), isNull);
    expect(paletteByName('not-a-theme'), isNull);
  });

  test('buildTheme applies the selected palette brightness', () {
    final dark = paletteByName('dark')!;

    final theme = buildTheme(dark);

    expect(theme.colorScheme.brightness, Brightness.dark);
    expect(ShukPaletteStore.current.name, 'dark');
  });

  test('selected theme is restored and persisted', () async {
    SharedPreferences.setMockInitialValues(const {'theme_name': 'dracula'});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(selectedThemeProvider), 'dracula');

    await container.read(selectedThemeProvider.notifier).setTheme('nord');

    expect(container.read(selectedThemeProvider), 'nord');
    expect(prefs.getString('theme_name'), 'nord');
  });

  test('invalid stored theme falls back to light', () async {
    SharedPreferences.setMockInitialValues(const {'theme_name': 'unknown'});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(selectedThemeProvider), appPalettes.first.name);
  });
}

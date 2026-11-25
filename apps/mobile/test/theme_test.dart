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

  test('all 35 named palettes are available', () {
    expect(appPalettes, hasLength(35));
    expect(
      appPalettes.map((palette) => palette.name).toSet(),
      containsAll(<String>[
        'light',
        'dark',
        'cupcake',
        'bumblebee',
        'emerald',
        'corporate',
        'synthwave',
        'retro',
        'cyberpunk',
        'valentine',
        'halloween',
        'garden',
        'forest',
        'aqua',
        'lofi',
        'pastel',
        'fantasy',
        'wireframe',
        'black',
        'luxury',
        'dracula',
        'cmyk',
        'autumn',
        'business',
        'acid',
        'lemonade',
        'night',
        'coffee',
        'winter',
        'dim',
        'nord',
        'sunset',
        'caramellatte',
        'abyss',
        'silk',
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../core/ui/shuk_back_button.dart';
import '../../../core/ui/user_avatar.dart';
import '../../auth/session.dart';
import '../../notifications/notification_settings.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _selectedLanguage = 'English';

  Future<void> _logout() async {
    await ref.read(sessionProvider.notifier).signOut();
    if (mounted) context.go('/login');
  }

  void _confirmLogout() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? ShukColors.surfaceDark : Colors.white,
        title: Text(
          'Log out of Shuk?',
          style: TextStyle(
            color: isDark ? Colors.white : ShukColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'You will need to sign in again to access your account.',
          style: TextStyle(
            color: isDark ? const Color(0xFFDDD9E2) : ShukColors.inkMuted,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ShukColors.negative),
            onPressed: () {
              Navigator.of(context).pop();
              _logout();
            },
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
  }

  void _openPrivacySheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final session = ref.read(sessionProvider);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? ShukColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ShukColors.inkFaint.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Privacy & Security',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : ShukColors.ink,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.shield_outlined,
                  color: isDark ? const Color(0xFFB9B4BF) : ShukColors.inkMuted,
                ),
                title: Text(
                  'Account',
                  style: TextStyle(
                    color: isDark ? Colors.white : ShukColors.ink,
                  ),
                ),
                subtitle: Text(
                  session.isRegistered ? 'Signed in' : 'Browsing as guest',
                  style: TextStyle(
                    color: isDark
                        ? const Color(0xFF9A959F)
                        : ShukColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openThemeSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final currentTheme = ref.watch(selectedThemeProvider);
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.78,
            ),
            decoration: BoxDecoration(
              color: isDark ? ShukColors.surfaceDark : Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black).withValues(
                        alpha: 0.2,
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF8B6FA8)
                              .withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.palette_rounded,
                          color: Color(0xFF8B6FA8),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'DaisyUI Themes',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : ShukColors.ink,
                              ),
                            ),
                            Text(
                              'Choose from 35 curated color themes',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isDark
                                    ? const Color(0xFFB9B4BF)
                                    : ShukColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  color: isDark ? const Color(0xFF3E3C42) : ShukColors.line,
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 2.1,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                    itemCount: appPalettes.length,
                    itemBuilder: (context, index) {
                      final palette = appPalettes[index];
                      final isSelected = currentTheme == palette.name;
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            ref
                                .read(selectedThemeProvider.notifier)
                                .setTheme(palette.name);
                          },
                          borderRadius: ShukRadius.card,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: palette.canvas,
                              borderRadius: ShukRadius.card,
                              border: Border.all(
                                color: isSelected
                                    ? palette.primary
                                    : (isDark
                                          ? const Color(0xFF3E3C42)
                                          : ShukColors.line),
                                width: isSelected ? 2.5 : 1,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: palette.primary.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: palette.primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: palette.isDark
                                          ? Colors.white24
                                          : Colors.black12,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: isSelected
                                      ? const Icon(
                                          Icons.check,
                                          size: 14,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        palette.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: palette.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        palette.isDark ? 'Dark' : 'Light',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w500,
                                          color: palette.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openLanguageSheet() {
    final languages = [
      'English',
      'አማርኛ (Amharic)',
      'Afaan Oromoo',
      'ትግርኛ (Tigrinya)',
      'Français',
      'Español',
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? ShukColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: ShukColors.inkFaint.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Select Language',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : ShukColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            ...languages.map(
              (lang) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  lang,
                  style: TextStyle(
                    color: isDark ? Colors.white : ShukColors.ink,
                  ),
                ),
                trailing:
                    _selectedLanguage == lang ||
                        (_selectedLanguage == 'English' && lang == 'English')
                    ? const Icon(Icons.check_rounded, color: Color(0xFF91AD9B))
                    : null,
                onTap: () {
                  setState(() => _selectedLanguage = lang.split(' ').first);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Language set to $lang')),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openHelpSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? ShukColors.surfaceDark : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: ShukColors.inkFaint.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Help & Support',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : ShukColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.help_center_outlined,
                color: isDark ? const Color(0xFFB9B4BF) : ShukColors.inkMuted,
              ),
              title: Text(
                'Frequently Asked Questions',
                style: TextStyle(color: isDark ? Colors.white : ShukColors.ink),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Opening Help Center...')),
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.mail_outline_rounded,
                color: isDark ? const Color(0xFFB9B4BF) : ShukColors.inkMuted,
              ),
              title: Text(
                'Contact Support',
                style: TextStyle(color: isDark ? Colors.white : ShukColors.ink),
              ),
              subtitle: const Text('support@shuk.app'),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Support email: support@shuk.app'),
                  ),
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.bug_report_outlined,
                color: isDark ? const Color(0xFFB9B4BF) : ShukColors.inkMuted,
              ),
              title: Text(
                'Report a Problem',
                style: TextStyle(color: isDark ? Colors.white : ShukColors.ink),
              ),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Thank you for helping us improve Shuk!'),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openAboutSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? ShukColors.surfaceDark : Colors.white,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Color(0xFF91AD9B),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.favorite_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'About Shuk',
              style: TextStyle(
                color: isDark ? Colors.white : ShukColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Shuk Mobile v1.0.0',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : ShukColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'A mindful, welcoming space for heartfelt connection, shared thoughts, and emotional well-being.',
              style: TextStyle(
                color: isDark ? const Color(0xFFDDD9E2) : ShukColors.inkMuted,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '© 2026 Shuk. All rights reserved.',
              style: TextStyle(fontSize: 12, color: ShukColors.inkFaint),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final notificationsEnabled = ref.watch(notificationSettingsProvider);
    final themeName = ref.watch(selectedThemeProvider);
    final themeLabel =
        paletteByName(themeName)?.label ?? appPalettes.first.label;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final displayName = session.isRegistered
        ? session.displayName
        : (session.isGuest ? 'Guest' : 'Visitor');
    final handle =
        session.isRegistered && (session.username?.isNotEmpty == true)
        ? session.username!
        : (session.isGuest ? 'guest' : 'visitor');

    return Scaffold(
      backgroundColor: isDark ? ShukColors.dark : ShukColors.canvas,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: const Border(),
        leading: const ShukBackButton(),
        title: Text(
          'Settings',
          style: TextStyle(
            color: isDark ? Colors.white : ShukColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // User profile header card - Always visible matching reference
          Material(
            color: isDark ? ShukColors.surfaceDark : ShukColors.surface,
            borderRadius: ShukRadius.card,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.push('/profile'),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: ShukRadius.card,
                  border: Border.all(
                    color: isDark ? const Color(0xFF404347) : ShukColors.line,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF3A3C3E)
                            : const Color(0xFFE6EEE8),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF91AD9B)
                              .withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      child: ClipOval(
                        child: UserAvatar(
                          username: handle,
                          imageUrl: session.avatarUrl,
                          size: 48,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : ShukColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '@$handle',
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark
                                  ? const Color(0xFFB9B4BF)
                                  : ShukColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: isDark
                          ? const Color(0xFFB9B4BF)
                          : ShukColors.inkFaint,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Settings list panel
          Material(
            color: isDark ? ShukColors.surfaceDark : ShukColors.surface,
            borderRadius: ShukRadius.card,
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: ShukRadius.card,
                border: Border.all(
                  color: isDark ? const Color(0xFF404347) : ShukColors.line,
                ),
              ),
              child: Column(
                children: [
                  _SettingsTile(
                    icon: Icons.person_outline_rounded,
                    title: 'Account Settings',
                    onTap: () {
                      if (session.isRegistered) {
                        context.push('/profile/edit');
                      } else {
                        context.push('/login');
                      }
                    },
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: isDark ? const Color(0xFF404347) : ShukColors.line,
                  ),
                  _SettingsTile(
                    icon: Icons.lock_outline_rounded,
                    title: 'Privacy & Security',
                    onTap: _openPrivacySheet,
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: isDark ? const Color(0xFF404347) : ShukColors.line,
                  ),
                  _SettingsTile(
                    icon: Icons.notifications_none_rounded,
                    title: 'Notifications',
                    trailing: Switch(
                      value: notificationsEnabled,
                      activeTrackColor: const Color(0xFF91AD9B),
                      activeThumbColor: Colors.white,
                      onChanged: (v) {
                        ref
                            .read(notificationSettingsProvider.notifier)
                            .setEnabled(v);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              v
                                  ? 'Notifications turned on'
                                  : 'Notifications paused',
                            ),
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      },
                    ),
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: isDark ? const Color(0xFF404347) : ShukColors.line,
                  ),
                  _SettingsTile(
                    icon: Icons.dark_mode_outlined,
                    title: 'Appearance',
                    trailing: Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF35333A)
                            : ShukColors.field,
                        borderRadius: ShukRadius.pill,
                      ),
                      padding: const EdgeInsets.all(3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ThemePill(
                            label: 'Light',
                            isSelected: !isDark,
                            onTap: () async {
                              await ref
                                  .read(themeModeProvider.notifier)
                                  .setThemeMode(ThemeMode.light);
                              final cur = ref.read(selectedThemeProvider);
                              final pal = paletteByName(cur);
                              if (pal?.isDark == true) {
                                await ref
                                    .read(selectedThemeProvider.notifier)
                                    .setTheme('light');
                              }
                            },
                          ),
                          _ThemePill(
                            label: 'Dark',
                            isSelected: isDark,
                            onTap: () async {
                              await ref
                                  .read(themeModeProvider.notifier)
                                  .setThemeMode(ThemeMode.dark);
                              final cur = ref.read(selectedThemeProvider);
                              final pal = paletteByName(cur);
                              if (pal?.isDark != true) {
                                await ref
                                    .read(selectedThemeProvider.notifier)
                                    .setTheme('dark');
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: isDark ? const Color(0xFF404347) : ShukColors.line,
                  ),
                  _SettingsTile(
                    icon: Icons.palette_outlined,
                    title: 'Theme',
                    onTap: _openThemeSheet,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 14,
                          height: 14,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: ShukPaletteStore.current.brand,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark ? Colors.white24 : Colors.black12,
                              width: 1.5,
                            ),
                          ),
                        ),
                        Text(
                          themeLabel,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFB9B4BF)
                                : ShukColors.inkMuted,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: isDark
                              ? const Color(0xFFB9B4BF)
                              : ShukColors.inkFaint,
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: isDark ? const Color(0xFF404347) : ShukColors.line,
                  ),
                  _SettingsTile(
                    icon: Icons.language_rounded,
                    title: 'Language',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _selectedLanguage,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? const Color(0xFFB9B4BF)
                                : ShukColors.inkMuted,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: isDark
                              ? const Color(0xFFB9B4BF)
                              : ShukColors.inkFaint,
                        ),
                      ],
                    ),
                    onTap: _openLanguageSheet,
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: isDark ? const Color(0xFF404347) : ShukColors.line,
                  ),
                  _SettingsTile(
                    icon: Icons.help_outline_rounded,
                    title: 'Help & Support',
                    onTap: _openHelpSheet,
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: isDark ? const Color(0xFF404347) : ShukColors.line,
                  ),
                  _SettingsTile(
                    icon: Icons.info_outline_rounded,
                    title: 'About Shuk',
                    onTap: _openAboutSheet,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 28),

          // Log Out button matching reference
          OutlinedButton.icon(
            onPressed: _confirmLogout,
            icon: Icon(
              Icons.logout_rounded,
              size: 18,
              color: ShukColors.negative,
            ),
            label: Text(
              'Log Out',
              style: TextStyle(
                color: ShukColors.negative,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              side: BorderSide(color: ShukColors.negativeBorder, width: 1.5),
              shape: const RoundedRectangleBorder(
                borderRadius: ShukRadius.field,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(
            icon,
            size: 22,
            color: isDark ? const Color(0xFFB9B4BF) : ShukColors.inkMuted,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : ShukColors.ink,
              ),
            ),
          ),
          if (trailing != null)
            trailing!
          else
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: isDark ? const Color(0xFFB9B4BF) : ShukColors.inkFaint,
            ),
        ],
      ),
    );

    if (onTap == null) {
      return row;
    }

    return InkWell(onTap: onTap, child: row);
  }
}

class _ThemePill extends StatelessWidget {
  const _ThemePill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF8B6FA8) : Colors.transparent,
            borderRadius: ShukRadius.pill,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isSelected
                  ? Colors.white
                  : (isDark ? const Color(0xFFB9B4BF) : ShukColors.inkMuted),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app_lock.dart';
import '../../../core/theme.dart';
import '../../../core/ui/app_lock_screen.dart';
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
    final scheme = Theme.of(context).colorScheme;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: scheme.surface,
        title: Text(
          'Log out of Shuk?',
          style: TextStyle(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'You will need to sign in again to access your account.',
          style: TextStyle(color: ShukColors.inkMuted),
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

  String _lockStatusLabel(AppLockState lock) {
    if (lock.pinEnabled && lock.biometricsEnabled) return 'PIN & Biometrics';
    if (lock.pinEnabled) return 'PIN on';
    if (lock.biometricsEnabled) return 'Biometrics on';
    return 'Off';
  }

  Future<void> _togglePin(BuildContext sheetContext, bool enable) async {
    final controller = ref.read(appLockProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    if (enable) {
      final newPin = await showPinEntryModal(
        sheetContext,
        title: 'Create 4-digit PIN',
        subtitle: 'Choose a 4-digit passcode to lock Shuk',
        confirm: true,
      );
      if (newPin == null || !mounted) return;
      await controller.setPin(newPin);
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('PIN lock enabled')),
      );
      return;
    }
    final verified = await showPinEntryModal(
      sheetContext,
      title: 'Disable PIN lock',
      subtitle: 'Enter your current PIN to turn it off',
      verifyPin: controller.checkPin,
    );
    if (verified == null || !mounted) return;
    final disabled = await controller.disablePin(currentPin: verified);
    if (!mounted) return;
    if (disabled) {
      messenger.showSnackBar(
        const SnackBar(content: Text('PIN lock turned off')),
      );
    }
  }

  Future<void> _changePin(BuildContext sheetContext) async {
    final controller = ref.read(appLockProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final current = await showPinEntryModal(
      sheetContext,
      title: 'Current PIN',
      subtitle: 'Verify your current PIN before changing it',
      verifyPin: controller.checkPin,
    );
    if (current == null || !sheetContext.mounted || !mounted) return;
    final updated = await showPinEntryModal(
      sheetContext,
      title: 'New 4-digit PIN',
      subtitle: 'Enter a new 4-digit passcode',
      confirm: true,
    );
    if (updated == null || !mounted) return;
    await controller.setPin(updated);
    if (!mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('PIN updated')),
    );
  }

  Future<void> _toggleBiometrics(bool enable) async {
    final controller = ref.read(appLockProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await controller.toggleBiometrics(enable);
    if (!mounted) return;
    if (enable && !ok) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Biometrics unavailable or not enrolled on this device',
          ),
        ),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          enable ? 'Biometric unlock enabled' : 'Biometric unlock turned off',
        ),
      ),
    );
  }

  void _openPrivacySheet() {
    ref.read(appLockProvider.notifier).refreshBiometricAvailability();
    final session = ref.read(sessionProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (sheetCtx, sheetRef, _) {
          final scheme = Theme.of(sheetCtx).colorScheme;
          final lock = sheetRef.watch(appLockProvider);
          return Container(
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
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
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Protect Shuk with an optional PIN and fingerprint/Face ID lock.',
                      style: TextStyle(
                        fontSize: 13,
                        color: ShukColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.shield_outlined,
                        color: ShukColors.inkMuted,
                      ),
                      title: Text(
                        'Account',
                        style: TextStyle(color: scheme.onSurface),
                      ),
                      subtitle: Text(
                        session.isRegistered ? 'Signed in' : 'Browsing as guest',
                        style: TextStyle(color: ShukColors.inkMuted),
                      ),
                    ),
                    Divider(height: 1, color: scheme.outlineVariant),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.pin_outlined,
                        color: lock.pinEnabled
                            ? scheme.primary
                            : ShukColors.inkMuted,
                      ),
                      title: Text(
                        'Passcode PIN',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        lock.pinEnabled
                            ? 'Require 4-digit PIN when opening Shuk'
                            : 'Lock app with a 4-digit PIN',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: ShukColors.inkMuted,
                        ),
                      ),
                      value: lock.pinEnabled,
                      activeTrackColor: scheme.primary,
                      onChanged: (v) => _togglePin(sheetCtx, v),
                    ),
                    if (lock.pinEnabled)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.password_rounded,
                          color: ShukColors.inkMuted,
                        ),
                        title: Text(
                          'Change PIN',
                          style: TextStyle(color: scheme.onSurface),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _changePin(sheetCtx),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        Icons.fingerprint_rounded,
                        color: lock.biometricsEnabled
                            ? scheme.primary
                            : ShukColors.inkMuted,
                      ),
                      title: Text(
                        'Biometric Unlock',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        lock.biometricAvailable
                            ? 'Unlock with fingerprint or Face ID'
                            : 'Requires fingerprint or Face ID enrolled on device',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: ShukColors.inkMuted,
                        ),
                      ),
                      value: lock.biometricsEnabled,
                      activeTrackColor: scheme.primary,
                      onChanged: _toggleBiometrics,
                    ),
                    if (lock.isEnabled) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          ref.read(appLockProvider.notifier).lockNow();
                        },
                        icon: const Icon(Icons.lock_outline_rounded, size: 18),
                        label: const Text('Lock App Now'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          shape: const RoundedRectangleBorder(
                            borderRadius: ShukRadius.field,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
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
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          final isDark = theme.brightness == Brightness.dark;
          final currentTheme = ref.watch(selectedThemeProvider);
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.78,
            ),
            decoration: BoxDecoration(
              color: scheme.surface,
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
                          color: scheme.primary.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.palette_rounded,
                          color: scheme.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Themes',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                              ),
                            ),
                            Text(
                              '5 light & 5 dark curated themes',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: ShukColors.inkMuted,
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
                  color: scheme.outlineVariant,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                    children: [
                      for (final group in [
                        (
                          title: 'LIGHT THEMES',
                          items: appPalettes
                              .where((p) => !p.isDark)
                              .toList(),
                        ),
                        (
                          title: 'DARK THEMES',
                          items: appPalettes
                              .where((p) => p.isDark)
                              .toList(),
                        ),
                      ]) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10, top: 4),
                          child: Text(
                            group.title,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: isDark
                                  ? const Color(0xFFB9B4BF)
                                  : ShukColors.inkMuted,
                            ),
                          ),
                        ),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 16),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 2.1,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                              ),
                          itemCount: group.items.length,
                          itemBuilder: (context, index) {
                            final palette = group.items[index];
                            final isSelected = currentTheme == palette.name;
                            return Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () async {
                                  await ref
                                      .read(selectedThemeProvider.notifier)
                                      .setTheme(palette.name);
                                  await ref
                                      .read(themeModeProvider.notifier)
                                      .setThemeMode(
                                        palette.isDark
                                            ? ThemeMode.dark
                                            : ThemeMode.light,
                                      );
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
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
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
                      ],
                    ],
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
    final scheme = Theme.of(context).colorScheme;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: scheme.surface,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: scheme.primary,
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
                color: scheme.onSurface,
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
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'A mindful, welcoming space for heartfelt connection, shared thoughts, and emotional well-being.',
              style: TextStyle(
                color: ShukColors.inkMuted,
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
    final appLock = ref.watch(appLockProvider);
    final themeName = ref.watch(selectedThemeProvider);
    final themeLabel =
        paletteByName(themeName)?.label ?? appPalettes.first.label;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final displayName = session.isRegistered
        ? session.displayName
        : (session.isGuest ? 'Guest' : 'Visitor');
    final handle =
        session.isRegistered && (session.username?.isNotEmpty == true)
        ? session.username!
        : (session.isGuest ? 'guest' : 'visitor');

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: const Border(),
        leading: const ShukBackButton(),
        title: Text(
          'Settings',
          style: TextStyle(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // User profile header card - Always visible matching reference
          Material(
            color: scheme.surface,
            borderRadius: ShukRadius.card,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.push('/profile'),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: ShukRadius.card,
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.42),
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
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '@$handle',
                            style: TextStyle(
                              fontSize: 13,
                              color: ShukColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: ShukColors.inkFaint,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Settings list panel
          Material(
            color: scheme.surface,
            borderRadius: ShukRadius.card,
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: ShukRadius.card,
                border: Border.all(color: scheme.outlineVariant),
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
                    color: scheme.outlineVariant,
                  ),
                  _SettingsTile(
                    icon: Icons.lock_outline_rounded,
                    title: 'Privacy & Security',
                    onTap: _openPrivacySheet,
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: scheme.outlineVariant,
                  ),
                  _SettingsTile(
                    icon: Icons.fingerprint_rounded,
                    title: 'PIN & Biometrics',
                    onTap: _openPrivacySheet,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: appLock.isEnabled
                                ? scheme.primary.withValues(alpha: 0.14)
                                : ShukColors.field,
                            borderRadius: ShukRadius.pill,
                          ),
                          child: Text(
                            _lockStatusLabel(appLock),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: appLock.isEnabled
                                  ? scheme.primary
                                  : ShukColors.inkMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: ShukColors.inkFaint,
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: scheme.outlineVariant,
                  ),
                  _SettingsTile(
                    icon: Icons.notifications_none_rounded,
                    title: 'Notifications',
                    trailing: Switch(
                      value: notificationsEnabled,
                      activeTrackColor: scheme.primary,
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
                    color: scheme.outlineVariant,
                  ),
                  _SettingsTile(
                    icon: Icons.dark_mode_outlined,
                    title: 'Appearance',
                    trailing: Container(
                      decoration: BoxDecoration(
                        color: ShukColors.field,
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
                    color: scheme.outlineVariant,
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
                            color: scheme.primary,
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
                            color: ShukColors.inkMuted,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: ShukColors.inkFaint,
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: scheme.outlineVariant,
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
                            color: ShukColors.inkMuted,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: ShukColors.inkFaint,
                        ),
                      ],
                    ),
                    onTap: _openLanguageSheet,
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: scheme.outlineVariant,
                  ),
                  _SettingsTile(
                    icon: Icons.help_outline_rounded,
                    title: 'Help & Support',
                    onTap: _openHelpSheet,
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    color: scheme.outlineVariant,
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
    final scheme = Theme.of(context).colorScheme;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(
            icon,
            size: 22,
            color: ShukColors.inkMuted,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
          if (trailing != null)
            trailing!
          else
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: ShukColors.inkFaint,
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
    final scheme = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? scheme.primary : Colors.transparent,
            borderRadius: ShukRadius.pill,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isSelected ? Colors.white : ShukColors.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

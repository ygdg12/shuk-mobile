import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/session.dart';
import '../app_lock.dart';
import '../theme.dart';
import 'shuk_logo.dart';

/// Full-screen security gate rendered on top of routes whenever [AppLockState.isLocked].
class AppLockOverlay extends ConsumerStatefulWidget {
  const AppLockOverlay({super.key});

  @override
  ConsumerState<AppLockOverlay> createState() => _AppLockOverlayState();
}

class _AppLockOverlayState extends ConsumerState<AppLockOverlay>
    with WidgetsBindingObserver {
  String _pin = '';
  String? _error;
  bool _checking = false;
  bool _biometricTriggered = false;
  bool _confirmReset = false;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_maybePromptBiometrics());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_biometricTriggered) {
      unawaited(_maybePromptBiometrics());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _maybePromptBiometrics() async {
    if (!mounted) return;
    final lock = ref.read(appLockProvider);
    if (!lock.isLocked || !lock.biometricsEnabled || _biometricTriggered) {
      return;
    }
    _biometricTriggered = true;
    await ref.read(appLockProvider.notifier).unlockWithBiometrics();
    if (!mounted) return;
    if (ref.read(appLockProvider).isLocked) {
      _biometricTriggered = false;
    }
  }

  Future<void> _unlockBiometricManual() async {
    if (_checking) return;
    await ref.read(appLockProvider.notifier).unlockWithBiometrics();
  }

  void _ensureCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final left = ref.read(appLockProvider).remainingLockoutSeconds;
      setState(() {});
      if (left <= 0) {
        timer.cancel();
      }
    });
  }

  Future<void> _onDigit(String digit) async {
    final lock = ref.read(appLockProvider);
    if (_checking || lock.remainingLockoutSeconds > 0) return;
    if (_pin.length >= 4) return;
    final next = '$_pin$digit';
    setState(() {
      _pin = next;
      _error = null;
    });
    if (next.length == 4) {
      setState(() => _checking = true);
      final ok = await ref.read(appLockProvider.notifier).verifyPin(next);
      if (!mounted) return;
      if (ok) {
        setState(() {
          _pin = '';
          _error = null;
          _checking = false;
        });
        return;
      }
      final remaining = ref.read(appLockProvider).remainingLockoutSeconds;
      if (remaining > 0) _ensureCountdown();
      setState(() {
        _pin = '';
        _checking = false;
        _error = remaining > 0
            ? 'Too many attempts. Try again in ${remaining}s.'
            : 'Incorrect PIN. Please try again.';
      });
    }
  }

  void _onBackspace() {
    if (_checking || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  Future<void> _resetAppLock() async {
    await ref.read(sessionProvider.notifier).signOut();
    await ref.read(appLockProvider.notifier).clearAll();
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lockout = lock.remainingLockoutSeconds;

    return PopScope(
      canPop: false,
      child: Material(
        color: theme.scaffoldBackgroundColor,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.28),
                        ),
                      ),
                      child: lock.pinEnabled
                          ? Icon(
                              Icons.lock_outline_rounded,
                              size: 32,
                              color: scheme.primary,
                            )
                          : Icon(
                              Icons.fingerprint_rounded,
                              size: 36,
                              color: scheme.primary,
                            ),
                    ),
                    const SizedBox(height: 16),
                    const ShukLogo(size: 32),
                    const SizedBox(height: 10),
                    Text(
                      lock.pinEnabled ? 'Enter your PIN' : 'Unlock Shuk',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lock.pinEnabled
                          ? 'Verify your 4-digit PIN to continue'
                          : 'Use your fingerprint or Face ID to continue',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: scheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                    if (lock.pinEnabled) ...[
                      const SizedBox(height: 22),
                      _PinDotsRow(filled: _pin.length, length: 4),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 20,
                        child: Text(
                          lockout > 0
                              ? 'Too many attempts. Try again in ${lockout}s.'
                              : (_error ?? ''),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.error,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      PinKeypad(
                        enabled: !_checking && lockout == 0,
                        showBiometric: lock.biometricsEnabled,
                        onDigit: _onDigit,
                        onBackspace: _onBackspace,
                        onBiometric: _unlockBiometricManual,
                      ),
                    ] else ...[
                      const SizedBox(height: 28),
                      FilledButton.icon(
                        onPressed: _unlockBiometricManual,
                        icon: const Icon(Icons.fingerprint_rounded),
                        label: const Text('Unlock with Biometrics'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(220, 48),
                          shape: const RoundedRectangleBorder(
                            borderRadius: ShukRadius.pill,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (_confirmReset)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: ShukRadius.card,
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Reset App Lock?',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Resetting App Lock signs you out of this device to protect your privacy.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurface.withValues(alpha: 0.72),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        setState(() => _confirmReset = false),
                                    child: const Text('Cancel'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: ShukColors.negative,
                                    ),
                                    onPressed: _resetAppLock,
                                    child: const Text('Sign out'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
                    else
                      TextButton(
                        onPressed: () => setState(() => _confirmReset = true),
                        child: Text(
                          lock.pinEnabled ? 'Forgot PIN?' : 'Sign out & reset lock',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinDotsRow extends StatelessWidget {
  const _PinDotsRow({required this.filled, required this.length});

  final int filled;
  final int length;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            margin: const EdgeInsets.symmetric(horizontal: 10),
            width: 15,
            height: 15,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? scheme.primary : Colors.transparent,
              border: Border.all(
                color: i < filled
                    ? scheme.primary
                    : scheme.onSurface.withValues(alpha: 0.32),
                width: 2,
              ),
            ),
          ),
      ],
    );
  }
}

/// Clean numeric keypad used on both the lock overlay and PIN setup modal.
class PinKeypad extends StatelessWidget {
  const PinKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.onBiometric,
    this.showBiometric = false,
    this.enabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;
  final bool showBiometric;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 22),
                  _DigitKey(
                    label: row[i],
                    onTap: enabled ? () => onDigit(row[i]) : null,
                  ),
                ],
              ],
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 68,
              height: 68,
              child: showBiometric && onBiometric != null
                  ? IconButton(
                      tooltip: 'Use biometrics',
                      onPressed: enabled ? onBiometric : null,
                      icon: Icon(
                        Icons.fingerprint_rounded,
                        size: 28,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 22),
            _DigitKey(
              label: '0',
              onTap: enabled ? () => onDigit('0') : null,
            ),
            const SizedBox(width: 22),
            SizedBox(
              width: 68,
              height: 68,
              child: IconButton(
                tooltip: 'Delete digit',
                onPressed: enabled ? onBackspace : null,
                icon: const Icon(Icons.backspace_outlined, size: 22),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DigitKey extends StatelessWidget {
  const _DigitKey({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Prompts the user to create (enter + confirm) or verify an existing 4-digit PIN.
Future<String?> showPinEntryModal(
  BuildContext context, {
  required String title,
  required String subtitle,
  bool confirm = false,
  Future<bool> Function(String pin)? verifyPin,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _PinSetupModal(
      title: title,
      subtitle: subtitle,
      confirm: confirm,
      verifyPin: verifyPin,
    ),
  );
}

class _PinSetupModal extends StatefulWidget {
  const _PinSetupModal({
    required this.title,
    required this.subtitle,
    required this.confirm,
    this.verifyPin,
  });

  final String title;
  final String subtitle;
  final bool confirm;
  final Future<bool> Function(String pin)? verifyPin;

  @override
  State<_PinSetupModal> createState() => _PinSetupModalState();
}

class _PinSetupModalState extends State<_PinSetupModal> {
  String _pin = '';
  String? _firstPin;
  String? _error;
  bool _busy = false;

  Future<void> _onDigit(String digit) async {
    if (_busy || _pin.length >= 4) return;
    final next = '$_pin$digit';
    setState(() {
      _pin = next;
      _error = null;
    });
    if (next.length < 4) return;

    if (widget.confirm) {
      if (_firstPin == null) {
        setState(() {
          _firstPin = next;
          _pin = '';
        });
        return;
      }
      if (next != _firstPin) {
        setState(() {
          _firstPin = null;
          _pin = '';
          _error = 'PINs did not match. Try again.';
        });
        return;
      }
      Navigator.of(context).pop(next);
      return;
    }

    if (widget.verifyPin != null) {
      setState(() => _busy = true);
      final ok = await widget.verifyPin!(next);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(next);
      } else {
        setState(() {
          _pin = '';
          _busy = false;
          _error = 'Incorrect PIN. Please try again.';
        });
      }
      return;
    }

    Navigator.of(context).pop(next);
  }

  void _onBackspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final confirmingStep = widget.confirm && _firstPin != null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              confirmingStep ? 'Confirm your PIN' : widget.title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              confirmingStep
                  ? 'Re-enter the 4 digits to confirm'
                  : widget.subtitle,
              style: TextStyle(
                fontSize: 13,
                color: scheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 20),
            _PinDotsRow(filled: _pin.length, length: 4),
            const SizedBox(height: 10),
            SizedBox(
              height: 18,
              child: Text(
                _error ?? '',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.error,
                ),
              ),
            ),
            const SizedBox(height: 12),
            PinKeypad(
              enabled: !_busy,
              onDigit: _onDigit,
              onBackspace: _onBackspace,
            ),
          ],
        ),
      ),
    );
  }
}


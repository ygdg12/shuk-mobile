import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/theme.dart';
import '../../../core/ui/states.dart';
import '../auth_repository.dart';
import '../biometric_auth.dart';
import '../session.dart';

// ───────────────────────────────────────────────────────────────────────────────
// Neumorphic Login Screen
//
// Layout inspired by the reference design, but using the Shuk brand palette:
//   • Orange #FC6E20, Cream #FFE7D0, Dark #1B1B1B, Charcoal #323232
//
// All original functionality is preserved:
//   - Auto email/username detection (if identifier contains "@")
//   - Biometric login
//   - Guest mode
//   - Email verification redirect
// ───────────────────────────────────────────────────────────────────────────────

/// Neumorphic color tokens derived from the Shuk palette.
abstract final class _Neu {
  static const bg = Color(0xFFF2EDE8); // warm neumorphic base
  static const lightShadow = Color(0xFFFFFBF7); // highlight edge
  static const darkShadow = Color(0xFFD5CFC9); // shadow edge
  static const fieldBg = Color(0xFFF2EDE8); // inset field surface
  static const fieldBorder = Color(0xFFE6DFD8); // subtle border
  static const ink = Color(0xFF1B1B1B); // primary text
  static const muted = Color(0xFF7A7570); // secondary text
  static const hint = Color(0xFFABA5A0); // placeholder text
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _loading = false;
  bool _passwordVisible = false;
  bool _rememberMe = true;

  /// Set when the server says the credentials were right but the email was
  /// never verified; turns into a "verify my email" action.
  bool _verifyPending = false;

  /// True once a biometric login is possible on this install.
  bool _biometricReady = false;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
  }

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _checkBiometric() async {
    final ready = await isBiometricAvailable() && await hasEnrolledDevice();
    if (mounted) setState(() => _biometricReady = ready);
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  /// Auto-detect whether the identifier looks like an email.
  bool get _looksLikeEmail => _identifier.text.contains('@');

  String? _validate() {
    final id = _identifier.text.trim();
    if (id.isEmpty) return 'Enter your username or email';
    if (_looksLikeEmail) {
      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(id)) {
        return 'Enter a valid email address';
      }
      return null;
    }
    if (!RegExp(r'^[a-zA-Z0-9_]{3,20}$').hasMatch(id)) {
      return 'Username must be 3–20 characters: letters, numbers, underscores';
    }
    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _verifyPending = false;
    });
    try {
      final id = _identifier.text.trim();
      final auth = ref.read(authRepositoryProvider);
      final resolved = _looksLikeEmail
          ? await auth.login(email: id, password: _password.text)
          : await auth.login(username: id, password: _password.text);
      await ref
          .read(sessionProvider.notifier)
          .adoptRegistered(resolved ?? id);
      if (!mounted) return;
      context.go('/home');
      unawaited(_maybeOfferBiometric());
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = describeError(e, fallback: 'Could not sign you in');
          _verifyPending = _isUnverifiedError(e);
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static bool _isUnverifiedError(Object e) {
    if (e is! DioException) return false;
    final data = e.response?.data;
    return data is Map && data['code'] == 'EMAIL_NOT_VERIFIED';
  }

  Future<void> _biometricLogin() async {
    final granted = await authenticateBiometric();
    if (!granted || !mounted) return;
    final id = await storedDeviceId();
    final secret = await storedDeviceSecret();
    if (id == null || secret == null || !mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final resolved = await ref
          .read(authRepositoryProvider)
          .biometricLogin(id, secret);
      await ref
          .read(sessionProvider.notifier)
          .adoptRegistered(resolved ?? 'you');
      if (mounted) context.go('/home');
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = describeError(e, fallback: 'Biometric sign-in failed'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _maybeOfferBiometric() async {
    if (!mounted) return;
    if (!await isBiometricAvailable()) return;
    if (await hasEnrolledDevice()) return;
    if (await biometricPromptDismissed()) return;
    if (!mounted) return;

    final enable = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enable biometric sign-in?'),
        content: const Text(
          'Next time, unlock Shuk with your fingerprint or face instead '
          'of your password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Enable'),
          ),
        ],
      ),
    );
    if (enable != true) {
      await dismissBiometricPrompt();
      return;
    }
    await _enableBiometric();
  }

  Future<void> _enableBiometric() async {
    if (!mounted) return;
    final granted = await authenticateBiometric();
    if (!granted || !mounted) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .enrollBiometric(deviceId: newDeviceId(), deviceName: 'This device');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Biometric sign-in enabled')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not enable biometric sign-in')),
        );
      }
    }
  }

  Future<void> _continueAsGuest() async {
    setState(() => _loading = true);
    await ref.read(sessionProvider.notifier).continueAsGuest();
    if (mounted) context.go('/home');
  }

  void _goVerifyEmail() {
    final id = _identifier.text.trim();
    final email = _looksLikeEmail && id.isNotEmpty ? id : null;
    final path = email != null && email.isNotEmpty
        ? '/verify-email?email=${Uri.encodeComponent(email)}'
        : '/verify-email';
    context.go(path);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _Neu.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const SizedBox(height: 16),

                      // ── Logo emblem ────────────────────────────────
                      _buildLogoEmblem(),

                      const SizedBox(height: 24),

                      // ── Welcome text ───────────────────────────────
                      const Text(
                        'Welcome Back',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: _Neu.ink,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Sign in to continue',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: _Neu.muted,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // ── Error banner ───────────────────────────────
                      if (_error != null) ...[
                        _buildErrorBanner(),
                        const SizedBox(height: 16),
                      ],

                      // ── Username or Email field ────────────────────
                      _buildNeumorphicField(
                        controller: _identifier,
                        hintText: 'Username or Email',
                        prefixIcon: Icons.person_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textCapitalization: TextCapitalization.none,
                        onSubmitted: (_) => _submit(),
                      ),

                      const SizedBox(height: 16),

                      // ── Password field ─────────────────────────────
                      _buildNeumorphicField(
                        controller: _password,
                        hintText: 'Password',
                        prefixIcon: Icons.lock_outline_rounded,
                        obscureText: !_passwordVisible,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _passwordVisible = !_passwordVisible),
                          icon: Icon(
                            _passwordVisible
                                ? Icons.visibility_rounded
                                : Icons.visibility_off_rounded,
                            size: 20,
                            color: _Neu.hint,
                          ),
                        ),
                        onSubmitted: (_) => _submit(),
                      ),

                      const SizedBox(height: 12),

                      // ── Remember Me + Forgot Password ──────────────
                      _buildRememberForgotRow(),

                      const SizedBox(height: 20),

                      // ── Login button ───────────────────────────────
                      _buildLoginButton(),

                      // ── Biometric ──────────────────────────────────
                      if (_biometricReady) ...[
                        const SizedBox(height: 12),
                        _buildBiometricButton(),
                      ],

                      const SizedBox(height: 22),

                      // ── OR CONTINUE WITH ───────────────────────────
                      _buildDividerRow(),

                      const SizedBox(height: 16),

                      // ── Social / Guest row ─────────────────────────
                      _buildSocialRow(),

                      const SizedBox(height: 20),

                      // ── Create account link ────────────────────────
                      _buildSignupLink(),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Widget Builders ──────────────────────────────────────────────────────

  Widget _buildLogoEmblem() {
    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        color: _Neu.bg,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: _Neu.lightShadow,
            offset: Offset(-6, -6),
            blurRadius: 14,
          ),
          BoxShadow(
            color: _Neu.darkShadow,
            offset: Offset(6, 6),
            blurRadius: 14,
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [ShukColors.orange, ShukColors.brandDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: ShukColors.orange.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const Text(
            'S',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormErrorBanner(message: _error!),
        if (_verifyPending) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loading ? null : _goVerifyEmail,
            icon: const Icon(Icons.mark_email_read_outlined, size: 18),
            label: const Text('Verify my email'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _Neu.ink,
              side: const BorderSide(color: _Neu.fieldBorder),
              shape: const RoundedRectangleBorder(
                borderRadius: ShukRadius.pill,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNeumorphicField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    ValueChanged<String>? onSubmitted,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _Neu.fieldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Neu.fieldBorder),
        boxShadow: const [
          // Inset-like effect: inner highlight top-left, shadow bottom-right
          BoxShadow(
            color: _Neu.darkShadow,
            offset: Offset(2, 2),
            blurRadius: 6,
          ),
          BoxShadow(
            color: _Neu.lightShadow,
            offset: Offset(-2, -2),
            blurRadius: 6,
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        textCapitalization: textCapitalization,
        autocorrect: false,
        enableSuggestions: false,
        onSubmitted: onSubmitted,
        style: const TextStyle(
          fontSize: 15,
          color: _Neu.ink,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          filled: false,
          hintText: hintText,
          hintStyle: const TextStyle(
            color: _Neu.hint,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          prefixIcon: Icon(prefixIcon, size: 20, color: _Neu.hint),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildRememberForgotRow() {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        // Remember Me
        GestureDetector(
          onTap: () => setState(() => _rememberMe = !_rememberMe),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: _rememberMe ? ShukColors.orange : _Neu.bg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _rememberMe
                        ? ShukColors.orange
                        : _Neu.fieldBorder,
                    width: 1.5,
                  ),
                ),
                child: _rememberMe
                    ? const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Colors.white,
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              const Text(
                'Remember Me',
                style: TextStyle(
                  color: _Neu.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        // Forgot Password
        GestureDetector(
          onTap: _loading ? null : () {
            // Navigate to forgot password if route exists, otherwise no-op
          },
          child: const Text(
            'Forgot Password?',
            style: TextStyle(
              color: ShukColors.orange,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginButton() {
    return GestureDetector(
      onTap: _loading ? null : _submit,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          borderRadius: ShukRadius.pill,
          gradient: const LinearGradient(
            colors: [ShukColors.orange, ShukColors.brandDark],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          boxShadow: [
            BoxShadow(
              color: ShukColors.orange.withValues(alpha: 0.38),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: _loading
            ? const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                ),
              )
            : Row(
                children: [
                  const SizedBox(width: 44),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'Login',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildBiometricButton() {
    return GestureDetector(
      onTap: _loading ? null : _biometricLogin,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: _Neu.bg,
          borderRadius: ShukRadius.pill,
          border: Border.all(color: _Neu.fieldBorder),
          boxShadow: const [
            BoxShadow(
              color: _Neu.lightShadow,
              offset: Offset(-4, -4),
              blurRadius: 10,
            ),
            BoxShadow(
              color: _Neu.darkShadow,
              offset: Offset(4, 4),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.fingerprint_rounded,
              size: 20,
              color: ShukColors.orange,
            ),
            const SizedBox(width: 8),
            const Text(
              'Sign in with biometrics',
              style: TextStyle(
                color: _Neu.ink,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDividerRow() {
    return Row(
      children: [
        Expanded(
          child: Container(height: 1, color: _Neu.fieldBorder),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'OR CONTINUE WITH',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: _Neu.hint,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        ),
        Expanded(
          child: Container(height: 1, color: _Neu.fieldBorder),
        ),
      ],
    );
  }

  Widget _buildSocialRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Guest mode button (replacing social buttons since Shuk
        // doesn't have Google/Discord/Facebook auth – keeping the
        // neumorphic style from the reference)
        _buildNeumorphicIconButton(
          icon: Icons.visibility_outlined,
          label: 'Continue as guest',
          onTap: _loading ? null : _continueAsGuest,
        ),
      ],
    );
  }

  Widget _buildNeumorphicIconButton({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: _Neu.bg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: _Neu.lightShadow,
              offset: Offset(-4, -4),
              blurRadius: 10,
            ),
            BoxShadow(
              color: _Neu.darkShadow,
              offset: Offset(4, 4),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: _Neu.muted),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                color: _Neu.ink,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignupLink() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'New to Shuk? ',
          style: TextStyle(
            color: _Neu.muted,
            fontSize: 14,
          ),
        ),
        GestureDetector(
          onTap: _loading ? null : () => context.go('/signup'),
          child: const Text(
            'Create an account',
            style: TextStyle(
              color: ShukColors.orange,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }
}

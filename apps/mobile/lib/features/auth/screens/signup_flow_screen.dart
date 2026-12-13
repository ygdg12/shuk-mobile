import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/theme.dart';
import '../../../core/ui/shuk_logo.dart';
import '../../../core/ui/states.dart';
import '../auth_repository.dart';
import '../session.dart';

// ───────────────────────────────────────────────────────────────────────────────
// Neumorphic Sign Up Screen
//
// Shares the exact same visual language as LoginScreen:
//   • Neumorphic warm base (#F2EDE8), soft dual shadows
//   • Official Shuk Logo emblem at the top
//   • Neumorphic inset text fields
//   • Primary orange gradient pill CTA button
//   • Responsive layouts (zero overflow across text scales)
// ───────────────────────────────────────────────────────────────────────────────

abstract final class _Neu {
  static const bg = Color(0xFFF8F6F2); // Warm Ivory neumorphic base
  static const lightShadow = Color(0xFFFFFFFF); // highlight edge
  static const darkShadow = Color(0xFFE0DCD7); // shadow edge
  static const fieldBg = Color(0xFFF3F1ED); // inset field surface
  static const fieldBorder = Color(0xFFE3E6E0); // subtle border
  static const ink = Color(0xFF29272B); // primary text
  static const muted = Color(0xFF6B6670); // secondary text
  static const hint = Color(0xFF9A959F); // placeholder text
}

/// Three-step registration: credentials, then email verification, then a
/// username.
class SignupFlowScreen extends ConsumerStatefulWidget {
  const SignupFlowScreen({super.key});

  @override
  ConsumerState<SignupFlowScreen> createState() => _SignupFlowScreenState();
}

class _SignupFlowScreenState extends ConsumerState<SignupFlowScreen> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _otp = TextEditingController();

  /// 0 = credentials, 1 = verify code, 2 = username.
  int _step = 0;
  String? _error;
  bool _loading = false;
  bool _suggesting = false;
  bool _sendingOtp = false;

  bool _passwordVisible = false;
  bool _confirmVisible = false;

  /// The lowercase email the server registered, used for verify + resend.
  String? _registeredEmail;

  /// Short-lived token proving the email, required by the username step.
  String? _registrationToken;

  Timer? _resendTimer;
  int _resendIn = 0;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _otp.dispose();
    super.dispose();
  }

  String? _validateUsername(String raw) {
    final username = raw.trim();
    if (username.isEmpty) return 'Choose a username';
    if (!RegExp(r'^[a-zA-Z0-9_]{3,20}$').hasMatch(username)) {
      return 'Username must be 3–20 characters: letters, numbers, underscores';
    }
    if (RegExp(
      r'^(admin|administrator|moderator|mod|support|help|shuk|system|root|null|undefined|guest)$',
      caseSensitive: false,
    ).hasMatch(username)) {
      return 'That username is reserved';
    }
    return null;
  }

  String? _validateCredentials() {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address';
    }
    if (_password.text.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (_password.text != _confirm.text) return 'Passwords do not match';
    return null;
  }

  Future<void> _submitCredentials() async {
    final problem = _validateCredentials();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final email = await ref
          .read(authRepositoryProvider)
          .signup(_email.text.trim(), _password.text);
      if (!mounted) return;
      setState(() {
        _registeredEmail = email;
        _step = 1;
        _otp.clear();
      });
      _startResendCountdown();
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = describeError(e, fallback: 'Could not sign you up'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitOtp() async {
    final otp = _otp.text.trim();
    if (otp.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from your email');
      return;
    }
    if (_registeredEmail == null) {
      setState(() => _error = 'Please go back and sign up again');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authRepositoryProvider);
      final token = await auth.verifyEmail(_registeredEmail!, otp);
      if (!mounted) return;
      setState(() {
        _registrationToken = token;
        _step = 2;
      });
      await _regenerate();
    } catch (e) {
      if (mounted) {
        setState(() => _error = describeError(e, fallback: 'Invalid code'));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    if (_sendingOtp || _resendIn > 0 || _registeredEmail == null) return;
    setState(() => _sendingOtp = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .resendVerification(_registeredEmail!);
      if (mounted) {
        setState(() {
          _error = null;
          _otp.clear();
        });
        _startResendCountdown();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = describeError(e, fallback: 'Could not resend'));
      }
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendIn = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() {
        _resendIn -= 1;
        if (_resendIn <= 0) timer.cancel();
      });
    });
  }

  Future<void> _regenerate() async {
    setState(() {
      _suggesting = true;
      _error = null;
    });
    try {
      final suggestion = await ref
          .read(authRepositoryProvider)
          .suggestUsername();
      if (!mounted) return;
      setState(() {
        _username.text = suggestion;
        _username.selection = TextSelection.collapsed(
          offset: suggestion.length,
        );
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = describeError(
            e,
            fallback: 'Could not suggest a username — type your own',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _suggesting = false);
    }
  }

  Future<void> _submit() async {
    final username = _username.text.trim();
    final problem = _validateUsername(username);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final token = _registrationToken;
    if (token == null) {
      setState(() => _error = 'Verification missing — please sign up again');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authRepositoryProvider);
      final resolved = await auth.setUsername(token, username);
      await ref
          .read(sessionProvider.notifier)
          .adoptRegistered(resolved ?? username);
      if (mounted) context.go('/interests');
    } catch (e) {
      final message = describeError(
        e,
        fallback: 'Could not finish your account',
      );
      if (mounted) {
        setState(() {
          _error = message;
          if (message.toLowerCase().contains('taken')) _step = 2;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _continueAsGuest() async {
    setState(() => _loading = true);
    await ref.read(sessionProvider.notifier).continueAsGuest();
    if (mounted) context.go('/home');
  }

  void _backTo(int step) {
    _resendTimer?.cancel();
    setState(() {
      _step = step;
      _error = null;
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (_step) {
      0 => ('Create Account', 'Sign up to get started'),
      1 => (
        'Verify Email',
        'Enter the 6-digit code sent to ${_registeredEmail ?? 'your inbox'}',
      ),
      _ => ('Pick Username', 'Choose how you\'ll appear on Shuk'),
    };

    return Scaffold(
      backgroundColor: _Neu.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Top back bar if on step 1 or 2
                    if (_step > 0)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: _buildBackButton(),
                        ),
                      ),

                    // ── Logo emblem ────────────────────────────────
                    _buildLogoEmblem(),

                    const SizedBox(height: 24),

                    // ── Header text ────────────────────────────────
                    Text(
                      title,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: _Neu.ink,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: _Neu.muted,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ── Error banner ───────────────────────────────
                    if (_error != null) ...[
                      FormErrorBanner(message: _error!),
                      const SizedBox(height: 16),
                    ],

                    // ── Dynamic step fields ────────────────────────
                    ...switch (_step) {
                      0 => _buildCredentialsStep(),
                      1 => _buildVerifyStep(),
                      _ => _buildUsernameStep(),
                    },

                    // ── Bottom Navigation Links ────────────────────
                    if (_step == 0) ...[
                      const SizedBox(height: 20),
                      _buildDividerRow(),
                      const SizedBox(height: 16),
                      _buildGuestButton(),
                      const SizedBox(height: 20),
                      _buildLoginLink(),
                      const SizedBox(height: 20),
                    ] else ...[
                      const SizedBox(height: 24),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Step Builders ────────────────────────────────────────────────────────

  List<Widget> _buildCredentialsStep() {
    return [
      _buildNeumorphicField(
        controller: _email,
        hintText: 'Email address',
        prefixIcon: Icons.alternate_email_rounded,
        keyboardType: TextInputType.emailAddress,
        textCapitalization: TextCapitalization.none,
      ),
      const SizedBox(height: 16),
      _buildNeumorphicField(
        controller: _password,
        hintText: 'Password (at least 8 chars)',
        prefixIcon: Icons.lock_outline_rounded,
        obscureText: !_passwordVisible,
        suffixIcon: IconButton(
          onPressed: () => setState(() => _passwordVisible = !_passwordVisible),
          icon: Icon(
            _passwordVisible
                ? Icons.visibility_rounded
                : Icons.visibility_off_rounded,
            size: 20,
            color: _Neu.hint,
          ),
        ),
      ),
      const SizedBox(height: 16),
      _buildNeumorphicField(
        controller: _confirm,
        hintText: 'Confirm password',
        prefixIcon: Icons.lock_outline_rounded,
        obscureText: !_confirmVisible,
        suffixIcon: IconButton(
          onPressed: () => setState(() => _confirmVisible = !_confirmVisible),
          icon: Icon(
            _confirmVisible
                ? Icons.visibility_rounded
                : Icons.visibility_off_rounded,
            size: 20,
            color: _Neu.hint,
          ),
        ),
        onSubmitted: (_) => _submitCredentials(),
      ),
      const SizedBox(height: 20),
      _buildPillButton(
        label: 'Continue',
        loading: _loading,
        onTap: _submitCredentials,
      ),
    ];
  }

  List<Widget> _buildVerifyStep() {
    final resendLabel = _resendIn > 0
        ? 'Resend code in ${_resendIn}s'
        : 'Resend code';

    return [
      _buildNeumorphicField(
        controller: _otp,
        hintText: '6-digit code',
        prefixIcon: Icons.pin_outlined,
        keyboardType: TextInputType.number,
        autofocus: true,
        onSubmitted: (_) => _submitOtp(),
      ),
      const SizedBox(height: 20),
      _buildPillButton(
        label: 'Verify Email',
        loading: _loading,
        onTap: _submitOtp,
      ),
      const SizedBox(height: 16),
      Center(
        child: TextButton.icon(
          onPressed: _sendingOtp || _resendIn > 0 || _loading ? null : _resend,
          icon: _sendingOtp
              ? const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded, size: 17),
          label: Text(
            resendLabel,
            textScaler: TextScaler.noScaling,
            style:       TextStyle(
              color: ShukColors.brand,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      const SizedBox(height: 4),
      Center(
        child: TextButton.icon(
          onPressed: _loading ? null : () => _backTo(0),
          icon: const Icon(Icons.arrow_back_rounded, size: 17),
          label: const Text(
            'Back to credentials',
            textScaler: TextScaler.noScaling,
            style: TextStyle(color: _Neu.muted, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildUsernameStep() {
    return [
      Row(
        children: [
          Expanded(
            child: _buildNeumorphicField(
              controller: _username,
              hintText: 'Username (3–20 chars)',
              prefixIcon: Icons.person_outline_rounded,
              textCapitalization: TextCapitalization.none,
              onSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(width: 12),
          _buildDiceButton(),
        ],
      ),
      const SizedBox(height: 20),
      _buildPillButton(
        label: 'Create Account',
        loading: _loading,
        onTap: _submit,
      ),
      const SizedBox(height: 16),
      Center(
        child: TextButton.icon(
          onPressed: _loading ? null : () => _backTo(1),
          icon: const Icon(Icons.arrow_back_rounded, size: 17),
          label: const Text(
            'Back to verification',
            textScaler: TextScaler.noScaling,
            style: TextStyle(color: _Neu.muted, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    ];
  }

  // ── Component Builders ───────────────────────────────────────────────────

  Widget _buildBackButton() {
    return GestureDetector(
      onTap: () => _backTo(_step - 1),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _Neu.bg,
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(
              color: _Neu.lightShadow,
              offset: Offset(-3, -3),
              blurRadius: 6,
            ),
            BoxShadow(
              color: _Neu.darkShadow,
              offset: Offset(3, 3),
              blurRadius: 6,
            ),
          ],
        ),
        child: const Icon(Icons.arrow_back_rounded, size: 20, color: _Neu.ink),
      ),
    );
  }

  Widget _buildLogoEmblem() {
    return const Center(child: ShukLogo(size: 38, dark: false, useAsset: true));
  }

  Widget _buildNeumorphicField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool autofocus = false,
    ValueChanged<String>? onSubmitted,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _Neu.fieldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Neu.fieldBorder),
        boxShadow: const [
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
        autofocus: autofocus,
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

  Widget _buildDiceButton() {
    return GestureDetector(
      onTap: _suggesting || _loading ? null : _regenerate,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: _Neu.bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _Neu.fieldBorder),
          boxShadow: const [
            BoxShadow(
              color: _Neu.lightShadow,
              offset: Offset(-3, -3),
              blurRadius: 8,
            ),
            BoxShadow(
              color: _Neu.darkShadow,
              offset: Offset(3, 3),
              blurRadius: 8,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: _suggesting
            ?       SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: ShukColors.brand,
                ),
              )
            :       Icon(
                Icons.casino_outlined,
                size: 22,
                color: ShukColors.brand,
              ),
      ),
    );
  }

  Widget _buildPillButton({
    required String label,
    required bool loading,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          borderRadius: ShukRadius.pill,
          color: ShukColors.brand,
          boxShadow: [
            BoxShadow(
              color: ShukColors.brand.withValues(alpha: 0.38),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: loading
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
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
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

  Widget _buildDividerRow() {
    return Row(
      children: [
        Expanded(child: Container(height: 1, color: _Neu.fieldBorder)),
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
        Expanded(child: Container(height: 1, color: _Neu.fieldBorder)),
      ],
    );
  }

  Widget _buildGuestButton() {
    return Center(
      child: GestureDetector(
        onTap: _loading ? null : _continueAsGuest,
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 16),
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
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.visibility_outlined, size: 20, color: _Neu.muted),
              SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Continue as guest',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: _Neu.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoginLink() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Already registered? ',
          style: TextStyle(color: _Neu.muted, fontSize: 14),
        ),
        GestureDetector(
          onTap: _loading ? null : () => context.go('/login'),
          child:       Text(
            'Sign in',
            style: TextStyle(
              color: ShukColors.brand,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }
}

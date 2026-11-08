import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_error.dart';
import '../../../core/theme.dart';
import '../../../core/ui/states.dart';
import '../auth_repository.dart';
import '../session.dart';
import 'auth_scaffold.dart';

/// Three-step registration: credentials, then email verification, then a
/// username.
///
/// Signup only proves the email and password; a six-digit code is emailed and
/// must be answered before any tokens exist. The username is the last step
/// because the account's public identity is what the user signs in with
/// afterwards, so it is worth letting them choose it deliberately. The API
/// supplies candidates so the suggestion is always actually free, and the
/// user may regenerate until one lands or type their own.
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

  /// Mirrors the server's rules so obvious mistakes never cost a round trip.
  /// The API remains the authority — this is convenience, not security.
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

  /// Creates the pending account; the server emails the code. On success the
  /// screen moves to the verification step and starts the resend countdown.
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
      // A burnt or expired code should offer a fresh one rather than hiding
      // the roadblock, so surface the server's message directly.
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
      // Straight into interest selection: the feed is built from it, and this
      // is the only place the picker is forced — sign-in never sees it.
      if (mounted) context.go('/interests');
    } catch (e) {
      // A name can be taken between suggesting and submitting, so send the
      // user back to the picker rather than dumping them on the code.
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

  @override
  Widget build(BuildContext context) {
    final (eyebrow, title, subtitle) = switch (_step) {
      0 => (
        'CREATE ACCOUNT',
        'Create your account',
        'Start with an email and password — we will verify it',
      ),
      1 => (
        'VERIFY EMAIL',
        'Check your email',
        'We sent a 6-digit code to ${_registeredEmail ?? 'your inbox'}',
      ),
      _ => (
        'YOUR IDENTITY',
        'Pick your username',
        'This is how you will sign in from now on',
      ),
    };
    return AuthScaffold(
      eyebrow: eyebrow,
      title: title,
      subtitle: subtitle,
      children: [
        if (_error != null) ...[
          FormErrorBanner(message: _error!),
          const SizedBox(height: 18),
        ],
        ...switch (_step) {
          0 => _credentialsStep(),
          1 => _verifyStep(),
          _ => _usernameStep(),
        },
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Already registered?',
              style: TextStyle(
                color: ShukColors.cream.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
            TextButton(
              onPressed: _loading ? null : () => context.go('/login'),
              child: const Text('Sign in'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _orDivider(),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: _loading ? null : _continueAsGuest,
          icon: const Icon(Icons.visibility_outlined, size: 18),
          label: const Text('Sign in as guest'),
          style: OutlinedButton.styleFrom(
            foregroundColor: ShukColors.cream,
            side: const BorderSide(color: Color(0xFF383838)),
            shape: const RoundedRectangleBorder(borderRadius: ShukRadius.pill),
            minimumSize: const Size.fromHeight(48),
          ),
        ),
      ],
    );
  }

  List<Widget> _credentialsStep() {
    return [
      AuthField(
        controller: _email,
        label: 'Email',
        hint: 'you@example.com',
        keyboardType: TextInputType.emailAddress,
      ),
      AuthField(
        controller: _password,
        label: 'Password',
        hint: 'At least 8 characters',
        obscure: true,
      ),
      AuthField(
        controller: _confirm,
        label: 'Confirm password',
        obscure: true,
        onSubmitted: (_) => _submitCredentials(),
      ),
      const SizedBox(height: 8),
      SubmitButton(
        label: 'Continue',
        loading: _loading,
        onPressed: _submitCredentials,
      ),
    ];
  }

  List<Widget> _verifyStep() {
    final resendLabel = _resendIn > 0
        ? 'Resend code in ${_resendIn}s'
        : 'Resend code';
    return [
      AuthField(
        controller: _otp,
        label: 'Verification code',
        hint: '6-digit code',
        keyboardType: TextInputType.number,
        autofocus: true,
        onSubmitted: (_) => _submitOtp(),
      ),
      const SizedBox(height: 8),
      SubmitButton(
        label: 'Verify email',
        loading: _loading,
        onPressed: _submitOtp,
      ),
      const SizedBox(height: 6),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton.icon(
            onPressed: _sendingOtp || _resendIn > 0 || _loading
                ? null
                : _resend,
            icon: _sendingOtp
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, size: 17),
            label: Text(resendLabel),
          ),
        ],
      ),
      const SizedBox(height: 6),
      TextButton.icon(
        onPressed: _loading ? null : () => _backTo(0),
        icon: const Icon(Icons.arrow_back_rounded, size: 17),
        label: const Text('Back to credentials'),
      ),
    ];
  }

  List<Widget> _usernameStep() {
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: AuthField(
              controller: _username,
              label: 'Username',
              hint: '3–20 characters',
              textCapitalization: TextCapitalization.none,
              onSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _RegenerateButton(
              busy: _suggesting,
              onPressed: _loading ? null : _regenerate,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      SubmitButton(
        label: 'Create account',
        loading: _loading,
        onPressed: _submit,
      ),
      const SizedBox(height: 6),
      TextButton.icon(
        onPressed: _loading ? null : () => _backTo(1),
        icon: const Icon(Icons.arrow_back_rounded, size: 17),
        label: const Text('Back to verification'),
      ),
    ];
  }

  Widget _orDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: Color(0xFF33363E))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'or',
            style: TextStyle(
              color: ShukColors.cream.withValues(alpha: 0.45),
              fontSize: 13,
            ),
          ),
        ),
        const Expanded(child: Divider(color: Color(0xFF33363E))),
      ],
    );
  }
}

class _RegenerateButton extends StatelessWidget {
  const _RegenerateButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: IconButton.outlined(
        tooltip: 'Suggest another username',
        onPressed: busy ? null : onPressed,
        icon: busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            : const Icon(
                Icons.casino_outlined,
                size: 20,
                color: ShukColors.cream,
              ),
        style: IconButton.styleFrom(
          foregroundColor: ShukColors.cream,
          side: const BorderSide(color: Color(0xFF33363E)),
          shape: const RoundedRectangleBorder(borderRadius: ShukRadius.field),
        ),
      ),
    );
  }
}

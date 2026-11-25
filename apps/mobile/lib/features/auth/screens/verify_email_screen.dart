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

/// Recovery path for an account stuck in `pending_verification` (e.g. the app
/// was closed between signing up and entering the code, or the code fell
/// through a misconfigured SMTP relay).
///
/// It holds the two halves of that unfinished registration: prove the email
/// with an [OTP], then pick the username that was never chosen. A completed
/// verification that already has a username (never true today, but future
/// proof) would go straight to the app instead.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail?.trim() ?? '',
  );
  final _otp = TextEditingController();
  final _username = TextEditingController();

  /// 0 = code entry, 1 = username selection.
  int _phase = 0;
  String? _error;
  bool _loading = false;
  bool _suggesting = false;
  bool _sendingOtp = false;
  String? _registrationToken;

  Timer? _resendTimer;
  int _resendIn = 0;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _email.dispose();
    _otp.dispose();
    _username.dispose();
    super.dispose();
  }

  bool get _hasEmail => _email.text.trim().isNotEmpty;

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

  Future<void> _resend() async {
    if (_sendingOtp || _resendIn > 0 || !_hasEmail) return;
    setState(() => _sendingOtp = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .resendVerification(_email.text.trim());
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

  Future<void> _verify() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address');
      return;
    }
    final otp = _otp.text.trim();
    if (otp.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from your email');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await ref
          .read(authRepositoryProvider)
          .verifyEmail(email, otp);
      if (!mounted) return;
      setState(() {
        _registrationToken = token;
        _phase = 1;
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

  Future<void> _finish() async {
    final username = _username.text.trim();
    final token = _registrationToken;
    if (token == null) {
      setState(() => _error = 'Verification missing — start again');
      return;
    }
    if (!RegExp(r'^[a-zA-Z0-9_]{3,20}$').hasMatch(username)) {
      setState(() => _error = 'Username must be 3–20 characters');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final resolved = await ref
          .read(authRepositoryProvider)
          .setUsername(token, username);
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
        setState(() => _error = message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVerify = _phase == 0;
    return AuthScaffold(
      eyebrow: isVerify ? 'VERIFY EMAIL' : 'YOUR IDENTITY',
      title: isVerify ? 'Verify your email' : 'Pick your username',
      subtitle: isVerify
          ? (widget.initialEmail == null
                ? 'Enter the email you registered with and the code we sent'
                : 'We sent a 6-digit code to ${widget.initialEmail}')
          : 'This is how you will sign in from now on',
      children: [
        if (_error != null) ...[
          FormErrorBanner(message: _error!),
          const SizedBox(height: 18),
        ],
        if (isVerify) ..._verifyPhase() else ..._usernamePhase(),
      ],
    );
  }

  List<Widget> _verifyPhase() {
    final resendLabel = _resendIn > 0
        ? 'Resend code in ${_resendIn}s'
        : 'Resend code';
    return [
      AuthField(
        controller: _email,
        label: 'Email',
        hint: 'you@example.com',
        keyboardType: TextInputType.emailAddress,
      ),
      AuthField(
        controller: _otp,
        label: 'Verification code',
        hint: '6-digit code',
        keyboardType: TextInputType.number,
        autofocus: _hasEmail,
        onSubmitted: (_) => _verify(),
      ),
      const SizedBox(height: 8),
      SubmitButton(
        label: 'Verify email',
        loading: _loading,
        onPressed: _verify,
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
        onPressed: _loading ? null : () => context.go('/login'),
        icon: const Icon(Icons.arrow_back_rounded, size: 17),
        label: const Text('Back to sign in'),
      ),
    ];
  }

  List<Widget> _usernamePhase() {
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
              onSubmitted: (_) => _finish(),
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: IconButton.outlined(
              tooltip: 'Suggest another username',
              onPressed: _loading ? null : _regenerate,
              icon: _suggesting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    )
                  : const Icon(Icons.casino_outlined, size: 20),
              style: IconButton.styleFrom(
                side:       BorderSide(color: ShukColors.line),
                shape: const RoundedRectangleBorder(
                  borderRadius: ShukRadius.field,
                ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      SubmitButton(label: 'Finish', loading: _loading, onPressed: _finish),
    ];
  }
}

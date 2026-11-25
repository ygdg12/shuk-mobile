import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../session.dart';

/// Returns true when the current session is allowed to perform a write action.
/// When it is not, shows the sign-in sheet and returns false so callers can
/// bail out early: `if (!requireRegistered(context, session)) return;`
bool requireRegistered(
  BuildContext context,
  SessionState session, {
  required String action,
}) {
  if (session.canParticipate) return true;
  showSignInSheet(context, action: action);
  return false;
}

Future<void> showSignInSheet(
  BuildContext context, {
  required String action,
}) {
  return showModalBottomSheet<void>(
    context: context,
    // Sheets opened from a tab screen must cover the bottom navigation bar.
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _SignInSheet(action: action),
  );
}

class _SignInSheet extends ConsumerWidget {
  const _SignInSheet({required this.action});

  final String action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration:       BoxDecoration(
                  color: ShukColors.brandSoft,
                  shape: BoxShape.circle,
                ),
                child:       Icon(
                  Icons.lock_outline_rounded,
                  size: 26,
                  color: ShukColors.brand,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Sign in to $action',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              session.isGuest
                  ? 'You are browsing as a guest. Create an account to '
                        '$action and unlock the rest of Shuk.'
                  : 'Browsing is open to everyone. Create a free account to '
                        '$action and unlock the rest of Shuk.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop();
                context.go('/signup');
              },
              child: const Text('Create an account'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).pop();
                context.go('/login');
              },
              child: const Text('Sign in'),
            ),
            if (!session.isGuest) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await ref.read(sessionProvider.notifier).continueAsGuest();
                },
                child: const Text('Continue as guest'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

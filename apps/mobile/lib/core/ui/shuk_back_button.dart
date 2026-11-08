import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Back arrow shared by every screen so the navigation affordance looks and
/// behaves the same everywhere.
///
/// Pops the current route when there is history to unwind. On the tab-root
/// screens there is nothing to pop, so it falls back to the Home tab rather
/// than leaving a dead button; pressing it while already Home does nothing.
class ShukBackButton extends StatelessWidget {
  const ShukBackButton({super.key, this.tooltip = 'Back'});

  final String tooltip;

  void _handleTap(BuildContext context) {
    if (context.canPop()) {
      context.pop();
      return;
    }
    if (GoRouterState.of(context).matchedLocation != '/home') {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: const Icon(Icons.arrow_back_rounded),
      onPressed: () => _handleTap(context),
    );
  }
}

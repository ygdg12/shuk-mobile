import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../core/ui/shuk_hero_panel.dart';
import '../../../core/ui/states.dart';
import '../preferences_controller.dart';
import '../preferences_repository.dart';

/// Interest picker. Doubles as the first-run onboarding step — signup lands
/// here and back-navigation is refused until a selection is saved — and as the
/// editor they come back to from their profile, which is the only difference
/// between the two.
class InterestsScreen extends ConsumerStatefulWidget {
  const InterestsScreen({super.key});

  @override
  ConsumerState<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends ConsumerState<InterestsScreen> {
  Future<void> _save() async {
    final saved = await ref.read(preferencesProvider.notifier).save();
    if (!mounted || !saved) return;
    // Only pop when the member got here voluntarily; during onboarding the
    // router sends them on to the feed instead.
    if (Navigator.of(context).canPop()) {
      context.pop();
      return;
    }
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final onboarding = !prefs.onboardingCompleted;
    final controller = ref.read(preferencesProvider.notifier);

    return PopScope(
      // Onboarding is mandatory: leaving without a selection would drop them
      // straight back here, so refuse and say why instead of looping silently.
      canPop: !onboarding && Navigator.of(context).canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final message = prefs.hasEnough
            ? 'Save your interests to continue'
            : 'Pick at least ${prefs.minSelections} topics to continue';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !onboarding,
          title: Text(onboarding ? 'Pick your interests' : 'Your interests'),
        ),
        body: _body(prefs, controller),
        bottomNavigationBar: _footer(prefs, controller),
      ),
    );
  }

  Widget _body(PreferencesState prefs, PreferencesController controller) {
    if (prefs.loading && !prefs.loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (prefs.error != null && prefs.catalog.isEmpty) {
      return ErrorView(message: prefs.error!, onRetry: controller.reload);
    }
    if (prefs.catalog.isEmpty) {
      return const EmptyState(
        icon: Icons.tune_rounded,
        title: 'No topics available',
        message: 'Interest topics have not been published yet.',
      );
    }

    return Column(
      children: [
        ShukHeroPanel(
          eyebrow: 'Personalise',
          title: prefs.onboardingCompleted
              ? 'Tune your feed'
              : 'What are you into?',
          subtitle: prefs.onboardingCompleted
              ? 'These shape what shows up in your home feed. Pick as many as you like.'
              : 'Choose at least ${prefs.minSelections} topics so your feed '
                    'starts with something worth reading.',
          icon: Icons.interests_rounded,
          trailing: _SelectionBadge(
            count: prefs.selected.length,
            total: prefs.catalog.length,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: controller.reload,
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 100,
              ),
              itemCount: prefs.catalog.length,
              itemBuilder: (context, i) {
                final topic = prefs.catalog[i];
                return _TopicTile(
                  topic: topic,
                  selected: prefs.isSelected(topic.slug),
                  onTap: () => controller.toggle(topic.slug),
                );
              },
            ),
          ),
        ),
        if (prefs.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: FormErrorBanner(message: prefs.error!),
          ),
      ],
    );
  }

  Widget _footer(PreferencesState prefs, PreferencesController controller) {
    final total = prefs.catalog.length;
    final count = prefs.selected.length;
    final progress = total == 0 ? 0.0 : (count / total).clamp(0.0, 1.0);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ShukColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: prefs.hasEnough
                          ? ShukColors.positiveSoft
                          : ShukColors.brandSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      prefs.hasEnough
                          ? Icons.check_rounded
                          : Icons.tune_rounded,
                      size: 14,
                      color: prefs.hasEnough
                          ? ShukColors.positive
                          : ShukColors.brand,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      prefs.hasEnough
                          ? '$count of $total selected'
                          : 'Pick ${prefs.remaining} more to continue',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: ShukColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: ShukRadius.pill,
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: ShukColors.field,
                  valueColor: const AlwaysStoppedAnimation(ShukColors.brand),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: prefs.saving || prefs.loading
                    ? null
                    : () => _save(),
                child: prefs.saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        prefs.onboardingCompleted
                            ? 'Save interests'
                            : 'Start exploring',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    required this.topic,
    required this.selected,
    required this.onTap,
  });

  final InterestTopic topic;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = _accentFor(topic.slug);
    return InkWell(
      onTap: onTap,
      borderRadius: ShukRadius.card,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    ShukColors.brandSoft,
                    Color.lerp(ShukColors.brandSoft, Colors.white, 0.35)!,
                  ],
                )
              : null,
          color: selected ? null : Colors.white,
          borderRadius: ShukRadius.card,
          border: Border.all(
            color: selected ? ShukColors.brand : ShukColors.line,
            width: selected ? 1.6 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: ShukColors.brand.withValues(alpha: 0.10),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: selected ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _iconFor(topic.slug),
                    size: 15,
                    color: selected ? ShukColors.brand : accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    topic.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: selected ? ShukColors.brandDark : ShukColors.ink,
                    ),
                  ),
                ),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.add_circle_outline_rounded,
                  size: 17,
                  color: selected ? ShukColors.brand : ShukColors.inkFaint,
                ),
              ],
            ),
            const SizedBox(height: 7),
            Expanded(
              child: Text(
                topic.blurb,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: selected ? ShukColors.brandDark : ShukColors.inkMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconFor(String slug) {
    switch (slug) {
      case 'technology':
        return Icons.memory_rounded;
      case 'gaming':
        return Icons.sports_esports_rounded;
      case 'music':
        return Icons.music_note_rounded;
      case 'books':
        return Icons.menu_book_rounded;
      case 'sports':
        return Icons.sports_basketball_rounded;
      case 'movies':
        return Icons.movie_outlined;
      case 'art':
        return Icons.palette_outlined;
      case 'science':
        return Icons.science_outlined;
      default:
        return Icons.tag_rounded;
    }
  }

  static Color _accentFor(String slug) {
    final hue = slug.isEmpty
        ? 24.0
        : (slug.codeUnits.reduce((a, b) => a + b) % 360).toDouble();
    return HSLColor.fromAHSL(1, hue, 0.62, 0.48).toColor();
  }
}

class _SelectionBadge extends StatelessWidget {
  const _SelectionBadge({required this.count, required this.total});

  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: ShukRadius.pill,
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Text(
        '$count/$total',
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: ShukColors.cream,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

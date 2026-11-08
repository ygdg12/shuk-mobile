import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shuk_mobile/core/ui/cute_owl_illustration.dart';
import 'package:shuk_mobile/core/ui/shuk_curved_nav_bar.dart';
import 'package:shuk_mobile/core/ui/curved_auth_container.dart';
import 'package:shuk_mobile/features/auth/screens/auth_scaffold.dart';
import 'package:shuk_mobile/features/onboarding/onboarding_screen.dart';

void main() {
  group('Shuk UI Components Test', () {
    testWidgets('ShukCurvedNavBar renders all items and handles tap', (
      tester,
    ) async {
      int selected = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: StatefulBuilder(
              builder: (context, setState) {
                return ShukCurvedNavBar(
                  currentIndex: selected,
                  onTap: (index) {
                    setState(() {
                      selected = index;
                    });
                  },
                  items: const [
                    ShukNavItem(
                      icon: Icons.home_outlined,
                      selectedIcon: Icons.home_rounded,
                      label: 'Home',
                    ),
                    ShukNavItem(
                      icon: Icons.search_outlined,
                      selectedIcon: Icons.search_rounded,
                      label: 'Search',
                    ),
                    ShukNavItem(
                      icon: Icons.groups_outlined,
                      selectedIcon: Icons.groups_rounded,
                      label: 'Communities',
                    ),
                    ShukNavItem(
                      icon: Icons.person_outline_rounded,
                      selectedIcon: Icons.person_rounded,
                      label: 'Profile',
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Search'), findsOneWidget);
      expect(find.text('Communities'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);

      // Tap on Search tab
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();

      expect(selected, 1);
    });

    testWidgets('CurvedAuthContainer renders illustration and bottom content', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CurvedAuthContainer(
            illustration: Text('Illustration Area'),
            bottomContent: Text('Bottom Wave Content'),
          ),
        ),
      );

      expect(find.text('Illustration Area'), findsOneWidget);
      expect(find.text('Bottom Wave Content'), findsOneWidget);
    });

    testWidgets('CuteOwlIllustration renders across all modes', (tester) async {
      for (final type in CuteOwlType.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CuteOwlIllustration(type: type, size: 200, animated: false),
            ),
          ),
        );
        expect(find.byType(CuteOwlIllustration), findsOneWidget);
      }
    });

    testWidgets('AuthScaffold renders the auth illustration by default', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AuthScaffold(
            title: 'Welcome back',
            subtitle: 'Sign in to your account',
            children: [Text('Form Fields Here')],
          ),
        ),
      );

      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Sign in to your account'), findsOneWidget);
      expect(find.text('Form Fields Here'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/images/onboarding_ideas.png',
        ),
        findsOneWidget,
      );
    });

    testWidgets('OnboardingScreen displays 3 slides matching brand mockup', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));

      // Verify first slide content & Skip button
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.textContaining('Your Ideas'), findsOneWidget);
      expect(find.textContaining('Home'), findsOneWidget);
      expect(find.textContaining('Share your thoughts'), findsOneWidget);

      // Tap Continue
      await tester.tap(find.text('Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 300));

      // Second slide content
      expect(find.textContaining('Connect &'), findsOneWidget);
      expect(find.textContaining('Be Heard'), findsOneWidget);
      expect(find.textContaining('real people'), findsOneWidget);

      // Tap Continue again
      await tester.tap(find.text('Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 300));

      // Third slide content
      expect(find.textContaining('Grow'), findsOneWidget);
      expect(find.textContaining('Together'), findsOneWidget);
      expect(find.textContaining('Discover new perspectives'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
    });
  });
}

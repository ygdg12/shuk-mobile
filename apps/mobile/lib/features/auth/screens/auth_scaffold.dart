import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/ui/curved_auth_container.dart';
import '../../../core/ui/shuk_back_button.dart';

/// Signature Auth Scaffold:
/// - Warm cream top half featuring the new Shuk owl illustration
/// - Organic S-curve wave boundary transitioning into deep obsidian
/// - Dark container with warm cream typography and orange pill button
/// - Keyboard-aware scrolling
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.eyebrow,
    this.illustrationAsset,
    this.illustrationWidget,
    this.showBackButton = true,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final String? eyebrow;
  final String? illustrationAsset;
  final Widget? illustrationWidget;
  final bool showBackButton;

  static const _defaultIllustration = 'assets/images/onboarding_ideas.png';

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isKeyboardOpen = mediaQuery.viewInsets.bottom > 80;
    final screenHeight = mediaQuery.size.height;
    final topHeight = isKeyboardOpen
        ? 104.0
        : (screenHeight * 0.44).clamp(260.0, 380.0);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Ambient warm backdrop for the illustration half
          Positioned.fill(child: _AuthBackdrop(compact: isKeyboardOpen)),

          SafeArea(
            top: false,
            bottom: true,
            child: Column(
              children: [
                // Top Half: Dedicated room for the owl (collapses on keyboard)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  height: topHeight,
                  padding: EdgeInsets.only(
                    top: isKeyboardOpen
                        ? mediaQuery.padding.top + 8
                        : mediaQuery.padding.top + 56,
                    bottom: isKeyboardOpen ? 0 : 50,
                  ),
                  child: isKeyboardOpen
                      ? const SizedBox.shrink()
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final size = (constraints.maxHeight - 8).clamp(
                              40.0,
                              260.0,
                            );
                            return Center(child: _buildIllustration(size));
                          },
                        ),
                ),

                // Bottom Half: Organic Wave Dark Sheet
                Expanded(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        top: -44,
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: ClipPath(
                          clipper: const OrganicWaveClipper(),
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xFF252833),
                                  Color(0xFF1A1B22),
                                  Color(0xFF111216),
                                ],
                                stops: [0.0, 0.24, 1.0],
                              ),
                            ),
                            child: Stack(
                              children: [
                                // Subtle orange glow inside the sheet
                                Positioned(
                                  top: -70,
                                  right: -70,
                                  child: IgnorePointer(
                                    child: Container(
                                      width: 230,
                                      height: 230,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(
                                          colors: [
                                            ShukColors.orange.withValues(
                                              alpha: 0.16,
                                            ),
                                            ShukColors.orange.withValues(
                                              alpha: 0.0,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(
                                    26,
                                    58,
                                    26,
                                    28,
                                  ),
                                  physics: const BouncingScrollPhysics(),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 440,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (eyebrow != null) ...[
                                          _buildEyebrow(eyebrow!),
                                          const SizedBox(height: 14),
                                        ],
                                        Text(
                                          title,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 26,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.6,
                                            height: 1.15,
                                          ),
                                        ),
                                        const SizedBox(height: 9),
                                        Text(
                                          subtitle,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.68,
                                            ),
                                            fontSize: 14,
                                            height: 1.5,
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        ...children,
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Top bar: back action + brand chip
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 14, 0),
                child: Row(
                  children: [
                    if (showBackButton)
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: ShukColors.line.withValues(alpha: 0.8),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: ShukColors.ink.withValues(alpha: 0.06),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const ShukBackButton(),
                      )
                    else
                      const SizedBox(width: 48),
                    const Spacer(),
                    _buildBrandChip(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEyebrow(String text) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: ShukColors.orange.withValues(alpha: 0.14),
          borderRadius: ShukRadius.pill,
          border: Border.all(color: ShukColors.orange.withValues(alpha: 0.24)),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: ShukColors.orange,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _buildBrandChip() {
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: ShukRadius.pill,
        border: Border.all(color: ShukColors.line),
        boxShadow: [
          BoxShadow(
            color: ShukColors.ink.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              gradient: const LinearGradient(
                colors: [ShukColors.orange, ShukColors.brandDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Text(
              'S',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                height: 1.0,
              ),
            ),
          ),
          const SizedBox(width: 7),
          const Text(
            'shuk',
            style: TextStyle(
              color: ShukColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIllustration(double size) {
    final cardSize = size * 0.92;
    final haloSize = cardSize * 0.72;
    final radius = size * 0.22;
    final asset = illustrationAsset ?? _defaultIllustration;

    final imageWidget =
        illustrationWidget ??
        Image.asset(
          asset,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              _buildFallbackIllustration(),
        );

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Warm radial halo
          Container(
            width: cardSize * 1.14,
            height: cardSize * 1.14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  ShukColors.cream.withValues(alpha: 0.9),
                  const Color(0xFFFFF8F3).withValues(alpha: 0.0),
                ],
                stops: const [0.35, 1.0],
              ),
            ),
          ),

          // Main backdrop illustration card (matching onboarding presentation)
          Container(
            width: cardSize,
            height: cardSize,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFFFF4EC)],
              ),
              border: Border.all(color: ShukColors.line),
              boxShadow: [
                BoxShadow(
                  color: ShukColors.ink.withValues(alpha: 0.08),
                  blurRadius: 30,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
          ),

          // Inner halo (matching onboarding page style)
          Container(
            width: haloSize,
            height: haloSize,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFFDECE2),
            ),
          ),

          // Decorative accent ring
          Positioned(
            bottom: size * 0.06,
            left: -size * 0.02,
            child: Container(
              width: size * 0.18,
              height: size * 0.18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ShukColors.orange.withValues(alpha: 0.28),
                  width: 1.4,
                ),
              ),
            ),
          ),

          // Mascot illustration from onboarding page
          SizedBox(
            width: cardSize * 0.92,
            height: cardSize * 0.92,
            child: imageWidget,
          ),

          // Floating reaction badges
          Positioned(
            top: size * 0.04,
            left: -size * 0.01,
            child: _buildFloatingBadge(
              icon: Icons.auto_awesome_rounded,
              color: ShukColors.orange,
              size: size * 0.18,
            ),
          ),
          Positioned(
            bottom: size * 0.05,
            right: -size * 0.02,
            child: _buildFloatingBadge(
              icon: Icons.favorite_rounded,
              color: const Color(0xFFFFC107),
              size: size * 0.20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackIllustration() {
    return const ColoredBox(
      color: Color(0xFFFFF4EC),
      child: Center(
        child: Icon(Icons.auto_awesome, size: 56, color: ShukColors.orange),
      ),
    );
  }

  Widget _buildFloatingBadge({
    required IconData icon,
    required Color color,
    required double size,
  }) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.36),
        border: Border.all(color: ShukColors.line),
        boxShadow: [
          BoxShadow(
            color: ShukColors.ink.withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Icon(icon, size: size * 0.48, color: color),
    );
  }
}

class _AuthBackdrop extends StatelessWidget {
  const _AuthBackdrop({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFF6EF), Colors.white, Color(0xFFFFFBF8)],
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          if (!compact) ...[
            Positioned(
              top: -110,
              right: -90,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      ShukColors.orange.withValues(alpha: 0.10),
                      ShukColors.orange.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 150,
              left: -90,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      ShukColors.cream.withValues(alpha: 0.65),
                      ShukColors.cream.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 70,
              left: 34,
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ShukColors.orange.withValues(alpha: 0.12),
                    width: 1.3,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Dark-themed auth field with a label above, crisp borders and orange focus
class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.autofocus = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  late bool _hidden;

  @override
  void initState() {
    super.initState();
    _hidden = widget.obscure;
  }

  @override
  void didUpdateWidget(covariant AuthField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.obscure != widget.obscure) {
      _hidden = widget.obscure;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              widget.label,
              style: TextStyle(
                color: ShukColors.cream.withValues(alpha: 0.62),
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
          TextField(
            controller: widget.controller,
            obscureText: _hidden,
            keyboardType: widget.keyboardType,
            textCapitalization: widget.textCapitalization,
            autofocus: widget.autofocus,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: widget.onSubmitted,
            style: const TextStyle(
              fontSize: 15,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF22242B),
              hintText: widget.hint,
              hintStyle: TextStyle(
                color: ShukColors.cream.withValues(alpha: 0.34),
                fontSize: 14,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              prefixIcon: Icon(
                _icon,
                size: 20,
                color: ShukColors.cream.withValues(alpha: 0.7),
              ),
              suffixIcon: widget.obscure
                  ? IconButton(
                      onPressed: () => setState(() => _hidden = !_hidden),
                      splashRadius: 20,
                      tooltip: _hidden ? 'Show password' : 'Hide password',
                      icon: Icon(
                        _hidden
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        size: 20,
                        color: ShukColors.cream.withValues(alpha: 0.6),
                      ),
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFF33363E)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFF33363E)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(
                  color: ShukColors.orange,
                  width: 1.8,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData get _icon {
    final lower = widget.label.toLowerCase();
    if (lower.contains('mail')) return Icons.alternate_email_rounded;
    if (lower.contains('user')) return Icons.person_outline_rounded;
    if (lower.contains('code')) return Icons.pin_outlined;
    return Icons.lock_outline_rounded;
  }
}

/// Primary action pill button ("Let's Start ->" / "Sign In ->")
class SubmitButton extends StatefulWidget {
  const SubmitButton({
    super.key,
    required this.label,
    required this.loading,
    required this.onPressed,
    this.withArrow = true,
  });

  final String label;
  final bool loading;
  final VoidCallback? onPressed;
  final bool withArrow;

  @override
  State<SubmitButton> createState() => _SubmitButtonState();
}

class _SubmitButtonState extends State<SubmitButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceController;
  late final Animation<double> _bounceAnimation;

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 130),
      lowerBound: 0.94,
      upperBound: 1.0,
      value: 1.0,
    );
    _bounceAnimation = CurvedAnimation(
      parent: _bounceController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _bounceController.reverse(),
      onTapUp: (_) {
        _bounceController.forward();
        if (!widget.loading && widget.onPressed != null) {
          widget.onPressed!();
        }
      },
      onTapCancel: () => _bounceController.forward(),
      child: ScaleTransition(
        scale: _bounceAnimation,
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: ShukRadius.pill,
            gradient: const LinearGradient(
              colors: [ShukColors.orange, ShukColors.brandDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: ShukColors.orange.withValues(alpha: 0.38),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: widget.loading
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
                          widget.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                    if (widget.withArrow)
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
                      )
                    else
                      const SizedBox(width: 44),
                  ],
                ),
        ),
      ),
    );
  }
}

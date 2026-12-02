import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/fade_slide_in.dart';
import '../../../core/widgets/glow_tilt_card.dart';
import '../widgets/auth_header.dart';
import '../widgets/login_form.dart';
import '../widgets/register_form.dart';

/// Login (front) and Register (back) live on one card that flips 180 degrees.
/// The URL decides which side is showing.
class AuthFlipScreen extends StatefulWidget {
  const AuthFlipScreen({super.key, required this.showRegister});

  final bool showRegister;

  @override
  State<AuthFlipScreen> createState() => _AuthFlipScreenState();
}

class _AuthFlipScreenState extends State<AuthFlipScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _flip;

  @override
  void initState() {
    super.initState();
    // 0.0 = Login side, 1.0 = Register side.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
      value: widget.showRegister ? 1.0 : 0.0,
    );
    _flip = CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic);
  }

  @override
  void didUpdateWidget(covariant AuthFlipScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showRegister != widget.showRegister) {
      if (widget.showRegister) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(bool register) {
    if (register == widget.showRegister) return;
    context.go(register ? AppRoutes.register : AppRoutes.login);
  }

  /// Keeps the hidden side mounted (so typed text is kept) but removed from
  /// layout, painting, focus and animations.
  Widget _side({required bool hidden, required Widget child}) {
    return Offstage(
      offstage: hidden,
      child: TickerMode(
        enabled: !hidden,
        child: ExcludeFocus(excluding: hidden, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const front = GlowTiltCard(
      tiltIntensity: 0.04,
      hoverLift: 0.0,
      hoverScale: 1.0,
      child: LoginForm(),
    );
    const back = GlowTiltCard(
      tiltIntensity: 0.04,
      hoverLift: 0.0,
      hoverScale: 1.0,
      child: RegisterForm(),
    );

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthHeader(),
                    const SizedBox(height: 20),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 250),
                      child: _ModeSwitch(
                        showRegister: widget.showRegister,
                        onSelect: _select,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 350),
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeInOut,
                        alignment: Alignment.topCenter,
                        clipBehavior: Clip.none,
                        child: AnimatedBuilder(
                          animation: _flip,
                          builder: (context, _) {
                            final progress = _flip.value;
                            final angle = progress * math.pi;
                            final showBack = angle > math.pi / 2;
                            final rotation =
                                showBack ? angle - math.pi : angle;
                            final mid = math.sin(angle);

                            return Transform.translate(
                              offset: Offset(0, -10 * mid),
                              child: Transform.scale(
                                scale: 1 - 0.04 * mid,
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.0012)
                                    ..rotateY(rotation),
                                  child: Stack(
                                    fit: StackFit.passthrough,
                                    children: [
                                      _side(hidden: showBack, child: front),
                                      _side(hidden: !showBack, child: back),
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: _FlipOverlay(
                                            progress: progress,
                                            intensity: mid,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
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

/// Shine that sweeps over the card and a soft shadow when it is edge-on.
class _FlipOverlay extends StatelessWidget {
  const _FlipOverlay({required this.progress, required this.intensity});

  final double progress;
  final double intensity;

  double _stop(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

  @override
  Widget build(BuildContext context) {
    final shine = progress * 1.6 - 0.3;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: Colors.black.withValues(alpha: 0.12 * intensity)),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.transparent,
                  Colors.white.withValues(alpha: 0.50 * intensity),
                  Colors.transparent,
                ],
                stops: [
                  _stop(shine - 0.22),
                  _stop(shine),
                  _stop(shine + 0.22),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Login | Register switch. The blue pill slides to the active side.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.showRegister, required this.onSelect});

  final bool showRegister;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            AnimatedAlign(
              alignment:
                  showRegister ? Alignment.centerRight : Alignment.centerLeft,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.secondary],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: _ModeTab(
                    label: 'Login',
                    icon: Icons.login_rounded,
                    selected: !showRegister,
                    onTap: () => onSelect(false),
                  ),
                ),
                Expanded(
                  child: _ModeTab(
                    label: 'Register',
                    icon: Icons.person_add_alt_1_rounded,
                    selected: showRegister,
                    onTap: () => onSelect(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Center(
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: selected ? Colors.white : AppColors.primary),
            duration: const Duration(milliseconds: 250),
            builder: (context, color, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

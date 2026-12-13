import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/logo.dart';

/// Анимированная заставка при запуске.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _SplashBody();
  }
}

class _SplashBody extends StatefulWidget {
  const _SplashBody();

  @override
  State<_SplashBody> createState() => _SplashBodyState();
}

class _SplashBodyState extends State<_SplashBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _interval(double from, double to,
          [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(
        parent: _c,
        curve: Interval(from, to, curve: curve),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final logoScale = _interval(0, 0.55, Curves.easeOutBack);
    final logoFade = _interval(0, 0.35);
    final titleFade = _interval(0.28, 0.8);
    final titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(_interval(0.28, 0.8));
    final footerFade = _interval(0.6, 1);

    return Scaffold(
      backgroundColor: paperColor(context),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 3),
            FadeTransition(
              opacity: logoFade,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.72, end: 1).animate(logoScale),
                child: const StoryLogo(size: 104),
              ),
            ),
            const SizedBox(height: 26),
            FadeTransition(
              opacity: titleFade,
              child: SlideTransition(
                position: titleSlide,
                child: Column(
                  children: [
                    Text(
                      'StoryNotes',
                      style: writing(34, weight: FontWeight.w800, height: 1.1),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'твоя история начинается здесь',
                      style: TextStyle(
                        fontSize: 14,
                        color: cs.onSurfaceVariant,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(flex: 4),
            FadeTransition(
              opacity: footerFade,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 26),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CreatorMark(size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Kvorum',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

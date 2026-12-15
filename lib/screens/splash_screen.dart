import 'package:flutter/material.dart';

import '../theme.dart';

/// Анимированная заставка при запуске. Держит тот же фон, что и нативный
/// splash, чтобы не было белой вспышки между кадрами.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const _SplashBody();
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
    duration: const Duration(milliseconds: 1400),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _interval(
    double from,
    double to, [
    Curve curve = Curves.easeOutCubic,
  ]) =>
      CurvedAnimation(parent: _c, curve: Interval(from, to, curve: curve));

  @override
  Widget build(BuildContext context) {
    final logoScale = _interval(0, 0.6, Curves.easeOutBack);
    final logoFade = _interval(0, 0.35);
    final titleFade = _interval(0.3, 0.85);
    final titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(_interval(0.3, 0.85));
    final footerFade = _interval(0.65, 1);

    return Scaffold(
      backgroundColor: const Color(0xFF150D24),
      body: SizedBox.expand(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.25),
              radius: 1.1,
              colors: [
                Color(0xFF2A1B3D),
                Color(0xFF150D24),
                Color(0xFF0D0818),
              ],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(flex: 3),
                  FadeTransition(
                    opacity: logoFade,
                    child: ScaleTransition(
                      scale:
                          Tween<double>(begin: 0.7, end: 1).animate(logoScale),
                      child: Container(
                        width: 132,
                        height: 132,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(34),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF8B6BFF)
                                  .withValues(alpha: 0.35),
                              blurRadius: 42,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          'assets/icon/app_icon.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  FadeTransition(
                    opacity: titleFade,
                    child: SlideTransition(
                      position: titleSlide,
                      child: Column(
                        children: [
                          Text(
                            'StoryNotes',
                            style: writing(
                              36,
                              weight: FontWeight.w800,
                              height: 1.1,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'твоя история начинается здесь',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withValues(alpha: 0.62),
                              letterSpacing: 0.3,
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
                      child: Column(
                        children: [
                          Text(
                            'создано Kvorum',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.5),
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: 24,
                            height: 2,
                            decoration: BoxDecoration(
                              color: const Color(0xFFB9A7FF)
                                  .withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../state/settings.dart';

/// Логотип приложения: раскрытая книга с искрой вдохновения.
class StoryLogo extends StatelessWidget {
  const StoryLogo({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = settings.accent;
    final dark = HSLColor.fromColor(accent)
        .withLightness(
          (HSLColor.fromColor(accent).lightness - 0.12).clamp(0.0, 1.0),
        )
        .toColor();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent, dark],
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.35),
            blurRadius: size * 0.35,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.auto_stories,
            size: size * 0.52,
            color: Colors.white,
          ),
          Positioned(
            right: size * 0.17,
            top: size * 0.15,
            child: Icon(
              Icons.auto_awesome,
              size: size * 0.22,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

/// Маленький знак создателя — монограмма в круге.
class CreatorMark extends StatelessWidget {
  const CreatorMark({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: settings.accent.withValues(alpha: 0.16),
      ),
      child: Text(
        'K',
        style: TextStyle(
          fontSize: size * 0.58,
          fontWeight: FontWeight.w800,
          color: settings.accent,
          height: 1,
        ),
      ),
    );
  }
}

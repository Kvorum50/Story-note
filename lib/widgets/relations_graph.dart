import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/models.dart';
import 'bot_face.dart';

/// Простой граф связей: узлы по кругу, линии — связи, подписи — роли.
class RelationsGraph extends StatelessWidget {
  const RelationsGraph({
    super.key,
    required this.entities,
    required this.relations,
  });

  final List<Entity> entities;
  final List<Relation> relations;

  @override
  Widget build(BuildContext context) {
    final shown = entities.take(14).toList();
    return SizedBox(
      height: 340,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          const h = 340.0;
          final center = Offset(w / 2, h / 2);
          final radius = math.min(w, h) / 2 - 52;
          final positions = <Offset>[];
          for (var i = 0; i < shown.length; i++) {
            final angle =
                -math.pi / 2 + (2 * math.pi * i / math.max(1, shown.length));
            positions.add(
              center +
                  Offset(math.cos(angle) * radius, math.sin(angle) * radius),
            );
          }
          final index = {for (var i = 0; i < shown.length; i++) shown[i].id: i};
          final cs = Theme.of(context).colorScheme;
          return Stack(
            children: [
              CustomPaint(
                size: Size(w, h),
                painter: _GraphPainter(
                  positions: positions,
                  index: index,
                  relations: relations,
                  color: cs.outline,
                  labelColor: cs.onSurface,
                  labelBackground: cs.surface.withValues(alpha: 0.9),
                ),
              ),
              for (var i = 0; i < shown.length; i++)
                Positioned(
                  left: positions[i].dx - 48,
                  top: positions[i].dy - 28,
                  width: 96,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cs.primary.withValues(alpha: 0.15),
                          border: Border.all(color: cs.primary, width: 2),
                        ),
                        child: shown[i].avatar.isEmpty
                            ? Center(
                                child: Text(
                                  shown[i].initials,
                                  style: TextStyle(
                                    color: cs.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              )
                            : avatarImage(shown[i].avatar),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        shown[i].name,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, height: 1.1),
                      ),
                    ],
                  ),
                ),
              if (shown.isEmpty)
                Center(
                  child: Text(
                    'Добавьте карточки, чтобы увидеть связи',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.positions,
    required this.index,
    required this.relations,
    required this.color,
    required this.labelColor,
    required this.labelBackground,
  });

  final List<Offset> positions;
  final Map<String, int> index;
  final List<Relation> relations;
  final Color color;
  final Color labelColor;
  final Color labelBackground;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (final r in relations) {
      final a = index[r.fromId];
      final b = index[r.toId];
      if (a == null || b == null || a == b) continue;
      canvas.drawLine(positions[a], positions[b], line);
      if (r.label.trim().isNotEmpty) {
        final mid = Offset(
          (positions[a].dx + positions[b].dx) / 2,
          (positions[a].dy + positions[b].dy) / 2,
        );
        final tp = TextPainter(
          text: TextSpan(
            text: r.label,
            style: TextStyle(fontSize: 10, color: labelColor),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 110);
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            mid.dx - tp.width / 2 - 4,
            mid.dy - tp.height / 2 - 2,
            tp.width + 8,
            tp.height + 4,
          ),
          const Radius.circular(4),
        );
        canvas.drawRRect(rect, Paint()..color = labelBackground);
        tp.paint(canvas, Offset(mid.dx - tp.width / 2, mid.dy - tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) =>
      old.relations != relations || old.positions.length != positions.length;
}

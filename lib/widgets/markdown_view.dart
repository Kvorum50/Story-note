import 'package:flutter/material.dart';

import '../state/settings.dart';
import '../theme.dart';
import '../utils/markdown.dart';

/// Режим чтения: облегчённый Markdown с заголовками, цитатами и списками.
class MarkdownView extends StatelessWidget {
  const MarkdownView({super.key, required this.text, this.fontSize});

  final String text;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final size = fontSize ?? settings.fontSize;
    final blocks = parseMarkdown(text);
    if (blocks.isEmpty) {
      return Text(
        'Пока пусто. Вернитесь в режим правки и начните историю.',
        style: writing(size, height: 1.6, color: cs.onSurfaceVariant),
      );
    }
    final base = writing(size, height: settings.lineHeight);
    final spans = <Widget>[];
    for (final b in blocks) {
      switch (b.type) {
        case MdType.h1:
          spans.add(
            _heading(context, b.text, size * 1.7, weight: FontWeight.w800),
          );
          break;
        case MdType.h2:
          spans.add(
            _heading(context, b.text, size * 1.4, weight: FontWeight.w700),
          );
          break;
        case MdType.h3:
          spans.add(
            _heading(context, b.text, size * 1.18, weight: FontWeight.w700),
          );
          break;
        case MdType.quote:
          spans.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: cs.primary, width: 3)),
                  color: cs.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text.rich(
                  TextSpan(
                    style: base.copyWith(fontStyle: FontStyle.italic),
                    children: inlineSpans(
                      b.text,
                      accent: cs.primary,
                      codeColor: cs.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          );
          break;
        case MdType.bullet:
        case MdType.numbered:
          spans.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 26,
                    child: Text(
                      b.type == MdType.bullet ? '•' : '${b.number ?? 1}.',
                      style: base.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: base,
                        children: inlineSpans(
                          b.text,
                          accent: cs.primary,
                          codeColor: cs.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          break;
        case MdType.rule:
          spans.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Divider(color: cs.outlineVariant),
            ),
          );
          break;
        case MdType.paragraph:
          spans.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text.rich(
                TextSpan(
                  style: base,
                  children: inlineSpans(
                    b.text,
                    accent: cs.primary,
                    codeColor: cs.onSurface,
                  ),
                ),
              ),
            ),
          );
          break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: spans,
    );
  }

  Widget _heading(
    BuildContext context,
    String text,
    double size, {
    required FontWeight weight,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      child: Text.rich(
        TextSpan(
          style: writing(size, weight: weight, height: 1.25),
          children: inlineSpans(
            text,
            accent: cs.primary,
            codeColor: cs.onSurface,
          ),
        ),
      ),
    );
  }
}

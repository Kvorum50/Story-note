import 'package:flutter/material.dart';

enum MdType { h1, h2, h3, quote, bullet, numbered, rule, paragraph }

class MdBlock {
  MdBlock(this.type, this.text, {this.number});
  final MdType type;
  final String text;
  final int? number;
}

final _heading = RegExp(r'^(#{1,3})\s+(.*)$');
final _quote = RegExp(r'^>\s?(.*)$');
final _bullet = RegExp(r'^[-*+]\s+(.*)$');
final _numbered = RegExp(r'^(\d+)[.)]\s+(.*)$');
final _rule = RegExp(r'^(?:-{3,}|\*{3,}|_{3,})$');

/// Разбирает облегчённый Markdown на блоки. Чистая функция — удобно тестировать.
List<MdBlock> parseMarkdown(String source) {
  final out = <MdBlock>[];
  final lines = source.replaceAll('\r\n', '\n').split('\n');
  for (final raw in lines) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) continue;

    final h = _heading.firstMatch(line);
    if (h != null) {
      final level = h[1]!.length;
      out.add(
        MdBlock(
          level == 1 ? MdType.h1 : (level == 2 ? MdType.h2 : MdType.h3),
          h[2]!.trim(),
        ),
      );
      continue;
    }
    final q = _quote.firstMatch(line);
    if (q != null) {
      out.add(MdBlock(MdType.quote, q[1]!.trim()));
      continue;
    }
    if (_rule.hasMatch(line.trim())) {
      out.add(MdBlock(MdType.rule, ''));
      continue;
    }
    final b = _bullet.firstMatch(line);
    if (b != null) {
      out.add(MdBlock(MdType.bullet, b[1]!.trim()));
      continue;
    }
    final n = _numbered.firstMatch(line);
    if (n != null) {
      out.add(
        MdBlock(MdType.numbered, n[2]!.trim(), number: int.tryParse(n[1]!)),
      );
      continue;
    }
    out.add(MdBlock(MdType.paragraph, line.trim()));
  }
  return out;
}

final _inline = RegExp(r'\*\*([^*]+)\*\*|\*([^*]+)\*|~~([^~]+)~~|`([^`]+)`');

/// Инлайн-разметка: **жирный**, *курсив*, ~~зачёркнутый~~, `код`.
List<InlineSpan> inlineSpans(String text, {Color? codeColor, Color? accent}) {
  final spans = <InlineSpan>[];
  var i = 0;
  for (final m in _inline.allMatches(text)) {
    if (m.start > i) spans.add(TextSpan(text: text.substring(i, m.start)));
    if (m[1] != null) {
      spans.add(
        TextSpan(
          text: m[1],
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      );
    } else if (m[2] != null) {
      spans.add(
        TextSpan(
          text: m[2],
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
      );
    } else if (m[3] != null) {
      spans.add(
        TextSpan(
          text: m[3],
          style: const TextStyle(decoration: TextDecoration.lineThrough),
        ),
      );
    } else if (m[4] != null) {
      spans.add(
        TextSpan(
          text: m[4],
          style: TextStyle(
            fontFamily: 'monospace',
            color: codeColor ?? accent,
            backgroundColor: (codeColor ?? accent)?.withValues(alpha: 0.10),
          ),
        ),
      );
    }
    i = m.end;
  }
  if (i < text.length) spans.add(TextSpan(text: text.substring(i)));
  return spans;
}

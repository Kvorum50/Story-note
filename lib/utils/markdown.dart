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

/// Роль фрагмента текста в редакторе.
///
/// [marker] — служебные символы (`#`, `**`, `~~`, `>`), которые в режиме
/// «чистого текста» рисуются невидимыми; [bullet] — маркер списка, который
/// заменяется точкой; [number] — номер пункта, остаётся видимым.
enum MdRunKind {
  text,
  marker,
  heading,
  quote,
  bullet,
  number,
  bold,
  italic,
  strike,
  code,
}

class MdRun {
  const MdRun(this.start, this.end, this.kind);
  final int start;
  final int end;
  final MdRunKind kind;

  int get length => end - start;
}

final _headingLine = RegExp(r'^(#{1,3})[ \t]+');
final _quoteLine = RegExp(r'^>[ \t]*');
final _bulletLine = RegExp(r'^[-*+][ \t]+');
final _numberedLine = RegExp(r'^(\d+[.)])[ \t]+');
final _inlineMd = RegExp(
  r'\*\*([^*\n]+)\*\*|\*([^*\n]+)\*|~~([^~\n]+)~~|`([^`\n]+)`',
);

/// Размечает текст на непрерывные фрагменты для редактора.
/// Сумма всех фрагментов ровно покрывает исходный текст.
List<MdRun> mdRuns(String text) {
  final runs = <MdRun>[];
  if (text.isEmpty) return runs;
  var lineStart = 0;
  while (lineStart <= text.length) {
    var lineEnd = text.indexOf('\n', lineStart);
    if (lineEnd < 0) lineEnd = text.length;
    _parseLine(text, lineStart, lineEnd, runs);
    if (lineEnd >= text.length) break;
    runs.add(MdRun(lineEnd, lineEnd + 1, MdRunKind.text));
    lineStart = lineEnd + 1;
  }
  return runs;
}

void _parseLine(String text, int start, int end, List<MdRun> runs) {
  if (start >= end) return;
  final line = text.substring(start, end);

  final heading = _headingLine.firstMatch(line);
  if (heading != null) {
    final markerEnd = start + heading.end;
    runs.add(MdRun(start, markerEnd, MdRunKind.marker));
    _inlineText(text, markerEnd, end, runs, MdRunKind.heading);
    return;
  }
  final quote = _quoteLine.firstMatch(line);
  if (quote != null) {
    final markerEnd = start + quote.end;
    runs.add(MdRun(start, markerEnd, MdRunKind.marker));
    _inlineText(text, markerEnd, end, runs, MdRunKind.quote);
    return;
  }
  final bullet = _bulletLine.firstMatch(line);
  if (bullet != null) {
    final markerEnd = start + bullet.end;
    runs.add(MdRun(start, markerEnd, MdRunKind.bullet));
    _inlineText(text, markerEnd, end, runs, MdRunKind.text);
    return;
  }
  final numbered = _numberedLine.firstMatch(line);
  if (numbered != null) {
    final markerEnd = start + numbered.end;
    runs.add(MdRun(start, markerEnd, MdRunKind.number));
    _inlineText(text, markerEnd, end, runs, MdRunKind.text);
    return;
  }
  _inlineText(text, start, end, runs, MdRunKind.text);
}

void _inlineText(
  String text,
  int start,
  int end,
  List<MdRun> runs,
  MdRunKind base,
) {
  if (start >= end) return;
  final line = text.substring(start, end);
  var i = 0;
  void addText(int from, int to) {
    if (to <= from) return;
    runs.add(MdRun(start + from, start + to, base));
  }

  for (final m in _inlineMd.allMatches(line)) {
    if (m.start > i) addText(i, m.start);
    final full = m.group(0)!;
    final markerLen = full.startsWith('`') ? 1 : 2;
    final kind = m.group(1) != null
        ? MdRunKind.bold
        : (m.group(2) != null
            ? MdRunKind.italic
            : (m.group(3) != null ? MdRunKind.strike : MdRunKind.code));
    runs.add(
        MdRun(start + m.start, start + m.start + markerLen, MdRunKind.marker));
    runs.add(
      MdRun(start + m.start + markerLen, start + m.end - markerLen, kind),
    );
    runs.add(MdRun(start + m.end - markerLen, start + m.end, MdRunKind.marker));
    i = m.end;
  }
  addText(i, line.length);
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

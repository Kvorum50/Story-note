import 'dart:typed_data';

/// Характер строки в сравнении двух версий.
enum DiffKind { equal, insert, delete }

class DiffLine {
  const DiffLine(this.kind, this.text);
  final DiffKind kind;
  final String text;

  bool get changed => kind != DiffKind.equal;
}

class DiffResult {
  DiffResult(this.lines)
      : added = lines.where((l) => l.kind == DiffKind.insert).length,
        removed = lines.where((l) => l.kind == DiffKind.delete).length;

  final List<DiffLine> lines;
  final int added;
  final int removed;

  bool get hasChanges => added > 0 || removed > 0;
}

/// Построчный diff на основе наибольшей общей подпоследовательности.
/// Чистая функция: одинаковый вход всегда даёт одинаковый результат.
DiffResult diffLines(
  String oldText,
  String newText, {
  int maxLines = 1500,
}) {
  final a = oldText.replaceAll('\r\n', '\n').split('\n');
  final b = newText.replaceAll('\r\n', '\n').split('\n');

  if (a.length > maxLines || b.length > maxLines) {
    // Слишком большие тексты: сохраняем общий префикс и суффикс, остальное
    // считаем полной заменой. Так сравнение остаётся быстрым и предсказуемым.
    return _coarseDiff(a, b);
  }

  final n = a.length;
  final m = b.length;
  final dp = List<Uint16List>.generate(
    n + 1,
    (_) => Uint16List(m + 1),
    growable: false,
  );

  for (var i = n - 1; i >= 0; i--) {
    final row = dp[i];
    final next = dp[i + 1];
    for (var j = m - 1; j >= 0; j--) {
      row[j] = a[i] == b[j]
          ? (next[j + 1] + 1)
          : (next[j] >= row[j + 1] ? next[j] : row[j + 1]);
    }
  }

  final out = <DiffLine>[];
  var i = 0;
  var j = 0;
  while (i < n && j < m) {
    if (a[i] == b[j]) {
      out.add(DiffLine(DiffKind.equal, a[i]));
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      out.add(DiffLine(DiffKind.delete, a[i]));
      i++;
    } else {
      out.add(DiffLine(DiffKind.insert, b[j]));
      j++;
    }
  }
  while (i < n) {
    out.add(DiffLine(DiffKind.delete, a[i++]));
  }
  while (j < m) {
    out.add(DiffLine(DiffKind.insert, b[j++]));
  }
  return DiffResult(out);
}

DiffResult _coarseDiff(List<String> a, List<String> b) {
  var prefix = 0;
  while (prefix < a.length && prefix < b.length && a[prefix] == b[prefix]) {
    prefix++;
  }
  var suffix = 0;
  while (suffix < a.length - prefix &&
      suffix < b.length - prefix &&
      a[a.length - 1 - suffix] == b[b.length - 1 - suffix]) {
    suffix++;
  }
  final out = <DiffLine>[];
  for (var i = 0; i < prefix; i++) {
    out.add(DiffLine(DiffKind.equal, a[i]));
  }
  for (var i = prefix; i < a.length - suffix; i++) {
    out.add(DiffLine(DiffKind.delete, a[i]));
  }
  for (var i = prefix; i < b.length - suffix; i++) {
    out.add(DiffLine(DiffKind.insert, b[i]));
  }
  for (var i = a.length - suffix; i < a.length; i++) {
    out.add(DiffLine(DiffKind.equal, a[i]));
  }
  return DiffResult(out);
}

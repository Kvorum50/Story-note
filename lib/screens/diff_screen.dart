import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';
import '../utils/diff.dart';
import '../utils/text.dart';

/// Построчное сравнение двух версий заметки.
class DiffScreen extends StatelessWidget {
  const DiffScreen({
    super.key,
    required this.oldVersion,
    required this.newVersion,
  });

  final NoteVersion oldVersion;
  final NoteVersion newVersion;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final diff = diffLines(oldVersion.text, newVersion.text);
    return Scaffold(
      appBar: AppBar(title: const Text('Сравнение версий')),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            color: cs.surfaceContainer,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${fmtDateTime(oldVersion.createdAt)}  →  '
                  '${fmtDateTime(newVersion.createdAt)}',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                Text(
                  diff.hasChanges
                      ? 'Добавлено строк: ${diff.added} · '
                          'Удалено строк: ${diff.removed}'
                      : 'Тексты совпадают',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: diff.hasChanges ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: diff.hasChanges
                ? ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: diff.lines.length,
                    itemBuilder: (context, i) => _line(cs, diff.lines[i]),
                  )
                : Center(
                    child: Text(
                      'В этих версиях одинаковый текст.',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _line(ColorScheme cs, DiffLine line) {
    final (prefix, background, color) = switch (line.kind) {
      DiffKind.insert => (
          '+ ',
          cs.primary.withValues(alpha: 0.10),
          cs.primary,
        ),
      DiffKind.delete => (
          '− ',
          cs.error.withValues(alpha: 0.10),
          cs.error,
        ),
      DiffKind.equal => ('  ', Colors.transparent, cs.onSurfaceVariant),
    };
    return Container(
      color: background,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 18,
            child: Text(
              prefix,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
              ),
            ),
          ),
          Expanded(
            child: Text(
              line.text.isEmpty ? ' ' : line.text,
              style: writing(15, height: 1.45).copyWith(
                color: line.kind == DiffKind.equal ? null : color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

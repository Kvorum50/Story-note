import 'package:flutter/material.dart';

import '../utils/proofread.dart';

/// Нижний лист вычитки: показывает замечания LanguageTool и применяет
/// выбранные замены прямо в редакторе.
class ProofreadSheet extends StatefulWidget {
  const ProofreadSheet({
    super.key,
    required this.text,
    required this.language,
    required this.onApply,
    required this.onJump,
  });

  final String text;
  final String language;
  final void Function(int start, int end, String replacement) onApply;
  final void Function(int start, int end) onJump;

  @override
  State<ProofreadSheet> createState() => _ProofreadSheetState();
}

class _ProofreadSheetState extends State<ProofreadSheet> {
  late String _text = widget.text;
  List<ProofIssue>? _issues;
  String? _error;
  bool _loading = true;
  int _applied = 0;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
      _issues = null;
    });
    try {
      final issues = await checkText(_text, language: widget.language);
      if (!mounted) return;
      setState(() {
        _issues = issues;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _apply(ProofIssue issue, String replacement) {
    final end = issue.offset + issue.length;
    if (end > _text.length) return;
    widget.onApply(issue.offset, end, replacement);
    final delta = replacement.length - issue.length;
    setState(() {
      _text = _text.replaceRange(issue.offset, end, replacement);
      _applied++;
      _issues = (_issues ?? const <ProofIssue>[])
          .where((i) => !identical(i, issue))
          .map((i) => i.offset >= end ? i.shifted(delta) : i)
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final issues = _issues ?? const <ProofIssue>[];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
            child: Row(
              children: [
                Icon(Icons.spellcheck, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Вычитка текста',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!_loading && _error == null)
                  Text(
                    _applied > 0
                        ? 'Исправлено: $_applied'
                        : 'Замечаний: ${issues.length}',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                IconButton(
                  tooltip: 'Закрыть',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: cs.outlineVariant),
          Expanded(child: _body(cs, issues)),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Проверка через LanguageTool. Замены применяются сразу.',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _loading ? null : _run,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Ещё раз'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(ColorScheme cs, List<ProofIssue> issues) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Отправляю текст на проверку…',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      );
    }
    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off, size: 42, color: cs.error),
              const SizedBox(height: 12),
              Text(error, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: _run,
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    }
    if (issues.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline, size: 48, color: cs.primary),
            const SizedBox(height: 12),
            const Text('Ошибок не найдено'),
            const SizedBox(height: 4),
            Text(
              'Текст выглядит чисто.',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      itemCount: issues.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final issue = issues[i];
        return Card(
          margin: EdgeInsets.zero,
          color: cs.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(issue.message),
                const SizedBox(height: 4),
                Text(
                  issue.snippet(_text),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final rep in issue.replacements)
                      ActionChip(
                        label: Text(rep),
                        avatar: const Icon(Icons.check, size: 16),
                        onPressed: () => _apply(issue, rep),
                      ),
                    TextButton(
                      onPressed: () => widget.onJump(issue.offset, issue.end),
                      child: const Text('Перейти'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

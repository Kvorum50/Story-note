import 'package:flutter/material.dart';

import '../ai/ai_client.dart';
import '../theme.dart';

class AiEditResult {
  const AiEditResult(this.text, {required this.replace});
  final String text;
  final bool replace;
}

/// Панель «продолжить / переписать» с потоковым ответом.
class AiEditSheet extends StatefulWidget {
  const AiEditSheet({
    super.key,
    required this.text,
    required this.hasSelection,
  });

  final String text;
  final bool hasSelection;

  @override
  State<AiEditSheet> createState() => _AiEditSheetState();
}

class _AiEditSheetState extends State<AiEditSheet> {
  static const _commands = [
    (
      'Продолжить',
      Icons.arrow_forward,
      false,
      'Продолжи текст с того места, где он заканчивается. Напиши следующий абзац в том же стиле и ритме. Верни только продолжение, без пояснений.',
    ),
    (
      'Сделать живее',
      Icons.auto_awesome,
      true,
      'Перепиши фрагмент живее и образнее: убери канцелярит, добавь конкретные детали и действие. Сохрани смысл и объём примерно прежним. Верни только новый текст.',
    ),
    (
      'Сократить',
      Icons.compress,
      true,
      'Сократи фрагмент примерно на треть, сохранив смысл и ключевые детали. Верни только новый текст.',
    ),
    (
      'Переписать',
      Icons.refresh,
      true,
      'Перепиши фрагмент другими словами, сохранив смысл, стиль и примерный объём. Верни только новый текст.',
    ),
    (
      'Исправить',
      Icons.spellcheck,
      true,
      'Исправь орфографию, пунктуацию и явные стилистические ошибки. Не меняй авторский голос. Верни только исправленный текст.',
    ),
    (
      'Другое время',
      Icons.schedule,
      true,
      'Перепиши фрагмент в прошедшем времени, если он в настоящем, или наоборот. Сохрани стиль. Верни только новый текст.',
    ),
  ];

  final _custom = TextEditingController();
  AiSession? _session;
  String _answer = '';
  String? _error;
  bool _loading = false;
  bool _cancelled = false;
  bool _started = false;
  bool _replace = false;

  @override
  void dispose() {
    _session?.cancel();
    _custom.dispose();
    super.dispose();
  }

  Future<void> _run(String prompt, bool replace) async {
    if (widget.text.trim().isEmpty) {
      setState(() {
        _error = 'В заметке пока нет текста.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _started = true;
      _cancelled = false;
      _replace = replace;
      _answer = '';
      _error = null;
    });
    try {
      final session = await startAiStream(
        prompt,
        noteText: widget.text,
        systemOverride:
            'Ты литературный редактор. Отвечай по-русски. Возвращай только готовый '
            'художественный текст без пояснений и без Markdown-разметки.',
      );
      _session = session;
      final buffer = StringBuffer();
      await for (final chunk in session.stream) {
        buffer.write(chunk);
        if (mounted) setState(() => _answer = buffer.toString());
      }
      if (buffer.toString().trim().isEmpty) {
        throw AiError('Помощник вернул пустой ответ. Попробуйте ещё раз.');
      }
    } catch (e) {
      if (!_cancelled && mounted) {
        setState(() {
          _error = e is AiError
              ? e.message
              : 'Не удалось получить ответ. Повторите.';
        });
      }
    } finally {
      _session = null;
      if (mounted) setState(() => _loading = false);
    }
  }

  void _cancel() {
    _cancelled = true;
    _session?.cancel();
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            22,
            0,
            22,
            MediaQuery.viewInsetsOf(context).bottom + 22,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Изменить текст',
                style: writing(24, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                widget.hasSelection
                    ? 'Выделенный фрагмент (${widget.text.length} символов)'
                    : 'Весь текст заметки',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              if (!widget.hasSelection)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Совет: выделите фрагмент в редакторе, чтобы переписать только его.',
                    style: TextStyle(color: cs.tertiary, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in _commands)
                    ActionChip(
                      avatar: Icon(c.$2, size: 18),
                      label: Text(c.$1),
                      onPressed: _loading || (c.$3 && !widget.hasSelection)
                          ? null
                          : () => _run(c.$4, c.$3),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _custom,
                      enabled: !_loading,
                      decoration: InputDecoration(
                        hintText: 'Своя инструкция, например «добавь диалог»',
                        filled: true,
                        fillColor: cs.surfaceContainer,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) {
                          _run(v.trim(), widget.hasSelection);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _loading
                        ? null
                        : () {
                            if (_custom.text.trim().isNotEmpty) {
                              _run(_custom.text.trim(), widget.hasSelection);
                            }
                          },
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      const Expanded(child: LinearProgressIndicator()),
                      const SizedBox(width: 10),
                      TextButton(
                        onPressed: _cancel,
                        child: const Text('Отмена'),
                      ),
                    ],
                  ),
                ),
              if (_error != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: cs.onErrorContainer),
                  ),
                ),
              if (_answer.trim().isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    border: Border(
                      left: BorderSide(color: cs.primary, width: 4),
                    ),
                  ),
                  child: SelectableText(
                    _answer.trim(),
                    style: writing(16, height: 1.5),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Закрыть'),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _loading
                          ? null
                          : () => Navigator.pop(
                                context,
                                AiEditResult(_answer.trim(), replace: _replace),
                              ),
                      icon: const Icon(Icons.add),
                      label: Text(_replace ? 'Заменить' : 'Вставить'),
                    ),
                  ],
                ),
              ],
              if (_started &&
                  !_loading &&
                  _answer.trim().isEmpty &&
                  _error == null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Ответ не получен. Попробуйте другую команду.',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

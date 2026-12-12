import 'dart:convert';

import 'package:flutter/material.dart';

import '../ai/ai_client.dart';
import '../models/models.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import 'bot_face.dart';

// ───────────── Плавающая кнопка помощника ─────────────
class AssistantOverlay extends StatefulWidget {
  const AssistantOverlay({super.key, required this.child, this.note});

  final Widget child;
  final Note? note;

  @override
  State<AssistantOverlay> createState() => _AssistantOverlayState();
}

class _AssistantOverlayState extends State<AssistantOverlay> {
  double _x = 0, _y = 0, _w = 0, _h = 0;
  bool _ready = false;
  bool dragging = false;

  double get size => settings.botSize;

  void _place(double w, double h) {
    final fx = settings.botX, fy = settings.botY;
    _x = fx < 0 ? w - size - 12 : fx * (w - size);
    _y = fy < 0 ? h * 0.62 : 40 + fy * (h - size - 52);
    _x = _x.clamp(0.0, (w - size).clamp(0.0, double.infinity)).toDouble();
    _y =
        _y.clamp(40.0, (h - size - 12).clamp(40.0, double.infinity)).toDouble();
    _ready = true;
  }

  void _savePosition() {
    if (_w <= size || _h <= size + 52) return;
    final fx = _x / (_w - size);
    final fy = (_y - 40) / (_h - size - 52);
    settings.change(() {
      settings.botX = fx.clamp(0.0, 1.0).toDouble();
      settings.botY = fy.clamp(0.0, 1.0).toDouble();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          _w = box.maxWidth;
          _h = box.maxHeight;
          if (!_ready) _place(_w, _h);
          _x =
              _x.clamp(0.0, (_w - size).clamp(0.0, double.infinity)).toDouble();
          _y = _y
              .clamp(40.0, (_h - size - 12).clamp(40.0, double.infinity))
              .toDouble();
          return Stack(
            children: [
              widget.child,
              if (settings.showAssistant)
                AnimatedPositioned(
                  duration: dragging
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  left: _x,
                  top: _y,
                  child: GestureDetector(
                    onTap: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) => AssistantSheet(note: widget.note),
                    ),
                    onPanStart: (_) => setState(() => dragging = true),
                    onPanUpdate: (d) => setState(() {
                      _x = (_x + d.delta.dx)
                          .clamp(0.0, (_w - size).clamp(0.0, double.infinity))
                          .toDouble();
                      _y = (_y + d.delta.dy)
                          .clamp(
                            40.0,
                            (_h - size - 12).clamp(40.0, double.infinity),
                          )
                          .toDouble();
                    }),
                    onPanEnd: (_) {
                      setState(() {
                        dragging = false;
                        _x = _x + size / 2 < _w / 2 ? 12 : _w - size - 12;
                      });
                      _savePosition();
                    },
                    child: BotFace(size: size),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ───────────── Панель помощника и чат ─────────────
class AssistantSheet extends StatefulWidget {
  const AssistantSheet({super.key, this.note});

  final Note? note;

  @override
  State<AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<AssistantSheet> {
  static const _commands = [
    (
      'Оценить историю',
      Icons.star_outline,
      true,
      'Оцени текст как строгий, но доброжелательный редактор: оценка от 1 до 10, сильные стороны, слабые стороны.',
    ),
    (
      'Кратко пересказать',
      Icons.short_text,
      true,
      'Перескажи текст в 2–3 предложениях.',
    ),
    (
      'Найти ошибки',
      Icons.spellcheck,
      true,
      'Найди орфографические, пунктуационные и стилистические ошибки. Для каждой укажи фрагмент и исправление. Если ошибок нет, так и скажи.',
    ),
    (
      'Что улучшить',
      Icons.lightbulb_outline,
      true,
      'Назови 3–5 конкретных улучшений сюжета, языка или структуры.',
    ),
    (
      'Сверить с карточками',
      Icons.fact_check_outlined,
      true,
      'Сверь текст с описаниями персонажей и мест ниже. Найди противоречия. Если противоречий нет, так и скажи.\n\nКарточки:\n{КАРТОЧКИ}',
    ),
    (
      'Идея для истории',
      Icons.auto_fix_high,
      false,
      'Предложи 3 необычные идеи для новой истории, по одному предложению на каждую.',
    ),
  ];

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];

  AiSession? _session;
  String _answer = '';
  String? _error;
  bool _loading = false;
  bool _cancelled = false;
  bool _loaded = false;

  String? _lastPrompt;
  bool _lastWithNote = true;
  List<ChatMessage> _lastHistory = const [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _session?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final list = await store.chatsFor(widget.note?.id);
      if (mounted) {
        setState(() {
          _messages
            ..clear()
            ..addAll(list);
          _loaded = true;
        });
        _scrollDown();
      }
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send({
    required String prompt,
    String? label,
    bool withNote = true,
  }) async {
    if (_loading) return;
    final history = List<ChatMessage>.from(_messages);
    final user = await store.addChat(
      ChatMessage(
        role: 'user',
        content: label ?? prompt,
        createdAt: DateTime.now(),
        noteId: widget.note?.id,
      ),
    );
    if (!mounted) return;
    setState(() => _messages.add(user));
    _scrollDown();
    await _generate(prompt, history, withNote);
  }

  Future<void> _generate(
    String prompt,
    List<ChatMessage> history,
    bool withNote,
  ) async {
    setState(() {
      _loading = true;
      _cancelled = false;
      _answer = '';
      _error = null;
      _lastPrompt = prompt;
      _lastWithNote = withNote;
      _lastHistory = history;
    });
    setMood('think');
    final buffer = StringBuffer();
    try {
      final session = await startAiStream(
        prompt,
        noteText: withNote ? widget.note?.text : null,
        history: history,
      );
      _session = session;
      await for (final chunk in session.stream) {
        buffer.write(chunk);
        if (mounted) {
          setState(() => _answer = buffer.toString());
          _scrollDown();
        }
      }
      final text = buffer.toString().trim();
      if (text.isEmpty) {
        throw AiError('Помощник вернул пустой ответ. Попробуйте ещё раз.');
      }
      final saved = await store.addChat(
        ChatMessage(
          role: 'assistant',
          content: text,
          createdAt: DateTime.now(),
          noteId: widget.note?.id,
        ),
      );
      if (!mounted) return;
      setState(() {
        _messages.add(saved);
        _answer = '';
      });
      setMood('happy', temporary: true);
    } catch (e) {
      final partial = buffer.toString().trim();
      if (_cancelled && partial.isNotEmpty) {
        final saved = await store.addChat(
          ChatMessage(
            role: 'assistant',
            content: partial,
            createdAt: DateTime.now(),
            noteId: widget.note?.id,
          ),
        );
        if (mounted) {
          setState(() {
            _messages.add(saved);
            _answer = '';
          });
        }
      } else if (mounted) {
        setState(() {
          _error = e is AiError
              ? e.message
              : 'Что-то пошло не так. Проверьте интернет и повторите.';
        });
        setMood('sad', temporary: true);
      }
    } finally {
      _session = null;
      if (mounted) setState(() => _loading = false);
      _scrollDown();
    }
  }

  void _cancel() {
    _cancelled = true;
    _session?.cancel();
    setState(() => _loading = false);
  }

  Future<void> _retry() async {
    final prompt = _lastPrompt;
    if (prompt == null) return;
    await _generate(prompt, _lastHistory, _lastWithNote);
  }

  Future<void> _clearChat() async {
    await store.clearChat(widget.note?.id);
    if (mounted) setState(() => _messages.clear());
  }

  Future<void> _extractEntities() async {
    final note = widget.note;
    if (note == null || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
      _answer = '';
    });
    setMood('think');
    try {
      final raw = await askAi(
        'Найди в тексте персонажей и места. Верни строго JSON-массив объектов '
        'с полями type ("Персонаж" или "Место"), name, aliases (другие имена '
        'через запятую, может быть пустым), description (1–2 предложения). '
        'Без пояснений и без Markdown.',
        noteText: note.text,
      );
      final start = raw.indexOf('[');
      final end = raw.lastIndexOf(']');
      if (start < 0 || end <= start) {
        throw AiError('Не удалось разобрать ответ. Попробуйте ещё раз.');
      }
      final list = jsonDecode(raw.substring(start, end + 1)) as List;
      final drafts = <Entity>[];
      for (final item in list) {
        if (item is! Map) continue;
        final name = '${item['name'] ?? ''}'.trim();
        if (name.isEmpty) continue;
        final type = '${item['type'] ?? ''}';
        drafts.add(
          Entity(
            id: '${DateTime.now().microsecondsSinceEpoch}${drafts.length}',
            type: type == Entity.place ? Entity.place : Entity.person,
            name: name,
            aliases: '${item['aliases'] ?? ''}',
            description: '${item['description'] ?? ''}',
          ),
        );
      }
      if (drafts.isEmpty) {
        throw AiError('Помощник не нашёл новых карточек.');
      }
      if (mounted) await _confirmDrafts(drafts);
      setMood('happy', temporary: true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is AiError
              ? e.message
              : 'Не удалось извлечь карточки. Повторите попытку.';
        });
        setMood('sad', temporary: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmDrafts(List<Entity> drafts) async {
    final selected = <int>{for (var i = 0; i < drafts.length; i++) i};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Найденные карточки'),
          content: SizedBox(
            width: 380,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (var i = 0; i < drafts.length; i++)
                  CheckboxListTile(
                    value: selected.contains(i),
                    dense: true,
                    title: Text(drafts[i].name),
                    subtitle: Text(
                      '${drafts[i].type}${drafts[i].description.isEmpty ? '' : ' · ${drafts[i].description}'}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onChanged: (v) => setDialog(() {
                      if (v == true) {
                        selected.add(i);
                      } else {
                        selected.remove(i);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed:
                  selected.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: Text('Добавить (${selected.length})'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    for (final i in selected) {
      // Не создаём дубли по имени.
      final exists = store.entities.any(
        (e) => e.name.toLowerCase() == drafts[i].name.toLowerCase(),
      );
      if (!exists) await store.saveEntity(drafts[i]);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Добавлено карточек: ${selected.length}')),
      );
    }
  }

  Future<void> _runCommand(String prompt, bool withNote) async {
    if (prompt.contains('{КАРТОЧКИ}')) {
      if (store.entities.isEmpty) {
        setState(() => _error = 'Сначала создайте карточки персонажей и мест.');
        return;
      }
      prompt = prompt.replaceAll(
        '{КАРТОЧКИ}',
        store.entities
            .map((e) => '${e.type} ${e.name}: ${e.description}')
            .join('\n'),
      );
    }
    await _send(prompt: prompt, withNote: withNote);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasNote = widget.note != null;
    final items = <ChatMessage>[
      ..._messages,
      if (_loading && _answer.isNotEmpty)
        ChatMessage(
          role: 'assistant',
          content: _answer,
          createdAt: DateTime.now(),
        ),
    ];

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            0,
            22,
            MediaQuery.viewInsetsOf(context).bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const BotFace(size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Помощник',
                      style: writing(24, weight: FontWeight.w700),
                    ),
                  ),
                  if (_messages.isNotEmpty)
                    IconButton(
                      tooltip: 'Очистить историю',
                      onPressed: _loading ? null : _clearChat,
                      icon: const Icon(Icons.delete_sweep_outlined),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                hasNote
                    ? 'Помнит контекст этой заметки'
                    : 'Откройте заметку, чтобы помощник мог её разобрать',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in _commands)
                    ActionChip(
                      avatar: Icon(c.$2, size: 18),
                      label: Text(c.$1),
                      onPressed: _loading || (c.$3 && !hasNote)
                          ? null
                          : () => _runCommand(c.$4, c.$3),
                    ),
                  if (hasNote)
                    ActionChip(
                      avatar: const Icon(Icons.travel_explore, size: 18),
                      label: const Text('Найти карточки'),
                      onPressed: _loading ? null : _extractEntities,
                    ),
                  for (final c in settings.commands)
                    ActionChip(
                      avatar: const Icon(Icons.bolt, size: 18),
                      label: Text(c.name),
                      onPressed: _loading
                          ? null
                          : () => _runCommand(c.prompt, hasNote),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.34,
                child: !_loaded
                    ? const Center(child: CircularProgressIndicator())
                    : items.isEmpty
                        ? Center(
                            child: Text(
                              hasNote
                                  ? 'Спросите что угодно о заметке или выберите команду.'
                                  : 'Здесь появится история диалога.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                          )
                        : ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.only(top: 4, bottom: 4),
                            itemCount: items.length,
                            itemBuilder: (context, i) => _bubble(cs, items[i]),
                          ),
              ),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      if (_answer.isEmpty)
                        const Expanded(child: LinearProgressIndicator()),
                      if (_answer.isEmpty) const SizedBox(width: 8),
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
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(color: cs.onErrorContainer),
                        ),
                      ),
                      if (_lastPrompt != null)
                        TextButton(
                          onPressed: _loading ? null : _retry,
                          child: const Text('Повторить'),
                        ),
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      enabled: !_loading,
                      textInputAction: TextInputAction.send,
                      minLines: 1,
                      maxLines: 4,
                      onSubmitted: (v) {
                        if (v.trim().isEmpty) return;
                        final text = v.trim();
                        _input.clear();
                        _send(prompt: text, withNote: hasNote);
                      },
                      decoration: InputDecoration(
                        hintText: 'Спросите своими словами',
                        filled: true,
                        fillColor: cs.surfaceContainer,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(settings.radius),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _loading
                        ? null
                        : () {
                            final text = _input.text.trim();
                            if (text.isEmpty) return;
                            _input.clear();
                            _send(prompt: text, withNote: hasNote);
                          },
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bubble(ColorScheme cs, ChatMessage m) {
    final mine = m.isUser;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? cs.primaryContainer : cs.surfaceContainerHigh,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(mine ? 14 : 4),
            bottomRight: Radius.circular(mine ? 4 : 14),
          ),
        ),
        child: SelectableText(
          m.content,
          style: TextStyle(
            height: 1.45,
            color: mine ? cs.onPrimaryContainer : cs.onSurface,
          ),
        ),
      ),
    );
  }
}

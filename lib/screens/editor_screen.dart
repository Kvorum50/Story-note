import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import '../utils/export.dart';
import '../utils/markdown.dart';
import '../utils/text.dart';
import '../widgets/ai_edit_sheet.dart';
import '../widgets/assistant.dart';
import '../widgets/markdown_view.dart';
import '../widgets/proofread_sheet.dart';
import 'entity_edit.dart';
import 'versions_screen.dart';

/// Подсвечивает Markdown-разметку, повторы слов и режим фокуса.
class StoryController extends TextEditingController {
  StoryController(String text) : super(text: text);

  bool focusMode = false;
  bool highlightRepeats = true;

  /// Прятать `#`, `**`, `~~` и другие служебные символы, оставляя эффект.
  bool hideMarkers = true;
  Set<String> repeats = {};
  Set<String> parasites = {};

  static final _structure = RegExp(
    r'^#{1,3} .*$|^> .*$|^[-*+] .*$|^\d+[.)] .*$|\*\*[^*\n]+\*\*|\*[^*\n]+\*|~~[^~\n]+~~',
    multiLine: true,
  );

  static final _wordRe = RegExp(r'[0-9A-Za-z\u0400-\u04FF]+');

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final cs = Theme.of(context).colorScheme;
    final spans = <InlineSpan>[];
    final focus = focusMode;

    var focusStart = 0;
    var focusEnd = text.length;
    if (focus) {
      final raw = selection.isValid ? selection.baseOffset : 0;
      final pos = raw.clamp(0, text.length).toInt();
      focusStart = pos <= 0 ? 0 : text.lastIndexOf('\n', pos - 1) + 1;
      final e = text.indexOf('\n', pos);
      focusEnd = e < 0 ? text.length : e;
    }

    void emitWord(String piece, int absoluteStart, TextStyle? extra) {
      if (piece.isEmpty) return;
      final dimmed = focus &&
          (focusStart >= focusEnd ||
              absoluteStart < focusStart ||
              absoluteStart >= focusEnd);
      var st = extra;
      if (dimmed) {
        st = (st ?? const TextStyle()).copyWith(
          color: cs.onSurface.withValues(alpha: 0.22),
        );
      }
      if (highlightRepeats &&
          !dimmed &&
          (repeats.isNotEmpty || parasites.isNotEmpty)) {
        var last = 0;
        for (final m in _wordRe.allMatches(piece)) {
          final w = m[0]!.toLowerCase();
          final isRepeat = repeats.contains(w);
          final isParasite = parasites.contains(w);
          if (!isRepeat && !isParasite) continue;
          if (m.start > last) {
            spans.add(
              TextSpan(text: piece.substring(last, m.start), style: st),
            );
          }
          spans.add(
            TextSpan(
              text: m[0],
              style: (st ?? const TextStyle()).copyWith(
                color: isParasite ? const Color(0xFFB26A00) : cs.error,
                decoration: TextDecoration.underline,
                decorationStyle: TextDecorationStyle.wavy,
                decorationColor:
                    isParasite ? const Color(0xFFB26A00) : cs.error,
              ),
            ),
          );
          last = m.end;
        }
        if (last < piece.length) {
          spans.add(TextSpan(text: piece.substring(last), style: st));
        }
        return;
      }
      spans.add(TextSpan(text: piece, style: st));
    }

    if (!hideMarkers) {
      var i = 0;
      for (final m in _structure.allMatches(text)) {
        if (m.start > i) {
          emitWord(text.substring(i, m.start), i, null);
        }
        final s = m[0]!;
        TextStyle? st;
        if (s.startsWith('#')) {
          st = TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: (style?.fontSize ?? 17) * 1.2,
          );
        } else if (s.startsWith('>')) {
          st = TextStyle(
            fontStyle: FontStyle.italic,
            color: cs.onSurfaceVariant,
          );
        } else if (s.startsWith('**')) {
          st = const TextStyle(fontWeight: FontWeight.w800);
        } else if (s.startsWith('~~')) {
          st = const TextStyle(decoration: TextDecoration.lineThrough);
        } else if (s.startsWith('*')) {
          st = const TextStyle(fontStyle: FontStyle.italic);
        } else {
          st = TextStyle(color: cs.primary);
        }
        emitWord(s, m.start, st);
        i = m.end;
      }
      if (i < text.length) emitWord(text.substring(i), i, null);
      return TextSpan(style: style, children: spans);
    }

    // Чистый вид: служебные символы невидимы, но стили текста сохранены.
    final base = style ?? const TextStyle();
    final hidden = base.copyWith(
      fontSize: 0.1,
      color: Colors.transparent,
      letterSpacing: 0,
      height: 1,
    );
    for (final run in mdRuns(text)) {
      final piece = text.substring(run.start, run.end);
      switch (run.kind) {
        case MdRunKind.marker:
          spans.add(TextSpan(text: piece, style: hidden));
          break;
        case MdRunKind.bullet:
          final dots = piece.isEmpty ? '•' : '•${' ' * (piece.length - 1)}';
          spans.add(
            TextSpan(
              text: dots,
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
          break;
        case MdRunKind.number:
          spans.add(
            TextSpan(
              text: piece,
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
          break;
        case MdRunKind.heading:
          emitWord(
            piece,
            run.start,
            TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: (base.fontSize ?? 17) * 1.2,
            ),
          );
          break;
        case MdRunKind.quote:
          emitWord(
            piece,
            run.start,
            TextStyle(
              fontStyle: FontStyle.italic,
              color: cs.onSurfaceVariant,
            ),
          );
          break;
        case MdRunKind.bold:
          emitWord(
              piece, run.start, const TextStyle(fontWeight: FontWeight.w800));
          break;
        case MdRunKind.italic:
          emitWord(
              piece, run.start, const TextStyle(fontStyle: FontStyle.italic));
          break;
        case MdRunKind.strike:
          emitWord(
            piece,
            run.start,
            const TextStyle(decoration: TextDecoration.lineThrough),
          );
          break;
        case MdRunKind.code:
          emitWord(
            piece,
            run.start,
            TextStyle(
              fontFamily: 'monospace',
              color: cs.primary,
              backgroundColor: cs.primary.withValues(alpha: 0.08),
            ),
          );
          break;
        case MdRunKind.text:
          emitWord(piece, run.start, null);
          break;
      }
    }
    return TextSpan(style: style, children: spans);
  }
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.note,
    this.initialQuery = '',
  });

  final Note note;

  /// Строка поиска, из-за которой открыли заметку: редактор прокрутит
  /// и выделит первое совпадение.
  final String initialQuery;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  Note get note => widget.note;
  late final StoryController c;

  final List<String> _undo = [];
  final List<String> _redo = [];
  String _prev = '';
  bool _applying = false;
  bool _preview = false;
  bool _focus = false;
  final bool _showMentions = true;
  final FocusNode _focusNode = FocusNode();
  Timer? _snapshotTimer;
  Timer? _sprintTick;
  DateTime? _sprintEnd;
  int _sprintBase = 0;

  @override
  void initState() {
    super.initState();
    c = StoryController(note.text)
      ..highlightRepeats = settings.highlightRepeats
      ..hideMarkers = settings.hideMarkdown;
    _prev = note.text;
    _refreshMarks();
    c.addListener(_onChanged);
    _snapshotTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => store.snapshot(note),
    );
    if (widget.initialQuery.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final needle = widget.initialQuery.trim().toLowerCase();
        final at = c.text.toLowerCase().indexOf(needle);
        if (at < 0) return;
        c.selection = TextSelection(
          baseOffset: at,
          extentOffset: at + needle.length,
        );
        _focusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _snapshotTimer?.cancel();
    _sprintTick?.cancel();
    _focusNode.dispose();
    c.removeListener(_onChanged);
    c.dispose();
    unawaited(store.snapshot(note, force: true));
    unawaited(store.flushNow());
    super.dispose();
  }

  void _refreshMarks() {
    c.repeats = repeatedWords(note.text);
    c.parasites = foundParasites(note.text);
  }

  void _onChanged() {
    if (_applying) return;
    final changed = c.text != _prev;
    if (changed) {
      final delta = wordDelta(_prev, c.text);
      final deltaChars = c.text.length - _prev.length;
      _undo.add(_prev);
      if (_undo.length > 200) _undo.removeAt(0);
      _redo.clear();
      _prev = c.text;
      note.text = c.text;
      store.noteEdited(note, delta, deltaChars: deltaChars);
      _refreshMarks();
    }
    if (changed || c.focusMode) setState(() {});
  }

  void _apply(String target) {
    _applying = true;
    final delta = wordDelta(_prev, target);
    final deltaChars = target.length - _prev.length;
    note.text = target;
    store.noteEdited(note, delta, deltaChars: deltaChars);
    _prev = target;
    c.value = TextEditingValue(
      text: target,
      selection: TextSelection.collapsed(offset: target.length),
    );
    _applying = false;
    _refreshMarks();
    setState(() {});
  }

  void undo() {
    if (_undo.isEmpty) return;
    final target = _undo.removeLast();
    _redo.add(c.text);
    _apply(target);
  }

  void redo() {
    if (_redo.isEmpty) return;
    final target = _redo.removeLast();
    _undo.add(c.text);
    _apply(target);
  }

  Future<void> _saveField(VoidCallback f) async {
    setState(f);
    await store.saveNote(note);
  }

  Future<void> pickDate() async {
    final first = DateTime(1900);
    final last = DateTime.now();
    final initial = note.createdAt.isBefore(first)
        ? first
        : (note.createdAt.isAfter(last) ? last : note.createdAt);
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: 'Дата создания заметки',
    );
    if (d != null) await _saveField(() => note.createdAt = d);
  }

  Future<void> pickTags() async {
    final ctl = TextEditingController();
    final selected = <String>{...note.tags};
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final all = <String>{...store.allTags, ...selected}.toList()..sort();
          return Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              0,
              22,
              MediaQuery.viewInsetsOf(ctx).bottom + 22,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Теги', style: writing(22, weight: FontWeight.w700)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in all)
                      FilterChip(
                        label: Text(t),
                        selected: selected.contains(t),
                        onSelected: (v) => setS(() {
                          if (v) {
                            selected.add(t);
                          } else {
                            selected.remove(t);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: ctl,
                  onSubmitted: (v) {
                    final t = v.trim();
                    if (t.isEmpty) return;
                    setS(() => selected.add(t));
                    ctl.clear();
                  },
                  decoration: InputDecoration(
                    hintText: 'Новый тег',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () {
                        final t = ctl.text.trim();
                        if (t.isEmpty) return;
                        setS(() => selected.add(t));
                        ctl.clear();
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setS(() => selected.clear()),
                      child: const Text('Снять все'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, selected.toList()),
                      child: const Text('Готово'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    ctl.dispose();
    if (result != null) {
      note.tags = result;
      await store.saveNote(note);
      if (mounted) setState(() {});
    }
  }

  void wrap(String marker) {
    final s = c.selection;
    if (!s.isValid) return;
    final t = c.text;
    final selected = t.substring(s.start, s.end);
    c.value = TextEditingValue(
      text: t.replaceRange(s.start, s.end, '$marker$selected$marker'),
      selection: TextSelection.collapsed(
        offset:
            s.isCollapsed ? s.start + marker.length : s.end + marker.length * 2,
      ),
    );
  }

  void prefix(String p) {
    final s = c.selection;
    if (!s.isValid) return;
    final t = c.text;
    final lineStart = s.start == 0 ? 0 : t.lastIndexOf('\n', s.start - 1) + 1;
    final nl = t.indexOf('\n', s.start);
    final lineEnd = nl < 0 ? t.length : nl;
    final line = t.substring(lineStart, lineEnd);
    final existing = RegExp(r'^(#{1,3}\s+|>\s+|[-*+]\s+|\d+[.)]\s+)')
            .firstMatch(line)
            ?.group(0) ??
        '';
    final body = line.substring(existing.length);
    final removing = existing == p;
    final nextLine = removing ? body : '$p$body';
    final offset =
        (s.start - lineStart - existing.length).clamp(0, body.length).toInt();
    c.value = TextEditingValue(
      text: t.replaceRange(lineStart, lineEnd, nextLine),
      selection: TextSelection.collapsed(
        offset: lineStart + (removing ? 0 : p.length) + offset,
      ),
    );
  }

  Future<void> _openAiEdit() async {
    final sel = c.selection;
    final hasSelection = sel.isValid && !sel.isCollapsed;
    final source = hasSelection ? sel.textInside(c.text) : c.text;
    final result = await showModalBottomSheet<AiEditResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AiEditSheet(text: source, hasSelection: hasSelection),
    );
    if (result == null) return;
    final s = c.selection;
    final stillSelected = s.isValid && !s.isCollapsed;
    final String next;
    final int caret;
    if (result.replace) {
      final from = stillSelected ? s.start : 0;
      final to = stillSelected ? s.end : c.text.length;
      next = c.text.replaceRange(from, to, result.text);
      caret = from + result.text.length;
    } else {
      final at = stillSelected ? s.end : c.text.length;
      next = c.text.replaceRange(at, at, result.text);
      caret = at + result.text.length;
    }
    c.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: caret),
    );
  }

  void _startSprint(int minutes) {
    _sprintTick?.cancel();
    _sprintBase = store.todayValue;
    setState(() => _sprintEnd = DateTime.now().add(Duration(minutes: minutes)));
    _sprintTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_sprintEnd == null || DateTime.now().isAfter(_sprintEnd!)) {
        final written = store.todayValue - _sprintBase;
        _sprintTick?.cancel();
        setState(() => _sprintEnd = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Спринт завершён: +$written ${settings.unitGenitive}',
            ),
          ),
        );
        return;
      }
      setState(() {});
    });
  }

  Future<void> _pickSprint() async {
    final minutes = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Писательский спринт'),
        children: [
          for (final m in const [15, 25, 45])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, m),
              child: Row(
                children: [
                  const Icon(Icons.timer_outlined),
                  const SizedBox(width: 12),
                  Text('$m минут'),
                ],
              ),
            ),
        ],
      ),
    );
    if (minutes != null) _startSprint(minutes);
  }

  void _cancelSprint() {
    _sprintTick?.cancel();
    setState(() => _sprintEnd = null);
  }

  Widget _sprintBanner(ColorScheme cs) {
    final end = _sprintEnd;
    if (end == null) return const SizedBox.shrink();
    final left = end.difference(DateTime.now());
    final seconds = left.inSeconds.clamp(0, 99999);
    final mm = (seconds ~/ 60).toString().padLeft(2, '0');
    final ss = (seconds % 60).toString().padLeft(2, '0');
    final written = store.todayValue - _sprintBase;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(settings.radius),
      ),
      child: Row(
        children: [
          Icon(Icons.timer_outlined, size: 18, color: cs.onPrimaryContainer),
          const SizedBox(width: 8),
          Text(
            '$mm:$ss',
            style: TextStyle(
              fontFeatures: const [FontFeature.tabularFigures()],
              fontWeight: FontWeight.w800,
              color: cs.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '+$written ${settings.unitGenitive}',
              style: TextStyle(
                color: cs.onPrimaryContainer.withValues(alpha: 0.8),
                fontSize: 12,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Завершить спринт',
            onPressed: _cancelSprint,
            icon: Icon(Icons.close, size: 18, color: cs.onPrimaryContainer),
          ),
        ],
      ),
    );
  }

  Future<void> _pickStatus() async {
    final value = await showDialog<NoteStatus>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Стадия главы'),
        children: [
          for (final s in NoteStatus.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, s),
              child: Row(
                children: [
                  Icon(
                    s == note.status
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Text(s.label),
                ],
              ),
            ),
        ],
      ),
    );
    if (value != null) {
      await store.setStatus(note, value);
      if (mounted) setState(() {});
    }
  }

  Future<void> _openProofread() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ProofreadSheet(
        text: c.text,
        language: settings.proofLang,
        onApply: (start, end, replacement) {
          final next = c.text.replaceRange(start, end, replacement);
          c.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(
              offset: start + replacement.length,
            ),
          );
        },
        onJump: (start, end) {
          c.selection = TextSelection(baseOffset: start, extentOffset: end);
        },
      ),
    );
  }

  Future<void> _openVersions() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VersionsScreen(note: note)),
    );
    if (!mounted) return;
    if (note.text != c.text) {
      _applying = true;
      _prev = note.text;
      c.value = TextEditingValue(
        text: note.text,
        selection: TextSelection.collapsed(offset: note.text.length),
      );
      _applying = false;
      _refreshMarks();
      setState(() {});
    }
  }

  Future<void> _shareNote({required bool markdown}) async {
    try {
      await shareTextFile(
        filename: '${safeFileName(note.title)}.${markdown ? 'md' : 'txt'}',
        content: markdown ? noteAsMarkdown(note) : noteAsPlainText(note),
        mime: markdown ? 'text/markdown' : 'text/plain',
        subject: note.title,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось поделиться заметкой.')),
        );
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Убрать заметку в корзину?'),
        content: Text(
          '«${note.title}» можно будет восстановить в течение 30 дней.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('В корзину'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await store.trashNote(note);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mentioned =
        store.entities.where((e) => e.mentionedIn(note.text)).toList();

    final editor = Column(
      children: [
        if (_showMentions && mentioned.isNotEmpty && !_preview && !_focus)
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              children: [
                for (final e in mentioned)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: const Icon(
                        Icons.person_pin_circle_outlined,
                        size: 18,
                      ),
                      label: Text(e.name),
                      onPressed: () => showEntityEditor(context, entity: e),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: _preview
              ? SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    settings.margin,
                    16,
                    settings.margin,
                    32,
                  ),
                  child: MarkdownView(text: note.text),
                )
              : Padding(
                  padding: EdgeInsets.symmetric(horizontal: settings.margin),
                  child: TextField(
                    controller: c,
                    focusNode: _focusNode,
                    textAlign:
                        settings.justify ? TextAlign.justify : TextAlign.start,
                    autofocus: note.text.isEmpty,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    style: writing(
                      settings.fontSize,
                      height: settings.lineHeight,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText:
                          'Первая строка станет названием.\nНачните историю…',
                    ),
                  ),
                ),
        ),
        if (!_preview && !_focus) _toolbar(cs),
        if (!_preview && !_focus) _footer(cs),
      ],
    );

    if (_focus) {
      return Scaffold(
        backgroundColor: paperColor(context),
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(child: editor),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filledTonal(
                  tooltip: 'Выйти из режима фокуса',
                  onPressed: () {
                    setState(() => _focus = false);
                    c.focusMode = false;
                  },
                  icon: const Icon(Icons.fullscreen_exit),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return AssistantOverlay(
      note: note,
      child: Scaffold(
        backgroundColor: paperColor(context),
        appBar: AppBar(
          backgroundColor: paperColor(context),
          actions: [
            IconButton(
              tooltip: _preview ? 'Режим правки' : 'Режим чтения',
              icon: Icon(
                _preview ? Icons.edit_outlined : Icons.menu_book_outlined,
              ),
              onPressed: () => setState(() => _preview = !_preview),
            ),
            IconButton(
              tooltip: 'Режим фокуса',
              icon: const Icon(Icons.center_focus_strong),
              onPressed: () {
                setState(() => _focus = true);
                c.focusMode = true;
              },
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'favorite':
                    _saveField(() => note.favorite = !note.favorite);
                    break;
                  case 'pin':
                    _saveField(() => note.pinned = !note.pinned);
                    break;
                  case 'sprint':
                    await _pickSprint();
                    break;
                  case 'versions':
                    await _openVersions();
                    break;
                  case 'proofread':
                    await _openProofread();
                    break;
                  case 'hideMarkdown':
                    settings.change(
                      () => settings.hideMarkdown = !settings.hideMarkdown,
                    );
                    c.hideMarkers = settings.hideMarkdown;
                    setState(() {});
                    break;
                  case 'shareMd':
                    await _shareNote(markdown: true);
                    break;
                  case 'shareTxt':
                    await _shareNote(markdown: false);
                    break;
                  case 'delete':
                    await _delete();
                    break;
                }
              },
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                  value: 'favorite',
                  checked: note.favorite,
                  child: const Text('В избранное'),
                ),
                CheckedPopupMenuItem(
                  value: 'pin',
                  checked: note.pinned,
                  child: const Text('Закрепить'),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'sprint',
                  child: Text('Спринт-таймер'),
                ),
                const PopupMenuItem(
                  value: 'versions',
                  child: Text('История версий'),
                ),
                const PopupMenuItem(
                  value: 'proofread',
                  child: Text('Вычитка (орфография)'),
                ),
                CheckedPopupMenuItem(
                  value: 'hideMarkdown',
                  checked: settings.hideMarkdown,
                  child: const Text('Скрывать разметку'),
                ),
                const PopupMenuItem(
                  value: 'shareMd',
                  child: Text('Поделиться .md'),
                ),
                const PopupMenuItem(
                  value: 'shareTxt',
                  child: Text('Поделиться .txt'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Удалить в корзину'),
                ),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (!_preview) _sprintBanner(Theme.of(context).colorScheme),
              if (!_preview)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.event, size: 18),
                        label: Text(fmtDate(note.createdAt)),
                        onPressed: pickDate,
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.circle_outlined,
                          size: 18,
                          color: note.status == NoteStatus.done
                              ? Colors.green
                              : null,
                        ),
                        label: Text(note.status.label),
                        onPressed: _pickStatus,
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.sell_outlined, size: 18),
                        label: Text(
                          note.tags.isEmpty
                              ? 'Добавить теги'
                              : '${note.tags.take(2).join(', ')}${note.tags.length > 2 ? ' +${note.tags.length - 2}' : ''}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: pickTags,
                      ),
                    ],
                  ),
                ),
              Expanded(child: editor),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolbar(ColorScheme cs) {
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Отменить',
              onPressed: _undo.isEmpty ? null : undo,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: 'Повторить',
              onPressed: _redo.isEmpty ? null : redo,
              icon: const Icon(Icons.redo),
            ),
            IconButton(
              tooltip: 'Жирный',
              onPressed: () => wrap('**'),
              icon: const Icon(Icons.format_bold),
            ),
            IconButton(
              tooltip: 'Курсив',
              onPressed: () => wrap('*'),
              icon: const Icon(Icons.format_italic),
            ),
            IconButton(
              tooltip: 'Зачёркнутый',
              onPressed: () => wrap('~~'),
              icon: const Icon(Icons.format_strikethrough),
            ),
            IconButton(
              tooltip: 'Заголовок',
              onPressed: () => prefix('# '),
              icon: const Icon(Icons.title),
            ),
            IconButton(
              tooltip: 'Цитата',
              onPressed: () => prefix('> '),
              icon: const Icon(Icons.format_quote),
            ),
            IconButton(
              tooltip: 'Список',
              onPressed: () => prefix('- '),
              icon: const Icon(Icons.format_list_bulleted),
            ),
            IconButton(
              tooltip: 'Помощник: продолжить или переписать',
              onPressed: _openAiEdit,
              icon: const Icon(Icons.auto_awesome),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footer(ColorScheme cs) {
    final goal = settings.goalValue;
    final today = store.todayValue;
    final progress =
        goal <= 0 ? 0.0 : (today / goal).clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      color: cs.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (goal > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: LinearProgressIndicator(value: progress, minHeight: 4),
              ),
            Row(
              children: [
                Text(
                  'Слов: ${note.words} · Символов: ${note.chars} · '
                  '${note.readingMinutes} мин чтения',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const Spacer(),
                if (goal > 0)
                  Text(
                    'Сегодня: $today / $goal ${settings.unitGenitive}',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

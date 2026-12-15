import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design.dart';
import '../models/models.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import '../utils/backup.dart';
import '../utils/export.dart';
import '../utils/home_widget.dart';
import '../utils/nav.dart';
import '../utils/text.dart';
import '../widgets/assistant.dart';
import '../widgets/note_tile.dart';
import '../widgets/template_sheet.dart';
import 'editor_screen.dart';
import 'entities_screen.dart';
import 'project_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'timeline_screen.dart';
import 'trash_screen.dart';

enum Sort {
  created('Дата создания'),
  updated('Дата изменения'),
  title('Название');

  const Sort(this.label);
  final String label;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String query = '';
  String? filter;
  bool titleOnly = false;
  Sort sort = Sort.created;
  DateTime? from;
  DateTime? to;
  Entity? entityFilter;
  final Set<String> selected = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeRemind();
      _maybeAutoBackup();
    });
  }

  /// Раз в день тихо сохраняет JSON-копию библиотеки.
  Future<void> _maybeAutoBackup() async {
    if (!settings.autoBackup || !store.loaded) return;
    final pr = await SharedPreferences.getInstance();
    final day = todayKey();
    if (pr.getString('backup_day') == day) return;
    try {
      final data = await store.buildExport();
      await writeBackup(data);
      await pr.setString('backup_day', day);
    } catch (_) {
      // Копия не должна мешать работе приложения.
    }
  }

  /// Мягкое напоминание о дневной цели: один баннер в день, после
  /// выбранного времени и только если сегодня ещё нет слов.
  Future<void> _maybeRemind() async {
    if (!mounted || !settings.remind || settings.goalValue <= 0) return;
    final now = DateTime.now();
    final target = settings.remindHour * 60 + settings.remindMinute;
    if (now.hour * 60 + now.minute < target) return;
    if (store.todayValue > 0) return;

    final pr = await SharedPreferences.getInstance();
    final day = todayKey();
    if (pr.getString('remind_day') == day) return;
    await pr.setString('remind_day', day);
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.showMaterialBanner(
      MaterialBanner(
        leading: const Icon(Icons.auto_stories_outlined),
        content: Text(
          'Цель на сегодня — ${settings.goalValue} ${settings.unitGenitive}. '
          'Ещё ни одного? Самое время начать.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              messenger.hideCurrentMaterialBanner();
              create();
            },
            child: const Text('Писать'),
          ),
          TextButton(
            onPressed: messenger.hideCurrentMaterialBanner,
            child: const Text('Позже'),
          ),
        ],
      ),
    );
  }

  Future<void> open(Note n, {String search = ''}) async {
    await Navigator.push(
      context,
      noteRoute(EditorScreen(note: n, initialQuery: search)),
    );
    await store.flushNow();
    if (n.text.trim().isEmpty && n.deletedAt == null) {
      await store.deleteNoteForever(n);
    }
  }

  Future<void> create() async {
    final template = await pickNoteTemplate(context);
    if (template == null) return;
    final n = Note(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: template.text,
      createdAt: DateTime.now(),
    );
    await store.addNote(n);
    if (mounted) await open(n);
  }

  Future<void> createProject() async {
    final name = TextEditingController();
    final desc = TextEditingController();
    final goal = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Новое произведение'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Название'),
              ),
              TextField(
                controller: desc,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Описание'),
              ),
              TextField(
                controller: goal,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Цель по словам',
                  helperText: '0 — без цели',
                ),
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
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Создать'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final p = Project(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name.text.trim(),
        description: desc.text.trim(),
        createdAt: DateTime.now(),
        goal: int.tryParse(goal.text.trim()) ?? 0,
      );
      await store.addProject(p);
      if (mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProjectScreen(project: p)),
        );
      }
    }
    name.dispose();
    desc.dispose();
    goal.dispose();
  }

  Future<void> _advancedSearch() async {
    var f = from;
    var t = to;
    String? entityId = entityFilter?.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Расширенный поиск'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: f ?? DateTime.now(),
                            firstDate: DateTime(1990),
                            lastDate: DateTime.now(),
                            helpText: 'С даты',
                          );
                          if (d != null) setS(() => f = d);
                        },
                        child: Text(f == null ? 'С даты' : fmtDate(f!)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: t ?? DateTime.now(),
                            firstDate: DateTime(1990),
                            lastDate: DateTime.now(),
                            helpText: 'По дату',
                          );
                          if (d != null) setS(() => t = d);
                        },
                        child: Text(t == null ? 'По дату' : fmtDate(t!)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: const InputDecoration(labelText: 'С карточкой'),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: entityId ?? '__all__',
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem(
                          value: '__all__',
                          child: Text('Любая'),
                        ),
                        for (final e in store.entities)
                          DropdownMenuItem(
                            value: e.id,
                            child: Text('${e.name} (${e.type})'),
                          ),
                      ],
                      onChanged: (v) =>
                          setS(() => entityId = v == '__all__' ? null : v),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => setS(() {
                f = null;
                t = null;
                entityId = null;
              }),
              child: const Text('Сбросить'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Применить'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        from = f;
        to = t;
        entityFilter = entityId == null ? null : store.entityById(entityId!);
      });
    }
  }

  Future<void> _import() async {
    try {
      final raw = await pickJsonFile();
      if (raw == null) return;
      final added = await store.importJson(raw);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Импортировано заметок: $added')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Не удалось импортировать: $e')));
      }
    }
  }

  Future<void> _export() async {
    try {
      final data = await store.buildExport();
      await shareTextFile(
        filename: 'storynotes-backup.json',
        content: JsonEncoder.withIndent('  ').convert(data),
        mime: 'application/json',
        subject: 'Резервная копия StoryNotes',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось экспортировать: $e')),
        );
      }
    }
  }

  List<Note> get _selectedNotes =>
      store.active.where((n) => selected.contains(n.id)).toList();

  void _toggleSelect(Note n) {
    setState(() {
      if (!selected.remove(n.id)) selected.add(n.id);
    });
  }

  Future<void> _moveSelected() async {
    final notes = _selectedNotes;
    if (notes.isEmpty) return;
    const none = '__none__';
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Перенести заметок: ${notes.length}'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, none),
            child: const Text('Без произведения'),
          ),
          for (final p in store.projects)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p.id),
              child: Text(p.name),
            ),
        ],
      ),
    );
    if (choice == null) return;
    await store.moveNotesToProject(notes, choice == none ? null : choice);
    if (!mounted) return;
    setState(selected.clear);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Перенесено заметок: ${notes.length}')),
    );
  }

  Future<void> _tagSelected() async {
    final notes = _selectedNotes;
    if (notes.isEmpty) return;
    final ctl = TextEditingController();
    final tag = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Тег для ${notes.length} заметок'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Новый тег'),
                onSubmitted: (v) => Navigator.pop(ctx, v),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final t in store.allTags)
                    ActionChip(
                      label: Text(t),
                      onPressed: () => Navigator.pop(ctx, t),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctl.text),
            child: const Text('Добавить'),
          ),
        ],
      ),
    );
    ctl.dispose();
    final clean = tag?.trim() ?? '';
    if (clean.isEmpty) return;
    await store.addTagsToNotes(notes, [clean]);
    if (!mounted) return;
    setState(selected.clear);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Тег «$clean» добавлен')));
  }

  Future<void> _trashSelected() async {
    final notes = _selectedNotes;
    if (notes.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Убрать в корзину?'),
        content: Text(
          notes.length == 1
              ? '«${notes.first.title}» можно будет восстановить 30 дней.'
              : 'Заметок: ${notes.length}. Их можно будет восстановить 30 дней.',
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
    await store.trashNotes(notes);
    if (!mounted) return;
    setState(selected.clear);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('В корзине: ${notes.length}')),
    );
  }

  List<Note> visible() {
    final q = query.trim().toLowerCase();
    final list = store.active.where((n) {
      if (filter == favFilter && !n.favorite) return false;
      if (filter != null && filter != favFilter && !n.tags.contains(filter)) {
        return false;
      }
      if (from != null && n.createdAt.isBefore(DateUtils.dateOnly(from!))) {
        return false;
      }
      if (to != null &&
          n.createdAt.isAfter(
            DateUtils.dateOnly(to!).add(const Duration(days: 1)),
          )) {
        return false;
      }
      if (entityFilter != null && !entityFilter!.mentionedIn(n.text)) {
        return false;
      }
      return (titleOnly ? n.title : n.text).toLowerCase().contains(q);
    }).toList();
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return switch (sort) {
        Sort.created => b.createdAt.compareTo(a.createdAt),
        Sort.updated => b.updatedAt.compareTo(a.updatedAt),
        Sort.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      };
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return WidgetSync(
      child: AssistantOverlay(
        child: Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab-home',
            onPressed: create,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Новая заметка'),
          ),
          body: SafeArea(
            child: ListenableBuilder(
              listenable: Listenable.merge([store, settings]),
              builder: (context, _) {
                final shown = visible();
                final selecting = selected.isNotEmpty;
                return Column(
                  children: [
                    if (selecting) _selectionBar(cs),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(22, 16, 22, 110),
                        itemCount: shown.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) return _header(cs, shown.length);
                          final n = shown[index - 1];
                          return Dismissible(
                            key: ValueKey(n.id),
                            direction: selecting
                                ? DismissDirection.none
                                : DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              color: cs.errorContainer,
                              child: Icon(
                                Icons.delete_outline,
                                color: cs.onErrorContainer,
                              ),
                            ),
                            onDismissed: (_) async {
                              selected.remove(n.id);
                              await store.trashNote(n);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('Заметка в корзине'),
                                  action: SnackBarAction(
                                    label: 'Вернуть',
                                    onPressed: () => store.restoreNote(n),
                                  ),
                                ),
                              );
                            },
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 1),
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, child) => Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, (1 - value) * 8),
                                  child: child,
                                ),
                              ),
                              child: NoteTile(
                                note: n,
                                query: query,
                                selected:
                                    selecting ? selected.contains(n.id) : null,
                                onTap: () => selecting
                                    ? _toggleSelect(n)
                                    : open(n, search: query),
                                onLongPress: () => _toggleSelect(n),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _selectionBar(ColorScheme cs) {
    return Material(
      color: cs.surfaceContainerHigh,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Отменить выбор',
                onPressed: () => setState(selected.clear),
                icon: const Icon(Icons.close),
              ),
              Text(
                'Выбрано: ${selected.length}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Перенести в произведение',
                onPressed: _moveSelected,
                icon: const Icon(Icons.library_books_outlined),
              ),
              IconButton(
                tooltip: 'Добавить тег',
                onPressed: _tagSelected,
                icon: const Icon(Icons.sell_outlined),
              ),
              IconButton(
                tooltip: 'В корзину',
                onPressed: _trashSelected,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(ColorScheme cs, int shownCount) {
    final hasAdvanced = from != null || to != null || entityFilter != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Мои истории',
                    style: writing(32, weight: FontWeight.w700, height: 1.2),
                  ),
                  Text(
                    'Заметок: ${store.active.length} · Произведений: ${store.projects.length}',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            PopupMenuButton<Sort>(
              tooltip: 'Сортировка',
              icon: const Icon(Icons.sort),
              initialValue: sort,
              onSelected: (s) => setState(() => sort = s),
              itemBuilder: (_) => [
                for (final s in Sort.values)
                  PopupMenuItem(value: s, child: Text(s.label)),
              ],
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (v) async {
                switch (v) {
                  case 'cards':
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const EntitiesScreen()),
                    );
                    break;
                  case 'timeline':
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TimelineScreen()),
                    );
                    break;
                  case 'stats':
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const StatsScreen()),
                    );
                    break;
                  case 'trash':
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TrashScreen()),
                    );
                    break;
                  case 'import':
                    await _import();
                    break;
                  case 'export':
                    await _export();
                    break;
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'cards',
                  child: Text('Персонажи и места'),
                ),
                const PopupMenuItem(
                  value: 'timeline',
                  child: Text('Хронология'),
                ),
                const PopupMenuItem(value: 'stats', child: Text('Статистика')),
                PopupMenuItem(
                  value: 'trash',
                  child: Text(
                    store.trashed.isEmpty
                        ? 'Корзина'
                        : 'Корзина (${store.trashed.length})',
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'import',
                  child: Text('Импорт из JSON'),
                ),
                const PopupMenuItem(
                  value: 'export',
                  child: Text('Экспорт библиотеки'),
                ),
              ],
            ),
            IconButton(
              tooltip: 'Оформление и настройки',
              icon: const Icon(Icons.tune),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: InputDecoration(
            hintText: titleOnly
                ? 'Искать по названиям'
                : 'Искать по названию и тексту',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Искать только в названиях',
                  icon: Icon(
                    Icons.title,
                    color: titleOnly ? cs.primary : cs.outline,
                  ),
                  onPressed: () => setState(() => titleOnly = !titleOnly),
                ),
                IconButton(
                  tooltip: 'Расширенный поиск',
                  icon: Icon(
                    Icons.manage_search,
                    color: hasAdvanced ? cs.primary : cs.outline,
                  ),
                  onPressed: _advancedSearch,
                ),
              ],
            ),
            filled: true,
            fillColor: cs.surfaceContainer,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(settings.radius),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (query.isEmpty && filter == null && store.lastEdited != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _continueCard(cs, store.lastEdited!),
          ),
        if (hasAdvanced)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (from != null)
                  InputChip(
                    label: Text('с ${fmtDate(from!)}'),
                    onDeleted: () => setState(() => from = null),
                  ),
                if (to != null)
                  InputChip(
                    label: Text('по ${fmtDate(to!)}'),
                    onDeleted: () => setState(() => to = null),
                  ),
                if (entityFilter != null)
                  InputChip(
                    label: Text(entityFilter!.name),
                    onDeleted: () => setState(() => entityFilter = null),
                  ),
              ],
            ),
          ),
        SizedBox(
          height: 54,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(vertical: 10),
            children: [
              for (final t in <String?>[null, favFilter, ...store.allTags])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(t ?? 'Все'),
                    selected: filter == t,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => filter = t),
                  ),
                ),
            ],
          ),
        ),
        if (store.projects.isNotEmpty) ...[
          Row(
            children: [
              Text('Произведения', style: writing(19, weight: FontWeight.w700)),
              const Spacer(),
              TextButton.icon(
                onPressed: createProject,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Новое'),
              ),
            ],
          ),
          SizedBox(
            height: 116,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final p in store.projects)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _projectCard(cs, p),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ] else
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: createProject,
              icon: const Icon(Icons.library_books_outlined),
              label: const Text('Создать произведение с главами'),
            ),
          ),
        Row(
          children: [
            Text('Заметки', style: writing(19, weight: FontWeight.w700)),
            const Spacer(),
            if (shownCount > 0)
              Text(
                '$shownCount',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (shownCount == 0)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(settings.radius),
              ),
              child: Column(
                children: [
                  Icon(
                    query.isEmpty
                        ? Icons.auto_stories_outlined
                        : Icons.search_off,
                    size: 42,
                    color: cs.primary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    query.isEmpty
                        ? (filter == null
                            ? 'Пока нет заметок'
                            : 'В этом фильтре пусто')
                        : 'Ничего не нашлось',
                    style: writing(18, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    query.isEmpty
                        ? 'Начните главу, сцену или идею — всё останется на устройстве.'
                        : 'Попробуйте другой запрос или сбросьте фильтры.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  if (query.isEmpty && filter == null)
                    FilledButton.icon(
                      onPressed: create,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Новая заметка'),
                    )
                  else
                    TextButton(
                      onPressed: () => setState(() {
                        query = '';
                        filter = null;
                        titleOnly = false;
                        from = null;
                        to = null;
                        entityFilter = null;
                      }),
                      child: const Text('Сбросить поиск'),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _continueCard(ColorScheme cs, Note n) {
    final goal = settings.goalValue;
    final today = store.todayValue;
    final progress =
        goal <= 0 ? 0.0 : (today / goal).clamp(0.0, 1.0).toDouble();
    final metric = settings.statUnit == StatUnit.words
        ? '${fmtCompact(n.words)} слов'
        : '${fmtCompact(n.chars)} символов';
    return Material(
      color: cs.primaryContainer,
      borderRadius: BorderRadius.circular(settings.radius + 2),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => open(n),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.play_circle_outline,
                          size: 16,
                          color: cs.onPrimaryContainer,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Продолжить',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      n.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: writing(19, weight: FontWeight.w700).copyWith(
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$metric · ${relativeTime(n.updatedAt)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onPrimaryContainer.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (goal > 0)
                SizedBox(
                  width: 46,
                  height: 46,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 4,
                        backgroundColor: cs.onPrimaryContainer.withValues(
                          alpha: 0.15,
                        ),
                      ),
                      Text(
                        '${(progress * 100).round()}%',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Icon(Icons.arrow_forward, color: cs.onPrimaryContainer),
            ],
          ),
        ),
      ),
    );
  }

  Widget _projectCard(ColorScheme cs, Project p) {
    final words = store.valueOfProject(p.id);
    final progress =
        p.goal <= 0 ? 0.0 : (words / p.goal).clamp(0.0, 1.0).toDouble();
    return SizedBox(
      width: 190,
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(settings.radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ProjectScreen(project: p)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: writing(16, weight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '$words ${settings.unitGenitive} · '
                  '${store.notesForProject(p.id).length} глав',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const Spacer(),
                if (p.goal > 0)
                  LinearProgressIndicator(value: progress, minHeight: 4)
                else
                  Text(
                    'Без цели',
                    style: TextStyle(fontSize: 11, color: cs.outline),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

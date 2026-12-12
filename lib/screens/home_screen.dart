import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import '../utils/export.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeRemind());
  }

  /// Мягкое напоминание о дневной цели: один баннер в день, после
  /// выбранного времени и только если сегодня ещё нет слов.
  Future<void> _maybeRemind() async {
    if (!mounted || !settings.remind || settings.dailyGoal <= 0) return;
    final now = DateTime.now();
    final target = settings.remindHour * 60 + settings.remindMinute;
    if (now.hour * 60 + now.minute < target) return;
    if (store.wordsToday > 0) return;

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
          'Цель на сегодня — ${settings.dailyGoal} слов. '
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

  Future<void> open(Note n) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditorScreen(note: n)),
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
    return AssistantOverlay(
      child: Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: create,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Новая заметка'),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([store, settings]),
            builder: (context, _) {
              final shown = visible();
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 110),
                itemCount: shown.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) return _header(cs, shown.length);
                  final n = shown[index - 1];
                  return Dismissible(
                    key: ValueKey(n.id),
                    direction: DismissDirection.endToStart,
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
                    child: NoteTile(note: n, onTap: () => open(n)),
                  );
                },
              );
            },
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
      ],
    );
  }

  Widget _projectCard(ColorScheme cs, Project p) {
    final words = store.wordsOfProject(p.id);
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
                  '$words слов · ${store.notesForProject(p.id).length} глав',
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

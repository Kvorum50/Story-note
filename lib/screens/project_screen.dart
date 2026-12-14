import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import '../utils/docx.dart';
import '../utils/epub.dart';
import '../utils/export.dart';
import '../utils/nav.dart';
import '../utils/pdf_export.dart';
import '../utils/text.dart';
import '../widgets/template_sheet.dart';
import 'chapter_board.dart';
import 'editor_screen.dart';

class ProjectScreen extends StatelessWidget {
  const ProjectScreen({super.key, required this.project});
  final Project project;

  Future<void> _open(BuildContext context, Note n) async {
    await Navigator.push(context, noteRoute(EditorScreen(note: n)));
    await store.flushNow();
    if (n.text.trim().isEmpty && n.deletedAt == null) {
      await store.deleteNoteForever(n);
    }
  }

  Future<void> _addChapter(BuildContext context) async {
    final template = await pickNoteTemplate(context);
    if (template == null) return;
    final n = Note(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: template.text,
      createdAt: DateTime.now(),
      projectId: project.id,
      position: store.nextPosition(project.id),
    );
    await store.addNote(n);
    if (context.mounted) await _open(context, n);
  }

  Future<void> _edit(BuildContext context) async {
    final name = TextEditingController(text: project.name);
    final desc = TextEditingController(text: project.description);
    final goal = TextEditingController(text: '${project.goal}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Произведение'),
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
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      project
        ..name = name.text.trim()
        ..description = desc.text.trim()
        ..goal = int.tryParse(goal.text.trim()) ?? 0;
      await store.saveProject(project);
    }
    name.dispose();
    desc.dispose();
    goal.dispose();
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить произведение?'),
        content: const Text(
          'Заметки не удалятся: они просто перестанут входить в произведение.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await store.deleteProject(project);
      if (context.mounted) Navigator.pop(context);
    }
  }

  Future<void> _trashChapter(BuildContext context, Note n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Убрать главу?'),
        content: Text('«${n.title}» отправится в корзину.'),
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
    if (ok == true) await store.trashNote(n);
  }

  /// Собирает главы произведения в один EPUB и открывает «Поделиться».
  Future<void> _exportEpub(BuildContext context) async {
    final chapters = store.notesForProject(project.id);
    if (chapters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('В произведении пока нет глав.')),
      );
      return;
    }
    try {
      final bytes = buildEpub(
        title: project.name,
        chapters: [
          for (final n in chapters)
            EpubChapter(title: n.title, body: _chapterBody(n)),
        ],
      );
      await shareBytesFile(
        filename: '${safeFileName(project.name)}.epub',
        bytes: bytes,
        mime: 'application/epub+zip',
        subject: project.name,
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось собрать EPUB: $e')),
      );
    }
  }

  /// Собирает главы произведения в DOCX.
  Future<void> _exportDocx(BuildContext context) async {
    final chapters = store.notesForProject(project.id);
    if (chapters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('В произведении пока нет глав.')),
      );
      return;
    }
    try {
      final bytes = buildDocx(
        title: project.name,
        chapters: [
          for (final n in chapters)
            DocxChapter(title: n.title, body: _chapterBody(n)),
        ],
      );
      await shareBytesFile(
        filename: '${safeFileName(project.name)}.docx',
        bytes: bytes,
        mime: 'application/vnd.openxmlformats-officedocument.'
            'wordprocessingml.document',
        subject: project.name,
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось собрать DOCX: $e')),
      );
    }
  }

  /// Собирает главы произведения в PDF с кириллицей.
  Future<void> _exportPdf(BuildContext context) async {
    final chapters = store.notesForProject(project.id);
    if (chapters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('В произведении пока нет глав.')),
      );
      return;
    }
    try {
      final bytes = await buildPdf(
        title: project.name,
        chapters: [
          for (final n in chapters)
            PdfChapter(title: n.title, body: _chapterBody(n)),
        ],
      );
      await shareBytesFile(
        filename: '${safeFileName(project.name)}.pdf',
        bytes: bytes,
        mime: 'application/pdf',
        subject: project.name,
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось собрать PDF: $e')),
      );
    }
  }

  /// Убирает первую строку, если она дублирует название главы.
  String _chapterBody(Note n) {
    final lines = n.text.split('\n');
    if (lines.length > 1 && stripMarkdown(lines.first).trim() == n.title) {
      return lines.skip(1).join('\n').trimLeft();
    }
    return n.text;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = store.projectById(project.id) ?? project;
        final chapters = store.notesForProject(p.id);
        final words = store.valueOfProject(p.id);
        final progress =
            p.goal <= 0 ? 0.0 : (words / p.goal).clamp(0.0, 1.0).toDouble();
        final cs = Theme.of(context).colorScheme;

        final header = Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (p.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    p.description,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(settings.radius),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$words ${settings.unitGenitive} · '
                            '${chapters.length} глав',
                            style: writing(17, weight: FontWeight.w700),
                          ),
                        ),
                        if (p.goal > 0)
                          Text(
                            '${(progress * 100).round()}%',
                            style: TextStyle(
                              color: cs.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                    if (p.goal > 0) ...[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(value: progress, minHeight: 6),
                      const SizedBox(height: 6),
                      Text(
                        'Цель: ${p.goal} слов',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('Главы', style: writing(19, weight: FontWeight.w700)),
                  const Spacer(),
                  Text(
                    'Удерживайте и перетаскивайте',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(p.name),
            actions: [
              IconButton(
                tooltip: 'Доска глав',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChapterBoard(project: p),
                  ),
                ),
                icon: const Icon(Icons.view_kanban_outlined),
              ),
              PopupMenuButton<String>(
                tooltip: 'Экспорт',
                onSelected: (v) {
                  switch (v) {
                    case 'epub':
                      _exportEpub(context);
                    case 'docx':
                      _exportDocx(context);
                    case 'pdf':
                      _exportPdf(context);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'epub', child: Text('Собрать EPUB')),
                  PopupMenuItem(value: 'docx', child: Text('Собрать DOCX')),
                  PopupMenuItem(value: 'pdf', child: Text('Собрать PDF')),
                ],
              ),
              IconButton(
                tooltip: 'Изменить',
                onPressed: () => _edit(context),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Удалить произведение',
                onPressed: () => _delete(context),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab-project',
            onPressed: () => _addChapter(context),
            icon: const Icon(Icons.add),
            label: const Text('Новая глава'),
          ),
          body: chapters.isEmpty
              ? ListView(
                  children: [
                    header,
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        'Пока нет глав. Добавьте первую — и пишите по порядку.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ],
                )
              : ReorderableListView.builder(
                  header: header,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 100),
                  buildDefaultDragHandles: false,
                  itemCount: chapters.length,
                  onReorder: (oldIndex, newIndex) {
                    if (newIndex > oldIndex) newIndex--;
                    final list = List<Note>.from(chapters);
                    final n = list.removeAt(oldIndex);
                    list.insert(newIndex, n);
                    store.reorderNotes(list);
                  },
                  itemBuilder: (context, i) {
                    final n = chapters[i];
                    return Padding(
                      key: ValueKey(n.id),
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: cs.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _open(context, n),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 30,
                                  child: Text(
                                    '${i + 1}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: cs.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        n.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: writing(
                                          16,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${n.words} слов',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'В корзину',
                                  onPressed: () => _trashChapter(context, n),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                                ReorderableDragStartListener(
                                  index: i,
                                  child: const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: Icon(Icons.drag_handle),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

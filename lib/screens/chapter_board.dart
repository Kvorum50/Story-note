import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import '../utils/nav.dart';
import 'editor_screen.dart';

/// Доска глав: колонки по стадиям готовности.
class ChapterBoard extends StatelessWidget {
  const ChapterBoard({super.key, required this.project});

  final Project project;

  Future<void> _move(BuildContext context, Note note) async {
    final status = await showModalBottomSheet<NoteStatus>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Стадия главы',
                style: writing(18, weight: FontWeight.w700),
              ),
            ),
            for (final s in NoteStatus.values)
              ListTile(
                leading: Icon(
                  s == note.status
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: Text(s.label),
                onTap: () => Navigator.pop(ctx, s),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (status == null || status == note.status) return;
    await store.setStatus(note, status);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('«${note.title}» → ${status.label}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = store.projectById(project.id) ?? project;
        final chapters = store.notesForProject(p.id);
        return Scaffold(
          appBar: AppBar(
            title: Text(p.name),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(20),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Доска глав · ${chapters.length}',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ),
            ),
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 720;
              final columns = [
                for (final status in NoteStatus.values)
                  _column(
                    context,
                    cs,
                    status,
                    chapters.where((n) => n.status == status).toList(),
                    wide,
                  ),
              ];
              return wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final c in columns)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: c,
                            ),
                          ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
                      children: [
                        for (final c in columns)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: c,
                          ),
                      ],
                    );
            },
          ),
        );
      },
    );
  }

  Widget _column(
    BuildContext context,
    ColorScheme cs,
    NoteStatus status,
    List<Note> notes,
    bool wide,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(settings.radius),
      ),
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      constraints: wide ? const BoxConstraints(minHeight: 480) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _statusColor(cs, status),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                status.label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                '${notes.length}',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (notes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Пусто',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
            )
          else
            for (final note in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(settings.radius),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () async {
                      await Navigator.push(
                        context,
                        noteRoute(EditorScreen(note: note)),
                      );
                      await store.flushNow();
                    },
                    onLongPress: () => _move(context, note),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            note.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${store.valueOf(note)} ${settings.unitGenitive}',
                            style: TextStyle(
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Color _statusColor(ColorScheme cs, NoteStatus status) {
    switch (status) {
      case NoteStatus.idea:
        return cs.tertiary;
      case NoteStatus.draft:
        return cs.primary;
      case NoteStatus.revise:
        return Colors.orange;
      case NoteStatus.done:
        return Colors.green;
    }
  }
}

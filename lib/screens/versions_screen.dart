import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/store.dart';
import '../utils/text.dart';

class VersionsScreen extends StatefulWidget {
  const VersionsScreen({super.key, required this.note});
  final Note note;

  @override
  State<VersionsScreen> createState() => _VersionsScreenState();
}

class _VersionsScreenState extends State<VersionsScreen> {
  late Future<List<NoteVersion>> _future;

  @override
  void initState() {
    super.initState();
    _future = store.versionsOf(widget.note.id);
  }

  void _reload() {
    setState(() => _future = store.versionsOf(widget.note.id));
  }

  Future<void> _snapshotNow() async {
    await store.snapshot(widget.note, force: true);
    _reload();
  }

  Future<void> _preview(NoteVersion v) async {
    final restore = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(fmtDateTime(v.createdAt)),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: SelectableText(v.text, style: const TextStyle(height: 1.5)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Закрыть'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Восстановить'),
          ),
        ],
      ),
    );
    if (restore == true) {
      await store.renameNoteFromVersion(widget.note, v);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('История версий'),
        actions: [
          IconButton(
            tooltip: 'Сохранить версию сейчас',
            onPressed: _snapshotNow,
            icon: const Icon(Icons.camera_alt_outlined),
          ),
        ],
      ),
      body: FutureBuilder<List<NoteVersion>>(
        future: _future,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snap.data!;
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Версий пока нет. Они создаются автоматически при правках '
                  'и при выходе из редактора.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, color: cs.outlineVariant),
            itemBuilder: (context, i) {
              final v = list[i];
              return ListTile(
                title: Text(
                  v.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text('${fmtDateTime(v.createdAt)} · ${v.words} слов'),
                trailing: const Icon(Icons.restore),
                onTap: () => _preview(v),
              );
            },
          );
        },
      ),
    );
  }
}

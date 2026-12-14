import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/store.dart';
import '../utils/text.dart';
import 'diff_screen.dart';

class VersionsScreen extends StatefulWidget {
  const VersionsScreen({super.key, required this.note});
  final Note note;

  @override
  State<VersionsScreen> createState() => _VersionsScreenState();
}

class _VersionsScreenState extends State<VersionsScreen> {
  List<NoteVersion>? _versions;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final list = await store.versionsOf(widget.note.id);
    if (!mounted) return;
    setState(() => _versions = list);
  }

  Future<void> _snapshotNow() async {
    final ctl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Сохранить версию'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Название версии',
            helperText: 'Например, «До правки финала». Можно оставить пустым.',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctl.text.trim()),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (name == null) return;
    await store.snapshot(widget.note, force: true, name: name);
    await _reload();
  }

  Future<void> _rename(NoteVersion v) async {
    final ctl = TextEditingController(text: v.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Название версии'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Название'),
          onSubmitted: (value) => Navigator.pop(ctx, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctl.text.trim()),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (name == null) return;
    await store.nameVersion(v, name);
    await _reload();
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

  Future<void> _compare() async {
    final list = _versions ?? const <NoteVersion>[];
    if (list.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Нужны хотя бы две версии.')),
      );
      return;
    }
    var oldIndex = 1;
    var newIndex = 0;
    final result = await showDialog<(NoteVersion, NoteVersion)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Сравнить версии'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _versionPicker(
                ctx,
                label: 'Старая',
                value: oldIndex,
                list: list,
                onChanged: (i) => setS(() => oldIndex = i),
              ),
              const SizedBox(height: 12),
              _versionPicker(
                ctx,
                label: 'Новая',
                value: newIndex,
                list: list,
                onChanged: (i) => setS(() => newIndex = i),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, (list[oldIndex], list[newIndex])),
              child: const Text('Сравнить'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            DiffScreen(oldVersion: result.$1, newVersion: result.$2),
      ),
    );
  }

  Widget _versionPicker(
    BuildContext context, {
    required String label,
    required int value,
    required List<NoteVersion> list,
    required ValueChanged<int> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: value,
          isExpanded: true,
          items: [
            for (var i = 0; i < list.length; i++)
              DropdownMenuItem(
                value: i,
                child: Text(
                  '${fmtDateTime(list[i].createdAt)} · '
                  '${list[i].words} слов',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = _versions;
    return Scaffold(
      appBar: AppBar(
        title: const Text('История версий'),
        actions: [
          IconButton(
            tooltip: 'Сравнить версии',
            onPressed: list == null ? null : _compare,
            icon: const Icon(Icons.compare_arrows),
          ),
          IconButton(
            tooltip: 'Сохранить версию сейчас',
            onPressed: list == null ? null : _snapshotNow,
            icon: const Icon(Icons.camera_alt_outlined),
          ),
        ],
      ),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'Версий пока нет. Они создаются автоматически при правках '
                      'и при выходе из редактора.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: cs.outlineVariant),
                  itemBuilder: (context, i) {
                    final v = list[i];
                    return ListTile(
                      title: Text(
                        v.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${fmtDateTime(v.createdAt)} · ${v.words} слов'
                        '${v.name.trim().isEmpty ? '' : ' · ${v.title}'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.restore),
                      onTap: () => _preview(v),
                      onLongPress: () => _rename(v),
                    );
                  },
                ),
    );
  }
}

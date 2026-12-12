import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/store.dart';
import '../theme.dart';
import '../utils/text.dart';

class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  Future<void> _empty(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Очистить корзину?'),
        content: const Text(
          'Все заметки в корзине будут удалены навсегда. Отменить это нельзя.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить навсегда'),
          ),
        ],
      ),
    );
    if (ok == true) await store.emptyTrash();
  }

  Future<void> _deleteForever(BuildContext context, Note n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить навсегда?'),
        content: Text(
          '«${n.title}» будет удалена без возможности восстановления.',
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
    if (ok == true) await store.deleteNoteForever(n);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store.trashed;
        final cs = Theme.of(context).colorScheme;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Корзина'),
            actions: [
              if (list.isNotEmpty)
                TextButton(
                  onPressed: () => _empty(context),
                  child: const Text('Очистить'),
                ),
            ],
          ),
          body: list.isEmpty
              ? const Center(child: Text('Корзина пуста'))
              : ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(
                        'Заметки удаляются навсегда через 30 дней после удаления.',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    for (final n in list)
                      ListTile(
                        title: Text(
                          n.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: writing(17, weight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          'Удалена ${fmtDate(n.deletedAt!)} · '
                          'останется до ${fmtDate(n.deletedAt!.add(const Duration(days: 30)))}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Восстановить',
                              icon: const Icon(Icons.restore),
                              onPressed: () => store.restoreNote(n),
                            ),
                            IconButton(
                              tooltip: 'Удалить навсегда',
                              icon: const Icon(Icons.delete_forever_outlined),
                              onPressed: () => _deleteForever(context, n),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

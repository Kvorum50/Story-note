import 'package:flutter/material.dart';

import '../theme.dart';

class NoteTemplate {
  const NoteTemplate(this.name, this.icon, this.text);
  final String name;
  final IconData icon;
  final String text;
}

const noteTemplates = [
  NoteTemplate('Пустая заметка', Icons.note_add_outlined, ''),
  NoteTemplate('Глава', Icons.menu_book_outlined, '# Название главы\n\n'),
  NoteTemplate(
    'Сцена',
    Icons.theater_comedy_outlined,
    '# Сцена\n\nМесто: \nВремя: \n\n',
  ),
  NoteTemplate('Диалог', Icons.forum_outlined, '# Диалог\n\n— \n\n— \n\n— \n'),
  NoteTemplate(
    'План рассказа',
    Icons.checklist_outlined,
    '# План рассказа\n\n1. Завязка\n2. Конфликт\n3. Поворот\n4. Развязка\n',
  ),
];

/// Возвращает выбранный шаблон или null, если пользователь закрыл панель.
Future<NoteTemplate?> pickNoteTemplate(BuildContext context) async {
  return showModalBottomSheet<NoteTemplate>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
              child: Text(
                'С чего начать?',
                style: writing(22, weight: FontWeight.w700),
              ),
            ),
            for (final t in noteTemplates)
              ListTile(
                leading: Icon(t.icon),
                title: Text(t.name),
                onTap: () => Navigator.pop(ctx, t),
              ),
          ],
        ),
      ),
    ),
  );
}

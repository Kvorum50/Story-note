import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/store.dart';
import '../theme.dart';
import '../widgets/bot_face.dart';

/// Единый редактор карточки: персонаж, место или событие.
Future<void> showEntityEditor(
  BuildContext context, {
  Entity? entity,
  String? initialType,
}) async {
  final isNew = entity == null;
  final ent = entity ??
      Entity(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        type: initialType ?? Entity.person,
        name: '',
      );

  final name = TextEditingController(text: ent.name);
  final aliases = TextEditingController(text: ent.aliases);
  final desc = TextEditingController(text: ent.description);
  final role = TextEditingController(text: ent.role);
  final age = TextEditingController(text: ent.age);
  final storyDate = TextEditingController(text: ent.storyDate);

  var type = ent.type;
  var avatar = ent.avatar;

  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final relations = isNew ? <Relation>[] : store.relationsOf(ent.id);

          Future<void> pickAvatar() async {
            final act = await showModalBottomSheet<String>(
              context: ctx,
              showDragHandle: true,
              builder: (c) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.photo_library_outlined),
                      title: const Text('Выбрать из галереи'),
                      onTap: () => Navigator.pop(c, 'gallery'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.link),
                      title: const Text('Указать ссылку'),
                      onTap: () => Navigator.pop(c, 'url'),
                    ),
                    if (avatar.isNotEmpty)
                      ListTile(
                        leading: const Icon(Icons.restart_alt),
                        title: const Text('Сбросить'),
                        onTap: () => Navigator.pop(c, 'reset'),
                      ),
                  ],
                ),
              ),
            );
            if (act == 'gallery') {
              final bytes = await pickImageBytes();
              final b64 = bytes == null ? null : await shrinkToB64(bytes);
              if (b64 != null && ctx.mounted) {
                setS(() => avatar = 'b64:$b64');
              }
            } else if (act == 'url' && ctx.mounted) {
              final ctl = TextEditingController(
                text: avatar.startsWith('http') ? avatar : '',
              );
              final url = await showDialog<String>(
                context: ctx,
                builder: (c) => AlertDialog(
                  title: const Text('Ссылка на картинку'),
                  content: TextField(
                    controller: ctl,
                    autofocus: true,
                    decoration: const InputDecoration(hintText: 'https://…'),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Отмена'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, ctl.text.trim()),
                      child: const Text('Сохранить'),
                    ),
                  ],
                ),
              );
              ctl.dispose();
              if (url != null && url.isNotEmpty) setS(() => avatar = url);
            } else if (act == 'reset') {
              setS(() => avatar = '');
            }
          }

          Future<void> addRelation() async {
            final others = store.entities.where((e) => e.id != ent.id).toList();
            if (others.isEmpty) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(
                  content: Text('Сначала создайте ещё одну карточку.'),
                ),
              );
              return;
            }
            final label = TextEditingController();
            var toId = others.first.id;
            final ok = await showDialog<bool>(
              context: ctx,
              builder: (c) => StatefulBuilder(
                builder: (c, setD) => AlertDialog(
                  title: const Text('Новая связь'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InputDecorator(
                        decoration: const InputDecoration(labelText: 'С кем'),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: toId,
                            isExpanded: true,
                            items: [
                              for (final e in others)
                                DropdownMenuItem(
                                  value: e.id,
                                  child: Text(e.name),
                                ),
                            ],
                            onChanged: (v) => setD(() => toId = v ?? toId),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: label,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Кем приходится',
                          hintText: 'брат, наставник, старый друг…',
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Отмена'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Добавить'),
                    ),
                  ],
                ),
              ),
            );
            if (ok == true) {
              await store.saveRelation(
                Relation(fromId: ent.id, toId: toId, label: label.text.trim()),
              );
              label.dispose();
              if (ctx.mounted) setS(() {});
            } else {
              label.dispose();
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              0,
              22,
              MediaQuery.viewInsetsOf(ctx).bottom + 22,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isNew ? 'Новая карточка' : 'Карточка',
                    style: writing(22, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: pickAvatar,
                        child: Container(
                          width: 64,
                          height: 64,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Theme.of(ctx)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.12),
                          ),
                          child: avatar.isEmpty
                              ? Center(
                                  child: Text(
                                    ent.initials,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Theme.of(ctx).colorScheme.primary,
                                    ),
                                  ),
                                )
                              : avatarImage(avatar),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          children: [
                            for (final t in Entity.types)
                              ChoiceChip(
                                label: Text(t),
                                selected: type == t,
                                onSelected: (_) => setS(() => type = t),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Имя или название',
                    ),
                    onChanged: (_) => setS(() {}),
                  ),
                  TextField(
                    controller: aliases,
                    decoration: const InputDecoration(
                      labelText: 'Другие имена через запятую',
                    ),
                  ),
                  TextField(
                    controller: desc,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Описание'),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: role,
                          decoration: const InputDecoration(labelText: 'Роль'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: age,
                          decoration: const InputDecoration(
                            labelText: 'Возраст',
                          ),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: storyDate,
                    decoration: const InputDecoration(
                      labelText: 'Дата в сюжете',
                      hintText: '12.05.1247 или «12 мая 1247»',
                    ),
                  ),
                  if (!isNew) ...[
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Text(
                          'Связи',
                          style: writing(16, weight: FontWeight.w700),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: addRelation,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Добавить'),
                        ),
                      ],
                    ),
                    if (relations.isEmpty)
                      Text(
                        'Связей пока нет',
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    for (final r in relations)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(
                          '${store.entityById(r.fromId)?.name ?? '?'} → '
                          '${store.entityById(r.toId)?.name ?? '?'}',
                        ),
                        subtitle: Text(r.label.isEmpty ? 'связь' : r.label),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () async {
                            await store.deleteRelation(r);
                            if (ctx.mounted) setS(() {});
                          },
                        ),
                      ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (!isNew)
                        TextButton(
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: ctx,
                              builder: (c) => AlertDialog(
                                title: const Text('Удалить карточку?'),
                                content: Text(
                                  '«${ent.name}» и её связи будут удалены. Заметки останутся.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(c, false),
                                    child: const Text('Отмена'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(c, true),
                                    child: const Text('Удалить'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              await store.deleteEntity(ent);
                              if (ctx.mounted) Navigator.pop(ctx);
                            }
                          },
                          child: const Text('Удалить'),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: name.text.trim().isEmpty
                            ? null
                            : () async {
                                ent.type = type;
                                ent.name = name.text.trim();
                                ent.aliases = aliases.text.trim();
                                ent.description = desc.text.trim();
                                ent.role = role.text.trim();
                                ent.age = age.text.trim();
                                ent.storyDate = storyDate.text.trim();
                                ent.avatar = avatar;
                                await store.saveEntity(ent);
                                if (ctx.mounted) Navigator.pop(ctx);
                              },
                        child: const Text('Сохранить'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  } finally {
    name.dispose();
    aliases.dispose();
    desc.dispose();
    role.dispose();
    age.dispose();
    storyDate.dispose();
  }
}

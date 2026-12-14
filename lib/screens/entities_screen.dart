import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import '../widgets/bot_face.dart';
import '../widgets/note_tile.dart';
import '../widgets/relations_graph.dart';
import 'editor_screen.dart';
import 'entity_edit.dart';

class EntitiesScreen extends StatefulWidget {
  const EntitiesScreen({super.key});

  @override
  State<EntitiesScreen> createState() => _EntitiesScreenState();
}

class _EntitiesScreenState extends State<EntitiesScreen> {
  String _query = '';
  String? _type;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final all = store.entities.where((e) {
          if (_type != null && e.type != _type) return false;
          if (_query.trim().isEmpty) return true;
          final q = _query.toLowerCase();
          return e.name.toLowerCase().contains(q) ||
              e.aliases.toLowerCase().contains(q) ||
              e.description.toLowerCase().contains(q);
        }).toList();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Персонажи и места'),
            actions: [
              IconButton(
                tooltip: 'Граф связей',
                onPressed: () => showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Граф связей'),
                    content: SizedBox(
                      width: 460,
                      child: RelationsGraph(
                        entities: store.entities,
                        relations: store.relations,
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Закрыть'),
                      ),
                    ],
                  ),
                ),
                icon: const Icon(Icons.hub_outlined),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab-entities',
            onPressed: () => showEntityEditor(context),
            icon: const Icon(Icons.add),
            label: const Text('Новая карточка'),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Поиск по карточкам',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: cs.surfaceContainer,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(settings.radius),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('Все'),
                        selected: _type == null,
                        onSelected: (_) => setState(() => _type = null),
                      ),
                    ),
                    for (final t in Entity.types)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(t),
                          selected: _type == t,
                          onSelected: (_) => setState(() => _type = t),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: all.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            store.entities.isEmpty
                                ? 'Здесь будут персонажи, места и события. '
                                    'Заметки с их именами находятся автоматически.'
                                : 'Ничего не найдено.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 100),
                        itemCount: all.length,
                        itemBuilder: (context, i) {
                          final e = all[i];
                          final mentions = store.active
                              .where((n) => e.mentionedIn(n.text))
                              .length;
                          final subtitle = [
                            e.type,
                            if (e.role.isNotEmpty) e.role,
                            if (e.age.isNotEmpty) '${e.age} лет',
                            if (e.storyDate.isNotEmpty) e.storyDate,
                            'упоминаний: $mentions',
                          ].join(' · ');
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: cs.primary.withValues(
                                alpha: 0.12,
                              ),
                              backgroundImage: e.avatar.startsWith('http')
                                  ? NetworkImage(e.avatar)
                                  : null,
                              child: e.avatar.startsWith('b64:')
                                  ? ClipOval(
                                      child: SizedBox(
                                        width: 40,
                                        height: 40,
                                        child: avatarImage(e.avatar),
                                      ),
                                    )
                                  : e.avatar.startsWith('http')
                                      ? null
                                      : Text(
                                          e.initials,
                                          style: TextStyle(
                                            color: cs.primary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                            ),
                            title: Text(
                              e.name,
                              style: writing(17, weight: FontWeight.w700),
                            ),
                            subtitle: Text(subtitle),
                            trailing: IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  showEntityEditor(context, entity: e),
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MentionsScreen(entity: e),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class MentionsScreen extends StatelessWidget {
  const MentionsScreen({super.key, required this.entity});
  final Entity entity;

  Future<void> _open(BuildContext context, Note n) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditorScreen(note: n)),
    );
    await store.flushNow();
    if (n.text.trim().isEmpty && n.deletedAt == null) {
      await store.deleteNoteForever(n);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final list = store.active
            .where((n) => entity.mentionedIn(n.text))
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
        return Scaffold(
          appBar: AppBar(
            title: Text(entity.name),
            actions: [
              IconButton(
                tooltip: 'Изменить карточку',
                onPressed: () => showEntityEditor(context, entity: entity),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 40),
            children: [
              if (entity.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    entity.description,
                    style: writing(16, height: 1.5),
                  ),
                ),
              if (entity.role.isNotEmpty ||
                  entity.age.isNotEmpty ||
                  entity.storyDate.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    [
                      if (entity.role.isNotEmpty) entity.role,
                      if (entity.age.isNotEmpty) '${entity.age} лет',
                      if (entity.storyDate.isNotEmpty) entity.storyDate,
                    ].join(' · '),
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
              Text(
                'Заметок с упоминанием: ${list.length}',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              for (final n in list)
                NoteTile(note: n, onTap: () => _open(context, n)),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Text(
                    'Это имя пока нигде не встречается в заметках.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

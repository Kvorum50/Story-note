import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import 'project_screen.dart';

/// Вкладка «Произведения»: книги, повести и сборники.
class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key});

  Future<void> _create(BuildContext context) async {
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
                  labelText: 'Цель',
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
    if (ok == true && name.text.trim().isNotEmpty && context.mounted) {
      final p = Project(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name.text.trim(),
        description: desc.text.trim(),
        createdAt: DateTime.now(),
        goal: int.tryParse(goal.text.trim()) ?? 0,
      );
      await store.addProject(p);
      if (!context.mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProjectScreen(project: p)),
      );
    }
    name.dispose();
    desc.dispose();
    goal.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final projects = store.projects;
        return Scaffold(
          appBar: AppBar(title: const Text('Произведения')),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab-projects',
            onPressed: () => _create(context),
            icon: const Icon(Icons.library_add_outlined),
            label: const Text('Новое'),
          ),
          body: projects.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.library_books_outlined,
                          size: 52,
                          color: cs.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Пока нет произведений',
                          style: writing(20, weight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Роман, повесть или сборник: главы станут заметками, '
                          'а прогресс будет виден по цели.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
                  itemCount: projects.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final p = projects[i];
                    final value = store.valueOfProject(p.id);
                    final chapters = store.notesForProject(p.id).length;
                    final progress =
                        p.goal <= 0 ? 0.0 : (value / p.goal).clamp(0.0, 1.0);
                    return Material(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(settings.radius),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProjectScreen(project: p),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: writing(
                                        18,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$value ${settings.unitGenitive}',
                                    style: TextStyle(
                                      color: cs.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              if (p.description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  p.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text(
                                    '$chapters глав',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (p.goal > 0)
                                    Text(
                                      '${(progress * 100).round()}%',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ),
                              if (p.goal > 0) ...[
                                const SizedBox(height: 6),
                                LinearProgressIndicator(
                                  value: progress.toDouble(),
                                  minHeight: 5,
                                ),
                              ],
                            ],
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

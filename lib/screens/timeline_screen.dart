import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/store.dart';
import '../theme.dart';
import 'entities_screen.dart';
import 'entity_edit.dart';

class TimelineScreen extends StatelessWidget {
  const TimelineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final events =
            store.entities.where((e) => e.type == Entity.event).toList()
              ..sort((a, b) {
                final da = a.date;
                final db = b.date;
                if (da == null && db == null) return a.name.compareTo(b.name);
                if (da == null) return 1;
                if (db == null) return -1;
                return da.compareTo(db);
              });
        return Scaffold(
          appBar: AppBar(title: const Text('Хронология')),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab-timeline',
            onPressed: () =>
                showEntityEditor(context, initialType: Entity.event),
            icon: const Icon(Icons.add),
            label: const Text('Новое событие'),
          ),
          body: events.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'Добавьте события с датой внутри сюжета — и они выстроятся '
                      'в хронологическую линейку.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  itemCount: events.length,
                  itemBuilder: (context, i) {
                    final e = events[i];
                    final last = i == events.length - 1;
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 72,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 4, right: 8),
                              child: Text(
                                e.storyDate.isEmpty ? 'без даты' : e.storyDate,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: e.storyDate.isEmpty
                                      ? cs.outline
                                      : cs.primary,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 24,
                            child: Column(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  margin: const EdgeInsets.only(top: 5),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: cs.primary,
                                    border: Border.all(
                                      color: cs.surface,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                if (!last)
                                  Expanded(
                                    child: Container(
                                      width: 2,
                                      color: cs.outlineVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 18),
                              child: Material(
                                color: cs.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => MentionsScreen(entity: e),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          e.name,
                                          style: writing(
                                            17,
                                            weight: FontWeight.w700,
                                          ),
                                        ),
                                        if (e.description.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: Text(
                                              e.description,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: cs.onSurfaceVariant,
                                                height: 1.4,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

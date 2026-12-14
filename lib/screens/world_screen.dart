import 'package:flutter/material.dart';

import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import 'entities_screen.dart';
import 'timeline_screen.dart';

/// Вкладка «Мир»: карточки персонажей/мест, хронология и связи.
class WorldScreen extends StatelessWidget {
  const WorldScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final people = store.entities.where((e) => e.type == 'person').length;
        final places = store.entities.where((e) => e.type == 'place').length;
        final events = store.entities.where((e) => e.type == 'event').length;
        void push(Widget page) => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => page),
            );
        return Scaffold(
          appBar: AppBar(title: const Text('Мир истории')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(settings.radius),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${store.entities.length}',
                            style: writing(
                              34,
                              weight: FontWeight.w800,
                              height: 1,
                            ).copyWith(color: cs.onPrimaryContainer),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'карточек: $people персонажей, $places мест, '
                            '$events событий',
                            style: TextStyle(
                              color: cs.onPrimaryContainer,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.public,
                      size: 42,
                      color: cs.onPrimaryContainer.withValues(alpha: 0.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _tile(
                cs,
                icon: Icons.groups_2_outlined,
                title: 'Персонажи, места и события',
                subtitle: 'Карточки, аватары, роли, связи и граф',
                onTap: () => push(const EntitiesScreen()),
              ),
              _tile(
                cs,
                icon: Icons.timeline,
                title: 'Хронология',
                subtitle: 'События по дате внутри сюжета',
                onTap: () => push(const TimelineScreen()),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tile(
    ColorScheme cs, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(settings.radius),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: cs.primary),
          ),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
  }
}

import 'dart:convert';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import '../utils/backup.dart';
import '../utils/export.dart';
import '../utils/home_widget.dart';
import '../utils/import.dart' as importer;
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'trash_screen.dart';

/// Вкладка «Ещё»: статистика, корзина, копии и настройки.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  Future<void> _export(BuildContext context) async {
    try {
      final data = await store.buildExport();
      await shareTextFile(
        filename: 'storynotes-backup.json',
        content: JsonEncoder.withIndent('  ').convert(data),
        mime: 'application/json',
        subject: 'Резервная копия StoryNotes',
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось экспортировать: $e')));
    }
  }

  Future<void> _import(BuildContext context) async {
    try {
      final raw = await pickJsonFile();
      if (raw == null) return;
      final added = await store.importJson(raw);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Импортировано заметок: $added')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось импортировать: $e')));
    }
  }

  Future<void> _importText(BuildContext context) async {
    try {
      final files = await importer.pickTextFiles();
      if (files.isEmpty) return;
      var added = 0;
      for (final file in files) {
        final docs = importer.splitImportedDoc(file.name, file.text);
        for (final doc in docs) {
          final text = doc.body.trim().isEmpty
              ? '# ${doc.title}'
              : '# ${doc.title}\n\n${doc.body.trim()}';
          await store.addNote(
            Note(
              id: '${DateTime.now().microsecondsSinceEpoch}$added',
              text: text,
              createdAt: DateTime.now(),
              tags: doc.tags,
            ),
          );
          added++;
        }
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Импортировано заметок: $added')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось импортировать: $e')));
    }
  }

  Future<void> _backup(BuildContext context) async {
    try {
      final data = await store.buildExport();
      final file = await writeBackup(data);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
          SnackBar(content: Text('Копия: ${file.path.split('\\').last}')));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Не удалось создать копию: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([store, settings]),
      builder: (context, _) {
        void push(Widget page) => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => page),
            );
        return Scaffold(
          appBar: AppBar(title: const Text('Ещё')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [cs.primaryContainer, cs.surfaceContainerLow],
                  ),
                  borderRadius: BorderRadius.circular(settings.radius),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Сегодня',
                            style: TextStyle(
                              color: cs.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${store.todayValue} ${settings.unitGenitive}',
                            style: writing(
                              26,
                              weight: FontWeight.w800,
                              height: 1.1,
                            ).copyWith(color: cs.onPrimaryContainer),
                          ),
                          Text(
                            settings.goalValue > 0
                                ? 'цель ${settings.goalValue} · '
                                    'серия ${store.streak} дн.'
                                : 'серия ${store.streak} дн.',
                            style: TextStyle(
                              color: cs.onPrimaryContainer.withValues(
                                alpha: 0.7,
                              ),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Обновить виджет',
                      onPressed: () async {
                        await syncHomeWidget();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Виджет обновлён')),
                        );
                      },
                      icon: Icon(
                        Icons.widgets_outlined,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _section(cs, 'Письмо'),
              _tile(
                cs,
                Icons.insights_outlined,
                'Статистика',
                'График, серия и дневная цель',
                () => push(const StatsScreen()),
              ),
              _tile(
                cs,
                Icons.delete_outline,
                'Корзина',
                store.trashed.isEmpty
                    ? 'Пусто'
                    : '${store.trashed.length} заметок',
                () => push(const TrashScreen()),
              ),
              _section(cs, 'Данные'),
              _tile(
                cs,
                Icons.backup_outlined,
                'Резервная копия',
                'Последние 10 JSON-копий в папке приложения',
                () => _backup(context),
              ),
              _tile(
                cs,
                Icons.ios_share,
                'Экспорт библиотеки',
                'JSON со всеми заметками, карточками и версиями',
                () => _export(context),
              ),
              _tile(
                cs,
                Icons.file_download_outlined,
                'Импорт из JSON',
                'Добавляет данные, не затирая существующие',
                () => _import(context),
              ),
              _tile(
                cs,
                Icons.description_outlined,
                'Импорт Markdown или TXT',
                'Файлы .md и .txt станут заметками, заголовки — главами',
                () => _importText(context),
              ),
              _section(cs, 'Приложение'),
              _tile(
                cs,
                Icons.tune,
                'Оформление и настройки',
                'Тема, шрифт, цель, помощник и подпись',
                () => push(const SettingsScreen()),
              ),
              _tile(
                cs,
                Icons.info_outline,
                'StoryNotes 2.2.0',
                'Локальные заметки для писателей',
                () => showAboutDialog(
                  context: context,
                  applicationName: 'StoryNotes',
                  applicationVersion: '2.2.0',
                  applicationLegalese:
                      'Создано Kvorum. Текст и карточки хранятся на устройстве.',
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _section(ColorScheme cs, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
        child: Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: cs.onSurfaceVariant,
          ),
        ),
      );

  Widget _tile(
    ColorScheme cs,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(settings.radius),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(icon, color: cs.primary),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
  }
}

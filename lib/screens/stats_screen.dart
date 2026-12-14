import 'package:flutter/material.dart';

import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import '../utils/text.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  Future<void> _editGoal(BuildContext context) async {
    final chars = settings.statUnit == StatUnit.chars;
    final ctl = TextEditingController(text: '${settings.goalValue}');
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Дневная цель'),
        content: TextField(
          controller: ctl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            labelText: chars ? 'Символов в день' : 'Слов в день',
            helperText: chars
                ? 'Например, 3000 или 5000 символов'
                : 'Например, 500 или 1667 для NaNoWriMo',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctl.text.trim())),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (value != null) {
      settings.change(() => settings.setGoalValue(value));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([store, settings]),
      builder: (context, _) {
        final unit = settings.statUnit;
        final chars = unit == StatUnit.chars;
        final goal = settings.goalValue;
        final today = store.todayValue;
        final progress =
            goal <= 0 ? 0.0 : (today / goal).clamp(0.0, 1.0).toDouble();
        final now = DateTime.now();
        final days = <DateTime>[
          for (var i = 6; i >= 0; i--)
            DateTime(now.year, now.month, now.day - i),
        ];
        final source = chars ? store.charStats : store.stats;
        final values = [for (final d in days) source[dayKey(d)] ?? 0];
        final maxValue = values.fold<int>(1, (m, v) => v > m ? v : m);
        final total = store.totalValue;
        final week = store.weekValue;

        return Scaffold(
          appBar: AppBar(title: const Text('Статистика письма')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
            children: [
              SegmentedButton<StatUnit>(
                segments: const [
                  ButtonSegment(
                    value: StatUnit.words,
                    icon: Icon(Icons.text_fields),
                    label: Text('Слова'),
                  ),
                  ButtonSegment(
                    value: StatUnit.chars,
                    icon: Icon(Icons.tag),
                    label: Text('Символы'),
                  ),
                ],
                selected: {unit},
                onSelectionChanged: (set) => settings.change(
                  () => settings.statUnit = set.first,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(settings.radius),
                ),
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
                    const SizedBox(height: 4),
                    Text(
                      '$today ${goal > 0 ? '/ $goal' : ''} '
                      '${unit.genitive}',
                      style: writing(
                        30,
                        weight: FontWeight.w800,
                        height: 1.1,
                      ).copyWith(color: cs.onPrimaryContainer),
                    ),
                    if (goal > 0) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: cs.onPrimaryContainer.withValues(
                          alpha: 0.15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        progress >= 1
                            ? 'Цель выполнена. Отличная работа!'
                            : 'Осталось ${goal - today} ${unit.genitive}',
                        style: TextStyle(color: cs.onPrimaryContainer),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: () => _editGoal(context),
                      icon: const Icon(Icons.flag_outlined, size: 18),
                      label: Text(goal > 0 ? 'Изменить цель' : 'Задать цель'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _stat('За неделю', '$week', unit.genitive, cs),
                  _stat('Серия', '${store.streak}', 'дней подряд', cs),
                  _stat('Всего', '$total', '${unit.genitive} в заметках', cs),
                  _stat(
                    'Чтение',
                    '${(store.totalWords / 200).ceil()}',
                    'минут всего',
                    cs,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                'Последние 7 дней',
                style: writing(18, weight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                decoration: BoxDecoration(
                  color: cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(settings.radius),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: 150,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < days.length; i++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${values[i]}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Container(
                                      height: barHeight(
                                        values[i],
                                        maxValue,
                                        108,
                                      ),
                                      decoration: BoxDecoration(
                                        color: i == days.length - 1
                                            ? cs.primary
                                            : cs.primary.withValues(
                                                alpha: 0.45,
                                              ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final d in days)
                          Expanded(
                            child: Text(
                              const [
                                'пн',
                                'вт',
                                'ср',
                                'чт',
                                'пт',
                                'сб',
                                'вс',
                              ][d.weekday - 1],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                chars
                    ? 'Статистика считается по символам, которые вы добавляете '
                        'в заметки. Удалённые символы вычитаются, поэтому '
                        'счётчик показывает чистый прирост за день.'
                    : 'Статистика считается по словам, которые вы добавляете '
                        'в заметки. Удалённые слова вычитаются, поэтому '
                        'счётчик показывает чистый прирост за день.',
                style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _stat(String label, String value, String unit, ColorScheme cs) {
    return Container(
      width: 166,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(settings.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(value, style: writing(24, weight: FontWeight.w800, height: 1.1)),
          Text(
            unit,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

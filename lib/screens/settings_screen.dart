import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../ai/ai_client.dart';
import '../ai/presets.dart';
import '../state/settings.dart';
import '../state/store.dart';
import '../theme.dart';
import '../utils/backup.dart';
import '../utils/export.dart';
import '../widgets/bot_face.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final keyCtl = TextEditingController(text: settings.apiKey);
  final modelCtl = TextEditingController(text: settings.model);
  final urlCtl = TextEditingController(text: settings.customUrl);
  bool hideKey = true;
  bool testing = false;
  String? testResult;

  @override
  void dispose() {
    keyCtl.dispose();
    modelCtl.dispose();
    urlCtl.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickRemindTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: settings.remindHour,
        minute: settings.remindMinute,
      ),
    );
    if (picked == null) return;
    settings.change(() {
      settings.remindHour = picked.hour;
      settings.remindMinute = picked.minute;
    });
  }

  Future<void> _testConnection() async {
    setState(() {
      testing = true;
      testResult = null;
    });
    try {
      await testConnection();
      if (mounted) setState(() => testResult = 'Подключение работает.');
    } catch (e) {
      if (mounted) {
        setState(() {
          testResult = e is AiError ? e.message : 'Не удалось подключиться.';
        });
      }
    } finally {
      if (mounted) setState(() => testing = false);
    }
  }

  Future<void> _editFace(String key) async {
    final act = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Выбрать из галереи'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('Указать ссылку на картинку'),
              onTap: () => Navigator.pop(ctx, 'url'),
            ),
            if (settings.faces.containsKey(key))
              ListTile(
                leading: const Icon(Icons.restart_alt),
                title: const Text('Сбросить'),
                onTap: () => Navigator.pop(ctx, 'reset'),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (act == 'gallery') {
      final bytes = await pickImageBytes();
      final b64 = bytes == null ? null : await shrinkToB64(bytes);
      if (b64 != null) {
        settings.setFace(key, 'b64:$b64');
      } else if (mounted) {
        _snack('Картинка не выбрана. Можно указать ссылку.');
      }
    } else if (act == 'url') {
      final ctl = TextEditingController();
      final url = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ссылка на картинку'),
          content: TextField(
            controller: ctl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'https://…'),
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
      if (url != null && url.isNotEmpty) settings.setFace(key, url);
    } else if (act == 'reset') {
      settings.setFace(key, null);
    }
  }

  Future<void> _addCommand() async {
    final name = TextEditingController();
    final prompt = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Своя команда'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(
                labelText: 'Название кнопки',
                hintText: 'Например, «Придумать имя»',
              ),
            ),
            TextField(
              controller: prompt,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Задание для ИИ',
                hintText: 'Придумай 10 имён для второстепенного героя…',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Добавить'),
          ),
        ],
      ),
    );
    if (ok == true &&
        name.text.trim().isNotEmpty &&
        prompt.text.trim().isNotEmpty) {
      settings.change(() {
        settings.commands = [
          ...settings.commands,
          CustomCommand(name.text.trim(), prompt.text.trim()),
        ];
      });
    }
    name.dispose();
    prompt.dispose();
  }

  Future<void> _removeCommand(CustomCommand c) async {
    settings.change(() {
      settings.commands = settings.commands.where((x) => x != c).toList();
    });
  }

  Future<void> _pinDialog({required bool enable}) async {
    final a = TextEditingController();
    final b = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(enable ? 'Включить PIN' : 'Отключить PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!enable)
                TextField(
                  controller: a,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 8,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Текущий PIN'),
                )
              else ...[
                TextField(
                  controller: a,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 8,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'PIN (4–8 цифр)',
                  ),
                ),
                TextField(
                  controller: b,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 8,
                  decoration: const InputDecoration(labelText: 'Повторите PIN'),
                ),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                final pin = a.text.trim();
                if (!enable) {
                  if (AppSettings.hashPin(pin) != settings.pinHash) {
                    setS(() => error = 'Неверный PIN');
                    return;
                  }
                  Navigator.pop(ctx, true);
                  return;
                }
                if (pin.length < 4) {
                  setS(() => error = 'Минимум 4 цифры');
                  return;
                }
                if (pin != b.text.trim()) {
                  setS(() => error = 'PIN не совпадает');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(enable ? 'Включить' : 'Отключить'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      settings.change(() {
        settings.pinHash = enable ? AppSettings.hashPin(a.text.trim()) : '';
      });
      _snack(
        enable
            ? 'PIN включён. Он спросится при следующем запуске.'
            : 'PIN отключён.',
      );
    }
    a.dispose();
    b.dispose();
  }

  Future<void> _exportAll() async {
    try {
      final data = await store.buildExport();
      await shareTextFile(
        filename: 'storynotes-backup.json',
        content: JsonEncoder.withIndent('  ').convert(data),
        mime: 'application/json',
        subject: 'Резервная копия StoryNotes',
      );
    } catch (e) {
      _snack('Не удалось экспортировать: $e');
    }
  }

  Future<void> _backupNow() async {
    try {
      final data = await store.buildExport();
      final file = await writeBackup(data);
      _snack('Копия сохранена: ${p.basename(file.path)}');
    } catch (e) {
      _snack('Не удалось сохранить копию: $e');
    }
  }

  Future<void> _importAll() async {
    try {
      final raw = await pickJsonFile();
      if (raw == null) return;
      final added = await store.importJson(raw);
      _snack('Импортировано заметок: $added');
    } catch (e) {
      _snack('Не удалось импортировать: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget section(String t) => Padding(
          padding: const EdgeInsets.only(top: 26, bottom: 8),
          child: Text(
            t,
            style: TextStyle(fontWeight: FontWeight.w700, color: cs.primary),
          ),
        );
    Widget sliderRow(
      String label,
      double value,
      double min,
      double max, {
      int? divisions,
      String Function(double)? fmt,
      required ValueChanged<double> onChanged,
      double labelWidth = 110,
    }) =>
        Row(
          children: [
            SizedBox(width: labelWidth, child: Text(label)),
            Expanded(
              child: Slider(
                value: value,
                min: min,
                max: max,
                divisions: divisions,
                label: fmt?.call(value) ?? value.toStringAsFixed(0),
                onChanged: onChanged,
              ),
            ),
          ],
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Оформление и настройки')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
          children: [
            section('Тема'),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.light, label: Text('Светлая')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Тёмная')),
                ButtonSegment(value: ThemeMode.system, label: Text('Авто')),
              ],
              selected: {settings.mode},
              onSelectionChanged: (s) =>
                  settings.change(() => settings.mode = s.first),
            ),
            section('Цвет акцента'),
            Wrap(
              spacing: 14,
              children: [
                for (var i = 0; i < accents.length; i++)
                  GestureDetector(
                    onTap: () =>
                        settings.change(() => settings.accentIndex = i),
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: accents[i],
                      child: settings.accentIndex == i
                          ? const Icon(Icons.check, color: Colors.white)
                          : null,
                    ),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Свой цвет акцента'),
              value: settings.accentIndex < 0,
              onChanged: (v) =>
                  settings.change(() => settings.accentIndex = v ? -1 : 0),
            ),
            if (settings.accentIndex < 0)
              sliderRow(
                'Оттенок',
                settings.hue,
                0,
                360,
                divisions: 72,
                fmt: (v) => v.round().toString(),
                onChanged: (v) => settings.change(() => settings.hue = v),
              ),
            section('Вид приложения'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Заметки карточками'),
              value: settings.cards,
              onChanged: (v) => settings.change(() => settings.cards = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Чёрная тема для AMOLED'),
              subtitle: const Text('Работает в тёмной теме'),
              value: settings.amoled,
              onChanged: (v) => settings.change(() => settings.amoled = v),
            ),
            sliderRow(
              'Скругление',
              settings.radius,
              4,
              28,
              onChanged: (v) => settings.change(() => settings.radius = v),
            ),
            Row(
              children: [
                const SizedBox(width: 110, child: Text('Строк превью')),
                Expanded(
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('0')),
                      ButtonSegment(value: 1, label: Text('1')),
                      ButtonSegment(value: 2, label: Text('2')),
                      ButtonSegment(value: 3, label: Text('3')),
                    ],
                    selected: {settings.previewLines},
                    onSelectionChanged: (s) =>
                        settings.change(() => settings.previewLines = s.first),
                  ),
                ),
              ],
            ),
            section('Шрифт историй'),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'sans-serif', label: Text('Прямой')),
                ButtonSegment(value: 'serif', label: Text('Книжный')),
                ButtonSegment(value: 'monospace', label: Text('Печатный')),
              ],
              selected: {settings.font},
              onSelectionChanged: (s) =>
                  settings.change(() => settings.font = s.first),
            ),
            section('Размер текста'),
            Slider(
              value: settings.fontSize,
              min: 14,
              max: 24,
              divisions: 10,
              label: '${settings.fontSize.round()}',
              onChanged: (v) => settings.change(() => settings.fontSize = v),
            ),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(settings.radius),
              ),
              child: Text(
                'Туман пришёл раньше, чем рыбаки успели вернуться к берегу.',
                style: writing(settings.fontSize, height: settings.lineHeight),
              ),
            ),
            section('Межстрочный интервал'),
            Slider(
              value: settings.lineHeight,
              min: 1.3,
              max: 2.1,
              divisions: 8,
              label: settings.lineHeight.toStringAsFixed(1),
              onChanged: (v) => settings.change(() => settings.lineHeight = v),
            ),
            sliderRow(
              'Поля текста',
              settings.margin,
              12,
              40,
              onChanged: (v) => settings.change(() => settings.margin = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Текст по ширине'),
              value: settings.justify,
              onChanged: (v) => settings.change(() => settings.justify = v),
            ),
            section('Фон редактора'),
            Wrap(
              spacing: 14,
              children: [
                for (var i = 0; i < 4; i++)
                  GestureDetector(
                    onTap: () => settings.change(() => settings.paperIndex = i),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: paperColor(context, i) ?? cs.surface,
                        border: Border.all(
                          color: settings.paperIndex == i
                              ? cs.primary
                              : cs.outlineVariant,
                          width: settings.paperIndex == i ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            section('Писательские настройки'),
            SegmentedButton<StatUnit>(
              segments: const [
                ButtonSegment(
                  value: StatUnit.words,
                  icon: Icon(Icons.text_fields, size: 18),
                  label: Text('Слова'),
                ),
                ButtonSegment(
                  value: StatUnit.chars,
                  icon: Icon(Icons.tag, size: 18),
                  label: Text('Символы'),
                ),
              ],
              selected: {settings.statUnit},
              onSelectionChanged: (set) => settings.change(
                () => settings.statUnit = set.first,
              ),
            ),
            sliderRow(
              'Цель в день',
              settings.goalValue
                  .clamp(
                    0,
                    settings.statUnit == StatUnit.words ? 3000 : 50000,
                  )
                  .toDouble(),
              0,
              settings.statUnit == StatUnit.words ? 3000 : 50000,
              divisions: settings.statUnit == StatUnit.words ? 30 : 50,
              fmt: (v) => '${v.round()} ${settings.unitGenitive}',
              onChanged: (v) => settings.change(
                () => settings.setGoalValue(v.round()),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Подсвечивать повторы и слова-паразиты'),
              subtitle: const Text(
                'Волнистая линия в редакторе, без интернета',
              ),
              value: settings.highlightRepeats,
              onChanged: (v) =>
                  settings.change(() => settings.highlightRepeats = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Напоминать о дневной цели'),
              subtitle: Text(
                settings.remind
                    ? 'Баннер в приложении после ${settings.remindTime}, '
                        'если сегодня ещё нет слов'
                    : 'Мягкое напоминание при открытии приложения',
              ),
              value: settings.remind,
              onChanged: (v) => settings.change(() => settings.remind = v),
            ),
            if (settings.remind)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Время напоминания'),
                trailing: Text(
                  settings.remindTime,
                  style: TextStyle(
                    fontSize: 16,
                    color: cs.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: _pickRemindTime,
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Скрывать Markdown-разметку'),
              subtitle: const Text(
                'Символы **, ~~, # не видны, а текст сразу выглядит готовым',
              ),
              value: settings.hideMarkdown,
              onChanged: (v) =>
                  settings.change(() => settings.hideMarkdown = v),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Язык вычитки'),
              trailing: DropdownButton<String>(
                value: settings.proofLang,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 'ru-RU', child: Text('Русский')),
                  DropdownMenuItem(value: 'en-US', child: Text('English')),
                  DropdownMenuItem(value: 'uk-UA', child: Text('Українська')),
                  DropdownMenuItem(value: 'de-DE', child: Text('Deutsch')),
                ],
                onChanged: (v) {
                  if (v != null) settings.change(() => settings.proofLang = v);
                },
              ),
            ),
            section('Резервные копии'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Сохранять копию раз в день'),
              subtitle: const Text(
                'В папке приложения, последние 10 копий. Не заменяет '
                'экспорт библиотеки.',
              ),
              value: settings.autoBackup,
              onChanged: (v) => settings.change(() => settings.autoBackup = v),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.backup_outlined),
              title: const Text('Создать копию сейчас'),
              subtitle:
                  const Text('JSON со всеми заметками, карточками и версиями'),
              trailing: IconButton(
                tooltip: 'Создать',
                onPressed: _backupNow,
                icon: const Icon(Icons.save_alt),
              ),
              onTap: _backupNow,
            ),
            section('Помощник на экране'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Показывать помощника'),
              value: settings.showAssistant,
              onChanged: (v) =>
                  settings.change(() => settings.showAssistant = v),
            ),
            sliderRow(
              'Размер',
              settings.botSize,
              44,
              80,
              labelWidth: 64,
              onChanged: (v) => settings.change(() => settings.botSize = v),
            ),
            sliderRow(
              'Яркость',
              settings.botOpacity,
              0.4,
              1,
              labelWidth: 64,
              onChanged: (v) => settings.change(() => settings.botOpacity = v),
            ),
            Wrap(
              spacing: 12,
              children: [
                for (var i = 0; i < botIcons.length; i++)
                  ChoiceChip(
                    label: Icon(botIcons[i], size: 22),
                    selected: settings.botIcon == i,
                    showCheckmark: false,
                    onSelected: (_) =>
                        settings.change(() => settings.botIcon = i),
                  ),
              ],
            ),
            TextButton.icon(
              onPressed: () => settings.change(() {
                settings.botX = -1;
                settings.botY = -1;
              }),
              icon: const Icon(Icons.restart_alt),
              label: const Text('Вернуть помощника на место по умолчанию'),
            ),
            section('Облик помощника'),
            Text(
              'Добавьте свои картинки для настроений. Если для настроения '
              'картинки нет, показывается «обычная».',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                for (final e in moodNames.entries)
                  GestureDetector(
                    onTap: () => _editFace(e.key),
                    child: Column(
                      children: [
                        BotFace(size: 56, forMood: e.key),
                        const SizedBox(height: 4),
                        Text(e.value, style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Круглая рамка'),
              subtitle: const Text('Выключите для PNG с прозрачным фоном'),
              value: settings.botFrame,
              onChanged: (v) => settings.change(() => settings.botFrame = v),
            ),
            section('Нейросеть'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in presets)
                  ChoiceChip(
                    label: Text(p.name),
                    selected: settings.provider == p.id,
                    showCheckmark: false,
                    onSelected: (_) {
                      settings.change(() => settings.provider = p.id);
                      keyCtl.text = settings.apiKey;
                      modelCtl.text = settings.models[p.id] ?? p.model;
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: keyCtl,
              obscureText: hideKey,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (v) => settings.change(
                () => settings.keys[settings.keyId] = v.trim(),
              ),
              decoration: InputDecoration(
                labelText: 'API-ключ: ${settings.preset.name}',
                helperText: settings.provider == 'gemma'
                    ? 'Тот же ключ, что у Gemini (Google AI Studio).'
                    : settings.preset.site.isEmpty
                        ? 'Ключ вашего сервиса. Хранится только на телефоне.'
                        : 'Ключ создаётся на ${settings.preset.site}. Хранится только на телефоне.',
                helperMaxLines: 3,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(
                    hideKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => hideKey = !hideKey),
                ),
              ),
            ),
            if (settings.provider == 'custom') ...[
              const SizedBox(height: 16),
              TextField(
                controller: urlCtl,
                autocorrect: false,
                keyboardType: TextInputType.url,
                onChanged: (v) =>
                    settings.change(() => settings.customUrl = v.trim()),
                decoration: const InputDecoration(
                  labelText: 'Адрес API',
                  helperText:
                      'Полный адрес в формате OpenAI, например https://…/v1/chat/completions',
                  helperMaxLines: 2,
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: modelCtl,
              autocorrect: false,
              onChanged: (v) => settings.change(
                () => settings.models[settings.provider] = v.trim(),
              ),
              decoration: const InputDecoration(
                labelText: 'Модель',
                helperText:
                    'Названия моделей меняются. Если «модель не найдена» — возьмите актуальное на сайте сервиса.',
                helperMaxLines: 3,
                border: OutlineInputBorder(),
              ),
            ),
            if (settings.preset.models.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final m in settings.preset.models)
                      ActionChip(
                        label: Text(m),
                        onPressed: () {
                          settings.change(
                            () => settings.models[settings.provider] = m,
                          );
                          modelCtl.text = m;
                        },
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: testing ? null : _testConnection,
                  icon: testing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering),
                  label: const Text('Проверить подключение'),
                ),
                const SizedBox(width: 12),
                if (testResult != null)
                  Expanded(
                    child: Text(
                      testResult!,
                      style: TextStyle(
                        color: testResult!.contains('работает')
                            ? cs.primary
                            : cs.error,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Свои команды',
                  style: writing(16, weight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _addCommand,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Добавить'),
                ),
              ],
            ),
            if (settings.commands.isEmpty)
              Text(
                'Добавьте кнопки с собственными заданиями — они появятся у помощника.',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            for (final c in settings.commands)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(c.name),
                subtitle: Text(
                  c.prompt,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => _removeCommand(c),
                ),
              ),
            section('Данные'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.upload_file),
              title: const Text('Экспорт библиотеки'),
              subtitle: const Text(
                'JSON со всеми заметками, карточками и статистикой',
              ),
              onTap: _exportAll,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.download_outlined),
              title: const Text('Импорт из JSON'),
              subtitle: const Text('Добавит данные, не затирая существующие'),
              onTap: _importAll,
            ),
            section('Защита'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_outline),
              title: Text(settings.hasPin ? 'PIN включён' : 'PIN-код'),
              subtitle: Text(
                settings.hasPin
                    ? 'Спрашивается при запуске приложения'
                    : 'Закройте заметки от чужих глаз',
              ),
              trailing: Switch(
                value: settings.hasPin,
                onChanged: (v) => _pinDialog(enable: v),
              ),
            ),
            section('О приложении'),
            Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: Text(
                'StoryNotes 2.0\nЗаметки для писателей с ИИ-помощником.\n\n'
                'Данные хранятся локально в SQLite. API-ключи хранятся в '
                'настройках телефона и никуда не отправляются, кроме выбранного '
                'сервиса ИИ.',
                style: TextStyle(color: cs.onSurfaceVariant, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

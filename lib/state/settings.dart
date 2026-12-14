import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/presets.dart';

const accents = [
  Color(0xFF2F6F73),
  Color(0xFF7B3F6E),
  Color(0xFF34509A),
  Color(0xFF5E7A3A),
  Color(0xFFB07A1F),
];

const defaultTags = ['Фэнтези', 'Детектив', 'Идеи', 'Драма'];
const favFilter = '★ Избранное';

/// Что считается основной единицей статистики и дневной цели.
enum StatUnit {
  words('слова', 'слов'),
  chars('символы', 'символов');

  const StatUnit(this.title, this.genitive);
  final String title;
  final String genitive;
}

/// Пользовательская команда помощника.
class CustomCommand {
  const CustomCommand(this.name, this.prompt);
  final String name;
  final String prompt;

  Map<String, dynamic> toJson() => {'name': name, 'prompt': prompt};

  factory CustomCommand.fromJson(Map<String, dynamic> j) =>
      CustomCommand('${j['name'] ?? 'Команда'}', '${j['prompt'] ?? ''}');
}

class AppSettings extends ChangeNotifier {
  ThemeMode mode = ThemeMode.system;
  int accentIndex = 0, paperIndex = 0, botIcon = 0, previewLines = 2;
  int dailyGoal = 500, dailyCharGoal = 3000;
  StatUnit statUnit = StatUnit.words;
  String font = 'serif', provider = 'gemini', customUrl = '';
  double fontSize = 17,
      lineHeight = 1.65,
      botSize = 60,
      botOpacity = 1,
      hue = 200,
      radius = 14,
      margin = 24;
  bool showAssistant = true,
      botFrame = true,
      cards = false,
      amoled = false,
      justify = false,
      onboarded = false,
      highlightRepeats = true,
      hideMarkdown = true,
      autoBackup = true,
      remind = false;
  String proofLang = 'ru-RU';
  int remindHour = 19, remindMinute = 0;
  double botX = -1, botY = -1; // доля экрана; -1 = позиция по умолчанию
  String pinHash = '';
  Map<String, String> keys = {}, models = {}, faces = {};
  List<CustomCommand> commands = [];

  Timer? _saveTimer;

  Color get accent => accentIndex < 0
      ? HSLColor.fromAHSL(1, hue, 0.5, 0.38).toColor()
      : accents[accentIndex >= accents.length ? 0 : accentIndex];

  Preset get preset =>
      presets.firstWhere((p) => p.id == provider, orElse: () => presets.first);

  String get keyId => preset.keyId ?? provider;
  String get apiKey => keys[keyId] ?? '';

  String get model {
    final m = models[provider];
    return (m == null || m.isEmpty) ? preset.model : m;
  }

  bool get hasPin => pinHash.isNotEmpty;

  /// Текущая дневная цель в выбранной единице.
  int get goalValue => statUnit == StatUnit.words ? dailyGoal : dailyCharGoal;

  String get unitGenitive => statUnit.genitive;

  void setGoalValue(int value) {
    final clean = value.clamp(0, 50000).toInt();
    if (statUnit == StatUnit.words) {
      dailyGoal = clean;
    } else {
      dailyCharGoal = clean;
    }
  }

  String get remindTime => '${remindHour.toString().padLeft(2, '0')}:'
      '${remindMinute.toString().padLeft(2, '0')}';

  static String hashPin(String pin) =>
      sha256.convert(utf8.encode('storynotes:$pin')).toString();

  void change(VoidCallback f) {
    f();
    notifyListeners();
    saveSoon();
  }

  void setFace(String k, String? v) {
    if (v == null) {
      faces.remove(k);
    } else {
      faces[k] = v;
    }
    notifyListeners();
    saveFaces();
  }

  void saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), save);
  }

  Future<void> save() async {
    try {
      final pr = await SharedPreferences.getInstance();
      await pr.setString(
        'settings',
        jsonEncode({
          'mode': mode.index,
          'accent': accentIndex,
          'paper': paperIndex,
          'botIcon': botIcon,
          'preview': previewLines,
          'font': font,
          'provider': provider,
          'url': customUrl,
          'size': fontSize,
          'line': lineHeight,
          'botSize': botSize,
          'botOpacity': botOpacity,
          'hue': hue,
          'radius': radius,
          'margin': margin,
          'bot': showAssistant,
          'frame': botFrame,
          'cards': cards,
          'amoled': amoled,
          'justify': justify,
          'keys': keys,
          'models': models,
          'goal': dailyGoal,
          'charGoal': dailyCharGoal,
          'unit': statUnit.name,
          'botX': botX,
          'botY': botY,
          'onboarded': onboarded,
          'pin': pinHash,
          'repeats': highlightRepeats,
          'hideMarkdown': hideMarkdown,
          'autoBackup': autoBackup,
          'proofLang': proofLang,
          'remind': remind,
          'remindHour': remindHour,
          'remindMinute': remindMinute,
          'commands': commands.map((c) => c.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  Future<void> saveFaces() async {
    try {
      final pr = await SharedPreferences.getInstance();
      await pr.setString('faces', jsonEncode(faces));
    } catch (_) {}
  }

  Future<void> load() async {
    final pr = await SharedPreferences.getInstance();
    final raw = pr.getString('settings');
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        final mi = (j['mode'] as num?)?.toInt() ?? 0;
        mode =
            ThemeMode.values[mi < 0 || mi >= ThemeMode.values.length ? 0 : mi];
        accentIndex = _int(j['accent'], 0);
        paperIndex = _clampInt(j['paper'], 0, 3, 0);
        botIcon = _clampInt(j['botIcon'], 0, 3, 0);
        previewLines = _clampInt(j['preview'], 0, 3, 2);
        font = _str(j['font'], 'serif');
        provider = _str(j['provider'], 'gemini');
        customUrl = _str(j['url'], '');
        fontSize = _clampDouble(j['size'], 14, 24, 17);
        lineHeight = _clampDouble(j['line'], 1.3, 2.1, 1.65);
        botSize = _clampDouble(j['botSize'], 44, 80, 60);
        botOpacity = _clampDouble(j['botOpacity'], 0.4, 1, 1);
        hue = _clampDouble(j['hue'], 0, 360, 200);
        radius = _clampDouble(j['radius'], 4, 28, 14);
        margin = _clampDouble(j['margin'], 12, 40, 24);
        showAssistant = _bool(j['bot'], true);
        botFrame = _bool(j['frame'], true);
        cards = _bool(j['cards'], false);
        amoled = _bool(j['amoled'], false);
        justify = _bool(j['justify'], false);
        dailyGoal = _clampInt(j['goal'], 0, 3000, 500);
        dailyCharGoal = _clampInt(j['charGoal'], 0, 50000, 3000);
        final unit = j['unit'];
        statUnit = unit is String
            ? StatUnit.values.firstWhere(
                (u) => u.name == unit,
                orElse: () => StatUnit.words,
              )
            : StatUnit.values[_clampInt(unit, 0, 1, 0)];
        botX = _dbl(j['botX'], -1);
        botY = _dbl(j['botY'], -1);
        onboarded = _bool(
          j['onboarded'],
          true,
        ); // старым пользователям — без онбординга
        pinHash = _str(j['pin'], '');
        highlightRepeats = _bool(j['repeats'], true);
        hideMarkdown = _bool(j['hideMarkdown'], true);
        autoBackup = _bool(j['autoBackup'], true);
        proofLang = _str(j['proofLang'], 'ru-RU');
        remind = _bool(j['remind'], false);
        remindHour = _clampInt(j['remindHour'], 0, 23, 19);
        remindMinute = _clampInt(j['remindMinute'], 0, 59, 0);
        final cmds = j['commands'];
        if (cmds is List) {
          commands = cmds
              .whereType<Map>()
              .map((e) => CustomCommand.fromJson(Map<String, dynamic>.from(e)))
              .where((c) => c.prompt.trim().isNotEmpty)
              .toList();
        }
        if (j['keys'] is Map) {
          keys = Map<String, String>.from(j['keys'] as Map);
        }
        if (j['models'] is Map) {
          models = Map<String, String>.from(j['models'] as Map);
        }
      } catch (_) {}
    }
    final f = pr.getString('faces');
    if (f != null) {
      try {
        faces = Map<String, String>.from(jsonDecode(f) as Map);
      } catch (_) {}
    }
  }

  static int _int(Object? v, int fallback) => v is num ? v.toInt() : fallback;
  static int _clampInt(Object? v, int min, int max, int fallback) =>
      _int(v, fallback).clamp(min, max).toInt();
  static double _clampDouble(
    Object? v,
    double min,
    double max,
    double fallback,
  ) =>
      _dbl(v, fallback).clamp(min, max).toDouble();
  static double _dbl(Object? v, double fallback) =>
      v is num ? v.toDouble() : fallback;
  static bool _bool(Object? v, bool fallback) => v is bool ? v : fallback;
  static String _str(Object? v, String fallback) => v is String ? v : fallback;
}

final settings = AppSettings();

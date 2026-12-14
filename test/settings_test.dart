import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:story_notes/state/settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppSettings.load', () {
    test('новый пользователь получает онбординг и цель по умолчанию', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final s = AppSettings();
      await s.load();

      expect(s.onboarded, isFalse);
      expect(s.dailyGoal, 500);
      expect(s.hasPin, isFalse);
      expect(s.provider, 'gemini');
      expect(s.font, 'serif');
      expect(s.mode, ThemeMode.system);
      expect(s.statUnit, StatUnit.words);
      expect(s.goalValue, 500);
    });

    test('единица статистики и отдельные цели сохраняются', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final s = AppSettings();
      await s.load();

      s.statUnit = StatUnit.chars;
      s.setGoalValue(3200);
      await s.save();
      expect(s.dailyCharGoal, 3200);
      expect(s.dailyGoal, 500);
      expect(s.goalValue, 3200);
      expect(s.unitGenitive, 'символов');

      final again = AppSettings();
      await again.load();
      expect(again.statUnit, StatUnit.chars);
      expect(again.goalValue, 3200);
    });

    test('старые настройки не запускают онбординг повторно', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'settings': jsonEncode(<String, Object>{
          'mode': 1,
          'provider': 'openai',
          'size': 18,
        }),
      });
      final s = AppSettings();
      await s.load();

      expect(s.onboarded, isTrue);
      expect(s.mode, ThemeMode.light);
      expect(s.provider, 'openai');
      expect(s.fontSize, 18);
    });

    test('испорченные значения не выходят за пределы интерфейса', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'settings': jsonEncode(<String, Object>{
          'mode': 99,
          'paper': 99,
          'botIcon': 99,
          'preview': 99,
          'size': 99,
          'line': 0.1,
          'margin': 1,
          'radius': 99,
          'goal': 99999,
          'botSize': 999,
          'botOpacity': -3,
        }),
      });
      final s = AppSettings();
      await s.load();

      expect(s.mode, ThemeMode.system);
      expect(s.paperIndex, 3);
      expect(s.botIcon, 3);
      expect(s.previewLines, 3);
      expect(s.fontSize, 24);
      expect(s.lineHeight, 1.3);
      expect(s.margin, 12);
      expect(s.radius, 28);
      expect(s.dailyGoal, 3000);
      expect(s.botSize, 80);
      expect(s.botOpacity, 0.4);
    });

    test('пользовательские команды и ключи восстанавливаются', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'settings': jsonEncode(<String, Object>{
          'keys': {'gemini': 'test-key'},
          'models': {'gemini': 'gemini-test'},
          'commands': [
            {'name': 'Имя', 'prompt': 'Придумай имя'},
            {'name': 'Пустая', 'prompt': '   '},
          ],
          'pin': 'abc',
        }),
      });
      final s = AppSettings();
      await s.load();

      expect(s.apiKey, 'test-key');
      expect(s.model, 'gemini-test');
      expect(s.commands, hasLength(1));
      expect(s.commands.first.name, 'Имя');
      expect(s.hasPin, isTrue);
    });

    test('напоминание выключено по умолчанию, а время читается безопасно',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final defaults = AppSettings();
      await defaults.load();
      expect(defaults.remind, isFalse);
      expect(defaults.remindTime, '19:00');

      SharedPreferences.setMockInitialValues(<String, Object>{
        'settings': jsonEncode(<String, Object>{
          'remind': true,
          'remindHour': 99,
          'remindMinute': -5,
        }),
      });
      final s = AppSettings();
      await s.load();
      expect(s.remind, isTrue);
      expect(s.remindHour, 23);
      expect(s.remindMinute, 0);
      expect(s.remindTime, '23:00');
    });
  });

  group('PIN', () {
    test('хэш стабилен и не хранит открытый PIN', () {
      final a = AppSettings.hashPin('1234');
      final b = AppSettings.hashPin('1234');
      final c = AppSettings.hashPin('4321');

      expect(a, b);
      expect(a, isNot(c));
      expect(a, hasLength(64));
      expect(a, isNot(contains('1234')));
    });
  });
}

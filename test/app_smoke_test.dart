import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:story_notes/app.dart';
import 'package:story_notes/models/models.dart';
import 'package:story_notes/screens/editor_screen.dart';
import 'package:story_notes/state/settings.dart';
import 'package:story_notes/state/store.dart';
import 'package:story_notes/widgets/note_tile.dart';

/// Дымовой тест интерфейса: приложение собирается, показывает список,
/// открывает редактор и не падает на реальных виджетах.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() async {
    await store.db.close();
    final path = p.join(
      await databaseFactory.getDatabasesPath(),
      'storynotes.db',
    );
    await databaseFactory.deleteDatabase(path);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings': jsonEncode(<String, Object>{
        'mode': 1,
        'font': 'serif',
        'autoBackup': false,
      }),
      'db_ready': true,
    });
    await settings.load();
    await store.load();
    await store.addNote(
      Note(
        id: 'smoke',
        text: 'Тестовая глава\nТуман пришёл раньше, чем рыбаки.',
        createdAt: DateTime.now(),
        tags: ['Фэнтези'],
      ),
    );
  });

  tearDown(() async {
    await store.db.close();
  });

  testWidgets('главный экран показывает заметку', (tester) async {
    await tester.pumpWidget(const StoryNotesApp(splash: false));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Заметки'), findsWidgets);
    expect(find.text('Тестовая глава'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('напоминание о дневной цели показывается после выбранного часа', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings': jsonEncode(<String, Object>{
        'mode': 1,
        'remind': true,
        'remindHour': 0,
        'remindMinute': 0,
        'autoBackup': false,
      }),
      'db_ready': true,
    });
    await settings.load();

    await tester.pumpWidget(const StoryNotesApp(splash: false));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('Цель на сегодня'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('заметка открывается в редакторе', (tester) async {
    await tester.pumpWidget(const StoryNotesApp(splash: false));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Тестовая глава').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(EditorScreen), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('долгое нажатие включает режим выбора', (tester) async {
    await tester.pumpWidget(const StoryNotesApp(splash: false));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.longPress(find.byType(NoteTile).first);
    await tester.pump();

    expect(find.text('Выбрано: 1'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}

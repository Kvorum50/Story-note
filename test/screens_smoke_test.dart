import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:story_notes/models/models.dart';
import 'package:story_notes/screens/diff_screen.dart';
import 'package:story_notes/screens/entities_screen.dart';
import 'package:story_notes/screens/lock_screen.dart';
import 'package:story_notes/screens/onboarding_screen.dart';
import 'package:story_notes/screens/project_screen.dart';
import 'package:story_notes/screens/settings_screen.dart';
import 'package:story_notes/screens/splash_screen.dart';
import 'package:story_notes/screens/stats_screen.dart';
import 'package:story_notes/screens/timeline_screen.dart';
import 'package:story_notes/screens/trash_screen.dart';
import 'package:story_notes/screens/versions_screen.dart';
import 'package:story_notes/state/settings.dart';
import 'package:story_notes/state/store.dart';
import 'package:story_notes/storage/db.dart';
import 'package:story_notes/theme.dart';

/// Каждый экран собирается без исключений на реальных данных.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Store store;
  late Project project;
  late Note chapter;

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      MaterialApp(theme: buildTheme(Brightness.light), home: screen),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  }

  setUp(() async {
    final path = p.join(
      await databaseFactory.getDatabasesPath(),
      'screens_test.db',
    );
    await databaseFactory.deleteDatabase(path);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings': jsonEncode(<String, Object>{'mode': 1}),
      'db_ready': true,
    });
    await settings.load();
    store = Store(AppDb(fileName: 'screens_test.db'));
    await store.load();

    project = Project(
      id: 'project-1',
      name: 'Серый маяк',
      createdAt: DateTime.now(),
    );
    await store.addProject(project);
    chapter = Note(
      id: 'chapter-1',
      text: 'Глава первая\nТуман пришёл раньше рыбаков.',
      createdAt: DateTime.now(),
      projectId: project.id,
      tags: ['Детектив'],
    );
    await store.addNote(chapter);
    await store.saveEntity(
      Entity(
        id: 'entity-1',
        type: Entity.person,
        name: 'Вейс',
        role: 'Инспектор',
        storyDate: '12.05.1921',
      ),
    );
    await store.trashNote(
      Note(id: 'trash-1', text: 'Черновик', createdAt: DateTime.now()),
    );
  });

  tearDown(() async {
    await store.db.close();
  });

  testWidgets('настройки', (tester) async {
    await pumpScreen(tester, const SettingsScreen());
  });

  testWidgets('статистика', (tester) async {
    await pumpScreen(tester, const StatsScreen());
  });

  testWidgets('карточки', (tester) async {
    await pumpScreen(tester, const EntitiesScreen());
  });

  testWidgets('хронология', (tester) async {
    await pumpScreen(tester, const TimelineScreen());
  });

  testWidgets('корзина', (tester) async {
    await pumpScreen(tester, const TrashScreen());
  });

  testWidgets('произведение и главы', (tester) async {
    await pumpScreen(tester, ProjectScreen(project: project));
  });

  testWidgets('история версий', (tester) async {
    await pumpScreen(tester, VersionsScreen(note: chapter));
  });

  testWidgets('онбординг', (tester) async {
    await pumpScreen(tester, const OnboardingScreen(onDone: _noop));
  });

  testWidgets('экран PIN', (tester) async {
    await pumpScreen(tester, const LockScreen(onUnlock: _noop));
  });

  testWidgets('сравнение версий', (tester) async {
    final oldVersion = NoteVersion(
      noteId: chapter.id,
      text: 'Туман пришёл раньше.\nВейс ждал.',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    );
    final newVersion = NoteVersion(
      noteId: chapter.id,
      text: 'Туман пришёл раньше.\nВейс вернулся.\nМаяк погас.',
      createdAt: DateTime.now(),
    );
    await pumpScreen(
      tester,
      DiffScreen(oldVersion: oldVersion, newVersion: newVersion),
    );
  });

  testWidgets('заставка', (tester) async {
    await pumpScreen(tester, const SplashScreen());
  });
}

void _noop() {}

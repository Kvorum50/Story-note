import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:story_notes/models/models.dart';
import 'package:story_notes/state/store.dart';
import 'package:story_notes/storage/db.dart';

/// Проверяет реальный слой SQLite через FFI-реализацию sqflite.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Store store;

  Future<void> deleteDb() async {
    final path = p.join(
      await databaseFactory.getDatabasesPath(),
      'store_test.db',
    );
    await databaseFactory.deleteDatabase(path);
  }

  setUp(() async {
    await deleteDb();
    // Пустая, но уже инициализированная база: без демо-данных.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'db_ready': true,
    });
    store = Store(AppDb(fileName: 'store_test.db'));
    await store.load();
  });

  tearDown(() async {
    await store.db.close();
  });

  group('Store.load', () {
    test('новый пользователь получает демо-заметки и карточки', () async {
      await store.db.close();
      await deleteDb();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      store = Store(AppDb(fileName: 'store_test.db'));
      await store.load();

      expect(store.loaded, isTrue);
      expect(store.notes, hasLength(3));
      expect(store.entities, isNotEmpty);
      expect(store.notes.any((n) => n.tags.contains('Фэнтези')), isTrue);
      expect(store.allTags, contains('Детектив'));
    });

    test('старые заметки и карточки переносятся из SharedPreferences',
        () async {
      await store.db.close();
      await deleteDb();
      SharedPreferences.setMockInitialValues(<String, Object>{
        'notes': jsonEncode(<Map<String, Object?>>[
          {
            'text': 'Старая заметка',
            'tag': 'Идеи',
            'fav': true,
            'created': '2024-05-01T10:00:00.000',
          },
        ]),
        'entities': jsonEncode(<Map<String, Object?>>[
          {'type': 'person', 'name': 'Мира', 'desc': 'Героиня романа'},
        ]),
      });
      store = Store(AppDb(fileName: 'store_test.db'));
      await store.load();

      expect(store.notes, hasLength(1));
      expect(store.notes.single.text, 'Старая заметка');
      expect(store.notes.single.tags, ['Идеи']);
      expect(store.notes.single.favorite, isTrue);
      expect(store.entities.single.name, 'Мира');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('db_ready'), isTrue);

      // Данные действительно легли в SQLite, а не остались в памяти.
      final fromDb = await store.db.notes();
      expect(fromDb, hasLength(1));
    });

    test('готовую базу повторно не заполняет демо-данными', () async {
      expect(store.notes, isEmpty);
      expect(store.entities, isEmpty);
    });
  });

  group('Заметки', () {
    test('добавление, корзина, восстановление и очистка', () async {
      final note = Note(
        id: 'test-note',
        text: 'Новая глава',
        createdAt: DateTime.now(),
      );
      await store.addNote(note);

      expect(store.active.any((n) => n.id == note.id), isTrue);

      await store.trashNote(note);
      expect(store.active.any((n) => n.id == note.id), isFalse);
      expect(store.trashed.any((n) => n.id == note.id), isTrue);

      await store.restoreNote(note);
      expect(store.active.any((n) => n.id == note.id), isTrue);

      await store.trashNote(note);
      await store.emptyTrash();
      expect(store.notes.any((n) => n.id == note.id), isFalse);
      final fromDb = await store.db.notes();
      expect(fromDb.any((n) => n.id == note.id), isFalse);
    });

    test('правки из редактора сохраняются и попадают в статистику', () async {
      final note = Note(
        id: 'edited',
        text: '',
        createdAt: DateTime.now(),
      );
      await store.addNote(note);

      note.text = 'раз два три';
      store.noteEdited(note, 3);
      await store.flushNow();

      expect(store.wordsToday, 3);
      final saved =
          (await store.db.notes()).firstWhere((n) => n.id == 'edited');
      expect(saved.text, 'раз два три');
    });

    test('заметка со стадией «Готово» не попадает в «Продолжить»', () async {
      final done = Note(
        id: 'done',
        text: 'Финальная сцена',
        createdAt: DateTime.now(),
        status: NoteStatus.done,
      );
      final draft = Note(
        id: 'draft',
        text: 'Черновик сцены',
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      );
      await store.addNote(draft);
      await store.addNote(done);

      expect(store.lastEdited?.id, 'draft');

      await store.setStatus(draft, NoteStatus.done);
      expect(store.lastEdited, isNull);

      await store.setStatus(draft, NoteStatus.revise);
      expect(store.lastEdited?.id, 'draft');
    });

    test('позиция новой главы идёт после существующих', () async {
      final project = Project(
        id: 'p1',
        name: 'Роман',
        createdAt: DateTime.now(),
      );
      await store.addProject(project);
      expect(store.nextPosition('p1'), 0);

      await store.addNote(
        Note(
          id: 'c1',
          text: 'Глава 1',
          createdAt: DateTime.now(),
          projectId: 'p1',
        ),
      );
      expect(store.nextPosition('p1'), 1);
      expect(store.notesForProject('p1'), hasLength(1));
    });
  });

  group('Экспорт и импорт', () {
    test('бэкап переносит заметки в чистую базу', () async {
      final note = Note(
        id: 'backup-1',
        text: 'Глава для импорта',
        createdAt: DateTime.now(),
        tags: ['Драма'],
      );
      await store.addNote(note);
      final dump = await store.buildExport();

      await store.db.close();
      await deleteDb();
      SharedPreferences.setMockInitialValues(<String, Object>{
        'db_ready': true,
      });
      store = Store(AppDb(fileName: 'store_test.db'));
      await store.load();
      expect(store.notes, isEmpty);

      final added = await store.importJson(dump);
      expect(added, 1);
      expect(store.notes.single.id, 'backup-1');
      expect(store.notes.single.tags, ['Драма']);
    });

    test('повторный импорт не создаёт дубликатов', () async {
      await store.addNote(
        Note(id: 'dup', text: 'Глава', createdAt: DateTime.now()),
      );
      final dump = await store.buildExport();
      final added = await store.importJson(dump);
      expect(added, 0);
      expect(store.notes, hasLength(1));
    });
  });

  group('Массовые действия', () {
    test('переносит заметки в произведение и задаёт порядок', () async {
      final project = Project(
        id: 'bulk-project',
        name: 'Сборник',
        createdAt: DateTime.now(),
      );
      await store.addProject(project);
      final a = Note(id: 'bulk-a', text: 'А', createdAt: DateTime.now());
      final b = Note(id: 'bulk-b', text: 'Б', createdAt: DateTime.now());
      await store.addNote(a);
      await store.addNote(b);

      await store.moveNotesToProject([a, b], project.id);
      expect(a.projectId, project.id);
      expect(store.notesForProject(project.id), hasLength(2));
      expect(store.notesForProject(project.id).map((n) => n.id), [
        'bulk-a',
        'bulk-b',
      ]);

      await store.moveNotesToProject([a], null);
      expect(a.projectId, isNull);
      expect(store.notesForProject(project.id), hasLength(1));
    });

    test('добавляет и убирает теги сразу у нескольких заметок', () async {
      final a = Note(id: 'tag-a', text: 'А', createdAt: DateTime.now());
      final b = Note(
        id: 'tag-b',
        text: 'Б',
        createdAt: DateTime.now(),
        tags: ['Драма'],
      );
      await store.addNote(a);
      await store.addNote(b);

      await store.addTagsToNotes([a, b], ['Новое', '  ']);
      expect(a.tags, ['Новое']);
      expect(b.tags, containsAll(<String>['Драма', 'Новое']));
      expect(store.allTags, contains('Новое'));

      await store.removeTagFromNotes([a, b], 'Новое');
      expect(a.tags, isEmpty);
      expect(b.tags, ['Драма']);
    });

    test('отправляет несколько заметок в корзину', () async {
      final a = Note(id: 'trash-a', text: 'А', createdAt: DateTime.now());
      final b = Note(id: 'trash-b', text: 'Б', createdAt: DateTime.now());
      await store.addNote(a);
      await store.addNote(b);

      await store.trashNotes([a, b]);
      expect(store.active, isEmpty);
      expect(store.trashed, hasLength(2));
      final fromDb = await store.db.notes();
      expect(fromDb.where((n) => n.deletedAt != null), hasLength(2));
    });
  });
}

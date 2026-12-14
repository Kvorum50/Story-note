import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// Локальная база SQLite. Одна строка на заметку — библиотека может расти
/// без риска потерять всё из-за одной повреждённой JSON-строки.
class AppDb {
  AppDb({this.fileName = 'storynotes.db'});

  /// Имя файла базы. Отдельное имя в тестах не даёт параллельным наборам
  /// тестов работать с одним и тем же файлом.
  final String fileName;

  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), fileName);
    return openDatabase(
      path,
      version: 3,
      onCreate: (d, version) async {
        await d.execute('''
          CREATE TABLE projects(
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            description TEXT NOT NULL DEFAULT '',
            created TEXT NOT NULL,
            goal INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await d.execute('''
          CREATE TABLE notes(
            id TEXT PRIMARY KEY,
            text TEXT NOT NULL DEFAULT '',
            created TEXT NOT NULL,
            updated TEXT NOT NULL,
            projectId TEXT,
            position INTEGER NOT NULL DEFAULT 0,
            pinned INTEGER NOT NULL DEFAULT 0,
            favorite INTEGER NOT NULL DEFAULT 0,
            deleted TEXT,
            status TEXT NOT NULL DEFAULT 'draft',
            tags TEXT NOT NULL DEFAULT '[]'
          )
        ''');
        await d.execute(
          'CREATE INDEX idx_notes_project ON notes(projectId, position)',
        );
        await d.execute('CREATE INDEX idx_notes_deleted ON notes(deleted)');
        await d.execute('''
          CREATE TABLE versions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            noteId TEXT NOT NULL,
            text TEXT NOT NULL,
            created TEXT NOT NULL,
            name TEXT NOT NULL DEFAULT ''
          )
        ''');
        await d.execute(
          'CREATE INDEX idx_versions_note ON versions(noteId, id)',
        );
        await d.execute('''
          CREATE TABLE entities(
            id TEXT PRIMARY KEY,
            type TEXT NOT NULL,
            name TEXT NOT NULL,
            description TEXT NOT NULL DEFAULT '',
            aliases TEXT NOT NULL DEFAULT '',
            avatar TEXT NOT NULL DEFAULT '',
            role TEXT NOT NULL DEFAULT '',
            age TEXT NOT NULL DEFAULT '',
            storyDate TEXT NOT NULL DEFAULT ''
          )
        ''');
        await d.execute('''
          CREATE TABLE relations(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            fromId TEXT NOT NULL,
            toId TEXT NOT NULL,
            label TEXT NOT NULL DEFAULT ''
          )
        ''');
        await d.execute('''
          CREATE TABLE stats(
            day TEXT PRIMARY KEY,
            words INTEGER NOT NULL DEFAULT 0,
            chars INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await d.execute('''
          CREATE TABLE chat(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            noteId TEXT,
            role TEXT NOT NULL,
            content TEXT NOT NULL,
            created TEXT NOT NULL
          )
        ''');
        await d.execute('CREATE INDEX idx_chat_note ON chat(noteId, id)');
      },
      onUpgrade: (d, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await d.execute(
            "ALTER TABLE notes ADD COLUMN status TEXT NOT NULL DEFAULT 'draft'",
          );
          await d.execute(
            'ALTER TABLE stats ADD COLUMN chars INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 3) {
          await d.execute(
            "ALTER TABLE versions ADD COLUMN name TEXT NOT NULL DEFAULT ''",
          );
        }
      },
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  // ── Загрузка ─────────────────────────────────────────────
  Future<List<Note>> notes() async {
    final rows = await (await db).query('notes', orderBy: 'position, created');
    return rows.map(Note.fromMap).toList();
  }

  Future<List<Project>> projects() async {
    final rows = await (await db).query('projects', orderBy: 'created');
    return rows.map(Project.fromMap).toList();
  }

  Future<List<Entity>> entities() async {
    final rows = await (await db).query('entities', orderBy: 'name');
    return rows.map(Entity.fromMap).toList();
  }

  Future<List<Relation>> relations() async {
    final rows = await (await db).query('relations', orderBy: 'id');
    return rows.map(Relation.fromMap).toList();
  }

  Future<Map<String, int>> stats() async {
    final rows = await (await db).query('stats');
    return {
      for (final r in rows) '${r['day']}': (r['words'] as num?)?.toInt() ?? 0,
    };
  }

  Future<Map<String, int>> charStats() async {
    final rows = await (await db).query('stats');
    return {
      for (final r in rows) '${r['day']}': (r['chars'] as num?)?.toInt() ?? 0,
    };
  }

  Future<List<NoteVersion>> allVersions() async {
    final rows = await (await db).query('versions', orderBy: 'id');
    return rows.map(NoteVersion.fromMap).toList();
  }

  Future<List<ChatMessage>> allChats() async {
    final rows = await (await db).query('chat', orderBy: 'id');
    return rows.map(ChatMessage.fromMap).toList();
  }

  // ── Заметки ──────────────────────────────────────────────
  Future<void> putNote(Note n) async {
    await (await db).insert(
      'notes',
      n.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteNote(String id) async {
    await (await db).delete('notes', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteNotes(Iterable<String> ids) async {
    final d = await db;
    final batch = d.batch();
    for (final id in ids) {
      batch.delete('notes', where: 'id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  // ── Проекты ──────────────────────────────────────────────
  Future<void> putProject(Project p) async {
    await (await db).insert(
      'projects',
      p.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteProject(String id) async {
    final d = await db;
    await d.delete('projects', where: 'id = ?', whereArgs: [id]);
    await d.update(
      'notes',
      {'projectId': null},
      where: 'projectId = ?',
      whereArgs: [id],
    );
  }

  // ── Карточки и связи ─────────────────────────────────────
  Future<void> putEntity(Entity e) async {
    await (await db).insert(
      'entities',
      e.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteEntity(String id) async {
    final d = await db;
    await d.delete('entities', where: 'id = ?', whereArgs: [id]);
    await d.delete(
      'relations',
      where: 'fromId = ? OR toId = ?',
      whereArgs: [id, id],
    );
  }

  Future<Relation> putRelation(Relation r) async {
    final d = await db;
    final id = await d.insert(
      'relations',
      r.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return Relation(
      id: r.id ?? id,
      fromId: r.fromId,
      toId: r.toId,
      label: r.label,
    );
  }

  Future<void> deleteRelation(int id) async {
    await (await db).delete('relations', where: 'id = ?', whereArgs: [id]);
  }

  // ── Статистика ───────────────────────────────────────────
  Future<void> setStats(
    String day, {
    required int words,
    required int chars,
  }) async {
    final d = await db;
    final rows = await d.query(
      'stats',
      columns: ['day'],
      where: 'day = ?',
      whereArgs: [day],
      limit: 1,
    );
    if (rows.isEmpty) {
      await d.insert('stats', {'day': day, 'words': words, 'chars': chars});
    } else {
      await d.update(
        'stats',
        {'words': words, 'chars': chars},
        where: 'day = ?',
        whereArgs: [day],
      );
    }
  }

  // ── Версии ───────────────────────────────────────────────
  Future<NoteVersion?> lastVersion(String noteId) async {
    final rows = await (await db).query(
      'versions',
      where: 'noteId = ?',
      whereArgs: [noteId],
      orderBy: 'id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : NoteVersion.fromMap(rows.first);
  }

  Future<List<NoteVersion>> versions(String noteId) async {
    final rows = await (await db).query(
      'versions',
      where: 'noteId = ?',
      whereArgs: [noteId],
      orderBy: 'id DESC',
    );
    return rows.map(NoteVersion.fromMap).toList();
  }

  Future<void> insertVersion(NoteVersion v) async {
    await (await db).insert('versions', v.toMap());
  }

  Future<void> renameVersion(int id, String name) async {
    await (await db).update(
      'versions',
      {'name': name},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> trimVersions(String noteId, int keep) async {
    await (await db).rawDelete(
      'DELETE FROM versions WHERE noteId = ? AND id NOT IN '
      '(SELECT id FROM versions WHERE noteId = ? ORDER BY id DESC LIMIT ?)',
      [noteId, noteId, keep],
    );
  }

  Future<void> deleteVersions(String noteId) async {
    await (await db).delete(
      'versions',
      where: 'noteId = ?',
      whereArgs: [noteId],
    );
  }

  // ── Чат помощника ────────────────────────────────────────
  Future<List<ChatMessage>> chats(String? noteId) async {
    final d = await db;
    final rows = noteId == null
        ? await d.query('chat', where: 'noteId IS NULL', orderBy: 'id')
        : await d.query(
            'chat',
            where: 'noteId = ?',
            whereArgs: [noteId],
            orderBy: 'id',
          );
    return rows.map(ChatMessage.fromMap).toList();
  }

  Future<ChatMessage> insertChat(ChatMessage m) async {
    final d = await db;
    final id = await d.insert('chat', m.toMap());
    return ChatMessage(
      id: id,
      noteId: m.noteId,
      role: m.role,
      content: m.content,
      createdAt: m.createdAt,
    );
  }

  Future<void> clearChat(String? noteId) async {
    final d = await db;
    if (noteId == null) {
      await d.delete('chat', where: 'noteId IS NULL');
    } else {
      await d.delete('chat', where: 'noteId = ?', whereArgs: [noteId]);
    }
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../storage/db.dart';
import '../utils/text.dart';
import 'settings.dart';

/// Единый источник данных приложения. Пишет изменения в SQLite.
class Store extends ChangeNotifier {
  Store([AppDb? database]) : db = database ?? AppDb();

  final AppDb db;

  List<Note> notes = [];
  List<Project> projects = [];
  List<Entity> entities = [];
  List<Relation> relations = [];
  Map<String, int> stats = {};
  Map<String, int> charStats = {};

  bool loaded = false;

  final Map<String, Note> _dirty = {};
  final Set<String> _statDirty = {};
  Timer? _flushTimer;

  // ── Загрузка и миграция из старой JSON-версии ─────────────
  Future<void> load() async {
    projects = await db.projects();
    notes = await db.notes();
    entities = await db.entities();
    relations = await db.relations();
    stats = await db.stats();
    charStats = await db.charStats();

    final pr = await SharedPreferences.getInstance();
    final ready = pr.getBool('db_ready') ?? false;
    if (!ready) {
      await _migrateLegacy(pr);
      await pr.setBool('db_ready', true);
    }

    await _cleanTrash();
    loaded = true;
    notifyListeners();
  }

  Future<void> _migrateLegacy(SharedPreferences pr) async {
    final hadLegacy = pr.containsKey('notes') || pr.containsKey('entities');
    if (notes.isEmpty) {
      final raw = pr.getString('notes');
      if (raw != null) {
        try {
          final list = jsonDecode(raw) as List;
          for (final item in list) {
            if (item is Map) {
              final n = Note.fromJson(Map<String, dynamic>.from(item));
              notes.add(n);
              await db.putNote(n);
            }
          }
        } catch (_) {}
      }
    }
    if (entities.isEmpty) {
      final raw = pr.getString('entities');
      if (raw != null) {
        try {
          final list = jsonDecode(raw) as List;
          for (final item in list) {
            if (item is Map) {
              final e = Entity.fromJson(Map<String, dynamic>.from(item));
              entities.add(e);
              await db.putEntity(e);
            }
          }
        } catch (_) {}
      }
    }
    if (notes.isEmpty && entities.isEmpty && !hadLegacy) {
      await _seedDemo();
    }
  }

  Future<void> _seedDemo() async {
    final now = DateTime.now();
    final demo = [
      Note(
        id: 'd1',
        text:
            'Хроники Серой гавани\nГлава 1. Туман пришёл раньше, чем рыбаки успели вернуться к берегу, и город на минуту перестал узнавать собственные улицы.',
        createdAt: now.subtract(const Duration(days: 2)),
        tags: ['Фэнтези'],
      ),
      Note(
        id: 'd2',
        text:
            'Дело о пропавшем маяке\nИнспектор Вейс пересчитал ступени дважды. Сорок одна. Вчера их было сорок.',
        createdAt: now.subtract(const Duration(days: 5)),
        tags: ['Детектив'],
      ),
      Note(
        id: 'd3',
        text:
            'Город, где время течёт по улицам\nКаждая улица живёт в своём часовом поясе, а жители договариваются о встречах на перекрёстках.',
        createdAt: now.subtract(const Duration(days: 9)),
        tags: ['Идеи'],
      ),
    ];
    for (final n in demo) {
      notes.add(n);
      await db.putNote(n);
    }
    final demoEntities = [
      Entity(
        id: 'e1',
        type: Entity.place,
        name: 'Серая гавань',
        description: 'Портовый город, где часто бывает туман.',
      ),
      Entity(
        id: 'e2',
        type: Entity.person,
        name: 'Вейс',
        aliases: 'инспектор Вейс',
        role: 'Инспектор',
        description: 'Ведёт дело о пропавшем маяке.',
      ),
    ];
    for (final e in demoEntities) {
      entities.add(e);
      await db.putEntity(e);
    }
  }

  Future<void> _cleanTrash() async {
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final stale = notes
        .where((n) => n.deletedAt != null && n.deletedAt!.isBefore(cutoff))
        .toList();
    for (final n in stale) {
      notes.remove(n);
      await db.deleteNote(n.id);
      await db.deleteVersions(n.id);
      await db.clearChat(n.id);
    }
  }

  // ── Выборки ──────────────────────────────────────────────
  List<Note> get active => notes.where((n) => n.deletedAt == null).toList();
  List<Note> get trashed => notes.where((n) => n.deletedAt != null).toList();

  List<String> get allTags {
    final set = <String>{...defaultTags};
    for (final n in active) {
      set.addAll(n.tags);
    }
    return set.toList()..sort();
  }

  Note? noteById(String id) {
    for (final n in notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  Project? projectById(String id) {
    for (final p in projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  Entity? entityById(String id) {
    for (final e in entities) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<Note> notesForProject(String? projectId) {
    final list = notes
        .where((n) => n.deletedAt == null && n.projectId == projectId)
        .toList();
    list.sort((a, b) {
      final c = a.position.compareTo(b.position);
      return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
    });
    return list;
  }

  List<Note> notesWithoutProject() =>
      notesForProject(null).where((n) => n.tags.isNotEmpty).toList();

  int wordsOfProject(String projectId) =>
      notesForProject(projectId).fold(0, (sum, n) => sum + n.words);

  int charsOfProject(String projectId) =>
      notesForProject(projectId).fold(0, (sum, n) => sum + n.chars);

  int valueOfProject(String projectId) =>
      notesForProject(projectId).fold(0, (sum, n) => sum + valueOf(n));

  int get totalWords => active.fold(0, (sum, n) => sum + n.words);

  int get totalChars => active.fold(0, (sum, n) => sum + n.chars);

  int get wordsToday => stats[todayKey()] ?? 0;

  int get charsToday => charStats[todayKey()] ?? 0;

  /// Значение заметки в выбранной единице.
  int valueOf(Note n) =>
      settings.statUnit == StatUnit.words ? n.words : n.chars;

  /// Сегодняшний прогресс в выбранной единице.
  int get todayValue =>
      settings.statUnit == StatUnit.words ? wordsToday : charsToday;

  int get totalValue =>
      settings.statUnit == StatUnit.words ? totalWords : totalChars;

  int get weekValue {
    final map = settings.statUnit == StatUnit.words ? stats : charStats;
    final now = DateTime.now();
    var sum = 0;
    for (var i = 0; i < 7; i++) {
      final d = DateTime(now.year, now.month, now.day - i);
      sum += map[dayKey(d)] ?? 0;
    }
    return sum;
  }

  /// Последняя изменённая заметка — для карточки «Продолжить».
  /// Готовые главы не предлагаются к продолжению.
  Note? get lastEdited {
    final list = active
        .where(
          (n) => n.text.trim().isNotEmpty && n.status != NoteStatus.done,
        )
        .toList();
    if (list.isEmpty) return null;
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list.first;
  }

  Future<void> setStatus(Note n, NoteStatus status) async {
    n.status = status;
    await saveNote(n);
  }

  int get weekWords {
    final now = DateTime.now();
    var sum = 0;
    for (var i = 0; i < 7; i++) {
      final d = DateTime(now.year, now.month, now.day - i);
      sum += stats[dayKey(d)] ?? 0;
    }
    return sum;
  }

  int get streak {
    var day = DateTime.now();
    if ((stats[dayKey(day)] ?? 0) == 0) {
      day = DateTime(day.year, day.month, day.day - 1);
    }
    var count = 0;
    while ((stats[dayKey(day)] ?? 0) > 0) {
      count++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return count;
  }

  List<Relation> relationsOf(String entityId) => relations
      .where((r) => r.fromId == entityId || r.toId == entityId)
      .toList();

  // ── Заметки ──────────────────────────────────────────────
  Future<void> addNote(Note n) async {
    notes.add(n);
    notifyListeners();
    await db.putNote(n);
  }

  Future<void> saveNote(Note n) async {
    final i = notes.indexWhere((x) => x.id == n.id);
    if (i < 0) {
      notes.add(n);
    } else {
      notes[i] = n;
    }
    notifyListeners();
    await db.putNote(n);
  }

  Future<void> trashNote(Note n) async {
    n.deletedAt = DateTime.now();
    await saveNote(n);
  }

  Future<void> restoreNote(Note n) async {
    n.deletedAt = null;
    await saveNote(n);
  }

  Future<void> deleteNoteForever(Note n) async {
    notes.removeWhere((x) => x.id == n.id);
    notifyListeners();
    await db.deleteNote(n.id);
    await db.deleteVersions(n.id);
    await db.clearChat(n.id);
  }

  Future<void> emptyTrash() async {
    final list = trashed;
    notes.removeWhere((n) => n.deletedAt != null);
    notifyListeners();
    await db.deleteNotes(list.map((n) => n.id));
    for (final n in list) {
      await db.deleteVersions(n.id);
      await db.clearChat(n.id);
    }
  }

  /// Переносит заметки в произведение (null — без произведения).
  Future<void> moveNotesToProject(
      Iterable<Note> list, String? projectId) async {
    var position = projectId == null ? 0 : nextPosition(projectId);
    for (final n in list) {
      n.projectId = projectId;
      if (projectId != null) n.position = position++;
      await db.putNote(n);
    }
    notifyListeners();
  }

  /// Добавляет теги сразу нескольким заметкам.
  Future<void> addTagsToNotes(
      Iterable<Note> list, Iterable<String> tags) async {
    final clean = tags.map((t) => t.trim()).where((t) => t.isNotEmpty);
    if (clean.isEmpty) return;
    for (final n in list) {
      n.tags = <String>{...n.tags, ...clean}.toList();
      await db.putNote(n);
    }
    notifyListeners();
  }

  /// Убирает тег у нескольких заметок.
  Future<void> removeTagFromNotes(Iterable<Note> list, String tag) async {
    for (final n in list) {
      if (!n.tags.contains(tag)) continue;
      n.tags = n.tags.where((t) => t != tag).toList();
      await db.putNote(n);
    }
    notifyListeners();
  }

  /// Отправляет несколько заметок в корзину одним действием.
  Future<void> trashNotes(Iterable<Note> list) async {
    final now = DateTime.now();
    for (final n in list) {
      n.deletedAt = now;
      await db.putNote(n);
    }
    notifyListeners();
  }

  /// Вызывается редактором на каждое изменение текста.
  void noteEdited(Note n, int delta, {int deltaChars = 0}) {
    n.updatedAt = DateTime.now();
    if (delta != 0 || deltaChars != 0) {
      final key = todayKey();
      stats[key] = math.max(0, (stats[key] ?? 0) + delta);
      charStats[key] = math.max(0, (charStats[key] ?? 0) + deltaChars);
      _statDirty.add(key);
    }
    _dirty[n.id] = n;
    _flushTimer?.cancel();
    _flushTimer = Timer(const Duration(milliseconds: 700), _flush);
  }

  Future<void> _flush() async {
    if (_dirty.isEmpty && _statDirty.isEmpty) return;
    final dirty = List<Note>.from(_dirty.values);
    final statDays = Set<String>.from(_statDirty);
    _dirty.clear();
    _statDirty.clear();
    for (final n in dirty) {
      await db.putNote(n);
    }
    for (final day in statDays) {
      await db.setStats(
        day,
        words: stats[day] ?? 0,
        chars: charStats[day] ?? 0,
      );
    }
    notifyListeners();
  }

  Future<void> flushNow() async {
    _flushTimer?.cancel();
    await _flush();
  }

  Future<void> snapshot(Note n, {bool force = false, String name = ''}) async {
    try {
      final last = await db.lastVersion(n.id);
      if (last != null && last.text == n.text && name.isEmpty) return;
      if (!force &&
          last != null &&
          DateTime.now().difference(last.createdAt).inMinutes < 5) {
        return;
      }
      await db.insertVersion(
        NoteVersion(
          noteId: n.id,
          text: n.text,
          createdAt: DateTime.now(),
          name: name,
        ),
      );
      await db.trimVersions(n.id, 50);
    } catch (_) {}
  }

  Future<List<NoteVersion>> versionsOf(String noteId) => db.versions(noteId);

  Future<void> nameVersion(NoteVersion v, String name) async {
    if (v.id == null) return;
    await db.renameVersion(v.id!, name);
  }

  Future<void> renameNoteFromVersion(Note n, NoteVersion v) async {
    n.text = v.text;
    n.updatedAt = DateTime.now();
    await saveNote(n);
    await snapshot(n, force: true);
  }

  // ── Проекты ──────────────────────────────────────────────
  int nextPosition(String projectId) {
    final list = notesForProject(projectId);
    if (list.isEmpty) return 0;
    return list.map((n) => n.position).reduce(math.max) + 1;
  }

  Future<void> addProject(Project p) async {
    projects.add(p);
    notifyListeners();
    await db.putProject(p);
  }

  Future<void> saveProject(Project p) async {
    final i = projects.indexWhere((x) => x.id == p.id);
    if (i < 0) {
      projects.add(p);
    } else {
      projects[i] = p;
    }
    notifyListeners();
    await db.putProject(p);
  }

  Future<void> deleteProject(Project p) async {
    projects.removeWhere((x) => x.id == p.id);
    for (final n in notes) {
      if (n.projectId == p.id) {
        n.projectId = null;
        await db.putNote(n);
      }
    }
    notifyListeners();
    await db.deleteProject(p.id);
  }

  Future<void> reorderNotes(List<Note> ordered) async {
    for (var i = 0; i < ordered.length; i++) {
      ordered[i].position = i;
      await db.putNote(ordered[i]);
    }
    notifyListeners();
  }

  // ── Карточки и связи ─────────────────────────────────────
  Future<void> saveEntity(Entity e) async {
    final i = entities.indexWhere((x) => x.id == e.id);
    if (i < 0) {
      entities.add(e);
    } else {
      entities[i] = e;
    }
    notifyListeners();
    await db.putEntity(e);
  }

  Future<void> deleteEntity(Entity e) async {
    entities.removeWhere((x) => x.id == e.id);
    relations.removeWhere((r) => r.fromId == e.id || r.toId == e.id);
    notifyListeners();
    await db.deleteEntity(e.id);
  }

  Future<void> saveRelation(Relation r) async {
    final saved = await db.putRelation(r);
    final i = relations.indexWhere((x) => x.id == saved.id);
    if (i < 0) {
      relations.add(saved);
    } else {
      relations[i] = saved;
    }
    notifyListeners();
  }

  Future<void> deleteRelation(Relation r) async {
    relations.removeWhere((x) => x.id == r.id);
    notifyListeners();
    if (r.id != null) await db.deleteRelation(r.id!);
  }

  // ── Чат ──────────────────────────────────────────────────
  Future<List<ChatMessage>> chatsFor(String? noteId) => db.chats(noteId);

  Future<ChatMessage> addChat(ChatMessage m) async {
    final saved = await db.insertChat(m);
    return saved;
  }

  Future<void> clearChat(String? noteId) async {
    await db.clearChat(noteId);
  }

  // ── Экспорт / импорт ─────────────────────────────────────
  Future<Map<String, dynamic>> buildExport() async {
    final versions = await db.allVersions();
    return {
      'app': 'storynotes',
      'version': 2,
      'exported': DateTime.now().toIso8601String(),
      'projects': projects.map((e) => e.toJson()).toList(),
      'notes': notes.map((e) => e.toJson()).toList(),
      'entities': entities.map((e) => e.toJson()).toList(),
      'relations': relations.map((e) => e.toJson()).toList(),
      'stats': stats,
      'charStats': charStats,
      'versions': versions.map((e) => e.toJson()).toList(),
    };
  }

  /// Импорт понимает и новый бэкап, и старый список заметок.
  Future<int> importJson(dynamic raw) async {
    final map =
        raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final list = raw is List ? raw : (map['notes'] as List? ?? const []);
    final existing = notes.map((n) => n.id).toSet();
    final newIds = <String>{};
    var added = 0;

    for (final item in list) {
      if (item is! Map) continue;
      final n = Note.fromJson(Map<String, dynamic>.from(item));
      if (existing.contains(n.id)) continue;
      notes.add(n);
      existing.add(n.id);
      newIds.add(n.id);
      await db.putNote(n);
      added++;
    }

    final projList = map['projects'] as List? ?? const [];
    final projIds = projects.map((p) => p.id).toSet();
    for (final item in projList) {
      if (item is! Map) continue;
      final p = Project.fromJson(Map<String, dynamic>.from(item));
      if (projIds.contains(p.id)) continue;
      projects.add(p);
      projIds.add(p.id);
      await db.putProject(p);
    }

    final entList = map['entities'] as List? ?? const [];
    final entIds = entities.map((e) => e.id).toSet();
    for (final item in entList) {
      if (item is! Map) continue;
      final e = Entity.fromJson(Map<String, dynamic>.from(item));
      if (entIds.contains(e.id)) continue;
      entities.add(e);
      entIds.add(e.id);
      await db.putEntity(e);
    }

    final relList = map['relations'] as List? ?? const [];
    final relIds = relations.map((r) => r.id).whereType<int>().toSet();
    for (final item in relList) {
      if (item is! Map) continue;
      final r = Relation.fromJson(Map<String, dynamic>.from(item));
      if (r.id != null && relIds.contains(r.id)) continue;
      if (!entIds.contains(r.fromId) || !entIds.contains(r.toId)) continue;
      final saved = await db.putRelation(
        Relation(fromId: r.fromId, toId: r.toId, label: r.label),
      );
      relations.add(saved);
    }

    final touchedStats = <String>{};
    final st = map['stats'];
    if (st is Map) {
      for (final entry in st.entries) {
        final key = '${entry.key}';
        final value = entry.value;
        if (value is! num) continue;
        final v = value.toInt();
        if (v > (stats[key] ?? 0)) {
          stats[key] = v;
          touchedStats.add(key);
        }
      }
    }
    final cst = map['charStats'];
    if (cst is Map) {
      for (final entry in cst.entries) {
        final key = '${entry.key}';
        final value = entry.value;
        if (value is! num) continue;
        final v = value.toInt();
        if (v > (charStats[key] ?? 0)) {
          charStats[key] = v;
          touchedStats.add(key);
        }
      }
    }
    for (final key in touchedStats) {
      await db.setStats(
        key,
        words: stats[key] ?? 0,
        chars: charStats[key] ?? 0,
      );
    }

    final verList = map['versions'] as List? ?? const [];
    for (final item in verList) {
      if (item is! Map) continue;
      final v = NoteVersion.fromJson(Map<String, dynamic>.from(item));
      if (!newIds.contains(v.noteId)) continue;
      await db.insertVersion(
        NoteVersion(noteId: v.noteId, text: v.text, createdAt: v.createdAt),
      );
    }

    notifyListeners();
    return added;
  }
}

/// Глобальный синглтон приложения. В тестах можно подменить на экземпляр
/// со своей базой, чтобы файлы разных наборов не пересекались.
Store store = Store();

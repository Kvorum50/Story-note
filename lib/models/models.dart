import 'dart:convert';

import '../utils/text.dart';

/// Стадия главы/сцены на доске произведения.
enum NoteStatus {
  idea('Идея'),
  draft('Черновик'),
  revise('Правка'),
  done('Готово');

  const NoteStatus(this.label);
  final String label;

  static NoteStatus parse(Object? value) {
    final raw = '$value';
    for (final s in NoteStatus.values) {
      if (s.name == raw) return s;
    }
    return NoteStatus.draft;
  }
}

/// Одна заметка. В проекте заметка = глава/сцена.
class Note {
  Note({
    required this.id,
    this.text = '',
    required this.createdAt,
    DateTime? updatedAt,
    this.projectId,
    this.position = 0,
    this.pinned = false,
    this.favorite = false,
    this.deletedAt,
    this.status = NoteStatus.draft,
    List<String>? tags,
  })  : updatedAt = updatedAt ?? createdAt,
        tags = tags ?? <String>[];

  final String id;
  String text;
  DateTime createdAt;
  DateTime updatedAt;
  String? projectId;
  int position;
  bool pinned;
  bool favorite;
  DateTime? deletedAt;
  NoteStatus status;
  List<String> tags;

  int get words => countWords(text);
  int get chars => text.length;
  int get readingMinutes => words <= 0 ? 0 : (words / 200).ceil();

  String get title {
    final first = text.trim().split('\n').first;
    final clean = stripMarkdown(first);
    return clean.isEmpty ? 'Без названия' : clean;
  }

  String get preview {
    final rest = text.trim().split('\n').skip(1).join(' ');
    return stripMarkdown(rest).replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool mentions(Entity e) => e.mentionedIn(text);

  Note copy() => Note(
        id: id,
        text: text,
        createdAt: createdAt,
        updatedAt: updatedAt,
        projectId: projectId,
        position: position,
        pinned: pinned,
        favorite: favorite,
        deletedAt: deletedAt,
        status: status,
        tags: List<String>.from(tags),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'text': text,
        'created': createdAt.toIso8601String(),
        'updated': updatedAt.toIso8601String(),
        'projectId': projectId,
        'position': position,
        'pinned': pinned ? 1 : 0,
        'favorite': favorite ? 1 : 0,
        'deleted': deletedAt?.toIso8601String(),
        'status': status.name,
        'tags': jsonEncode(tags),
      };

  factory Note.fromMap(Map<String, Object?> m) => Note(
        id: '${m['id']}',
        text: (m['text'] ?? '') as String,
        createdAt: _date(m['created']) ?? DateTime.now(),
        updatedAt: _date(m['updated']),
        projectId: m['projectId'] as String?,
        position: (m['position'] as num?)?.toInt() ?? 0,
        pinned: (m['pinned'] as num? ?? 0) != 0,
        favorite: (m['favorite'] as num? ?? 0) != 0,
        deletedAt: _date(m['deleted']),
        status: NoteStatus.parse(m['status']),
        tags: _tags(m['tags']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'created': createdAt.toIso8601String(),
        'updated': updatedAt.toIso8601String(),
        'projectId': projectId,
        'position': position,
        'pinned': pinned,
        'favorite': favorite,
        'deleted': deletedAt?.toIso8601String(),
        'status': status.name,
        'tags': tags,
      };

  /// Понимает и новый формат, и старый ({created, tag, fav}).
  factory Note.fromJson(Map<String, dynamic> j) {
    final rawTags = j['tags'] ?? j['tag'];
    return Note(
      id: '${j['id'] ?? DateTime.now().microsecondsSinceEpoch}',
      text: (j['text'] ?? '') as String,
      createdAt: _date(j['created'] ?? j['createdAt']) ?? DateTime.now(),
      updatedAt: _date(j['updated'] ?? j['updatedAt']),
      projectId: j['projectId'] as String?,
      position: (j['position'] as num?)?.toInt() ?? 0,
      pinned: j['pinned'] == true,
      favorite: j['fav'] == true || j['favorite'] == true,
      deletedAt: _date(j['deleted'] ?? j['deletedAt']),
      status: NoteStatus.parse(j['status']),
      tags: _tags(rawTags),
    );
  }
}

DateTime? _date(Object? v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

List<String> _tags(Object? raw) {
  if (raw == null) return <String>[];
  if (raw is List) {
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
  }
  final s = raw.toString().trim();
  if (s.isEmpty) return <String>[];
  if (s.startsWith('[')) {
    try {
      final list = jsonDecode(s);
      if (list is List) {
        return list
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toSet()
            .toList();
      }
    } catch (_) {}
  }
  return s
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toSet()
      .toList();
}

class NoteVersion {
  NoteVersion({
    this.id,
    required this.noteId,
    required this.text,
    required this.createdAt,
    this.name = '',
  });

  final int? id;
  final String noteId;
  final String text;
  final DateTime createdAt;
  final String name;

  int get words => countWords(text);

  String get title {
    final clean = stripMarkdown(text.trim().split('\n').first);
    return clean.isEmpty ? 'Без названия' : clean;
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'noteId': noteId,
        'text': text,
        'created': createdAt.toIso8601String(),
        'name': name,
      };

  String get label => name.trim().isEmpty ? title : name.trim();

  NoteVersion copyWith({String? name}) => NoteVersion(
        id: id,
        noteId: noteId,
        text: text,
        createdAt: createdAt,
        name: name ?? this.name,
      );

  factory NoteVersion.fromMap(Map<String, Object?> m) => NoteVersion(
        id: (m['id'] as num?)?.toInt(),
        noteId: '${m['noteId']}',
        text: (m['text'] ?? '') as String,
        createdAt: _date(m['created']) ?? DateTime.now(),
        name: '${m['name'] ?? ''}',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'noteId': noteId,
        'text': text,
        'created': createdAt.toIso8601String(),
        'name': name,
      };

  factory NoteVersion.fromJson(Map<String, dynamic> j) => NoteVersion(
        id: (j['id'] as num?)?.toInt(),
        noteId: '${j['noteId']}',
        text: (j['text'] ?? '') as String,
        createdAt: _date(j['created']) ?? DateTime.now(),
        name: '${j['name'] ?? ''}',
      );
}

/// Произведение: роман, повесть, рассказ, сборник.
class Project {
  Project({
    required this.id,
    required this.name,
    this.description = '',
    required this.createdAt,
    this.goal = 0,
  });

  final String id;
  String name;
  String description;
  DateTime createdAt;
  int goal;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'description': description,
        'created': createdAt.toIso8601String(),
        'goal': goal,
      };

  factory Project.fromMap(Map<String, Object?> m) => Project(
        id: '${m['id']}',
        name: '${m['name'] ?? 'Без названия'}',
        description: '${m['description'] ?? ''}',
        createdAt: _date(m['created']) ?? DateTime.now(),
        goal: (m['goal'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'created': createdAt.toIso8601String(),
        'goal': goal,
      };

  factory Project.fromJson(Map<String, dynamic> j) => Project(
        id: '${j['id'] ?? DateTime.now().microsecondsSinceEpoch}',
        name: '${j['name'] ?? 'Без названия'}',
        description: '${j['description'] ?? ''}',
        createdAt: _date(j['created'] ?? j['createdAt']) ?? DateTime.now(),
        goal: (j['goal'] as num?)?.toInt() ?? 0,
      );
}

/// Карточка персонажа, места или события.
class Entity {
  Entity({
    required this.id,
    required this.type,
    required this.name,
    this.description = '',
    this.aliases = '',
    this.avatar = '',
    this.role = '',
    this.age = '',
    this.storyDate = '',
  });

  static const person = 'Персонаж';
  static const place = 'Место';
  static const event = 'Событие';
  static const types = [person, place, event];

  final String id;
  String type;
  String name;
  String description;
  String aliases; // другие имена через запятую
  String avatar; // b64:… или https://…
  String role; // роль в истории
  String age; // возраст
  String storyDate; // дата внутри сюжета (для событий)

  List<String> get names => [
        name,
        ...aliases.split(','),
      ].map((s) => s.trim().toLowerCase()).where((s) => s.isNotEmpty).toList();

  String get initials {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    final first = parts.first.substring(0, 1);
    final last = parts.last.substring(0, 1);
    return '$first$last'.toUpperCase();
  }

  bool mentionedIn(String text) {
    final t = text.toLowerCase();
    return names.any(t.contains);
  }

  DateTime? get date => parseLooseDate(storyDate);

  Map<String, Object?> toMap() => {
        'id': id,
        'type': type,
        'name': name,
        'description': description,
        'aliases': aliases,
        'avatar': avatar,
        'role': role,
        'age': age,
        'storyDate': storyDate,
      };

  factory Entity.fromMap(Map<String, Object?> m) => Entity(
        id: '${m['id']}',
        type: '${m['type'] ?? person}',
        name: '${m['name'] ?? ''}',
        description: '${m['description'] ?? ''}',
        aliases: '${m['aliases'] ?? ''}',
        avatar: '${m['avatar'] ?? ''}',
        role: '${m['role'] ?? ''}',
        age: '${m['age'] ?? ''}',
        storyDate: '${m['storyDate'] ?? ''}',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'name': name,
        'description': description,
        'aliases': aliases,
        'avatar': avatar,
        'role': role,
        'age': age,
        'storyDate': storyDate,
      };

  factory Entity.fromJson(Map<String, dynamic> j) => Entity(
        id: '${j['id'] ?? DateTime.now().microsecondsSinceEpoch}',
        type: '${j['type'] ?? person}',
        name: '${j['name'] ?? ''}',
        description: '${j['description'] ?? j['desc'] ?? ''}',
        aliases: '${j['aliases'] ?? ''}',
        avatar: '${j['avatar'] ?? ''}',
        role: '${j['role'] ?? ''}',
        age: '${j['age'] ?? ''}',
        storyDate: '${j['storyDate'] ?? ''}',
      );
}

/// Связь между карточками: «Вейс — брат Марты».
class Relation {
  Relation({
    this.id,
    required this.fromId,
    required this.toId,
    required this.label,
  });

  final int? id;
  final String fromId;
  final String toId;
  String label;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'fromId': fromId,
        'toId': toId,
        'label': label,
      };

  factory Relation.fromMap(Map<String, Object?> m) => Relation(
        id: (m['id'] as num?)?.toInt(),
        fromId: '${m['fromId']}',
        toId: '${m['toId']}',
        label: '${m['label'] ?? ''}',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fromId': fromId,
        'toId': toId,
        'label': label,
      };

  factory Relation.fromJson(Map<String, dynamic> j) => Relation(
        id: (j['id'] as num?)?.toInt(),
        fromId: '${j['fromId']}',
        toId: '${j['toId']}',
        label: '${j['label'] ?? ''}',
      );
}

class ChatMessage {
  ChatMessage({
    this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.noteId,
  });

  final int? id;
  final String role; // user | assistant
  final String content;
  final DateTime createdAt;
  final String? noteId;

  bool get isUser => role == 'user';

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'noteId': noteId,
        'role': role,
        'content': content,
        'created': createdAt.toIso8601String(),
      };

  factory ChatMessage.fromMap(Map<String, Object?> m) => ChatMessage(
        id: (m['id'] as num?)?.toInt(),
        noteId: m['noteId'] as String?,
        role: '${m['role'] ?? 'assistant'}',
        content: '${m['content'] ?? ''}',
        createdAt: _date(m['created']) ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'noteId': noteId,
        'role': role,
        'content': content,
        'created': createdAt.toIso8601String(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: (j['id'] as num?)?.toInt(),
        noteId: j['noteId'] as String?,
        role: '${j['role'] ?? 'assistant'}',
        content: '${j['content'] ?? ''}',
        createdAt: _date(j['created']) ?? DateTime.now(),
      );
}

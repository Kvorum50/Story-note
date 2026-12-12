import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:story_notes/models/models.dart';

void main() {
  group('Note', () {
    test('заголовок и превью очищаются от разметки', () {
      final n = Note(
        id: '1',
        text: '# Глава первая\n\n**Туман** пришёл раньше, чем рыбаки.',
        createdAt: DateTime(2026, 1, 1),
      );
      expect(n.title, 'Глава первая');
      expect(n.preview, 'Туман пришёл раньше, чем рыбаки.');
      expect(n.title, isNot(contains('#')));
    });

    test('пустая заметка получает название по умолчанию', () {
      final n = Note(id: '1', createdAt: DateTime(2026, 1, 1));
      expect(n.title, 'Без названия');
      expect(n.words, 0);
      expect(n.readingMinutes, 0);
    });

    test('сериализация в JSON и обратно сохраняет поля', () {
      final n = Note(
        id: 'n1',
        text: 'Текст',
        createdAt: DateTime(2026, 1, 2),
        updatedAt: DateTime(2026, 1, 3),
        projectId: 'p1',
        position: 4,
        pinned: true,
        favorite: true,
        tags: ['Фэнтези', 'Идеи'],
      );
      final copy = Note.fromJson(n.toJson());
      expect(copy.id, n.id);
      expect(copy.text, n.text);
      expect(copy.createdAt, n.createdAt);
      expect(copy.updatedAt, n.updatedAt);
      expect(copy.projectId, n.projectId);
      expect(copy.position, n.position);
      expect(copy.pinned, isTrue);
      expect(copy.favorite, isTrue);
      expect(copy.tags, ['Фэнтези', 'Идеи']);
    });

    test('понимает старый формат с одним тегом и fav', () {
      final n = Note.fromJson({
        'id': 'old',
        'text': 'Старая заметка',
        'created': '2026-01-01T10:00:00.000',
        'updated': '2026-01-01T10:00:00.000',
        'tag': 'Детектив',
        'fav': true,
      });
      expect(n.tags, ['Детектив']);
      expect(n.favorite, isTrue);
    });

    test('читает теги из строки JSON в SQLite-строке', () {
      final n = Note.fromMap({
        'id': 'db1',
        'text': 'Текст',
        'created': '2026-01-01T00:00:00.000',
        'updated': '2026-01-01T00:00:00.000',
        'position': 2,
        'pinned': 1,
        'favorite': 0,
        'tags': jsonEncode(['Драма']),
      });
      expect(n.tags, ['Драма']);
      expect(n.position, 2);
      expect(n.pinned, isTrue);
      expect(n.favorite, isFalse);
    });

    test('копия не делит список тегов с оригиналом', () {
      final n = Note(id: '1', createdAt: DateTime(2026, 1, 1), tags: ['Идеи']);
      final copy = n.copy()..tags.add('Драма');
      expect(n.tags, ['Идеи']);
      expect(copy.tags, ['Идеи', 'Драма']);
    });
  });

  group('Entity', () {
    test('ищет упоминание по имени и псевдониму без учёта регистра', () {
      final e = Entity(
        id: 'e1',
        type: Entity.person,
        name: 'Вейс',
        aliases: 'инспектор, сыщик',
      );
      expect(e.mentionedIn('Инспектор Вейс вошёл в комнату.'), isTrue);
      expect(e.mentionedIn('Сыщик молчал.'), isTrue);
      expect(e.mentionedIn('Марта ждала.'), isFalse);
    });

    test('понимает старое поле desc', () {
      final e = Entity.fromJson({
        'id': 'e1',
        'type': 'Место',
        'name': 'Серая гавань',
        'desc': 'Портовый город.',
        'aliases': '',
      });
      expect(e.description, 'Портовый город.');
    });

    test('разбирает дату сюжета', () {
      final e = Entity(
        id: 'e1',
        type: Entity.event,
        name: 'Битва',
        storyDate: '12.05.1247',
      );
      expect(e.date, DateTime(1247, 5, 12));
      expect(e.date, isNotNull);
    });

    test('дата сюжета может отсутствовать', () {
      final e = Entity(id: 'e1', type: Entity.event, name: 'Событие');
      expect(e.date, isNull);
    });

    test('инициалы для одного и двух слов', () {
      expect(Entity(id: '1', type: Entity.person, name: 'Вейс').initials, 'В');
      expect(
        Entity(id: '2', type: Entity.person, name: 'Марта Вейс').initials,
        'МВ',
      );
    });
  });

  group('Project, Relation, ChatMessage', () {
    test('проект переживает сериализацию', () {
      final p = Project(
        id: 'p1',
        name: 'Роман',
        description: 'Описание',
        createdAt: DateTime(2026, 2, 3),
        goal: 50000,
      );
      final copy = Project.fromJson(p.toJson());
      expect(copy.id, p.id);
      expect(copy.name, p.name);
      expect(copy.description, p.description);
      expect(copy.createdAt, p.createdAt);
      expect(copy.goal, p.goal);
    });

    test('связь переживает сериализацию', () {
      final r = Relation(id: 7, fromId: 'a', toId: 'b', label: 'брат');
      final copy = Relation.fromJson(r.toJson());
      expect(copy.id, 7);
      expect(copy.fromId, 'a');
      expect(copy.toId, 'b');
      expect(copy.label, 'брат');
    });

    test('сообщение чата переживает сериализацию', () {
      final m = ChatMessage(
        id: 3,
        role: 'user',
        content: 'Привет',
        createdAt: DateTime(2026, 2, 3),
        noteId: 'n1',
      );
      final copy = ChatMessage.fromJson(m.toJson());
      expect(copy.id, 3);
      expect(copy.isUser, isTrue);
      expect(copy.content, 'Привет');
      expect(copy.noteId, 'n1');
      expect(copy.createdAt, m.createdAt);
    });
  });

  group('NoteVersion', () {
    test('считает слова и берёт заголовок из текста', () {
      final v = NoteVersion(
        noteId: 'n1',
        text: '# Версия\n\nТекст версии',
        createdAt: DateTime(2026, 1, 1),
      );
      expect(v.title, 'Версия');
      expect(v.words, 3);
    });
  });
}

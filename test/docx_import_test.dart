import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_notes/utils/docx.dart';
import 'package:story_notes/utils/import.dart';
import 'package:story_notes/utils/pdf_export.dart';

void main() {
  String textOf(Archive archive, String name) {
    final file = archive.files.firstWhere((f) => f.name == name);
    return utf8.decode(file.content as List<int>);
  }

  group('DOCX', () {
    test('содержит обязательные части пакета', () {
      final bytes = buildDocx(
        title: 'Серый маяк',
        author: 'Kvorum',
        chapters: [
          DocxChapter(title: 'Глава 1', body: 'Туман пришёл раньше.'),
          DocxChapter(title: 'Глава 2', body: '**Вейс** вернулся.'),
        ],
        modified: DateTime.utc(2026, 12, 14, 9),
      );
      expect(looksLikeValidDocx(bytes), isTrue);

      final archive = ZipDecoder().decodeBytes(bytes);
      expect(
        archive.files.map((f) => f.name),
        containsAll(<String>[
          '[Content_Types].xml',
          '_rels/.rels',
          'word/document.xml',
          'docProps/core.xml',
        ]),
      );

      final doc = textOf(archive, 'word/document.xml');
      expect(doc, contains('Серый маяк'));
      expect(doc, contains('Глава 2'));
      expect(doc, contains('<w:b/>'));
      expect(doc, contains('Вейс'));

      final core = textOf(archive, 'docProps/core.xml');
      expect(core, contains('<dc:title>Серый маяк</dc:title>'));
      expect(core, contains('<dc:creator>Kvorum</dc:creator>'));
    });

    test('экранирует опасные символы и переживает пустую книгу', () {
      final bytes = buildDocx(
        title: 'A & B <test>',
        chapters: [DocxChapter(title: '', body: '<script>')],
      );
      final doc = textOf(ZipDecoder().decodeBytes(bytes), 'word/document.xml');
      expect(doc, contains('A &amp; B &lt;test&gt;'));
      expect(doc, contains('&lt;script&gt;'));
      expect(doc, isNot(contains('<script>')));
      expect(doc, contains('Глава 1'));
    });

    test('снимает Markdown-акценты для превью', () {
      expect(stripDocxMarkup('**жирный** и *курсив*'), 'жирный и курсив');
    });
  });

  group('PDF', () {
    testWidgets('собирается с кириллицей', (tester) async {
      final bytes = await buildPdf(
        title: 'Серый маяк',
        author: 'Kvorum',
        chapters: [
          PdfChapter(title: 'Глава 1', body: 'Туман пришёл раньше.'),
        ],
      );
      expect(bytes.length, greaterThan(1000));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });
  });

  group('Импорт Markdown/TXT', () {
    test('разбивает файл по заголовкам первого и второго уровня', () {
      final docs = splitImportedDoc(
        'роман.md',
        '# Глава 1\nТекст первой.\n\n## Сцена\nТекст сцены.\n'
            '# Глава 2\nЕщё текст.',
      );
      expect(docs.length, 3);
      expect(docs[0].title, 'Глава 1');
      expect(docs[0].body, contains('Текст первой.'));
      expect(docs[1].title, 'Сцена');
      expect(docs[2].title, 'Глава 2');
    });

    test('без заголовков получается одна заметка с именем файла', () {
      final docs =
          splitImportedDoc('заметка.txt', 'Просто текст без разметки.');
      expect(docs.length, 1);
      expect(docs[0].title, 'заметка');
      expect(docs[0].body, 'Просто текст без разметки.');
    });

    test('нормализует переводы строк', () {
      final docs = splitImportedDoc('a.md', '# T\r\nстрока\r\n');
      expect(docs.single.body, 'строка');
    });
  });
}

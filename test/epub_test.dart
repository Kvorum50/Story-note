import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_notes/utils/epub.dart';

void main() {
  String textOf(Archive archive, String name) {
    final file = archive.files.firstWhere((f) => f.name == name);
    return utf8.decode(file.content as List<int>);
  }

  group('Markdown → XHTML', () {
    test('заголовки, списки, цитата и инлайн-стили', () {
      final html = markdownToXhtml(
        '# Глава\n'
        '**жирный** и *курсив* и ~~зачёркнутый~~\n'
        '- пункт\n'
        '- второй\n'
        '> цитата',
      );
      expect(html, contains('<h1>Глава</h1>'));
      expect(html, contains('<strong>жирный</strong>'));
      expect(html, contains('<em>курсив</em>'));
      expect(html, contains('<del>зачёркнутый</del>'));
      expect(html, contains('<ul class="md-list">'));
      expect(html, contains('<li>пункт</li>'));
      expect(html, contains('<blockquote>'));
    });

    test('экранирует опасные символы', () {
      final html = markdownToXhtml('<script>alert(1)</script>');
      expect(html, contains('&lt;script&gt;'));
      expect(html, isNot(contains('<script>')));
    });
  });

  group('EPUB', () {
    test('содержит обязательные файлы и главы', () {
      final bytes = buildEpub(
        title: 'Серый маяк',
        author: 'Kvorum',
        chapters: [
          EpubChapter(title: 'Глава 1', body: 'Туман пришёл раньше.'),
          EpubChapter(title: 'Глава 2', body: '**Вейс** вернулся.'),
        ],
        modified: DateTime.utc(2026, 12, 13, 10),
      );
      final archive = ZipDecoder().decodeBytes(bytes);

      expect(archive.files.first.name, 'mimetype');
      expect(
        utf8.decode(archive.files.first.content as List<int>),
        'application/epub+zip',
      );
      expect(
        archive.files.map((f) => f.name),
        containsAll(<String>[
          'META-INF/container.xml',
          'OEBPS/content.opf',
          'OEBPS/nav.xhtml',
          'OEBPS/style.css',
          'OEBPS/chapter1.xhtml',
          'OEBPS/chapter2.xhtml',
        ]),
      );

      final opf = textOf(archive, 'OEBPS/content.opf');
      expect(opf, contains('<dc:title>Серый маяк</dc:title>'));
      expect(opf, contains('<dc:creator>Kvorum</dc:creator>'));

      final ch2 = textOf(archive, 'OEBPS/chapter2.xhtml');
      expect(ch2, contains('<h1>Глава 2</h1>'));
      expect(ch2, contains('<strong>Вейс</strong>'));

      final nav = textOf(archive, 'OEBPS/nav.xhtml');
      expect(nav, contains('Глава 1'));
      expect(nav, contains('href="chapter2.xhtml"'));
    });

    test('пустая книга всё равно собирается', () {
      final bytes = buildEpub(title: 'Пусто', chapters: const []);
      final archive = ZipDecoder().decodeBytes(bytes);
      expect(
        archive.files.any((f) => f.name == 'OEBPS/chapter1.xhtml'),
        isTrue,
      );
    });
  });
}

import 'dart:convert';

import 'package:archive/archive.dart';

import 'markdown.dart';

/// Одна глава будущей книги.
class EpubChapter {
  EpubChapter({required this.title, required this.body});

  final String title;
  final String body;
}

const _xmlHeader = '<?xml version="1.0" encoding="utf-8"?>\n';

String escapeXml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

/// Переводит облегчённый Markdown в XHTML для EPUB.
String markdownToXhtml(String source) {
  final blocks = parseMarkdown(source);
  final out = StringBuffer();
  var i = 0;
  while (i < blocks.length) {
    final block = blocks[i];
    switch (block.type) {
      case MdType.h1:
        out.writeln('<h1>${_inline(block.text)}</h1>');
        i++;
      case MdType.h2:
        out.writeln('<h2>${_inline(block.text)}</h2>');
        i++;
      case MdType.h3:
        out.writeln('<h3>${_inline(block.text)}</h3>');
        i++;
      case MdType.quote:
        out.writeln('<blockquote><p>${_inline(block.text)}</p></blockquote>');
        i++;
      case MdType.rule:
        out.writeln('<hr/>');
        i++;
      case MdType.bullet:
        out.writeln('<ul class="md-list">');
        while (i < blocks.length && blocks[i].type == MdType.bullet) {
          out.writeln('<li>${_inline(blocks[i].text)}</li>');
          i++;
        }
        out.writeln('</ul>');
      case MdType.numbered:
        out.writeln('<ol class="md-list">');
        while (i < blocks.length && blocks[i].type == MdType.numbered) {
          out.writeln('<li>${_inline(blocks[i].text)}</li>');
          i++;
        }
        out.writeln('</ol>');
      case MdType.paragraph:
        out.writeln('<p>${_inline(block.text)}</p>');
        i++;
    }
  }
  return out.toString();
}

final _code = RegExp(r'`([^`\n]+)`');
final _bold = RegExp(r'\*\*([^*\n]+)\*\*');
final _italic = RegExp(r'\*([^*\n]+)\*');
final _strike = RegExp(r'~~([^~\n]+)~~');

String _inline(String text) {
  var s = escapeXml(text);
  s = s.replaceAllMapped(_code, (m) => '<code>${m[1]}</code>');
  s = s.replaceAllMapped(_bold, (m) => '<strong>${m[1]}</strong>');
  s = s.replaceAllMapped(_italic, (m) => '<em>${m[1]}</em>');
  s = s.replaceAllMapped(_strike, (m) => '<del>${m[1]}</del>');
  return s;
}

/// Собирает EPUB 3 в виде байтов. Чистая функция — удобно тестировать.
List<int> buildEpub({
  required String title,
  String author = '',
  String language = 'ru',
  required List<EpubChapter> chapters,
  DateTime? modified,
}) {
  final bookTitle = title.trim().isEmpty ? 'Без названия' : title.trim();
  final list =
      chapters.isEmpty ? [EpubChapter(title: bookTitle, body: '')] : chapters;
  final now = modified ?? DateTime.now();
  final stamp = '${now.toUtc().toIso8601String().split('.').first}Z';
  final uid = 'storynotes-${now.microsecondsSinceEpoch}';

  final archive = Archive();

  void add(String name, String content, {bool compress = true}) {
    final bytes = utf8.encode(content);
    archive.addFile(
      compress
          ? ArchiveFile(name, bytes.length, bytes)
          : ArchiveFile.noCompress(name, bytes.length, bytes),
    );
  }

  add('mimetype', 'application/epub+zip', compress: false);
  add('META-INF/container.xml',
      '''$_xmlHeader<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>
''');

  final manifest = StringBuffer();
  final spine = StringBuffer();
  final navItems = StringBuffer();

  for (var i = 0; i < list.length; i++) {
    final ch = list[i];
    final name = 'chapter${i + 1}.xhtml';
    add('OEBPS/$name', _chapterXhtml(ch, language));
    manifest.writeln(
      '    <item id="ch${i + 1}" href="$name" media-type="application/xhtml+xml"/>',
    );
    spine.writeln('    <itemref idref="ch${i + 1}"/>');
    final caption = ch.title.trim().isEmpty ? 'Глава ${i + 1}' : ch.title;
    navItems.writeln(
      '      <li><a href="$name">${escapeXml(caption)}</a></li>',
    );
  }

  add('OEBPS/nav.xhtml', '''$_xmlHeader<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="$language" xml:lang="$language">
  <head><title>${escapeXml(bookTitle)}</title><link rel="stylesheet" type="text/css" href="style.css"/></head>
  <body>
    <nav epub:type="toc" id="toc">
      <h1>Содержание</h1>
      <ol>
$navItems      </ol>
    </nav>
  </body>
</html>
''');

  add('OEBPS/style.css', '''
body { font-family: Georgia, serif; line-height: 1.6; margin: 1em; }
h1, h2, h3 { line-height: 1.25; }
blockquote { margin: 1em 1.5em; font-style: italic; color: #444; }
code { font-family: monospace; background: #f2f2f2; padding: 0 0.2em; }
hr { border: none; border-top: 1px solid #ccc; margin: 1.5em 0; }
''');

  final creator = author.trim().isEmpty
      ? ''
      : '    <dc:creator>${escapeXml(author.trim())}</dc:creator>\n';

  add('OEBPS/content.opf',
      '''$_xmlHeader<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="bookid" xml:lang="$language">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="bookid">$uid</dc:identifier>
    <dc:title>${escapeXml(bookTitle)}</dc:title>
    <dc:language>$language</dc:language>
$creator    <meta property="dcterms:modified">$stamp</meta>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="css" href="style.css" media-type="text/css"/>
$manifest  </manifest>
  <spine>
$spine  </spine>
</package>
''');

  final bytes = ZipEncoder().encode(archive);
  if (bytes == null) throw StateError('Не удалось собрать EPUB.');
  return bytes;
}

String _chapterXhtml(EpubChapter ch, String language) {
  final title = ch.title.trim().isEmpty ? 'Глава' : ch.title.trim();
  return '''$_xmlHeader<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="$language" xml:lang="$language">
  <head><title>${escapeXml(title)}</title><link rel="stylesheet" type="text/css" href="style.css"/></head>
  <body>
    <section epub:type="chapter">
      <h1>${escapeXml(title)}</h1>
${markdownToXhtml(ch.body)}
    </section>
  </body>
</html>
''';
}

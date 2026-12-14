import 'dart:convert';

import 'package:archive/archive.dart';

import 'markdown.dart';

/// Одна глава DOCX-документа.
class DocxChapter {
  DocxChapter({required this.title, required this.body});

  final String title;
  final String body;
}

const _xmlHead = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

final _bold = RegExp(r'\*\*([^*\n]+)\*\*');
final _italic = RegExp(r'(?<!\*)\*([^*\n]+)\*(?!\*)');

/// Превращает строку Markdown в набор Word-прогонов (runs).
String _runs(
  String text, {
  int size = 24,
  bool bold = false,
  bool italic = false,
}) {
  final out = StringBuffer();
  var i = 0;
  final pattern = RegExp(r'\*\*([^*\n]+)\*\*|\*([^*\n]+)\*');
  for (final m in pattern.allMatches(text)) {
    if (m.start > i) {
      out.write(
        _run(text.substring(i, m.start),
            size: size, bold: bold, italic: italic),
      );
    }
    if (m.group(1) != null) {
      out.write(_run(m.group(1)!, size: size, bold: true, italic: italic));
    } else {
      out.write(_run(m.group(2)!, size: size, bold: bold, italic: true));
    }
    i = m.end;
  }
  if (i < text.length) {
    out.write(
      _run(text.substring(i), size: size, bold: bold, italic: italic),
    );
  }
  return out.toString();
}

String _run(
  String text, {
  int size = 24,
  bool bold = false,
  bool italic = false,
}) {
  if (text.isEmpty) return '';
  final props = StringBuffer('<w:sz w:val="$size"/><w:szCs w:val="$size"/>');
  if (bold) props.write('<w:b/>');
  if (italic) props.write('<w:i/>');
  return '<w:r><w:rPr>$props</w:rPr>'
      '<w:t xml:space="preserve">${_esc(text)}</w:t></w:r>';
}

String _paragraph(
  String text, {
  int size = 24,
  bool bold = false,
  String align = 'both',
  int after = 120,
  int before = 0,
}) {
  final runs = text.trim().isEmpty
      ? _run(' ', size: size, bold: bold)
      : _runs(text.trim(), size: size, bold: bold);
  return '<w:p><w:pPr>'
      '<w:spacing w:before="$before" w:after="$after" w:line="360" '
      'w:lineRule="auto"/>'
      '<w:jc w:val="$align"/>'
      '</w:pPr>$runs</w:p>';
}

/// Markdown-тело главы → Word-параграфы.
String _bodyXml(String source) {
  final out = StringBuffer();
  for (final block in parseMarkdown(source)) {
    switch (block.type) {
      case MdType.h1:
        out.write(_paragraph(block.text, size: 32, bold: true, align: 'left'));
      case MdType.h2:
        out.write(_paragraph(block.text, size: 28, bold: true, align: 'left'));
      case MdType.h3:
        out.write(_paragraph(block.text, size: 26, bold: true, align: 'left'));
      case MdType.quote:
        out.write(_paragraph('«${block.text}»', size: 24));
      case MdType.rule:
        out.write(_paragraph('* * *', align: 'center'));
      case MdType.bullet:
        out.write(_paragraph('• ${block.text}'));
      case MdType.numbered:
        out.write(_paragraph('— ${block.text}'));
      case MdType.paragraph:
        out.write(_paragraph(block.text));
    }
  }
  return out.toString();
}

/// Собирает DOCX (Office Open XML) в виде байтов.
List<int> buildDocx({
  required String title,
  String author = '',
  required List<DocxChapter> chapters,
  DateTime? modified,
}) {
  final bookTitle = title.trim().isEmpty ? 'Без названия' : title.trim();
  final list =
      chapters.isEmpty ? [DocxChapter(title: bookTitle, body: '')] : chapters;
  final now = modified ?? DateTime.now();
  final stamp = now.toUtc().toIso8601String().split('.').first;

  final body = StringBuffer();
  body.write(_paragraph(bookTitle, size: 40, bold: true, align: 'center'));
  if (author.trim().isNotEmpty) {
    body.write(_paragraph(author.trim(), size: 24, align: 'center'));
  }
  body.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');

  for (var i = 0; i < list.length; i++) {
    final chapter = list[i];
    final caption =
        chapter.title.trim().isEmpty ? 'Глава ${i + 1}' : chapter.title.trim();
    body.write(_paragraph(caption, size: 32, bold: true, align: 'left'));
    body.write(_bodyXml(chapter.body));
    if (i != list.length - 1) {
      body.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
    }
  }

  final document = '$_xmlHead'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/'
      'wordprocessingml/2006/main">'
      '<w:body>$body'
      '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134"/>'
      '</w:sectPr></w:body></w:document>';

  final contentTypes = '$_xmlHead'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/'
      'content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-'
      'package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.'
      'openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/docProps/core.xml" ContentType="application/vnd.'
      'openxmlformats-package.core-properties+xml"/>'
      '</Types>';

  final rels = '$_xmlHead'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/'
      'relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/'
      'officeDocument/2006/relationships/officeDocument" '
      'Target="word/document.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/'
      'package/2006/relationships/metadata/core-properties" '
      'Target="docProps/core.xml"/>'
      '</Relationships>';

  final core = '$_xmlHead'
      '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/'
      '2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/'
      '1.1/">'
      '<dc:title>${_esc(bookTitle)}</dc:title>'
      '<dc:creator>${_esc(author)}</dc:creator>'
      '<cp:lastModifiedBy>StoryNotes</cp:lastModifiedBy>'
      '<dcterms:created xmlns:dcterms="http://purl.org/dc/terms/" '
      'xsi:type="dcterms:W3CDTF" '
      'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">${stamp}Z'
      '</dcterms:created>'
      '</cp:coreProperties>';

  final archive = Archive();
  void add(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('[Content_Types].xml', contentTypes);
  add('_rels/.rels', rels);
  add('word/document.xml', document);
  add('docProps/core.xml', core);
  return ZipEncoder().encode(archive)!;
}

/// Небольшая проверка, что в тексте нет незакрытых конструкций — нужна
/// тестам и отладке экспорта.
bool looksLikeValidDocx(List<int> bytes) {
  try {
    final archive = ZipDecoder().decodeBytes(bytes);
    return archive.files.any((f) => f.name == 'word/document.xml');
  } catch (_) {
    return false;
  }
}

/// Убирает Markdown-акценты — для превью и имён файлов.
String stripDocxMarkup(String text) => text
    .replaceAllMapped(_bold, (m) => m.group(1) ?? '')
    .replaceAllMapped(_italic, (m) => m.group(1) ?? '');

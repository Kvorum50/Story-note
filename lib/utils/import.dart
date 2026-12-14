import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

/// Один документ, полученный из Markdown или TXT-файла.
class ImportedDoc {
  ImportedDoc({required this.title, required this.body, this.tags = const []});

  final String title;
  final String body;
  final List<String> tags;
}

/// Читает выбранные файлы .md/.markdown/.txt. Возвращает текст каждого.
Future<List<({String name, String text})>> pickTextFiles() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['md', 'markdown', 'txt'],
    allowMultiple: true,
    withData: true,
  );
  if (result == null) return const [];
  final out = <({String name, String text})>[];
  for (final f in result.files) {
    final bytes =
        f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
    if (bytes == null) continue;
    out.add((name: f.name, text: _decode(bytes)));
  }
  return out;
}

/// UTF-8 с запасным вариантом для старых файлов в Windows-1251.
String _decode(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } catch (_) {
    return latin1.decode(bytes, allowInvalid: true);
  }
}

/// Разбивает файл на главы по заголовкам `#`/`##`. Если заголовков нет —
/// получается одна заметка с названием из имени файла.
List<ImportedDoc> splitImportedDoc(
  String filename,
  String text, {
  List<String> tags = const [],
}) {
  final base = p.basenameWithoutExtension(filename).trim();
  final clean = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final lines = clean.split('\n');
  final sections = <ImportedDoc>[];
  String? currentTitle;
  final buffer = <String>[];

  void flush() {
    final body = buffer.join('\n').trim();
    buffer.clear();
    if (currentTitle == null && body.isEmpty) return;
    sections.add(
      ImportedDoc(
        title: (currentTitle ?? base).trim(),
        body: body,
        tags: tags,
      ),
    );
  }

  for (final line in lines) {
    final match = RegExp(r'^#{1,2}\s+(.+)$').firstMatch(line);
    if (match != null) {
      flush();
      currentTitle = match.group(1)!.trim();
      continue;
    }
    buffer.add(line);
  }
  flush();

  if (sections.length == 1 && sections.first.body.trim().isEmpty) {
    return [
      ImportedDoc(
        title: base.isEmpty ? 'Импорт' : base,
        body: '',
        tags: tags,
      ),
    ];
  }
  return sections
      .where((s) => s.body.trim().isNotEmpty || s.title.isNotEmpty)
      .toList();
}

/// Заголовок заметки: первая непустая строка без Markdown-разметки.
String importedHeading(String body, {String fallback = 'Импорт'}) {
  for (final line in body.split('\n')) {
    final text = line.replaceAll(RegExp(r'^[#>\-*\d.\s]+'), '').trim();
    if (text.isNotEmpty) {
      return text.length > 80 ? text.substring(0, 80) : text;
    }
  }
  return fallback;
}

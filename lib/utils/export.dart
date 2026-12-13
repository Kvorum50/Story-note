import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';

String safeFileName(String name, {String fallback = 'storynotes'}) {
  final cleaned = name
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return cleaned.isEmpty ? fallback : cleaned;
}

/// Кладёт текст во временный файл и открывает системное меню «Поделиться».
Future<void> shareTextFile({
  required String filename,
  required String content,
  String mime = 'text/plain',
  String? subject,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, safeFileName(filename)));
  await file.writeAsString(content, encoding: utf8, flush: true);
  await Share.shareXFiles(
    [XFile(file.path, mimeType: mime)],
    subject: subject,
    text: subject,
  );
}

Future<void> sharePlainText(String text, {String? subject}) async {
  await Share.share(text, subject: subject);
}

/// Сохраняет байты (EPUB и т.п.) во временный файл и открывает «Поделиться».
Future<void> shareBytesFile({
  required String filename,
  required List<int> bytes,
  String mime = 'application/octet-stream',
  String? subject,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, safeFileName(filename)));
  await file.writeAsBytes(bytes, flush: true);
  await Share.shareXFiles(
    [XFile(file.path, mimeType: mime)],
    subject: subject,
    text: subject,
  );
}

String noteAsMarkdown(Note n) {
  final buffer = StringBuffer();
  if (n.tags.isNotEmpty) {
    buffer.writeln(n.tags.map((t) => '#$t').join(' '));
    buffer.writeln();
  }
  buffer.write(n.text.trim());
  buffer.writeln();
  return buffer.toString();
}

/// Тот же текст без Markdown-разметки — для .txt и буфера обмена.
String noteAsPlainText(Note n) {
  final buffer = StringBuffer();
  if (n.tags.isNotEmpty) {
    buffer.writeln('Теги: ${n.tags.join(', ')}');
    buffer.writeln();
  }
  buffer.write(n.text.trim());
  buffer.writeln();
  return buffer.toString();
}

/// Открывает выбор файла и возвращает разобранный JSON (или бросает ошибку).
Future<dynamic> pickJsonFile() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['json'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final f = result.files.first;
  final bytes =
      f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
  if (bytes == null) throw const FormatException('Не удалось прочитать файл.');
  final text = utf8.decode(bytes);
  return jsonDecode(text);
}

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const backupFolder = 'backups';
const backupRetention = 10;

/// Имя ежедневной копии: storynotes-2026-12-13.json.
String backupFileName(DateTime date) =>
    'storynotes-${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}.json';

/// Папка резервных копий внутри хранилища приложения.
Future<Directory> backupsDirectory() async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory(p.join(base.path, backupFolder));
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

/// Пишет JSON-копию и возвращает созданный файл.
Future<File> writeBackup(
  Map<String, dynamic> data, {
  Directory? directory,
  DateTime? now,
}) async {
  final dir = directory ?? await backupsDirectory();
  if (!await dir.exists()) await dir.create(recursive: true);
  final file = File(p.join(dir.path, backupFileName(now ?? DateTime.now())));
  final text = const JsonEncoder.withIndent('  ').convert(data);
  await file.writeAsString(text, encoding: utf8, flush: true);
  await pruneBackups(dir);
  return file;
}

/// Оставляет [keep] самых свежих копий, остальные удаляет.
Future<int> pruneBackups(Directory dir, {int keep = backupRetention}) async {
  if (!await dir.exists()) return 0;
  final files = await _backups(dir);
  if (files.length <= keep) return 0;
  final stale = files.sublist(keep);
  for (final f in stale) {
    try {
      await f.delete();
    } catch (_) {}
  }
  return stale.length;
}

/// Все копии, свежие первыми.
Future<List<File>> listBackups({Directory? directory}) async {
  final dir = directory ?? await backupsDirectory();
  return _backups(dir);
}

Future<List<File>> _backups(Directory dir) async {
  if (!await dir.exists()) return <File>[];
  final files = await dir
      .list()
      .where((e) => e is File && p.basename(e.path).startsWith('storynotes-'))
      .cast<File>()
      .toList();
  files.sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));
  return files;
}

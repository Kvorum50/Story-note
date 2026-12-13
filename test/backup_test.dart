import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:story_notes/utils/backup.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('storynotes_backup_test');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('имя файла содержит дату', () {
    expect(backupFileName(DateTime(2026, 1, 2)), 'storynotes-2026-01-02.json');
  });

  test('пишет читаемый JSON', () async {
    final file = await writeBackup(
      <String, dynamic>{
        'app': 'storynotes',
        'notes': [
          {'id': '1', 'text': 'Текст'},
        ],
      },
      directory: dir,
      now: DateTime(2026, 12, 13),
    );

    expect(p.basename(file.path), 'storynotes-2026-12-13.json');
    final decoded = jsonDecode(await file.readAsString()) as Map;
    expect(decoded['app'], 'storynotes');
    expect((decoded['notes'] as List).single['id'], '1');
  });

  test('старые копии удаляются, остаются последние 10', () async {
    for (var i = 0; i < 14; i++) {
      await writeBackup(
        <String, dynamic>{'day': i},
        directory: dir,
        now: DateTime(2026, 1, 1).add(Duration(days: i)),
      );
    }
    final files = await listBackups(directory: dir);
    expect(files, hasLength(backupRetention));
    expect(p.basename(files.first.path), 'storynotes-2026-01-14.json');
    expect(p.basename(files.last.path), 'storynotes-2026-01-05.json');
  });

  test('копии возвращаются от свежих к старым', () async {
    await writeBackup(<String, dynamic>{},
        directory: dir, now: DateTime(2026, 3, 1));
    await writeBackup(<String, dynamic>{},
        directory: dir, now: DateTime(2026, 3, 3));
    final files = await listBackups(directory: dir);
    expect(p.basename(files[0].path), 'storynotes-2026-03-03.json');
  });
}

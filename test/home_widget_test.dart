import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:story_notes/models/models.dart';
import 'package:story_notes/state/settings.dart';
import 'package:story_notes/state/store.dart';
import 'package:story_notes/storage/db.dart';
import 'package:story_notes/utils/home_widget.dart';
import 'package:story_notes/utils/text.dart';

/// Данные для Android-виджета: прогресс, цель, серия и последняя заметка.
/// Тест работает со своей базой, чтобы не мешать другим наборам.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Store data;
  late AppSettings config;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{'db_ready': true});
    final path = p.join(
      await databaseFactory.getDatabasesPath(),
      'home_widget_test.db',
    );
    await databaseFactory.deleteDatabase(path);
    data = Store(AppDb(fileName: 'home_widget_test.db'));
    await data.load();
    config = AppSettings();
    await config.load();
  });

  tearDown(() async {
    await data.db.close();
  });

  test('виджет получает прогресс, цель, серию и последнюю заметку', () async {
    final note = Note(
      id: 'widget',
      text: 'Глава первая\nТекст главы',
      createdAt: DateTime.now(),
    );
    await data.addNote(note);
    data.noteEdited(note, 40, deltaChars: 220);
    await data.flushNow();

    final payload = widgetPayload(data: data, config: config);

    expect(payload['today'], 40);
    expect(payload['goal'], config.dailyGoal);
    expect(payload['streak'], 1);
    expect(payload['total'], note.words);
    expect(payload['unit'], 'words');
    expect(payload['unitLabel'], 'слов');
    expect(payload['note'], 'Глава первая');
    expect(payload['day'], todayKey());
  });

  test('выбранные символы передаются с правильной подписью', () async {
    config.statUnit = StatUnit.chars;

    final payload = widgetPayload(data: data, config: config);

    expect(payload['unit'], 'chars');
    expect(payload['unitLabel'], 'символов');
    expect(payload['goal'], config.dailyCharGoal);
  });

  test('готовая глава не предлагается в «Продолжить»', () async {
    final done = Note(
      id: 'done-widget',
      text: 'Финальная глава',
      createdAt: DateTime.now(),
      status: NoteStatus.done,
    );
    await data.addNote(done);

    expect(widgetPayload(data: data, config: config)['note'], '');
  });
}

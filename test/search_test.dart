import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:story_notes/models/models.dart';
import 'package:story_notes/screens/editor_screen.dart';
import 'package:story_notes/state/settings.dart';
import 'package:story_notes/state/store.dart';
import 'package:story_notes/storage/db.dart';
import 'package:story_notes/widgets/note_tile.dart';

/// Поиск: подсветка совпадений в карточке и переход к первому совпадению
/// в редакторе.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Note note;

  setUp(() async {
    await store.db.close();
    final path = p.join(
      await databaseFactory.getDatabasesPath(),
      'search_test.db',
    );
    await databaseFactory.deleteDatabase(path);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings': jsonEncode(<String, Object>{
        'mode': 1,
        'autoBackup': false,
      }),
      'db_ready': true,
    });
    store = Store(AppDb(fileName: 'search_test.db'));
    await settings.load();
    await store.load();
    note = Note(
      id: 'search',
      text: 'Туман пришёл раньше рыбаков\nВторой абзац тоже про туман.',
      createdAt: DateTime.now(),
      tags: ['Фэнтези'],
    );
    await store.addNote(note);
  });

  tearDown(() async {
    await store.db.close();
  });

  List<TextSpan> redSpans(WidgetTester tester) {
    final spans = <TextSpan>[];
    final texts = tester.widgetList<RichText>(
      find.descendant(
        of: find.byType(NoteTile),
        matching: find.byType(RichText),
      ),
    );
    for (final rich in texts) {
      final root = rich.text as TextSpan;
      root.visitChildren((span) {
        if (span is TextSpan && span.style?.color == const Color(0xFFE53935)) {
          spans.add(span);
        }
        return true;
      });
    }
    return spans;
  }

  testWidgets('карточка заметки подсвечивает слова из поиска', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NoteTile(
            note: note,
            query: 'туман',
            onTap: () {},
          ),
        ),
      ),
    );

    final spans = redSpans(tester);
    expect(spans, hasLength(2));
    expect(spans.every((s) => s.text!.toLowerCase() == 'туман'), isTrue);
  });

  testWidgets('без запроса поиска подсветки нет', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NoteTile(note: note, onTap: () {})),
      ),
    );
    expect(redSpans(tester), isEmpty);
  });

  testWidgets('редактор выделяет первое найденное слово', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EditorScreen(note: note, initialQuery: 'рыбаков'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final editable = tester.widget<EditableText>(
      find.byType(EditableText).first,
    );
    final start = note.text.indexOf('рыбаков');
    expect(editable.controller.selection.baseOffset, start);
    expect(
        editable.controller.selection.extentOffset, start + 'рыбаков'.length);

    await tester.pumpWidget(const SizedBox());
  });
}

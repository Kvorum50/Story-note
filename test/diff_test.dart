import 'package:flutter_test/flutter_test.dart';
import 'package:story_notes/utils/diff.dart';

void main() {
  group('Построчный diff', () {
    test('одинаковые тексты не имеют изменений', () {
      final result = diffLines('один\nдва', 'один\nдва');
      expect(result.hasChanges, isFalse);
      expect(result.added, 0);
      expect(result.removed, 0);
      expect(result.lines.every((l) => l.kind == DiffKind.equal), isTrue);
    });

    test('находит добавленную строку', () {
      final result = diffLines('один\nдва', 'один\nновая\nдва');
      expect(result.added, 1);
      expect(result.removed, 0);
      final inserted =
          result.lines.where((l) => l.kind == DiffKind.insert).single;
      expect(inserted.text, 'новая');
    });

    test('находит удалённую строку', () {
      final result = diffLines('один\nлишняя\nдва', 'один\nдва');
      expect(result.removed, 1);
      expect(result.added, 0);
      expect(
        result.lines.where((l) => l.kind == DiffKind.delete).single.text,
        'лишняя',
      );
    });

    test('полностью переписанный текст', () {
      final result = diffLines('старый текст', 'совсем другой');
      expect(result.hasChanges, isTrue);
      expect(result.added, greaterThan(0));
      expect(result.removed, greaterThan(0));
    });

    test('понимает CRLF и сохраняет порядок', () {
      final result = diffLines('a\r\nb', 'a\r\nc');
      expect(
        result.lines.map((l) => l.text).toList(),
        containsAll(<String>['a', 'b', 'c']),
      );
      expect(result.lines.first.kind, DiffKind.equal);
      expect(result.lines.last.kind, DiffKind.insert);
    });

    test('большой текст сравнивается без падения', () {
      final oldText = List.generate(2000, (i) => 'строка $i').join('\n');
      final newText = List.generate(2000, (i) => 'строка $i').join('\n');
      final result = diffLines(oldText, newText, maxLines: 100);
      // Сработал быстрый путь: общий текст распознан как равный.
      expect(result.hasChanges, isFalse);
    });
  });
}

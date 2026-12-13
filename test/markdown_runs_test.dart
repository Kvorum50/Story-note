import 'package:flutter_test/flutter_test.dart';
import 'package:story_notes/utils/markdown.dart';

void main() {
  /// Проверяет, что фрагменты идут подряд и полностью покрывают текст.
  void expectCovers(String text, List<MdRun> runs) {
    var offset = 0;
    for (final run in runs) {
      expect(run.start, offset);
      expect(run.end, greaterThan(run.start));
      offset = run.end;
    }
    expect(offset, text.length);
  }

  group('Разметка редактора', () {
    test('обычный текст — один фрагмент', () {
      final runs = mdRuns('просто текст');
      expectCovers('просто текст', runs);
      expect(runs.single.kind, MdRunKind.text);
    });

    test('заголовок: маркер и текст', () {
      const text = '# Заголовок';
      final runs = mdRuns(text);
      expectCovers(text, runs);
      expect(runs.first.kind, MdRunKind.marker);
      expect(text.substring(runs.first.start, runs.first.end), '# ');
      expect(runs.last.kind, MdRunKind.heading);
      expect(text.substring(runs.last.start, runs.last.end), 'Заголовок');
    });

    test('жирный и зачёркнутый: маркеры скрываются, содержимое стилизуется',
        () {
      const text = 'а **жирный** б ~~старое~~';
      final runs = mdRuns(text);
      expectCovers(text, runs);

      final markers = runs
          .where((r) => r.kind == MdRunKind.marker)
          .map((r) => text.substring(r.start, r.end))
          .toList();
      expect(markers, ['**', '**', '~~', '~~']);

      final bold = runs.firstWhere((r) => r.kind == MdRunKind.bold);
      expect(text.substring(bold.start, bold.end), 'жирный');
      final strike = runs.firstWhere((r) => r.kind == MdRunKind.strike);
      expect(text.substring(strike.start, strike.end), 'старое');
    });

    test('список: маркер и содержимое, нумерация остаётся', () {
      const text = '- пункт\n1. первый';
      final runs = mdRuns(text);
      expectCovers(text, runs);
      expect(
        runs.firstWhere((r) => r.kind == MdRunKind.bullet).length,
        2,
      );
      expect(runs.firstWhere((r) => r.kind == MdRunKind.number).length, 3);
    });

    test('цитата и код', () {
      const text = '> цитата с `кодом`';
      final runs = mdRuns(text);
      expectCovers(text, runs);
      expect(runs.first.kind, MdRunKind.marker);
      expect(runs.any((r) => r.kind == MdRunKind.quote), isTrue);
      expect(runs.any((r) => r.kind == MdRunKind.code), isTrue);
    });

    test('незакрытая разметка не ломает покрытие', () {
      const text = '**не закрыто и `тоже';
      final runs = mdRuns(text);
      expectCovers(text, runs);
    });

    test('пустой текст', () {
      expect(mdRuns(''), isEmpty);
    });

    test('переводы строк сохраняются фрагментами', () {
      const text = 'a\nb';
      final runs = mdRuns(text);
      expectCovers(text, runs);
      expect(
        text.substring(runs[1].start, runs[1].end),
        '\n',
      );
    });
  });
}

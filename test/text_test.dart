import 'package:flutter_test/flutter_test.dart';
import 'package:story_notes/utils/text.dart';

void main() {
  group('Подсчёт слов и знаков', () {
    test('считает слова в русском и английском тексте', () {
      expect(countWords('Привет, мир!'), 2);
      expect(countWords('Hello, world!'), 2);
      expect(countWords('Слово 123 и ещё'), 4);
    });

    test('пустой текст не содержит слов', () {
      expect(countWords(''), 0);
      expect(countWords('   \n\t '), 0);
    });

    test('знаки препинания не считаются словами', () {
      expect(countWords('— … ! ? ; : « »'), 0);
    });

    test('считает символы без пробелов', () {
      expect(countChars('а б в'), 3);
      expect(countChars('привет мир'), 9);
    });

    test('время чтения округляется вверх', () {
      expect(readingMinutes(0), 0);
      expect(readingMinutes(1), 1);
      expect(readingMinutes(200), 1);
      expect(readingMinutes(201), 2);
    });
  });

  group('Повторы и слова-паразиты', () {
    test('находит часто повторяющиеся слова', () {
      final repeats = repeatedWords('Тень упала. Тень росла. Тень исчезла.');
      expect(repeats, contains('тень'));
      expect(repeats, isNot(contains('упала')));
    });

    test('не считает повторами стоп-слова', () {
      final repeats = repeatedWords('и и и в в в на на на');
      expect(repeats, isEmpty);
    });

    test('учитывает минимальную длину', () {
      final repeats = repeatedWords('кот кот кот', minLength: 4);
      expect(repeats, isEmpty);
    });

    test('находит слова-паразиты', () {
      final found = foundParasites('Это просто типа тест, короче.');
      expect(found, containsAll(<String>['просто', 'типа', 'короче']));
    });

    test('разница в словах может быть отрицательной', () {
      expect(wordDelta('один два три', 'один два'), -1);
      expect(wordDelta('один', 'один два'), 1);
      expect(wordDelta('один', 'два'), 0);
    });
  });

  group('Даты и форматирование', () {
    test('ключ дня всегда с ведущими нулями', () {
      expect(dayKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(dayKey(DateTime(2026, 12, 31)), '2026-12-31');
    });

    test('разбирает дату в разных форматах', () {
      expect(parseLooseDate('12.05.1247'), DateTime(1247, 5, 12));
      expect(parseLooseDate('1247-05-12'), DateTime(1247, 5, 12));
      expect(parseLooseDate('12 мая 1247'), DateTime(1247, 5, 12));
      expect(parseLooseDate('12 марта 1247'), DateTime(1247, 3, 12));
      expect(parseLooseDate('не дата'), isNull);
      expect(parseLooseDate(''), isNull);
    });

    test('форматирует дату по-русски', () {
      expect(fmtDate(DateTime(2026, 5, 12)), '12 мая 2026');
      expect(fmtDateTime(DateTime(2026, 5, 12, 9, 3)), '12 мая 2026, 09:03');
    });

    test('убирает markdown из заголовка', () {
      expect(stripMarkdown('## Привет *мир*'), 'Привет мир');
      expect(stripMarkdown('> Цитата'), 'Цитата');
      expect(stripMarkdown('- пункт'), 'пункт');
      expect(stripMarkdown('1. пункт'), 'пункт');
    });
  });

  group('Мини-график', () {
    test('нулевое значение имеет минимальную высоту', () {
      expect(barHeight(0, 100, 100), 4.0);
    });

    test('максимальное значение занимает всю высоту', () {
      expect(barHeight(100, 100, 100), 100.0);
      expect(barHeight(50, 100, 100), 50.0);
    });

    test('при нулевом максимуме не падает', () {
      expect(barHeight(10, 0, 100), 4.0);
    });
  });
}

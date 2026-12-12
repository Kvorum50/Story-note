import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_notes/utils/markdown.dart';

void main() {
  group('Блочный Markdown', () {
    test('разбирает заголовки, цитату, списки и линию', () {
      final blocks = parseMarkdown(
        '# Заголовок 1\n'
        '## Заголовок 2\n'
        '### Заголовок 3\n'
        '> Цитата\n'
        '- Пункт\n'
        '* Ещё пункт\n'
        '1. Первый\n'
        '2) Второй\n'
        '---\n'
        'Обычный текст',
      );

      expect(blocks.map((b) => b.type), [
        MdType.h1,
        MdType.h2,
        MdType.h3,
        MdType.quote,
        MdType.bullet,
        MdType.bullet,
        MdType.numbered,
        MdType.numbered,
        MdType.rule,
        MdType.paragraph,
      ]);
      expect(blocks[0].text, 'Заголовок 1');
      expect(blocks[3].text, 'Цитата');
      expect(blocks[6].number, 1);
      expect(blocks[7].number, 2);
      expect(blocks[9].text, 'Обычный текст');
    });

    test('игнорирует пустые строки и хвостовые пробелы', () {
      final blocks = parseMarkdown('\n\nтекст   \n\n');
      expect(blocks, hasLength(1));
      expect(blocks.first.type, MdType.paragraph);
      expect(blocks.first.text, 'текст');
    });

    test('понимает переводы строк CRLF', () {
      final blocks = parseMarkdown('# Один\r\n# Два');
      expect(blocks, hasLength(2));
      expect(blocks[0].text, 'Один');
      expect(blocks[1].text, 'Два');
    });

    test('пустой текст даёт пустой список блоков', () {
      expect(parseMarkdown(''), isEmpty);
      expect(parseMarkdown('   \n\n'), isEmpty);
    });
  });

  group('Инлайн-разметка', () {
    test('выделяет жирный, курсив, зачёркнутый и код', () {
      final spans = inlineSpans('a **b** *c* ~~d~~ `e`');
      final text = spans
          .whereType<TextSpan>()
          .map((s) => s.text)
          .whereType<String>()
          .toList();
      expect(text, ['a ', 'b', ' ', 'c', ' ', 'd', ' ', 'e']);

      final styles = spans
          .whereType<TextSpan>()
          .where((s) => s.style != null)
          .map((s) => s.style!)
          .toList();
      expect(styles[0].fontWeight, FontWeight.w800);
      expect(styles[1].fontStyle, FontStyle.italic);
      expect(styles[2].decoration, TextDecoration.lineThrough);
      expect(styles[3].fontFamily, 'monospace');
    });

    test('обычный текст остаётся одним участком', () {
      final spans = inlineSpans('просто текст');
      expect(spans.whereType<TextSpan>(), hasLength(1));
      expect(spans.whereType<TextSpan>().first.text, 'просто текст');
    });

    test('незакрытая разметка не ломает текст', () {
      final spans = inlineSpans('**незакрытый текст');
      final text = spans
          .whereType<TextSpan>()
          .map((s) => s.text)
          .whereType<String>()
          .join();
      expect(text, '**незакрытый текст');
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:story_notes/utils/proofread.dart';

void main() {
  group('Разбор ответа LanguageTool', () {
    test('собирает замечания и варианты замены', () {
      final issues = parseLanguageTool(<String, dynamic>{
        'matches': [
          {
            'offset': 10,
            'length': 4,
            'message': 'Возможная опечатка',
            'replacements': [
              {'value': 'слово'},
              {'value': 'слава'},
            ],
            'rule': {'id': 'MORFOLOGIK_RULE_RU_RU', 'category': 'TYPOS'},
          },
        ],
      });

      expect(issues, hasLength(1));
      expect(issues.single.offset, 10);
      expect(issues.single.length, 4);
      expect(issues.single.replacements, ['слово', 'слава']);
      expect(issues.single.rule, 'MORFOLOGIK_RULE_RU_RU');
      expect(issues.single.end, 14);
    });

    test('замечания сортируются по позиции и мусор игнорируется', () {
      final issues = parseLanguageTool(<String, dynamic>{
        'matches': [
          {'offset': 20, 'length': 2, 'message': 'второе'},
          {'offset': -1, 'length': 2, 'message': 'плохое'},
          {'length': 2, 'message': 'без смещения'},
          'строка',
          {'offset': 3, 'length': 1, 'message': 'первое'},
        ],
      });
      expect(issues.map((i) => i.offset), [3, 20]);
    });

    test('пустой ответ не падает', () {
      expect(parseLanguageTool(<String, dynamic>{}), isEmpty);
      expect(
        parseLanguageTool(<String, dynamic>{'matches': 'нет'}),
        isEmpty,
      );
    });
  });

  group('Куски текста', () {
    test('делит длинный текст и покрывает его целиком', () {
      final source = List.generate(500, (i) => 'строка номер $i').join('\n');
      final chunks = splitProofreadChunks(source, size: 1000);
      expect(chunks.length, greaterThan(1));
      final joined = chunks.map((c) => c.text).join();
      expect(joined, source);
      for (final chunk in chunks) {
        expect(chunk.text.length, lessThanOrEqualTo(1000));
      }
    });

    test('короткий текст — один кусок', () {
      final chunks = splitProofreadChunks('коротко');
      expect(chunks, hasLength(1));
      expect(chunks.single.start, 0);
      expect(chunks.single.text, 'коротко');
    });

    test('пустой текст не даёт кусков', () {
      expect(splitProofreadChunks(''), isEmpty);
    });
  });

  group('Фрагмент для показа', () {
    test('вырезает окно вокруг ошибки', () {
      const text = 'Начало предложения с ашипкой и продолжение';
      const issue = ProofIssue(offset: 20, length: 7, message: 'опечатка');
      final snippet = issue.snippet(text, radius: 6);
      expect(snippet, contains('ашипкой'));
      expect(snippet, startsWith('…'));
    });
  });
}

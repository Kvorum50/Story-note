import 'dart:math' as math;

/// Слова, которые не считаем повторами и «словами-паразитами».
const stopWords = <String>{
  'и',
  'в',
  'во',
  'не',
  'что',
  'он',
  'на',
  'я',
  'с',
  'со',
  'как',
  'а',
  'то',
  'все',
  'она',
  'так',
  'его',
  'но',
  'да',
  'ты',
  'к',
  'у',
  'же',
  'вы',
  'за',
  'бы',
  'по',
  'только',
  'ее',
  'мне',
  'было',
  'вот',
  'от',
  'меня',
  'еще',
  'нет',
  'о',
  'из',
  'ему',
  'теперь',
  'когда',
  'даже',
  'ну',
  'вдруг',
  'ли',
  'если',
  'уже',
  'или',
  'ни',
  'быть',
  'был',
  'него',
  'до',
  'вас',
  'нибудь',
  'опять',
  'уж',
  'вам',
  'ведь',
  'там',
  'потом',
  'себя',
  'ничего',
  'ей',
  'может',
  'они',
  'тут',
  'где',
  'есть',
  'надо',
  'ней',
  'для',
  'мы',
  'тебя',
  'их',
  'чем',
  'была',
  'сам',
  'чтоб',
  'без',
  'будто',
  'чего',
  'раз',
  'тоже',
  'себе',
  'под',
  'будет',
  'ж',
  'тогда',
  'кто',
  'этот',
  'того',
  'потому',
  'этого',
  'какой',
  'совсем',
  'ним',
  'здесь',
  'этом',
  'один',
  'почти',
  'мой',
  'тем',
  'чтобы',
  'нее',
  'сейчас',
  'были',
  'куда',
  'зачем',
  'всех',
  'никогда',
  'можно',
  'при',
  'наконец',
  'два',
  'об',
  'другой',
  'хоть',
  'после',
  'над',
  'больше',
  'тот',
  'через',
  'эти',
  'нас',
  'про',
  'всего',
  'них',
  'какая',
  'много',
  'разве',
  'три',
  'эту',
  'моя',
  'впрочем',
  'хорошо',
  'свою',
  'этой',
  'перед',
  'иногда',
  'лучше',
  'чуть',
  'том',
  'нельзя',
  'такой',
  'им',
  'более',
  'всегда',
  'конечно',
  'всю',
  'между',
  'это',
  'весь',
  'всё',
  'свой',
  'свои',
  'который',
  'которая',
  'которые',
  'которое',
};

/// Слова-паразиты, которые полезно подсветить автору.
const parasiteWords = <String>{
  'короче',
  'типа',
  'вообще',
  'просто',
  'буквально',
  'собственно',
  'значит',
  'вроде',
  'наверное',
  'достаточно',
  'некоторый',
  'является',
  'данный',
  'фактически',
  'практически',
  'конкретно',
  'естественно',
  'очевидно',
};

final _wordRe = RegExp(r'[0-9A-Za-z\u0400-\u04FF]+');

/// Считает слова без знаков препинания. Понимает кириллицу и латиницу.
int countWords(String text) => _wordRe.allMatches(text).length;

/// Количество символов без пробелов (то, что обычно показывают редакторы).
int countChars(String text) => text.replaceAll(RegExp(r'\s'), '').length;

/// Время чтения в минутах при скорости ~200 слов в минуту.
int readingMinutes(int words) => words <= 0 ? 0 : (words / 200).ceil();

String _two(int n) => n < 10 ? '0$n' : '$n';

/// Ключ дня для статистики: yyyy-MM-dd.
String dayKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

String todayKey() => dayKey(DateTime.now());

const _months = [
  'янв',
  'фев',
  'мар',
  'апр',
  'мая',
  'июн',
  'июл',
  'авг',
  'сен',
  'окт',
  'ноя',
  'дек',
];

String fmtDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String fmtDateTime(DateTime d) =>
    '${fmtDate(d)}, ${_two(d.hour)}:${_two(d.minute)}';

/// Убирает markdown-служебные символы для заголовков и превью.
String stripMarkdown(String s) => s
    .replaceAll(RegExp(r'^\s*#{1,3}\s*'), '')
    .replaceAll(RegExp(r'^\s*>\s*'), '')
    .replaceAll(RegExp(r'^\s*[-*+]\s+'), '')
    .replaceAll(RegExp(r'^\s*\d+[.)]\s+'), '')
    .replaceAll(RegExp(r'[*_~`]'), '')
    .trim();

/// Часто повторяющиеся слова (без стоп-слов). Возвращает до [limit] штук.
Set<String> repeatedWords(
  String text, {
  int minLength = 4,
  int minCount = 3,
  int limit = 25,
}) {
  final counts = <String, int>{};
  for (final m in _wordRe.allMatches(text.toLowerCase())) {
    final w = m[0]!;
    if (w.length < minLength || stopWords.contains(w)) continue;
    counts[w] = (counts[w] ?? 0) + 1;
  }
  final entries = counts.entries.where((e) => e.value >= minCount).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return entries.take(limit).map((e) => e.key).toSet();
}

/// Найденные в тексте слова-паразиты.
Set<String> foundParasites(String text) {
  final found = <String>{};
  for (final m in _wordRe.allMatches(text.toLowerCase())) {
    if (parasiteWords.contains(m[0])) found.add(m[0]!);
  }
  return found;
}

/// Разница в словах между старой и новой версией текста.
int wordDelta(String oldText, String newText) =>
    countWords(newText) - countWords(oldText);

/// Пытается разобрать дату в свободном формате: 12.05.1247, 1247-05-12,
/// «12 мая 1247». Возвращает null, если не получилось.
DateTime? parseLooseDate(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  final iso = DateTime.tryParse(s);
  if (iso != null) return iso;

  final dotted =
      RegExp(r'^(\d{1,2})[.\-/](\d{1,2})[.\-/](\d{1,4})$').firstMatch(s);
  if (dotted != null) {
    final d = int.parse(dotted[1]!);
    final m = int.parse(dotted[2]!);
    final y = int.parse(dotted[3]!);
    if (m >= 1 && m <= 12 && d >= 1 && d <= 31) return DateTime(y, m, d);
  }

  final words = RegExp(
    r'^(\d{1,2})\s+([а-яё]+)\s+(\d{1,4})$',
    caseSensitive: false,
  ).firstMatch(s);
  if (words != null) {
    final d = int.parse(words[1]!);
    final monthName = words[2]!.toLowerCase();
    const full = [
      'январ',
      'феврал',
      'март',
      'апрел',
      'ма',
      'июн',
      'июл',
      'август',
      'сентябр',
      'октябр',
      'ноябр',
      'декабр',
    ];
    final month = full.indexWhere(
      (m) => monthName.startsWith(m) || m.startsWith(monthName),
    );
    if (month >= 0) return DateTime(int.parse(words[3]!), month + 1, d);
  }
  return null;
}

/// Степенная шкала для мини-графика статистики.
double barHeight(int value, int maxValue, double maxHeight) {
  if (maxValue <= 0) return 4;
  return math.max(4.0, maxHeight * (value / maxValue));
}

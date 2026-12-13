import 'dart:convert';

import 'package:http/http.dart' as http;

const languageToolEndpoint = 'https://api.languagetool.org/v2/check';
const proofreadChunkSize = 12000;

/// Одно замечание LanguageTool.
class ProofIssue {
  const ProofIssue({
    required this.offset,
    required this.length,
    required this.message,
    this.replacements = const <String>[],
    this.rule = '',
    this.category = '',
  });

  final int offset;
  final int length;
  final String message;
  final List<String> replacements;
  final String rule;
  final String category;

  int get end => offset + length;

  ProofIssue shifted(int delta) => ProofIssue(
        offset: offset + delta,
        length: length,
        message: message,
        replacements: replacements,
        rule: rule,
        category: category,
      );

  /// Короткий фрагмент с ошибкой для показа в списке.
  String snippet(String text, {int radius = 24}) {
    if (text.isEmpty) return '';
    final from = (offset - radius).clamp(0, text.length).toInt();
    final to = (end + radius).clamp(0, text.length).toInt();
    final prefix = from > 0 ? '…' : '';
    final suffix = to < text.length ? '…' : '';
    return '$prefix${text.substring(from, to).replaceAll('\n', ' ')}$suffix';
  }
}

class ProofreadError implements Exception {
  ProofreadError(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Разбирает ответ LanguageTool. Вынесено отдельно, чтобы не ходить в сеть
/// в тестах.
List<ProofIssue> parseLanguageTool(Map<String, dynamic> json) {
  final matches = json['matches'];
  if (matches is! List) return <ProofIssue>[];
  final out = <ProofIssue>[];
  for (final raw in matches) {
    if (raw is! Map) continue;
    final offset = (raw['offset'] as num?)?.toInt();
    final length = (raw['length'] as num?)?.toInt();
    if (offset == null || length == null || offset < 0 || length < 0) continue;
    final replacements = <String>[];
    final reps = raw['replacements'];
    if (reps is List) {
      for (final r in reps) {
        if (r is Map) {
          final v = r['value'];
          if (v is String && v.isNotEmpty) replacements.add(v);
        }
        if (replacements.length >= 5) break;
      }
    }
    final category =
        raw['rule'] is Map ? '${(raw['rule'] as Map)['category'] ?? ''}' : '';
    out.add(
      ProofIssue(
        offset: offset,
        length: length,
        message: '${raw['message'] ?? 'Замечание'}',
        replacements: replacements,
        rule: raw['rule'] is Map ? '${(raw['rule'] as Map)['id'] ?? ''}' : '',
        category: category,
      ),
    );
  }
  out.sort((a, b) => a.offset.compareTo(b.offset));
  return out;
}

class ProofChunk {
  const ProofChunk(this.start, this.text);
  final int start;
  final String text;
}

/// Режет текст на куски не длиннее [size], по возможности по границам строк.
List<ProofChunk> splitProofreadChunks(String text,
    {int size = proofreadChunkSize}) {
  if (text.isEmpty) return const <ProofChunk>[];
  final out = <ProofChunk>[];
  var start = 0;
  while (start < text.length) {
    var end = start + size;
    if (end >= text.length) {
      end = text.length;
    } else {
      final nl = text.lastIndexOf('\n', end);
      if (nl > start) end = nl + 1;
    }
    out.add(ProofChunk(start, text.substring(start, end)));
    start = end;
  }
  return out;
}

/// Проверяет орфографию и грамматику через публичный API LanguageTool.
Future<List<ProofIssue>> checkText(
  String text, {
  String language = 'ru-RU',
  http.Client? client,
}) async {
  if (text.trim().isEmpty) return <ProofIssue>[];
  final own = client == null;
  final c = client ?? http.Client();
  final issues = <ProofIssue>[];
  try {
    for (final chunk in splitProofreadChunks(text)) {
      if (chunk.text.trim().isEmpty) continue;
      final response = await c.post(
        Uri.parse(languageToolEndpoint),
        headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'text': chunk.text,
          'language': language,
          'enabledOnly': 'false',
        },
      ).timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) {
        throw ProofreadError(
          'LanguageTool ответил ${response.statusCode}. '
          'Проверьте интернет и попробуйте ещё раз.',
        );
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) continue;
      final parsed = parseLanguageTool(Map<String, dynamic>.from(decoded));
      for (final issue in parsed) {
        issues.add(issue.shifted(chunk.start));
      }
    }
  } on ProofreadError {
    rethrow;
  } catch (e) {
    throw ProofreadError('Не удалось проверить текст: $e');
  } finally {
    if (own) c.close();
  }
  issues.sort((a, b) => a.offset.compareTo(b.offset));
  return issues;
}

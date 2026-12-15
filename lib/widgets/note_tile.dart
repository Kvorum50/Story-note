import 'package:flutter/material.dart';

import '../design.dart';
import '../models/models.dart';
import '../state/settings.dart';
import '../theme.dart';
import '../utils/text.dart';

class NoteTile extends StatelessWidget {
  const NoteTile({
    super.key,
    required this.note,
    required this.onTap,
    this.onLongPress,
    this.selected,
    this.query = '',
  });

  final Note note;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// null — обычный режим; true/false — режим множественного выбора.
  final bool? selected;

  /// Строка поиска: совпадения подсвечиваются красным.
  final String query;

  static Widget _marked(
    String text,
    String query,
    TextStyle style, {
    int? maxLines,
  }) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      );
    }
    final haystack = text.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final at = haystack.indexOf(needle, start);
      if (at < 0) {
        if (start < text.length) {
          spans.add(TextSpan(text: text.substring(start)));
        }
        break;
      }
      if (at > start) spans.add(TextSpan(text: text.substring(start, at)));
      spans.add(
        TextSpan(
          text: text.substring(at, at + needle.length),
          style: const TextStyle(
            color: Color(0xFFE53935),
            fontWeight: FontWeight.w800,
          ),
        ),
      );
      start = at + needle.length;
    }
    return Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    final firstTag = note.tags.isEmpty ? null : note.tags.first;
    final tc = firstTag == null
        ? cs.primary
        : tagColor(firstTag, Theme.of(context).brightness);
    final title = _marked(
      note.title,
      query,
      writing(19, weight: FontWeight.w700),
      maxLines: 1,
    );
    final titleRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (selected != null)
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 1),
            child: Icon(
              selected! ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 22,
              color: selected! ? tc : cs.outline,
            ),
          ),
        Expanded(child: title),
      ],
    );
    final preview = (note.preview.isEmpty || settings.previewLines == 0)
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _marked(
              note.preview,
              query,
              TextStyle(color: cs.onSurfaceVariant, height: 1.4),
              maxLines: settings.previewLines,
            ),
          );

    final tags = note.tags.isEmpty
        ? const SizedBox.shrink()
        : Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final t in note.tags.take(3))
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: tagColor(
                      t,
                      Theme.of(context).brightness,
                    ).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(settings.radius),
                  ),
                  child: Text(
                    t,
                    style: TextStyle(
                      fontSize: 12,
                      color: tagColor(t, Theme.of(context).brightness),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          );

    final metric = settings.statUnit == StatUnit.words
        ? '${fmtCompact(note.words)} сл.'
        : '${fmtCompact(note.chars)} зн.';
    final footer = Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Flexible(child: tags),
          const SizedBox(width: 10),
          Text(
            '$metric · ${relativeTime(note.updatedAt)}',
            style: small,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (note.pinned)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Icon(Icons.push_pin, size: 14, color: cs.primary),
            ),
          if (note.favorite)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(Icons.star, size: 14, color: cs.tertiary),
            ),
          if (settings.cards) ...[
            const Spacer(),
            Text(fmtDate(note.createdAt), style: small),
          ],
        ],
      ),
    );

    if (settings.cards) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: selected == true
              ? cs.surfaceContainerHigh
              : cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(settings.radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 5, color: tc),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [titleRow, preview, footer],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: selected == true
          ? cs.surfaceContainerHigh
          : Theme.of(context).scaffoldBackgroundColor,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: cs.outlineVariant)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 58,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${note.createdAt.day}',
                      style: writing(
                        30,
                        weight: FontWeight.w600,
                        height: 1.1,
                      ).copyWith(color: tc),
                    ),
                    Text(monthShort(note.createdAt.month), style: small),
                    Text('${note.createdAt.year}', style: small),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [titleRow, preview, footer],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String monthShort(int month) => const [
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
    ][month - 1];

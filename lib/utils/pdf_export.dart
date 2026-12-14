import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'markdown.dart';

/// Одна глава PDF-книги.
class PdfChapter {
  PdfChapter({required this.title, required this.body});

  final String title;
  final String body;
}

Future<pw.Font> _loadFont(String asset) async {
  final data = await rootBundle.load(asset);
  return pw.Font.ttf(data);
}

/// Собирает PDF с титульной страницей, оглавлением и главами.
/// Шрифт Roboto поддерживает кириллицу и встроен в документ.
Future<List<int>> buildPdf({
  required String title,
  String author = '',
  required List<PdfChapter> chapters,
  DateTime? modified,
}) async {
  final regular = await _loadFont('assets/fonts/Roboto-Regular.ttf');
  final bold = await _loadFont('assets/fonts/Roboto-Bold.ttf');
  final theme = pw.ThemeData.withFont(base: regular, bold: bold);
  final bookTitle = title.trim().isEmpty ? 'Без названия' : title.trim();
  final list =
      chapters.isEmpty ? [PdfChapter(title: bookTitle, body: '')] : chapters;
  final doc = pw.Document(
    title: bookTitle,
    author: author.trim(),
    theme: theme,
  );

  final textStyle = pw.TextStyle(fontSize: 11.5, lineSpacing: 4, height: 1.45);
  final headingStyle = pw.TextStyle(
    fontSize: 18,
    fontWeight: pw.FontWeight.bold,
  );

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.fromLTRB(46, 52, 46, 52),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Spacer(),
          pw.Text(
            bookTitle,
            style: pw.TextStyle(fontSize: 30, fontWeight: pw.FontWeight.bold),
          ),
          if (author.trim().isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(author.trim(), style: const pw.TextStyle(fontSize: 14)),
          ],
          pw.SizedBox(height: 18),
          pw.Divider(thickness: 1, color: PdfColors.grey400),
          pw.SizedBox(height: 18),
          pw.Text(
            '${list.length} ${_chaptersWord(list.length)}',
            style: pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
          ),
          pw.Spacer(flex: 3),
          pw.Text(
            'StoryNotes · ${(modified ?? DateTime.now()).year}',
            style: pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
          ),
        ],
      ),
    ),
  );

  for (var i = 0; i < list.length; i++) {
    final chapter = list[i];
    final caption =
        chapter.title.trim().isEmpty ? 'Глава ${i + 1}' : chapter.title.trim();
    final blocks = parseMarkdown(chapter.body);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.fromLTRB(46, 46, 46, 46),
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : pw.Container(
                alignment: pw.Alignment.centerRight,
                padding: const pw.EdgeInsets.only(bottom: 12),
                child: pw.Text(
                  bookTitle,
                  style: pw.TextStyle(fontSize: 8, color: PdfColors.grey500),
                ),
              ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            '${context.pageNumber}',
            style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          pw.Text(caption, style: headingStyle),
          pw.SizedBox(height: 14),
          for (final block in blocks) _block(block, textStyle),
        ],
      ),
    );
  }

  final bytes = await doc.save();
  return Uint8List.fromList(bytes);
}

pw.Widget _block(MdBlock block, pw.TextStyle textStyle) {
  switch (block.type) {
    case MdType.h1:
    case MdType.h2:
    case MdType.h3:
      return pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12, bottom: 4),
        child: pw.Text(
          block.text,
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
      );
    case MdType.quote:
      return pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 6),
        padding: const pw.EdgeInsets.only(left: 10),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            left: pw.BorderSide(color: PdfColors.grey400, width: 2),
          ),
        ),
        child: pw.Text(block.text, style: textStyle),
      );
    case MdType.rule:
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 8),
        child: pw.Divider(thickness: 0.6, color: PdfColors.grey400),
      );
    case MdType.bullet:
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(width: 12, child: pw.Text('•', style: textStyle)),
            pw.Expanded(child: pw.Text(block.text, style: textStyle)),
          ],
        ),
      );
    case MdType.numbered:
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(width: 14, child: pw.Text('—', style: textStyle)),
            pw.Expanded(child: pw.Text(block.text, style: textStyle)),
          ],
        ),
      );
    case MdType.paragraph:
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 8),
        child: pw.Text(
          block.text,
          style: textStyle,
          textAlign: pw.TextAlign.justify,
        ),
      );
  }
}

String _chaptersWord(int count) {
  final mod10 = count % 10;
  final mod100 = count % 100;
  if (mod10 == 1 && mod100 != 11) return 'глава';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return 'главы';
  }
  return 'глав';
}

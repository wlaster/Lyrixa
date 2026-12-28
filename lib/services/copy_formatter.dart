import '../models/poem_document.dart';
import '../poetry/chord_transposer.dart';
import '../poetry/poetry_analyzer.dart';
import '../poetry/russian_stress_lexicon.dart';

enum CopyFormatMode {
  cleanText(
    'Чистый текст',
    'Готовый текст стихотворения или песни без знаков ударения',
  ),
  withTitle(
    'С заголовком',
    'Название произведения и чистый отформатированный текст',
  ),
  withAccents(
    'С ударениями',
    'Сохраняет проставленные знаки ударения (удобно для чтецов и вокалистов)',
  ),
  lyricsOnlyNoChordsOrTags(
    'Только слова (без меток и аккордов)',
    'Убирает теги [Куплет]/[Припев] и строки аккордов, оставляя чистые строки',
  ),
  withTheoryMarkup(
    'С поэтическим разбором',
    'Добавляет схему ударений, число слогов, клаузулу и букву рифмы к каждой строке',
  );

  const CopyFormatMode(this.label, this.description);
  final String label;
  final String description;
}

class CopyFormatter {
  CopyFormatter._();

  static String format(
    PoemDocument doc,
    CopyFormatMode mode, {
    PoemAnalysisReport? report,
  }) {
    final normalized = doc.content.replaceAll('\r\n', '\n').trimRight();
    switch (mode) {
      case CopyFormatMode.cleanText:
        return RussianStressLexicon.stripAccents(normalized);

      case CopyFormatMode.withTitle:
        final cleanBody = RussianStressLexicon.stripAccents(normalized);
        final cleanTitle = RussianStressLexicon.stripAccents(doc.title.trim());
        if (cleanTitle.isEmpty) return cleanBody;
        return '$cleanTitle\n\n$cleanBody';

      case CopyFormatMode.withAccents:
        return normalized;

      case CopyFormatMode.lyricsOnlyNoChordsOrTags:
        final tagRegex = RegExp(r'^\s*\[[^\]]+\]\s*$');
        final lines = RussianStressLexicon.stripAccents(normalized)
            .split('\n')
            .where((l) => !tagRegex.hasMatch(l) && !ChordTransposer.isChordLine(l))
            .toList();
        return lines.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();

      case CopyFormatMode.withTheoryMarkup:
        final analysis =
            report ?? PoetryAnalyzer.analyze(doc.content, doc.config);
        final buf = StringBuffer();
        final title = RussianStressLexicon.stripAccents(doc.title.trim());
        if (title.isNotEmpty) {
          buf.writeln(title);
          buf.writeln(
            'Форма: ${doc.config.form.label} | Размер: ${doc.config.meter.label} | Рифмовка: ${doc.config.rhymeScheme.label}',
          );
          buf.writeln('─' * 56);
        }
        for (final line in analysis.lines) {
          if (line.isBlank) {
            buf.writeln();
            continue;
          }
          if (line.isSectionTag || line.isChordLine) {
            buf.writeln(line.rawText.trimRight());
            continue;
          }
          final cleanLine = RussianStressLexicon.stripAccents(line.rawText);
          final meta =
              '[${line.syllableCount} сл. | ${line.rhymeGroupLetter} | ${line.clauseType.shortCode} | ${line.scansionPattern}]';
          buf.writeln('${cleanLine.padRight(38)}  $meta');
        }
        return buf.toString().trimRight();
    }
  }
}

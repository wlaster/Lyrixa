import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/poem_document.dart';
import '../poetry/poetry_analyzer.dart';
import '../poetry/russian_stress_lexicon.dart';

enum ExportFileFormat {
  txt('Текст (.txt)', 'txt', 'text/plain'),
  markdown('Markdown (.md)', 'md', 'text/markdown'),
  pdf('PDF-документ (.pdf)', 'pdf', 'application/pdf'),
  backupJson('Резервная копия тетради (.json)', 'json', 'application/json');

  const ExportFileFormat(this.label, this.extension, this.mimeType);
  final String label;
  final String extension;
  final String mimeType;
}

class ExportImportService {
  ExportImportService._();

  static pw.Font? _regularFont;
  static pw.Font? _boldFont;
  static pw.Font? _italicFont;

  static Future<void> _ensurePdfFontsLoaded() async {
    if (_regularFont != null) return;
    final regData = await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/Roboto-Bold.ttf');
    final italicData = await rootBundle.load('assets/fonts/Roboto-Italic.ttf');
    _regularFont = pw.Font.ttf(regData);
    _boldFont = pw.Font.ttf(boldData);
    _italicFont = pw.Font.ttf(italicData);
  }

  /// Generates file bytes for either a single document (`[doc]`) or an entire collection (`docs`).
  static Future<Uint8List> buildExportBytes({
    required List<PoemDocument> docs,
    required ExportFileFormat format,
    bool preserveAccents = false,
    bool includeTheorySummary = true,
  }) async {
    switch (format) {
      case ExportFileFormat.txt:
        final buf = StringBuffer();
        for (int i = 0; i < docs.length; i++) {
          final d = docs[i];
          final title = preserveAccents
              ? d.title.trim()
              : RussianStressLexicon.stripAccents(d.title.trim());
          final body = preserveAccents
              ? d.content.trimRight()
              : RussianStressLexicon.stripAccents(d.content.trimRight());
          if (title.isNotEmpty) {
            buf.writeln(title);
            buf.writeln('=' * title.length.clamp(8, 40));
            buf.writeln();
          }
          if (includeTheorySummary) {
            buf.writeln(
              'Тип: ${d.kind.label} | Форма: ${d.config.form.label} | Размер: ${d.config.meter.label}',
            );
            buf.writeln();
          }
          buf.writeln(body);
          if (i < docs.length - 1) {
            buf.writeln('\n\n${"─" * 40}\n');
          }
        }
        return Uint8List.fromList(utf8.encode(buf.toString()));

      case ExportFileFormat.markdown:
        final buf = StringBuffer();
        if (docs.length > 1) {
          buf.writeln('# Сборник произведений — Lyrixa Studio\n');
        }
        for (int i = 0; i < docs.length; i++) {
          final d = docs[i];
          final title = preserveAccents
              ? d.title.trim()
              : RussianStressLexicon.stripAccents(d.title.trim());
          final body = preserveAccents
              ? d.content.trimRight()
              : RussianStressLexicon.stripAccents(d.content.trimRight());
          buf.writeln('## ${title.isEmpty ? "Без названия" : title}\n');
          if (includeTheorySummary) {
            final rep = PoetryAnalyzer.analyze(d.content, d.config);
            buf.writeln(
              '> **${d.kind.label}** • Размер: *${d.config.meter.label}* • '
              'Рифмовка: *${d.config.rhymeScheme.label}* • '
              'Строк: ${rep.verseLineCount} • Соблюдение теории: ${rep.theoryComplianceScore}%\n',
            );
          }
          for (final line in body.replaceAll('\r\n', '\n').split('\n')) {
            if (line.trim().isEmpty) {
              buf.writeln();
            } else {
              // Two trailing spaces preserve poetic line breaks in standard Markdown
              buf.writeln('$line  ');
            }
          }
          if (i < docs.length - 1) {
            buf.writeln('\n---\n');
          }
        }
        return Uint8List.fromList(utf8.encode(buf.toString()));

      case ExportFileFormat.backupJson:
        final jsonStr = const JsonEncoder.withIndent('  ').convert(
          docs.map((d) => d.toJson()).toList(growable: false),
        );
        return Uint8List.fromList(utf8.encode(jsonStr));

      case ExportFileFormat.pdf:
        return _buildPdfBytes(
          docs: docs,
          preserveAccents: preserveAccents,
          includeTheorySummary: includeTheorySummary,
        );
    }
  }

  static Future<Uint8List> _buildPdfBytes({
    required List<PoemDocument> docs,
    required bool preserveAccents,
    required bool includeTheorySummary,
  }) async {
    await _ensurePdfFontsLoaded();
    final pdf = pw.Document(
      title: docs.length == 1 ? docs.first.title : 'Сборник Lyrixa Studio',
      author: 'Lyrixa Studio',
    );

    final theme = pw.ThemeData.withFont(
      base: _regularFont!,
      bold: _boldFont!,
      italic: _italicFont!,
    );

    for (final doc in docs) {
      // Note: standard Roboto TTF doesn't always shape U+0301 combining acute in PDF engines cleanly,
      // so unless preserveAccents is explicitly requested, stripAccents gives crisp literary typography.
      final cleanTitle = RussianStressLexicon.stripAccents(doc.title.trim());
      final bodyText = preserveAccents
          ? doc.content.replaceAll('\r\n', '\n').trimRight()
          : RussianStressLexicon.stripAccents(
              doc.content.replaceAll('\r\n', '\n').trimRight(),
            );
      final report = PoetryAnalyzer.analyze(doc.content, doc.config);

      pdf.addPage(
        pw.MultiPage(
          theme: theme,
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 48, vertical: 44),
          footer: (ctx) => pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(top: 12),
            child: pw.Text(
              'Lyrixa Studio • Стр. ${ctx.pageNumber} из ${ctx.pagesCount}',
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey600,
              ),
            ),
          ),
          build: (ctx) => <pw.Widget>[
            pw.Text(
              cleanTitle.isEmpty ? 'Без названия' : cleanTitle,
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            if (includeTheorySummary) ...<pw.Widget>[
              pw.SizedBox(height: 6),
              pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  '${doc.kind.label}  •  Форма: ${doc.config.form.label}  •  '
                  'Размер: ${doc.config.meter.label}  •  Рифмовка: ${doc.config.rhymeScheme.label}  •  '
                  'Строк: ${report.verseLineCount}',
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontStyle: pw.FontStyle.italic,
                    color: PdfColors.grey800,
                  ),
                ),
              ),
            ],
            pw.SizedBox(height: 18),
            ...bodyText.split('\n').map((line) {
              if (line.trim().isEmpty) {
                return pw.SizedBox(height: 11);
              }
              final isTag =
                  line.trim().startsWith('[') && line.trim().endsWith(']');
              return pw.Padding(
                padding: pw.EdgeInsets.only(
                  top: isTag ? 8 : 1.5,
                  bottom: isTag ? 3 : 1.5,
                ),
                child: pw.Text(
                  line,
                  style: pw.TextStyle(
                    fontSize: isTag ? 11 : 12.5,
                    fontWeight:
                        isTag ? pw.FontWeight.bold : pw.FontWeight.normal,
                    color: isTag ? PdfColors.brown700 : PdfColors.black,
                  ),
                ),
              );
            }),
          ],
        ),
      );
    }

    return pdf.save();
  }

  /// Opens native Save File dialog on Windows / Android SAF and writes bytes.
  static Future<String?> saveToDeviceFile({
    required Uint8List bytes,
    required String suggestedBaseName,
    required ExportFileFormat format,
  }) async {
    final safeName = _sanitizeFileName(suggestedBaseName);
    final fileName = '$safeName.${format.extension}';

    final outputUri = await FilePicker.saveFile(
      dialogTitle: 'Сохранить ${format.label}',
      fileName: fileName,
      bytes: bytes,
      mimeType: format.mimeType,
      windowsOptions: WindowsOptions(
        saveExtensions: <String>[format.extension],
      ),
    );

    if (outputUri == null) return null;
    if (outputUri.scheme == 'file') {
      final path = outputUri.toFilePath();
      final outFile = File(path);
      if (!await outFile.exists() || await outFile.length() == 0) {
        await outFile.writeAsBytes(bytes, flush: true);
      }
      return path;
    }
    return outputUri.toString();
  }

  /// Shares exported file via native Android/Windows Share sheet (great for small-screen phone use!).
  static Future<void> shareExportedFile({
    required Uint8List bytes,
    required String suggestedBaseName,
    required ExportFileFormat format,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final safeName = _sanitizeFileName(suggestedBaseName);
    final filePath =
        '${tempDir.path}${Platform.pathSeparator}$safeName.${format.extension}';
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(filePath, mimeType: format.mimeType)],
        subject: safeName,
      ),
    );
  }

  /// Imports `.txt`, `.md`, or `.json` library backup from device storage.
  static Future<List<PoemDocument>> pickAndImportDocuments() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Импорт стихов, песен или резервной копии',
      type: FileType.custom,
      allowedExtensions: const <String>['txt', 'md', 'json'],
    );
    if (picked == null) {
      return const <PoemDocument>[];
    }

    final fileBytes = await picked.xFile.readAsBytes();
    final rawText = utf8.decode(fileBytes, allowMalformed: true);
    if (rawText.trim().isEmpty) return const <PoemDocument>[];

    final ext = (picked.extension ?? '').toLowerCase();
    if (ext == 'json') {
      final decoded = jsonDecode(rawText);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(PoemDocument.fromJson)
            .toList();
      } else if (decoded is Map<String, dynamic>) {
        return <PoemDocument>[PoemDocument.fromJson(decoded)];
      }
    }

    // Plain .txt or .md import -> create a clean new PoemDocument
    final rawName = picked.name;
    final dotIdx = rawName.lastIndexOf('.');
    final baseTitle =
        dotIdx > 0 ? rawName.substring(0, dotIdx) : rawName;
    final hasSongTags = RegExp(r'^\s*\[(Куплет|Припев|Бридж|Verse|Chorus)',
            caseSensitive: false, multiLine: true)
        .hasMatch(rawText);

    return <PoemDocument>[
      PoemDocument(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: baseTitle.isEmpty ? 'Импортированный текст' : baseTitle,
        content: rawText.replaceAll('\r\n', '\n').trim(),
        kind: hasSongTags ? WorkKind.song : WorkKind.poem,
        config: hasSongTags
            ? PoetryTargetConfig.forPreset(PoeticFormPreset.popSongStructure)
            : PoetryTargetConfig.forPreset(PoeticFormPreset.classicQuatrain),
        updatedAt: DateTime.now(),
      ),
    ];
  }

  static String _sanitizeFileName(String raw) {
    final cleaned = RussianStressLexicon.stripAccents(raw.trim())
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    return cleaned.isEmpty ? 'lyrixa_poem' : cleaned;
  }
}

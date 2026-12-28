import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:wwbox/main.dart';
import 'package:wwbox/models/poem_document.dart';
import 'package:wwbox/poetry/chord_transposer.dart';
import 'package:wwbox/poetry/poetry_analyzer.dart';
import 'package:wwbox/poetry/rhyme_suggester.dart';
import 'package:wwbox/poetry/synonym_suggester.dart';
import 'package:wwbox/services/copy_formatter.dart';
import 'package:wwbox/services/export_import_service.dart';
import 'package:wwbox/services/poem_storage.dart';

void main() {
  group('PoetryAnalyzer, Chords, Equirhythmia & Toggleable Euphony', () {
    test('recognizes 4-foot iambic ABAB quatrain with clause alternation', () {
      const text = 'В тума́не у́треннем доро́га\n'
          'Ведёт сквозь ти́хий со́нный сад,\n'
          'И от роди́мого поро́га\n'
          'Лучи́ холо́дные блестя́т.';

      final config =
          PoetryTargetConfig.forPreset(PoeticFormPreset.classicQuatrain);
      final report = PoetryAnalyzer.analyze(text, config);

      expect(report.verseLineCount, 4);
      expect(report.stanzas.length, 1);
      expect(report.stanzas.first.detectedRhymeScheme, 'ABAB');
      expect(report.stanzas.first.rhymeSchemeMatches, isTrue);
      expect(report.lines[0].syllableCount, 9);
      expect(report.lines[0].clauseType, ClauseType.feminine);
      expect(report.lines[1].syllableCount, 8);
      expect(report.lines[1].clauseType, ClauseType.masculine);
      expect(report.theoryComplianceScore, 100);
    });

    test('validates Haiku 5-7-5 syllable structure', () {
      final config = PoetryTargetConfig.forPreset(PoeticFormPreset.haiku);

      final validReport = PoetryAnalyzer.analyze(
        'Ти́хий ста́рый пруд\nВдруг пры́гнула лягу́шка\nЛёгкий всплеск в ночи́',
        config,
      );
      expect(validReport.lines[0].syllableCount, 5);
      expect(validReport.lines[1].syllableCount, 7);
      expect(validReport.lines[2].syllableCount, 5);
      expect(validReport.theoryComplianceScore, 100);
    });

    test('ignores song tags & chord lines, transposes chords, and compares Куплет 1 <-> Куплет 2',
        () {
      const songText = '[Куплет 1]\n'
          'Am          F\n'
          'Ве́тер но́сит ли́стья в па́рке,\n'
          'C           G\n'
          'Га́снет ме́дленно зака́т,\n'
          '\n'
          '[Куплет 2]\n'
          'Am          F\n'
          'Го́род ды́шит тёплым све́том,\n'
          'C           G\n'
          'До́ждь стучи́т в моё окно́,';

      final config =
          PoetryTargetConfig.forPreset(PoeticFormPreset.trochaicSong);
      final report = PoetryAnalyzer.analyze(songText, config);

      expect(report.hasChordLines, isTrue);
      expect(report.verseLineCount, 4);
      expect(report.equirhythmiaComparisons.length, 1);
      final equi = report.equirhythmiaComparisons.first;
      expect(equi.referenceTitle, 'Куплет 1');
      expect(equi.targetTitle, 'Куплет 2');
      expect(equi.pairs.first.syllableDelta, 0);

      final transposed = ChordTransposer.transposeTextChords(songText, 2);
      expect(transposed, contains('Bm          G'));
      expect(transposed, contains('D           A'));
      expect(transposed, contains('Ве́тер но́сит ли́стья в па́рке,'));
    });

    test('Point 5 euphony check flags consonant clusters & repetitions and can be turned OFF',
        () {
      const harshText = 'Встреч всплеск мглы звучит\n'
          'Снова всплеск уходит в лес';

      final enabledCfg = const PoetryTargetConfig(
        meter: PoeticMeter.free,
        rhymeScheme: RhymeSchemePreset.free,
        checkEuphony: true,
      );
      final enabledReport = PoetryAnalyzer.analyze(harshText, enabledCfg);
      expect(enabledReport.euphonyWarningCount, greaterThan(0));
      expect(enabledReport.lines[0].euphonyIssues, isNotEmpty);
      expect(enabledReport.lines[1].euphonyIssues, isNotEmpty);

      final disabledCfg = enabledCfg.copyWith(checkEuphony: false);
      final disabledReport = PoetryAnalyzer.analyze(harshText, disabledCfg);
      expect(disabledReport.euphonyWarningCount, 0);
      expect(disabledReport.lines[0].euphonyIssues, isEmpty);
      expect(disabledReport.lines[1].euphonyIssues, isEmpty);
    });

    test('RhymeSuggester, SynonymSuggester, CopyFormatter, and ExportImportService work cleanly',
        () async {
      final rhymes = RhymeSuggester.suggest('рассвет', hideWeakVerbRhymes: true);
      expect(
        rhymes.map((s) => s.word),
        containsAll(<String>['ответ', 'привет', 'куплет']),
      );

      final shorterSynonyms = SynonymSuggester.suggest(
        'дорога',
        deltaFilter: -1,
      );
      expect(shorterSynonyms.map((s) => s.word), contains('тропа'));

      final doc = PoemStorage.createStarterDocuments()[1];
      final lyricsOnly = CopyFormatter.format(
        doc,
        CopyFormatMode.lyricsOnlyNoChordsOrTags,
      );
      expect(lyricsOnly.contains('[Куплет 1]'), isFalse);
      expect(lyricsOnly.contains('Am          F'), isFalse);
      expect(lyricsOnly, contains('Ветер носит листья в парке,'));

      final mdBytes = await ExportImportService.buildExportBytes(
        docs: <PoemDocument>[doc],
        format: ExportFileFormat.markdown,
      );
      expect(utf8.decode(mdBytes), contains('## Огни ночного города'));

      final pdfBytes = await ExportImportService.buildExportBytes(
        docs: <PoemDocument>[doc],
        format: ExportFileFormat.pdf,
      );
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    });
  });

  group('Adaptive Desktop & Small-Screen Android Widget Tests', () {
    testWidgets('desktop studio edits text and copies clean poem',
        (WidgetTester tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall methodCall) async {
          if (methodCall.method == 'Clipboard.setData') {
            final args = methodCall.arguments as Map<dynamic, dynamic>;
            copiedText = args['text'] as String?;
          } else if (methodCall.method == 'Clipboard.getData') {
            return <String, dynamic>{'text': copiedText};
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await tester.binding.setSurfaceSize(const Size(1280, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        PoetryStudioApp(
          initialDocuments: PoemStorage.createStarterDocuments(),
        ),
      );
      await tester.pumpAndSettle();

      final editorFinder = find.byKey(const Key('poem_editor_field'));
      expect(find.text('Lyrixa Studio'), findsOneWidget);
      await tester.enterText(
        editorFinder,
        'Моро́з и со́лнце де́нь чуде́сный\nЕщё ты дре́млешь дру́г преле́стный',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('primary_copy_button')));
      await tester.pumpAndSettle();

      expect(
        copiedText,
        'Мороз и солнце день чудесный\nЕщё ты дремлешь друг прелестный',
      );
    });

    testWidgets('Android small screen (360x780) navigates all 4 tabs and toggles Euphony cleanly',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        PoetryStudioApp(
          initialDocuments: PoemStorage.createStarterDocuments(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('compact_bottom_nav')), findsOneWidget);
      expect(find.text('Тетрадь'), findsOneWidget);
      expect(find.text('Редактор'), findsOneWidget);
      expect(find.text('Разбор'), findsOneWidget);
      expect(find.text('Словари'), findsOneWidget);

      // Scroll horizontal mobile ribbon to Euphony chip and toggle it OFF
      final euphonyChip = find.byKey(const Key('toolbar_euphony_chip'));
      expect(euphonyChip, findsOneWidget);
      await tester.ensureVisible(euphonyChip);
      await tester.pumpAndSettle();
      await tester.tap(euphonyChip);
      await tester.pumpAndSettle();

      // Switch to Разбор tab and check Equirhythmia switcher
      await tester.tap(find.text('Разбор'));
      await tester.pumpAndSettle();
      expect(find.text('Благозвучие: Выкл'), findsOneWidget);

      // Switch to Словари tab (Рифмы / Синонимы / Теория / Справка)
      await tester.tap(find.text('Словари'));
      await tester.pumpAndSettle();
      expect(find.text('Подбор рифм'), findsOneWidget);

      await tester.tap(find.text('Синонимы'));
      await tester.pumpAndSettle();
      expect(find.text('Синонимы по числу слогов и ритму'), findsOneWidget);

      // Switch to Тетрадь tab and select song with chords
      await tester.tap(find.text('Тетрадь'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Огни ночного города'));
      await tester.pumpAndSettle();
      expect(find.text('118 BPM'), findsOneWidget);
    });
  });
}

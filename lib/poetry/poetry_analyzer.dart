import '../models/poem_document.dart';
import 'chord_transposer.dart';
import 'russian_stress_lexicon.dart';

enum StressSource {
  explicit, // User accent mark (а́) or letter ё
  dictionary, // Exact match in built-in or 135k lexicon
  monosyllable, // Single-syllable content word (prosodically flexible in Russian verse)
  clitic, // Preposition / particle / conjunction (normally unstressed)
  heuristic, // Morphological estimate
}

class SyllableUnit {
  const SyllableUnit({
    required this.text,
    required this.vowel,
    required this.indexInLine,
    required this.indexInWord,
    required this.isStressed,
    required this.stressSource,
  });

  final String text;
  final String vowel;
  final int indexInLine;
  final int indexInWord;
  final bool isStressed;
  final StressSource stressSource;
}

class WordUnit {
  const WordUnit({
    required this.rawWord,
    required this.cleanWord,
    required this.wordIndexInLine,
    required this.startOffsetInLine,
    required this.endOffsetInLine,
    required this.syllables,
    required this.stressedSyllableInWord,
    required this.stressSource,
  });

  final String rawWord;
  final String cleanWord;
  final int wordIndexInLine;
  final int startOffsetInLine;
  final int endOffsetInLine;
  final List<SyllableUnit> syllables;
  final int stressedSyllableInWord;
  final StressSource stressSource;
}

enum LineHealth {
  good,
  warning,
  issue,
  neutral,
}

class LineAnalysis {
  const LineAnalysis({
    required this.lineNumber,
    required this.rawText,
    required this.isBlank,
    required this.isSectionTag,
    required this.isChordLine,
    required this.sectionTitle,
    required this.words,
    required this.syllables,
    required this.scansionPattern,
    required this.detectedMeter,
    required this.detectedFeet,
    required this.clauseType,
    required this.rhymeTailExact,
    required this.rhymeTailAssonance,
    required this.rhymeGroupLetter,
    required this.rhymeGroupIndex,
    required this.matchesTargetMeter,
    required this.matchesTargetSyllables,
    required this.matchesTargetRhyme,
    required this.issues,
    required this.euphonyIssues,
    required this.health,
  });

  final int lineNumber;
  final String rawText;
  final bool isBlank;
  final bool isSectionTag;
  final bool isChordLine;
  final String? sectionTitle;
  final List<WordUnit> words;
  final List<SyllableUnit> syllables;
  final String scansionPattern;
  final PoeticMeter? detectedMeter;
  final int detectedFeet;
  final ClauseType clauseType;
  final String rhymeTailExact;
  final String rhymeTailAssonance;
  final String rhymeGroupLetter;
  final int rhymeGroupIndex;
  final bool matchesTargetMeter;
  final bool matchesTargetSyllables;
  final bool matchesTargetRhyme;
  final List<String> issues;
  /// Point 5 warnings (consonant junctions & close lexical repetitions), empty when `config.checkEuphony == false`.
  final List<String> euphonyIssues;
  final LineHealth health;

  int get syllableCount => syllables.length;
  bool get isVerseLine =>
      !isBlank && !isSectionTag && !isChordLine && syllables.isNotEmpty;

  String? get lastCleanWord =>
      words.isEmpty ? null : words.last.cleanWord.toLowerCase();

  List<int> get stressedSyllablePositions {
    final out = <int>[];
    for (int i = 0; i < syllables.length; i++) {
      if (syllables[i].isStressed) out.add(i + 1);
    }
    return out;
  }
}

class StanzaAnalysis {
  const StanzaAnalysis({
    required this.stanzaIndex,
    required this.sectionLabel,
    required this.lines,
    required this.detectedRhymeScheme,
    required this.expectedRhymeScheme,
    required this.rhymeSchemeMatches,
    required this.issues,
  });

  final int stanzaIndex;
  final String? sectionLabel;
  final List<LineAnalysis> lines;
  final String detectedRhymeScheme;
  final String expectedRhymeScheme;
  final bool rhymeSchemeMatches;
  final List<String> issues;

  String get displayTitle =>
      sectionLabel ?? 'Строфа $stanzaIndex';
}

class EquirhythmiaLinePair {
  const EquirhythmiaLinePair({
    required this.lineIndexInSection,
    required this.referenceLine,
    required this.targetLine,
    required this.syllableDelta,
    required this.accentsMatch,
    required this.note,
  });

  final int lineIndexInSection;
  final LineAnalysis referenceLine;
  final LineAnalysis targetLine;
  final int syllableDelta;
  final bool accentsMatch;
  final String note;

  bool get isPerfect => syllableDelta == 0 && accentsMatch;
}

class EquirhythmiaSectionComparison {
  const EquirhythmiaSectionComparison({
    required this.referenceTitle,
    required this.targetTitle,
    required this.pairs,
    required this.lineCountDiff,
  });

  final String referenceTitle;
  final String targetTitle;
  final List<EquirhythmiaLinePair> pairs;
  final int lineCountDiff;

  int get matchingLinesCount => pairs.where((p) => p.isPerfect).length;
}

class PoemAnalysisReport {
  const PoemAnalysisReport({
    required this.lines,
    required this.stanzas,
    required this.equirhythmiaComparisons,
    required this.verseLineCount,
    required this.wordCount,
    required this.totalSyllables,
    required this.averageSyllablesPerLine,
    required this.dominantMeter,
    required this.theoryComplianceScore,
    required this.estimatedDurationSeconds,
    required this.euphonyWarningCount,
    required this.hasChordLines,
    required this.formWarnings,
    required this.summaryTips,
  });

  final List<LineAnalysis> lines;
  final List<StanzaAnalysis> stanzas;
  final List<EquirhythmiaSectionComparison> equirhythmiaComparisons;
  final int verseLineCount;
  final int wordCount;
  final int totalSyllables;
  final double averageSyllablesPerLine;
  final PoeticMeter dominantMeter;
  final int theoryComplianceScore;
  final int estimatedDurationSeconds;
  final int euphonyWarningCount;
  final bool hasChordLines;
  final List<String> formWarnings;
  final List<String> summaryTips;
}

class PoetryAnalyzer {
  PoetryAnalyzer._();

  static final RegExp _sectionTagRegex = RegExp(r'^\s*\[([^\]]+)\]\s*$');
  static final RegExp _wordTokenRegex = RegExp(
    "[A-Za-zА-Яа-яЁё\u0301]+(?:-[A-Za-zА-Яа-яЁё\u0301]+)*",
  );

  static PoemAnalysisReport analyze(String content, PoetryTargetConfig config) {
    final rawLines = content.replaceAll('\r\n', '\n').split('\n');

    final prelimLines = <_PrelimLine>[];
    bool hasChordLines = false;
    for (int i = 0; i < rawLines.length; i++) {
      final pl = _analyzeSingleLinePrelim(i + 1, rawLines[i], config);
      if (pl.isChordLine) hasChordLines = true;
      prelimLines.add(pl);
    }

    // Group verse lines into stanzas (chord lines do NOT split a stanza, blank lines & [Section] tags DO)
    final stanzaGroups = <_StanzaBuilder>[];
    String? currentSection;
    _StanzaBuilder? activeStanza;

    for (final pl in prelimLines) {
      if (pl.isSectionTag) {
        if (activeStanza != null && activeStanza.prelimVerseLines.isNotEmpty) {
          stanzaGroups.add(activeStanza);
          activeStanza = null;
        }
        currentSection = pl.sectionTitle;
        continue;
      }
      if (pl.isChordLine) {
        // Chord line sits above a lyric line without breaking the stanza
        continue;
      }
      if (pl.isBlank || pl.syllables.isEmpty) {
        if (activeStanza != null && activeStanza.prelimVerseLines.isNotEmpty) {
          stanzaGroups.add(activeStanza);
          activeStanza = null;
        }
        continue;
      }
      activeStanza ??= _StanzaBuilder(
        index: stanzaGroups.length + 1,
        sectionLabel: currentSection,
      );
      activeStanza.prelimVerseLines.add(pl);
    }
    if (activeStanza != null && activeStanza.prelimVerseLines.isNotEmpty) {
      stanzaGroups.add(activeStanza);
    }

    final lineRhymeLetter = <int, String>{};
    final lineRhymeIdx = <int, int>{};
    final lineRhymeOk = <int, bool>{};
    final lineExtraIssues = <int, List<String>>{};
    final lineEuphonyIssues = <int, List<String>>{};

    for (final sb in stanzaGroups) {
      _evaluateStanzaRhymes(
        sb,
        config,
        lineRhymeLetter,
        lineRhymeIdx,
        lineRhymeOk,
        lineExtraIssues,
      );
      if (config.checkEuphony) {
        _evaluateStanzaEuphony(sb, config, lineEuphonyIssues);
      }
    }

    if (config.form == PoeticFormPreset.haiku) {
      const haikuTargets = <int>[5, 7, 5];
      for (final sb in stanzaGroups) {
        for (int idx = 0; idx < sb.prelimVerseLines.length; idx++) {
          final pl = sb.prelimVerseLines[idx];
          if (idx < haikuTargets.length) {
            final expected = haikuTargets[idx];
            if (pl.syllables.length != expected) {
              (lineExtraIssues[pl.lineNumber] ??= <String>[]).add(
                'В хокку ${idx + 1}-я строка должна содержать $expected слогов (сейчас ${pl.syllables.length})',
              );
            }
          } else {
            (lineExtraIssues[pl.lineNumber] ??= <String>[]).add(
              'Классическое хокку состоит ровно из 3 строк (5–7–5)',
            );
          }
        }
      }
    }

    final finalLines = <LineAnalysis>[];
    final lineByNumber = <int, LineAnalysis>{};
    int totalEuphonyWarnings = 0;

    for (final pl in prelimLines) {
      final extra = lineExtraIssues[pl.lineNumber] ?? const <String>[];
      final allIssues = <String>[...pl.issues, ...extra];
      final euphony = config.checkEuphony
          ? (lineEuphonyIssues[pl.lineNumber] ?? const <String>[])
          : const <String>[];
      totalEuphonyWarnings += euphony.length;

      final rhymeOk = lineRhymeOk[pl.lineNumber] ?? true;

      bool syllablesOk = pl.matchesTargetSyllables;
      if (config.form == PoeticFormPreset.haiku &&
          !pl.isBlank &&
          !pl.isSectionTag &&
          !pl.isChordLine) {
        syllablesOk = !extra.any((e) => e.contains('хокку'));
      }

      LineHealth health = LineHealth.neutral;
      if (!pl.isBlank &&
          !pl.isSectionTag &&
          !pl.isChordLine &&
          pl.syllables.isNotEmpty) {
        if (!pl.matchesTargetMeter || !syllablesOk || !rhymeOk) {
          health = allIssues.length >= 2 ? LineHealth.issue : LineHealth.warning;
        } else if (allIssues.isNotEmpty || euphony.isNotEmpty) {
          health = LineHealth.warning;
        } else {
          health = LineHealth.good;
        }
      }

      final la = LineAnalysis(
        lineNumber: pl.lineNumber,
        rawText: pl.rawText,
        isBlank: pl.isBlank,
        isSectionTag: pl.isSectionTag,
        isChordLine: pl.isChordLine,
        sectionTitle: pl.sectionTitle,
        words: pl.words,
        syllables: pl.syllables,
        scansionPattern: pl.scansionPattern,
        detectedMeter: pl.detectedMeter,
        detectedFeet: pl.detectedFeet,
        clauseType: pl.clauseType,
        rhymeTailExact: pl.rhymeTailExact,
        rhymeTailAssonance: pl.rhymeTailAssonance,
        rhymeGroupLetter: lineRhymeLetter[pl.lineNumber] ?? '·',
        rhymeGroupIndex: lineRhymeIdx[pl.lineNumber] ?? -1,
        matchesTargetMeter: pl.matchesTargetMeter,
        matchesTargetSyllables: syllablesOk,
        matchesTargetRhyme: rhymeOk,
        issues: allIssues,
        euphonyIssues: euphony,
        health: health,
      );
      finalLines.add(la);
      lineByNumber[la.lineNumber] = la;
    }

    final finalStanzas = <StanzaAnalysis>[];
    for (final sb in stanzaGroups) {
      final stanzaLines = sb.prelimVerseLines
          .map((p) => lineByNumber[p.lineNumber]!)
          .toList(growable: false);
      finalStanzas.add(
        StanzaAnalysis(
          stanzaIndex: sb.index,
          sectionLabel: sb.sectionLabel,
          lines: stanzaLines,
          detectedRhymeScheme: sb.detectedScheme,
          expectedRhymeScheme: sb.expectedScheme,
          rhymeSchemeMatches: sb.schemeMatches,
          issues: sb.stanzaIssues,
        ),
      );
    }

    // Build Verse-to-Verse Equirhythmia comparisons (Куплет 1 <-> Куплет 2/3... or Stanza 1 <-> Stanza 2...)
    final equirhythmia = _buildEquirhythmiaComparisons(finalStanzas);

    final verseLines = finalLines.where((l) => l.isVerseLine).toList();
    final verseLineCount = verseLines.length;
    int wordCount = 0;
    int totalSyllables = 0;
    final meterVotes = <PoeticMeter, int>{};

    int compliantChecks = 0;
    int totalChecks = 0;

    for (final vl in verseLines) {
      wordCount += vl.words.length;
      totalSyllables += vl.syllableCount;
      if (vl.detectedMeter != null && vl.detectedMeter != PoeticMeter.free) {
        meterVotes[vl.detectedMeter!] =
            (meterVotes[vl.detectedMeter!] ?? 0) + 1;
      }
      totalChecks += 3;
      if (vl.matchesTargetMeter) compliantChecks++;
      if (vl.matchesTargetSyllables) compliantChecks++;
      if (vl.matchesTargetRhyme) compliantChecks++;
    }

    PoeticMeter dominantMeter = PoeticMeter.free;
    int bestVotes = 0;
    meterVotes.forEach((meter, votes) {
      if (votes > bestVotes) {
        bestVotes = votes;
        dominantMeter = meter;
      }
    });

    final formWarnings = _checkOverallForm(verseLines, finalStanzas, config);
    int complianceScore = totalChecks == 0
        ? 100
        : ((compliantChecks / totalChecks) * 100).round();
    if (formWarnings.isNotEmpty && verseLines.isNotEmpty) {
      complianceScore =
          (complianceScore - formWarnings.length * 6).clamp(0, 100);
    }

    final syllablesPerSec = config.bpm > 0
        ? ((config.bpm / 60.0) * 1.15).clamp(1.5, 4.5)
        : 3.2;
    final estimatedSeconds = verseLineCount == 0
        ? 0
        : ((totalSyllables / syllablesPerSec) + finalStanzas.length * 1.5)
            .round();

    final summaryTips = _buildSummaryTips(
      verseLines,
      dominantMeter,
      totalEuphonyWarnings,
      config,
    );

    return PoemAnalysisReport(
      lines: finalLines,
      stanzas: finalStanzas,
      equirhythmiaComparisons: equirhythmia,
      verseLineCount: verseLineCount,
      wordCount: wordCount,
      totalSyllables: totalSyllables,
      averageSyllablesPerLine:
          verseLineCount == 0 ? 0 : totalSyllables / verseLineCount,
      dominantMeter: dominantMeter,
      theoryComplianceScore: complianceScore,
      estimatedDurationSeconds: estimatedSeconds,
      euphonyWarningCount: totalEuphonyWarnings,
      hasChordLines: hasChordLines,
      formWarnings: formWarnings,
      summaryTips: summaryTips,
    );
  }

  /// Point 5: Euphony (благозвучие — стыки 4+ согласных и скопление шипящих) & lexical repetitions.
  static void _evaluateStanzaEuphony(
    _StanzaBuilder sb,
    PoetryTargetConfig config,
    Map<int, List<String>> lineEuphonyIssues,
  ) {
    final lines = sb.prelimVerseLines;

    if (config.checkConsonantClusters) {
      for (final pl in lines) {
        final cleanWords = pl.words
            .map((w) => w.cleanWord.toLowerCase())
            .where((w) => w.isNotEmpty)
            .toList();
        if (cleanWords.isEmpty) continue;

        // 1. Check continuous consonant stream across words (ignoring spaces and ь/ъ)
        final joinedNoSpace = cleanWords.join(' ');
        int runCount = 0;
        final clusterBuf = StringBuffer();
        String? worstCluster;

        for (int i = 0; i < joinedNoSpace.length; i++) {
          final ch = joinedNoSpace[i];
          if (ch == ' ' || ch == '-') {
            if (runCount > 0) clusterBuf.write(ch);
            continue;
          }
          if (ch == 'ь' || ch == 'ъ') continue;
          if (RussianStressLexicon.isRussianConsonantChar(ch)) {
            runCount++;
            clusterBuf.write(ch);
            if (runCount >= 5 &&
                (worstCluster == null ||
                    clusterBuf.length > worstCluster.length)) {
              worstCluster = clusterBuf.toString().trim();
            }
          } else {
            runCount = 0;
            clusterBuf.clear();
          }
        }

        if (worstCluster != null) {
          (lineEuphonyIssues[pl.lineNumber] ??= <String>[]).add(
            'Благозвучие: тяжёлый стык 5+ согласных подряд («$worstCluster») — трудно для вокала и чтения вслух',
          );
        }

        // 2. Check excessive sibilants (ж, ш, щ, ч >= 4 in a single line)
        int sibilantCount = 0;
        for (int i = 0; i < joinedNoSpace.length; i++) {
          if (RussianStressLexicon.russianSibilants
              .contains(joinedNoSpace[i])) {
            sibilantCount++;
          }
        }
        if (sibilantCount >= 4) {
          (lineEuphonyIssues[pl.lineNumber] ??= <String>[]).add(
            'Благозвучие: обилие шипящих в строке ($sibilantCount звук. ж/ш/щ/ч)',
          );
        }
      }
    }

    if (config.checkWordRepetitions && lines.length >= 2) {
      // Check content-word / stem repetition across adjacent or 1-apart lines in the stanza
      for (int i = 1; i < lines.length; i++) {
        final currWords = _extractContentStems(lines[i].words);
        final prevWords = <String, String>{
          ..._extractContentStems(lines[i - 1].words),
          if (i >= 2) ..._extractContentStems(lines[i - 2].words),
        };

        final repeated = <String>[];
        currWords.forEach((stem, fullWord) {
          // Ignore intentional anaphora when identical first word starts consecutive lines
          final isAnaphora = lines[i].words.isNotEmpty &&
              lines[i - 1].words.isNotEmpty &&
              lines[i].words.first.cleanWord.toLowerCase() == fullWord &&
              lines[i - 1].words.first.cleanWord.toLowerCase() == fullWord;
          if (!isAnaphora && prevWords.containsKey(stem)) {
            final prevWord = prevWords[stem]!;
            repeated.add(
              prevWord == fullWord ? '«$fullWord»' : '«$prevWord / $fullWord»',
            );
          }
        });

        if (repeated.isNotEmpty) {
          (lineEuphonyIssues[lines[i].lineNumber] ??= <String>[]).add(
            'Лексический повтор рядом стоящих строк: ${repeated.take(2).join(", ")}',
          );
        }
      }
    }
  }

  static Map<String, String> _extractContentStems(List<WordUnit> words) {
    final map = <String, String>{};
    const ignoredCommon = <String>{
      'меня', 'тебя', 'себя', 'тебе', 'мной', 'тобой', 'него', 'нее', 'его',
      'моя', 'мое', 'мои', 'твоя', 'твое', 'твои', 'своя', 'свои', 'этот',
      'эта', 'это', 'эти', 'когда', 'тогда', 'только', 'снова', 'опять',
      'через', 'между', 'будет', 'было', 'были', 'есть',
    };
    for (final w in words) {
      final clean = w.cleanWord.toLowerCase().replaceAll('ё', 'е');
      if (clean.length < 4) continue;
      if (RussianStressLexicon.unstressedClitics.contains(clean)) continue;
      if (ignoredCommon.contains(clean)) continue;
      // Approximate stem (first 5+ chars or word minus 2-char inflection)
      final stemLen = clean.length >= 7
          ? clean.length - 2
          : (clean.length >= 5 ? clean.length - 1 : clean.length);
      final stem = clean.substring(0, stemLen);
      map.putIfAbsent(stem, () => w.cleanWord.toLowerCase());
    }
    return map;
  }

  /// Point 4: Compares `[Куплет 1]` with `[Куплет 2]`, `[Куплет 3]`... (or Stanza 1 with Stanza 2+ if unlabeled/verse)
  static List<EquirhythmiaSectionComparison> _buildEquirhythmiaComparisons(
    List<StanzaAnalysis> stanzas,
  ) {
    if (stanzas.length < 2) return const <EquirhythmiaSectionComparison>[];

    // Prefer comparing sections tagged as "Куплет ..." or "Verse ..."; if no section labels exist, compare Stanza 1 against subsequent stanzas!
    final verseStanzas = stanzas.where((s) {
      final label = (s.sectionLabel ?? '').toLowerCase();
      return label.contains('куплет') || label.contains('verse');
    }).toList();

    final pool = verseStanzas.length >= 2
        ? verseStanzas
        : (stanzas.every((s) => s.sectionLabel == null)
            ? stanzas
            : const <StanzaAnalysis>[]);
    if (pool.length < 2) return const <EquirhythmiaSectionComparison>[];

    final ref = pool.first;
    final comparisons = <EquirhythmiaSectionComparison>[];

    for (int s = 1; s < pool.length; s++) {
      final target = pool[s];
      final pairCount = ref.lines.length < target.lines.length
          ? ref.lines.length
          : target.lines.length;
      final pairs = <EquirhythmiaLinePair>[];

      for (int i = 0; i < pairCount; i++) {
        final rLine = ref.lines[i];
        final tLine = target.lines[i];
        final delta = tLine.syllableCount - rLine.syllableCount;

        // Compare main stressed beat positions (filtering out flexible monosyllables, focusing on primary rhythmic accents)
        final rAccents = _strongStressPositions(rLine);
        final tAccents = _strongStressPositions(tLine);
        final lastStressSame =
            (rLine.clauseType == tLine.clauseType) && delta == 0;
        final overlapOk = _accentsCompatible(rAccents, tAccents) && lastStressSame;

        String note;
        if (delta == 0 && overlapOk) {
          note = 'Идеальная эквиритмия (${tLine.syllableCount} сл.)';
        } else if (delta != 0) {
          final sign = delta > 0 ? '+$delta' : '$delta';
          note =
              'Разница в слогах: $sign (${tLine.syllableCount} вместо ${rLine.syllableCount} сл.)';
        } else if (rLine.clauseType != tLine.clauseType) {
          note =
              'Разная клаузула: «${tLine.clauseType.label}» вместо «${rLine.clauseType.label}»';
        } else {
          note =
              'Смещение вокальных акцентов: ударные слоги ${tAccents.join(",")} вместо ${rAccents.join(",")}';
        }

        pairs.add(
          EquirhythmiaLinePair(
            lineIndexInSection: i + 1,
            referenceLine: rLine,
            targetLine: tLine,
            syllableDelta: delta,
            accentsMatch: overlapOk,
            note: note,
          ),
        );
      }

      comparisons.add(
        EquirhythmiaSectionComparison(
          referenceTitle: ref.displayTitle,
          targetTitle: target.displayTitle,
          pairs: pairs,
          lineCountDiff: target.lines.length - ref.lines.length,
        ),
      );
    }

    return comparisons;
  }

  static List<int> _strongStressPositions(LineAnalysis line) {
    final pos = <int>[];
    for (int i = 0; i < line.syllables.length; i++) {
      final s = line.syllables[i];
      if (s.isStressed && s.stressSource != StressSource.monosyllable) {
        pos.add(i + 1);
      }
    }
    return pos.isEmpty ? line.stressedSyllablePositions : pos;
  }

  static bool _accentsCompatible(List<int> a, List<int> b) {
    if (a.isEmpty || b.isEmpty) return true;
    // Check that final accent matches and no stress sits +/-1 syllable off an anchor stress without shared beats
    if (a.last != b.last) return false;
    int shared = 0;
    for (final x in a) {
      if (b.contains(x)) shared++;
    }
    final minLen = a.length < b.length ? a.length : b.length;
    return shared >= (minLen + 1) ~/ 2;
  }

  static _PrelimLine _analyzeSingleLinePrelim(
    int lineNumber,
    String rawText,
    PoetryTargetConfig config,
  ) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return _PrelimLine.empty(lineNumber, rawText);
    }

    final tagMatch = _sectionTagRegex.firstMatch(trimmed);
    if (tagMatch != null) {
      return _PrelimLine.sectionTag(
        lineNumber,
        rawText,
        tagMatch.group(1)!.trim(),
      );
    }

    if (ChordTransposer.isChordLine(trimmed)) {
      return _PrelimLine.chordLine(lineNumber, rawText);
    }

    final words = <WordUnit>[];
    final lineSyllables = <SyllableUnit>[];
    int wordIdx = 0;

    for (final match in _wordTokenRegex.allMatches(rawText)) {
      final rawWord = match.group(0)!;
      final parsed = _parseWord(
        rawWord: rawWord,
        wordIndexInLine: wordIdx,
        startOffset: match.start,
        endOffset: match.end,
        startingSyllableIndexInLine: lineSyllables.length,
      );
      words.add(parsed);
      lineSyllables.addAll(parsed.syllables);
      wordIdx++;
    }

    if (lineSyllables.isEmpty) {
      return _PrelimLine.empty(lineNumber, rawText);
    }

    final scansionPattern =
        lineSyllables.map((s) => s.isStressed ? '—' : '∪').join(' ');

    final clauseType = _classifyClause(lineSyllables);
    final tails = _extractPhoneticRhymeTails(words, lineSyllables);
    final detectedMeter = _detectBestMeterForLine(lineSyllables);
    final activeMeter =
        config.meter == PoeticMeter.free ? detectedMeter : config.meter;
    final detectedFeet = activeMeter == null || activeMeter == PoeticMeter.free
        ? 0
        : _estimateFeetCount(lineSyllables.length, activeMeter);

    final issues = <String>[];

    bool matchesMeter = true;
    if (config.meter != PoeticMeter.free) {
      final meterEval = _checkMeterCompliance(
        lineSyllables,
        config.meter,
        allowPyrrhic: config.allowPyrrhic,
      );
      matchesMeter = meterEval.matches;
      if (!matchesMeter && meterEval.reason != null) {
        issues.add(meterEval.reason!);
      }

      if (config.targetFeet > 0) {
        final expectedBase = config.targetFeet * config.meter.footLength;
        final minSyl =
            (expectedBase - (config.meter.footLength - 1)).clamp(1, 100);
        final maxSyl = expectedBase + 2;
        if (lineSyllables.length < minSyl || lineSyllables.length > maxSyl) {
          matchesMeter = false;
          issues.add(
            'Для ${config.targetFeet}-стопного размера (${config.meter.label}) ожидается $minSyl–$maxSyl слогов, сейчас ${lineSyllables.length}',
          );
        }
      }
    }

    bool matchesSyllables = true;
    if (config.targetSyllables > 0) {
      final diff = (lineSyllables.length - config.targetSyllables).abs();
      if (diff > 1) {
        matchesSyllables = false;
        issues.add(
          'Целевая длина строки — ${config.targetSyllables} слогов (сейчас ${lineSyllables.length})',
        );
      } else if (diff == 1) {
        issues.add(
          'Отклонение в 1 слог от эталона (${lineSyllables.length} вместо ${config.targetSyllables})',
        );
      }
    }

    return _PrelimLine(
      lineNumber: lineNumber,
      rawText: rawText,
      isBlank: false,
      isSectionTag: false,
      isChordLine: false,
      sectionTitle: null,
      words: words,
      syllables: lineSyllables,
      scansionPattern: scansionPattern,
      detectedMeter: detectedMeter,
      detectedFeet: detectedFeet,
      clauseType: clauseType,
      rhymeTailExact: tails.exact,
      rhymeTailAssonance: tails.assonance,
      matchesTargetMeter: matchesMeter,
      matchesTargetSyllables: matchesSyllables,
      issues: issues,
    );
  }

  static WordUnit _parseWord({
    required String rawWord,
    required int wordIndexInLine,
    required int startOffset,
    required int endOffset,
    required int startingSyllableIndexInLine,
  }) {
    final cleanChars = <String>[];
    final vowelCharPositions = <int>[];
    int explicitStressVowelIdx = -1;
    int yoStressVowelIdx = -1;

    int vowelCounter = 0;
    for (int i = 0; i < rawWord.length; i++) {
      final ch = rawWord[i];
      if (ch == RussianStressLexicon.combiningAcute) {
        if (vowelCounter > 0) {
          explicitStressVowelIdx = vowelCounter - 1;
        }
        continue;
      }
      final cleanIdx = cleanChars.length;
      cleanChars.add(ch);
      final lower = ch.toLowerCase();
      if (RussianStressLexicon.isVowelChar(lower)) {
        final isCyrillic =
            RussianStressLexicon.isCyrillicWord(rawWord.toLowerCase());
        if (!isCyrillic &&
            lower == 'e' &&
            i == rawWord.length - 1 &&
            vowelCounter > 0 &&
            !rawWord.toLowerCase().endsWith('ee') &&
            !rawWord.toLowerCase().endsWith('le')) {
          continue;
        }
        if (!isCyrillic &&
            vowelCharPositions.isNotEmpty &&
            vowelCharPositions.last == cleanIdx - 1) {
          continue;
        }
        if (lower == 'ё' && yoStressVowelIdx == -1) {
          yoStressVowelIdx = vowelCounter;
        }
        vowelCharPositions.add(cleanIdx);
        vowelCounter++;
      }
    }

    final cleanWord = cleanChars.join();
    final cleanLower = cleanWord.toLowerCase();
    final vowelCount = vowelCharPositions.length;

    if (vowelCount == 0) {
      return WordUnit(
        rawWord: rawWord,
        cleanWord: cleanWord,
        wordIndexInLine: wordIndexInLine,
        startOffsetInLine: startOffset,
        endOffsetInLine: endOffset,
        syllables: const <SyllableUnit>[],
        stressedSyllableInWord: -1,
        stressSource: StressSource.clitic,
      );
    }

    int stressedIdx = -1;
    StressSource source = StressSource.heuristic;

    if (explicitStressVowelIdx >= 0 && explicitStressVowelIdx < vowelCount) {
      stressedIdx = explicitStressVowelIdx;
      source = StressSource.explicit;
    } else if (yoStressVowelIdx >= 0 && yoStressVowelIdx < vowelCount) {
      stressedIdx = yoStressVowelIdx;
      source = StressSource.explicit;
    } else if (vowelCount == 1) {
      if (RussianStressLexicon.unstressedClitics.contains(cleanLower)) {
        stressedIdx = -1;
        source = StressSource.clitic;
      } else {
        stressedIdx = 0;
        source = StressSource.monosyllable;
      }
    } else {
      final est = RussianStressLexicon.estimateStress(cleanLower, vowelCount);
      stressedIdx = est.index;
      source = est.isKnownOrStrong
          ? StressSource.dictionary
          : StressSource.heuristic;
    }

    final syllables = <SyllableUnit>[];
    int segStart = 0;
    for (int v = 0; v < vowelCount; v++) {
      final vPos = vowelCharPositions[v];
      int segEnd;
      if (v == vowelCount - 1) {
        segEnd = cleanChars.length;
      } else {
        final nextVPos = vowelCharPositions[v + 1];
        final consonantsBetween = nextVPos - vPos - 1;
        if (consonantsBetween <= 1) {
          segEnd = vPos + 1;
        } else {
          int splitAt = vPos + 1 + (consonantsBetween ~/ 2);
          while (splitAt < nextVPos &&
              (cleanChars[splitAt].toLowerCase() == 'ь' ||
                  cleanChars[splitAt].toLowerCase() == 'ъ')) {
            splitAt++;
          }
          segEnd = splitAt;
        }
      }

      final sylText = cleanChars.sublist(segStart, segEnd).join();
      final vowelChar = cleanChars[vPos].toLowerCase();
      syllables.add(
        SyllableUnit(
          text: sylText,
          vowel: vowelChar,
          indexInLine: startingSyllableIndexInLine + v,
          indexInWord: v,
          isStressed: v == stressedIdx,
          stressSource: source,
        ),
      );
      segStart = segEnd;
    }

    return WordUnit(
      rawWord: rawWord,
      cleanWord: cleanWord,
      wordIndexInLine: wordIndexInLine,
      startOffsetInLine: startOffset,
      endOffsetInLine: endOffset,
      syllables: syllables,
      stressedSyllableInWord: stressedIdx,
      stressSource: source,
    );
  }

  static ClauseType _classifyClause(List<SyllableUnit> syllables) {
    if (syllables.isEmpty) return ClauseType.unknown;
    int lastStressed = -1;
    for (int i = syllables.length - 1; i >= 0; i--) {
      if (syllables[i].isStressed) {
        lastStressed = i;
        break;
      }
    }
    if (lastStressed < 0) return ClauseType.unknown;
    final fromEnd = syllables.length - 1 - lastStressed;
    switch (fromEnd) {
      case 0:
        return ClauseType.masculine;
      case 1:
        return ClauseType.feminine;
      case 2:
        return ClauseType.dactylic;
      default:
        return ClauseType.hyperdactylic;
    }
  }

  static ({bool matches, String? reason}) _checkMeterCompliance(
    List<SyllableUnit> syllables,
    PoeticMeter meter, {
    required bool allowPyrrhic,
  }) {
    if (meter == PoeticMeter.free || syllables.isEmpty) {
      return (matches: true, reason: null);
    }

    int strongPositions = 0;
    int strongHits = 0;
    final misplacedWords = <int>[];

    for (int i = 0; i < syllables.length; i++) {
      final syl = syllables[i];
      final expectedStrong = meter.isExpectedStressAt(i);
      if (expectedStrong) {
        strongPositions++;
        if (syl.isStressed) strongHits++;
      } else {
        final isDefinitePolysyllableStress = syl.isStressed &&
            (syl.stressSource == StressSource.explicit ||
                syl.stressSource == StressSource.dictionary ||
                syl.stressSource == StressSource.heuristic);
        if (isDefinitePolysyllableStress) {
          misplacedWords.add(i + 1);
        }
      }
    }

    if (misplacedWords.isNotEmpty) {
      final posList = misplacedWords.join(', ');
      return (
        matches: false,
        reason:
            'Сбой ритма (${meter.label}): ударение попало на безударную позицию (слог $posList)',
      );
    }

    if (strongPositions > 0) {
      if (!allowPyrrhic && strongHits < strongPositions) {
        return (
          matches: false,
          reason:
              'Пропущено схемное ударение (пиррихий отключён в настройках размера)',
        );
      }
      final minRequiredHits = strongPositions <= 2 ? 1 : (strongPositions ~/ 2);
      if (strongHits < minRequiredHits) {
        return (
          matches: false,
          reason:
              'Слишком мало опорных ударений для размера «${meter.label}» ($strongHits из $strongPositions)',
        );
      }
    }

    return (matches: true, reason: null);
  }

  static PoeticMeter? _detectBestMeterForLine(List<SyllableUnit> syllables) {
    if (syllables.length < 3) return null;

    const candidates = <PoeticMeter>[
      PoeticMeter.iamb,
      PoeticMeter.trochee,
      PoeticMeter.dactyl,
      PoeticMeter.amphibrach,
      PoeticMeter.anapest,
    ];

    PoeticMeter? best;
    double bestScore = -999;

    for (final meter in candidates) {
      double score = 0;
      int strongTotal = 0;
      for (int i = 0; i < syllables.length; i++) {
        final syl = syllables[i];
        final expectedStrong = meter.isExpectedStressAt(i);
        final weight = (syl.stressSource == StressSource.explicit ||
                syl.stressSource == StressSource.dictionary)
            ? 2.0
            : (syl.stressSource == StressSource.monosyllable ? 0.6 : 1.3);

        if (expectedStrong) {
          strongTotal++;
          if (syl.isStressed) {
            score += 2.2 * weight;
          } else if (meter.footLength == 3) {
            score -= 1.4;
          } else {
            score -= 0.35;
          }
        } else {
          if (syl.isStressed && syl.stressSource != StressSource.monosyllable) {
            score -= 2.8 * weight;
          } else {
            score += 0.4;
          }
        }
      }
      if (strongTotal > 0) {
        final normalized = score / syllables.length;
        if (normalized > bestScore) {
          bestScore = normalized;
          best = meter;
        }
      }
    }

    return bestScore > 0.15 ? best : PoeticMeter.free;
  }

  static int _estimateFeetCount(int syllableCount, PoeticMeter meter) {
    if (meter == PoeticMeter.free || syllableCount == 0) return 0;
    return (syllableCount / meter.footLength).round().clamp(1, 12);
  }

  static ({String exact, String assonance}) _extractPhoneticRhymeTails(
    List<WordUnit> words,
    List<SyllableUnit> lineSyllables,
  ) {
    if (words.isEmpty || lineSyllables.isEmpty) {
      return (exact: '', assonance: '');
    }

    WordUnit targetWord = words.last;
    for (int i = words.length - 1; i >= 0; i--) {
      if (words[i].syllables.any((s) => s.isStressed)) {
        targetWord = words[i];
        break;
      }
    }

    return phoneticRhymeSignatureForWord(
      targetWord.cleanWord,
      stressedVowelIndex: targetWord.stressedSyllableInWord,
    );
  }

  static ({String exact, String assonance}) phoneticRhymeSignatureForWord(
    String cleanWord, {
    int? stressedVowelIndex,
  }) {
    final w =
        RussianStressLexicon.stripAccents(cleanWord).toLowerCase().trim();
    if (w.isEmpty) return (exact: '', assonance: '');

    final vowelIndices = <int>[];
    int yoIdx = -1;
    for (int i = 0; i < w.length; i++) {
      if (RussianStressLexicon.isVowelChar(w[i])) {
        if (w[i] == 'ё' && yoIdx == -1) yoIdx = vowelIndices.length;
        vowelIndices.add(i);
      }
    }
    if (vowelIndices.isEmpty) return (exact: w, assonance: '');

    int stressSyl = stressedVowelIndex ?? -1;
    if (stressSyl < 0 || stressSyl >= vowelIndices.length) {
      if (yoIdx >= 0) {
        stressSyl = yoIdx;
      } else {
        stressSyl =
            RussianStressLexicon.estimateStress(w, vowelIndices.length).index;
      }
    }
    if (stressSyl < 0) stressSyl = vowelIndices.length - 1;

    final startCharIdx = vowelIndices[stressSyl];
    String tail = w.substring(startCharIdx);

    tail = tail
        .replaceAll('ться', 'ца')
        .replaceAll('тся', 'ца')
        .replaceAll('стн', 'сн')
        .replaceAll('здн', 'зн')
        .replaceAll('лнц', 'нц')
        .replaceAll('ого', 'ова')
        .replaceAll('его', 'ева')
        .replaceAll('ь', '')
        .replaceAll('ъ', '');

    final exactBuf = StringBuffer();
    final vowelBuf = StringBuffer();

    for (int i = 0; i < tail.length; i++) {
      final ch = tail[i];
      final isFirstStressedVowel = i == 0;
      if (RussianStressLexicon.isVowelChar(ch)) {
        final normV = _normalizeRhymeVowel(ch, isStressed: isFirstStressedVowel);
        exactBuf.write(normV);
        vowelBuf.write(normV);
      } else {
        final isFinalConsonant = i == tail.length - 1;
        final normC = isFinalConsonant ? _devoiceConsonant(ch) : ch;
        final currentStr = exactBuf.toString();
        if (currentStr.isEmpty || currentStr[currentStr.length - 1] != normC) {
          exactBuf.write(normC);
        }
      }
    }

    return (exact: exactBuf.toString(), assonance: vowelBuf.toString());
  }

  static String _normalizeRhymeVowel(String v, {required bool isStressed}) {
    switch (v) {
      case 'я':
        return 'а';
      case 'ю':
        return 'у';
      case 'ё':
        return 'о';
      case 'е':
        return isStressed ? 'э' : 'и';
      case 'ы':
        return 'и';
      case 'о':
        return isStressed ? 'о' : 'а';
      default:
        return v;
    }
  }

  static String _devoiceConsonant(String c) {
    switch (c) {
      case 'б':
        return 'п';
      case 'в':
        return 'ф';
      case 'г':
        return 'к';
      case 'д':
        return 'т';
      case 'ж':
        return 'ш';
      case 'з':
        return 'с';
      default:
        return c;
    }
  }

  static bool _doLinesRhyme(_PrelimLine a, _PrelimLine b) {
    if (a.rhymeTailExact.isEmpty || b.rhymeTailExact.isEmpty) return false;
    if (a.rhymeTailExact == b.rhymeTailExact) return true;

    if (a.clauseType == b.clauseType) {
      final ta = a.rhymeTailExact;
      final tb = a == b ? ta : b.rhymeTailExact;

      if ((tb.endsWith('й') && tb.substring(0, tb.length - 1) == ta) ||
          (ta.endsWith('й') && ta.substring(0, ta.length - 1) == tb)) {
        return true;
      }

      if (a.rhymeTailAssonance.length >= 2 &&
          a.rhymeTailAssonance == b.rhymeTailAssonance) {
        final ca = _extractConsonants(ta);
        final cb = _extractConsonants(tb);
        if (ca == cb) return true;
        if (ca.isNotEmpty &&
            cb.isNotEmpty &&
            (ca[0] == cb[0] || ca[ca.length - 1] == cb[cb.length - 1])) {
          return true;
        }
      }

      if (a.rhymeTailAssonance.length == 1 &&
          a.rhymeTailAssonance == b.rhymeTailAssonance &&
          ta.length >= 2 &&
          tb.length >= 2 &&
          ta.substring(1) == tb.substring(1)) {
        return true;
      }
    }

    return false;
  }

  static String _extractConsonants(String s) {
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (!RussianStressLexicon.isVowelChar(s[i])) {
        buf.write(s[i]);
      }
    }
    return buf.toString();
  }

  static void _evaluateStanzaRhymes(
    _StanzaBuilder sb,
    PoetryTargetConfig config,
    Map<int, String> lineRhymeLetter,
    Map<int, int> lineRhymeIdx,
    Map<int, bool> lineRhymeOk,
    Map<int, List<String>> lineExtraIssues,
  ) {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    final lines = sb.prelimVerseLines;
    final assignedGroup = List<int>.filled(lines.length, -1);
    int nextGroup = 0;

    for (int i = 0; i < lines.length; i++) {
      if (assignedGroup[i] != -1) continue;
      assignedGroup[i] = nextGroup;
      for (int j = i + 1; j < lines.length; j++) {
        if (assignedGroup[j] == -1 && _doLinesRhyme(lines[i], lines[j])) {
          assignedGroup[j] = nextGroup;
        }
      }
      nextGroup++;
    }

    final schemeBuf = StringBuffer();
    for (int i = 0; i < lines.length; i++) {
      final g = assignedGroup[i];
      final letter = g < letters.length ? letters[g] : '?';
      schemeBuf.write(letter);
      lineRhymeLetter[lines[i].lineNumber] = letter;
      lineRhymeIdx[lines[i].lineNumber] = g;
      lineRhymeOk[lines[i].lineNumber] = true;
    }

    sb.detectedScheme = schemeBuf.toString();
    final targetPattern = config.rhymeScheme.normalizedPattern();
    sb.expectedScheme = targetPattern;

    if (targetPattern.isEmpty) {
      sb.schemeMatches = true;
      return;
    }

    bool allMatch = true;
    final chunkLen = targetPattern.length;

    for (int start = 0; start < lines.length; start += chunkLen) {
      final end = (start + chunkLen) < lines.length
          ? (start + chunkLen)
          : lines.length;
      final subLen = end - start;
      if (subLen < chunkLen) {
        allMatch = false;
        sb.stanzaIssues.add(
          'Строфа содержит $subLen стр., для схемы ${config.rhymeScheme.label} нужно $chunkLen стр.',
        );
      }

      for (int i = 0; i < subLen; i++) {
        for (int j = i + 1; j < subLen; j++) {
          final shouldRhyme = targetPattern[i] == targetPattern[j];
          final actuallyRhymes =
              _doLinesRhyme(lines[start + i], lines[start + j]);

          if (shouldRhyme && !actuallyRhymes) {
            allMatch = false;
            lineRhymeOk[lines[start + j].lineNumber] = false;
            (lineExtraIssues[lines[start + j].lineNumber] ??= <String>[]).add(
              'Ожидается рифма со строкой ${lines[start + i].lineNumber} по схеме $targetPattern',
            );
          }
        }
      }

      if (config.checkClauseAlternation && subLen >= 2) {
        for (int i = 0; i < subLen - 1; i++) {
          if (targetPattern[i] != targetPattern[i + 1]) {
            final c1 = lines[start + i].clauseType;
            final c2 = lines[start + i + 1].clauseType;
            if (c1 != ClauseType.unknown &&
                c2 != ClauseType.unknown &&
                c1 == c2) {
              (lineExtraIssues[lines[start + i + 1].lineNumber] ??= <String>[])
                  .add(
                'Нарушен альтернанс клаузул: соседние нерифмующиеся строки обе имеют окончание «${c2.label}»',
              );
            }
          }
        }
      }
    }

    sb.schemeMatches = allMatch;
  }

  static List<String> _checkOverallForm(
    List<LineAnalysis> verseLines,
    List<StanzaAnalysis> stanzas,
    PoetryTargetConfig config,
  ) {
    final warnings = <String>[];
    if (verseLines.isEmpty) return warnings;

    switch (config.form) {
      case PoeticFormPreset.haiku:
        if (stanzas.length == 1 && verseLines.length != 3) {
          warnings.add(
            'Хокку состоит из 3 строк по схеме 5–7–5 слогов (сейчас строк: ${verseLines.length}).',
          );
        }
        break;
      case PoeticFormPreset.limerick:
        for (final s in stanzas) {
          if (s.lines.length != 5) {
            warnings.add(
              'В строфе ${s.stanzaIndex} лимерика должно быть 5 строк со схемой AABBA (сейчас ${s.lines.length}).',
            );
          }
        }
        break;
      case PoeticFormPreset.sonnet:
        if (verseLines.length != 14) {
          warnings.add(
            'Классический сонет требует ровно 14 стихотворных строк (сейчас ${verseLines.length}).',
          );
        }
        break;
      case PoeticFormPreset.oneginStanza:
        if (verseLines.length % 14 != 0) {
          warnings.add(
            'Онегинская строфа состоит из 14 строк: AbAb CCdd EffE gg (сейчас ${verseLines.length}).',
          );
        }
        break;
      default:
        break;
    }

    return warnings;
  }

  static List<String> _buildSummaryTips(
    List<LineAnalysis> verseLines,
    PoeticMeter dominantMeter,
    int totalEuphonyWarnings,
    PoetryTargetConfig config,
  ) {
    if (verseLines.isEmpty) {
      return const <String>[
        'Начните писать стихотворение или песню — сразу появятся слоги, ударения и рифмовка.',
      ];
    }

    final tips = <String>[];
    final issueLines = verseLines
        .where((l) => l.health == LineHealth.issue || !l.matchesTargetMeter)
        .length;
    final unrhymedLines =
        verseLines.where((l) => !l.matchesTargetRhyme).length;

    if (issueLines == 0 && unrhymedLines == 0 && totalEuphonyWarnings == 0) {
      tips.add(
        'Ритм, рифмовка и благозвучие выдержаны отлично! Преобладающий размер: ${dominantMeter.label}.',
      );
    } else {
      if (issueLines > 0) {
        tips.add(
          'Проверьте ритм в $issueLines стр.: нажмите на любой слог в панели «Разбор», чтобы уточнить ударение.',
        );
      }
      if (unrhymedLines > 0) {
        tips.add(
          'В $unrhymedLines стр. рифма отклоняется от схемы ${config.rhymeScheme.label}.',
        );
      }
      if (config.checkEuphony && totalEuphonyWarnings > 0) {
        tips.add(
          'Найдено $totalEuphonyWarnings замеч. по благозвучию/повторам (проверку можно выключить в «Теории»).',
        );
      }
    }

    return tips;
  }
}

class _PrelimLine {
  _PrelimLine({
    required this.lineNumber,
    required this.rawText,
    required this.isBlank,
    required this.isSectionTag,
    required this.isChordLine,
    required this.sectionTitle,
    required this.words,
    required this.syllables,
    required this.scansionPattern,
    required this.detectedMeter,
    required this.detectedFeet,
    required this.clauseType,
    required this.rhymeTailExact,
    required this.rhymeTailAssonance,
    required this.matchesTargetMeter,
    required this.matchesTargetSyllables,
    required this.issues,
  });

  factory _PrelimLine.empty(int lineNumber, String rawText) => _PrelimLine(
        lineNumber: lineNumber,
        rawText: rawText,
        isBlank: true,
        isSectionTag: false,
        isChordLine: false,
        sectionTitle: null,
        words: const <WordUnit>[],
        syllables: const <SyllableUnit>[],
        scansionPattern: '',
        detectedMeter: null,
        detectedFeet: 0,
        clauseType: ClauseType.unknown,
        rhymeTailExact: '',
        rhymeTailAssonance: '',
        matchesTargetMeter: true,
        matchesTargetSyllables: true,
        issues: const <String>[],
      );

  factory _PrelimLine.sectionTag(
    int lineNumber,
    String rawText,
    String sectionTitle,
  ) =>
      _PrelimLine(
        lineNumber: lineNumber,
        rawText: rawText,
        isBlank: false,
        isSectionTag: true,
        isChordLine: false,
        sectionTitle: sectionTitle,
        words: const <WordUnit>[],
        syllables: const <SyllableUnit>[],
        scansionPattern: '',
        detectedMeter: null,
        detectedFeet: 0,
        clauseType: ClauseType.unknown,
        rhymeTailExact: '',
        rhymeTailAssonance: '',
        matchesTargetMeter: true,
        matchesTargetSyllables: true,
        issues: const <String>[],
      );

  factory _PrelimLine.chordLine(int lineNumber, String rawText) => _PrelimLine(
        lineNumber: lineNumber,
        rawText: rawText,
        isBlank: false,
        isSectionTag: false,
        isChordLine: true,
        sectionTitle: null,
        words: const <WordUnit>[],
        syllables: const <SyllableUnit>[],
        scansionPattern: '',
        detectedMeter: null,
        detectedFeet: 0,
        clauseType: ClauseType.unknown,
        rhymeTailExact: '',
        rhymeTailAssonance: '',
        matchesTargetMeter: true,
        matchesTargetSyllables: true,
        issues: const <String>[],
      );

  final int lineNumber;
  final String rawText;
  final bool isBlank;
  final bool isSectionTag;
  final bool isChordLine;
  final String? sectionTitle;
  final List<WordUnit> words;
  final List<SyllableUnit> syllables;
  final String scansionPattern;
  final PoeticMeter? detectedMeter;
  final int detectedFeet;
  final ClauseType clauseType;
  final String rhymeTailExact;
  final String rhymeTailAssonance;
  final bool matchesTargetMeter;
  final bool matchesTargetSyllables;
  final List<String> issues;
}

class _StanzaBuilder {
  _StanzaBuilder({
    required this.index,
    required this.sectionLabel,
  });

  final int index;
  final String? sectionLabel;
  final List<_PrelimLine> prelimVerseLines = <_PrelimLine>[];
  String detectedScheme = '';
  String expectedScheme = '';
  bool schemeMatches = true;
  final List<String> stanzaIssues = <String>[];
}

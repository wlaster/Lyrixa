import 'package:flutter/material.dart';

import '../../models/poem_document.dart';
import '../../poetry/poetry_analyzer.dart';
import '../../poetry/russian_stress_lexicon.dart';

class ProsodyBreakdownPanel extends StatefulWidget {
  const ProsodyBreakdownPanel({
    super.key,
    required this.report,
    required this.config,
    required this.onToggleWordStress,
    required this.onSearchRhymeForWord,
    required this.onSearchSynonymForWord,
    required this.onToggleEuphony,
  });

  final PoemAnalysisReport report;
  final PoetryTargetConfig config;
  final void Function(int lineNumber, WordUnit word, int syllableIdxInWord)
      onToggleWordStress;
  final ValueChanged<String> onSearchRhymeForWord;
  final ValueChanged<String> onSearchSynonymForWord;
  final ValueChanged<bool> onToggleEuphony;

  @override
  State<ProsodyBreakdownPanel> createState() => _ProsodyBreakdownPanelState();
}

class _ProsodyBreakdownPanelState extends State<ProsodyBreakdownPanel> {
  bool _showEquirhythmiaView = false;

  static const List<Color> _rhymePalette = <Color>[
    Color(0xFF2E7D32),
    Color(0xFF1565C0),
    Color(0xFF8E24AA),
    Color(0xFFEF6C00),
    Color(0xFF00838F),
    Color(0xFFC62828),
    Color(0xFF5D4037),
    Color(0xFF283593),
  ];

  Color _colorForRhymeIndex(int idx, ColorScheme cs) {
    if (idx < 0) return cs.outline;
    return _rhymePalette[idx % _rhymePalette.length];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final report = widget.report;
    final config = widget.config;
    final hasEqui = report.equirhythmiaComparisons.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: <Widget>[
        _SummaryScoreCard(
          report: report,
          config: config,
          onToggleEuphony: widget.onToggleEuphony,
        ),
        const SizedBox(height: 10),

        // Mode switcher: Line-by-line stress breakdown vs Verse-to-Verse Equirhythmia (Куплет 1 <-> Куплет 2)
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            visualDensity: VisualDensity.compact,
          ),
          segments: <ButtonSegment<bool>>[
            const ButtonSegment<bool>(
              value: false,
              icon: Icon(Icons.graphic_eq, size: 16),
              label: Text('Строки и ударения'),
            ),
            ButtonSegment<bool>(
              value: true,
              icon: const Icon(Icons.compare_arrows_rounded, size: 16),
              label: Text(
                hasEqui
                    ? 'Куплет 1 ↔ 2 (${report.equirhythmiaComparisons.length})'
                    : 'Куплет 1 ↔ 2',
              ),
            ),
          ],
          selected: <bool>{_showEquirhythmiaView},
          onSelectionChanged: (sel) {
            setState(() => _showEquirhythmiaView = sel.first);
          },
        ),
        const SizedBox(height: 10),

        if (_showEquirhythmiaView)
          _buildEquirhythmiaSection(context)
        else ...<Widget>[
          if (report.formWarnings.isNotEmpty) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.errorContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: report.formWarnings
                    .map(
                      (w) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 16,
                              color: cs.onErrorContainer,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                w,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cs.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (report.stanzas.isNotEmpty) ...<Widget>[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: report.stanzas.map((stanza) {
                  final title =
                      '${stanza.displayTitle}: ${stanza.detectedRhymeScheme}';
                  final ok = stanza.rhymeSchemeMatches;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        ok ? Icons.check_circle_outline : Icons.info_outline,
                        size: 16,
                        color: ok
                            ? Colors.green.shade700
                            : Colors.orange.shade800,
                      ),
                      label: Text(title, style: theme.textTheme.labelSmall),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
          ],

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: cs.secondaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.touch_app_outlined, size: 16, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Нажмите на слог, чтобы поставить или перенести ударение.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          ...report.lines
              .where((l) => !l.isBlank)
              .map((line) => _buildLineCard(context, line)),
        ],
      ],
    );
  }

  Widget _buildEquirhythmiaSection(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final comps = widget.report.equirhythmiaComparisons;

    if (comps.isEmpty) {
      return Card(
        elevation: 0,
        color: cs.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            'Для сравнения эквиритмии напишите хотя бы два куплета с метками [Куплет 1] и [Куплет 2] '
            '(или две отдельные строфы, разделённые пустой строкой).',
            style: theme.textTheme.bodyMedium,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: comps.map((comp) {
        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          color: cs.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.compare_arrows, size: 18, color: cs.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${comp.referenceTitle} ↔ ${comp.targetTitle}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${comp.matchingLinesCount}/${comp.pairs.length} точн.',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: comp.matchingLinesCount == comp.pairs.length
                            ? Colors.green.shade700
                            : Colors.orange.shade800,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (comp.lineCountDiff != 0) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    'Разное количество строк в куплетах (разница: ${comp.lineCountDiff > 0 ? "+${comp.lineCountDiff}" : comp.lineCountDiff}).',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.error,
                    ),
                  ),
                ],
                const Divider(height: 16),
                ...comp.pairs.map((pair) {
                  final ok = pair.isPerfect;
                  final refClean = RussianStressLexicon.stripAccents(
                    pair.referenceLine.rawText,
                  );
                  final tgtClean = RussianStressLexicon.stripAccents(
                    pair.targetLine.rawText,
                  );
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: ok
                            ? Colors.green.withValues(alpha: 0.45)
                            : Colors.orange.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              ok
                                  ? Icons.check_circle_rounded
                                  : Icons.tune_rounded,
                              size: 15,
                              color: ok
                                  ? Colors.green.shade700
                                  : Colors.orange.shade800,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Строка ${pair.lineIndexInSection}: ${pair.note}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '1: $refClean  [${pair.referenceLine.syllableCount}сл • ${pair.referenceLine.scansionPattern}]',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '2: $tgtClean  [${pair.targetLine.syllableCount}сл • ${pair.targetLine.scansionPattern}]',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLineCard(BuildContext context, LineAnalysis line) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (line.isSectionTag) {
      return Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Text(
          line.rawText.trim(),
          style: theme.textTheme.labelLarge?.copyWith(
            color: cs.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    if (line.isChordLine) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: <Widget>[
            Icon(Icons.music_note, size: 14, color: cs.tertiary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                line.rawText.trim(),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontFamily: 'monospace',
                  color: cs.tertiary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final Color borderColor = switch (line.health) {
      LineHealth.good => Colors.green.withValues(alpha: 0.35),
      LineHealth.warning => Colors.orange.withValues(alpha: 0.55),
      LineHealth.issue => cs.error.withValues(alpha: 0.65),
      LineHealth.neutral => cs.outlineVariant,
    };

    final rhymeColor = _colorForRhymeIndex(line.rhymeGroupIndex, cs);
    final lastWord = line.lastCleanWord;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: borderColor, width: 1.2),
      ),
      color: cs.surfaceContainerLowest,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '#${line.lineNumber}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _MetricPill(
                  label: '${line.syllableCount} сл.',
                  isOk: line.matchesTargetSyllables && line.matchesTargetMeter,
                ),
                Tooltip(
                  message:
                      'Клаузула: ${line.clauseType.label} (${line.clauseType.description})',
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: cs.tertiaryContainer,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      'Кл: ${line.clauseType.shortCode}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: cs.onTertiaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: rhymeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: rhymeColor.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Text(
                    line.rhymeGroupLetter,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: rhymeColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (lastWord != null && lastWord.isNotEmpty) ...<Widget>[
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => widget.onSearchRhymeForWord(lastWord),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.auto_awesome_outlined,
                            size: 14,
                            color: cs.primary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'Рифма',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: cs.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => widget.onSearchSynonymForWord(lastWord),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.swap_horiz_rounded,
                            size: 14,
                            color: cs.secondary,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            'Синоним',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: cs.secondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),

            // Finger-friendly interactive syllable chips grouped by word
            Wrap(
              spacing: 8,
              runSpacing: 7,
              children: line.words.map((word) {
                if (word.syllables.isEmpty) {
                  return Text(word.cleanWord, style: theme.textTheme.bodySmall);
                }
                return Container(
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List<Widget>.generate(word.syllables.length, (i) {
                      final syl = word.syllables[i];
                      final expectedStrong =
                          widget.config.meter != PoeticMeter.free &&
                              widget.config.meter
                                  .isExpectedStressAt(syl.indexInLine);
                      final isConflict =
                          widget.config.meter != PoeticMeter.free &&
                              syl.isStressed &&
                              !expectedStrong &&
                              syl.stressSource != StressSource.monosyllable;

                      Color bg = Colors.transparent;
                      Color fg = cs.onSurface;
                      if (isConflict) {
                        bg = cs.errorContainer;
                        fg = cs.onErrorContainer;
                      } else if (syl.isStressed) {
                        bg = cs.primaryContainer;
                        fg = cs.onPrimaryContainer;
                      } else if (expectedStrong) {
                        bg = cs.secondaryContainer.withValues(alpha: 0.45);
                      }

                      return InkWell(
                        borderRadius: BorderRadius.circular(7),
                        onTap: () => widget.onToggleWordStress(
                          line.lineNumber,
                          word,
                          i,
                        ),
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 38,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                syl.isStressed
                                    ? _decorateSyllableWithAccent(syl.text)
                                    : syl.text,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: syl.isStressed
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  color: fg,
                                ),
                              ),
                              Text(
                                syl.isStressed ? '—' : '∪',
                                style: TextStyle(
                                  fontSize: 10,
                                  height: 1.0,
                                  fontWeight: FontWeight.w700,
                                  color: isConflict
                                      ? cs.error
                                      : (syl.isStressed
                                          ? cs.primary
                                          : cs.outline),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                );
              }).toList(),
            ),

            // Rhythm & Rhyme issues
            if (line.issues.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              ...line.issues.map(
                (issue) => Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(Icons.error_outline, size: 14, color: cs.error),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          issue,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: cs.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Point 5: Euphony & Repetition issues (with one-tap inline Turn Off button!)
            if (line.euphonyIssues.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              ...line.euphonyIssues.map(
                (eIssue) => Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.hearing_outlined,
                        size: 14,
                        color: Colors.amber.shade800,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          eIssue,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.brightness == Brightness.dark
                                ? Colors.amber.shade200
                                : Colors.amber.shade900,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => widget.onToggleEuphony(false),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            'Скрыть',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: cs.primary,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _decorateSyllableWithAccent(String sylText) {
    final buf = StringBuffer();
    bool added = false;
    for (int i = 0; i < sylText.length; i++) {
      final ch = sylText[i];
      buf.write(ch);
      if (!added &&
          RussianStressLexicon.isVowelChar(ch.toLowerCase()) &&
          ch.toLowerCase() != 'ё') {
        buf.write(RussianStressLexicon.combiningAcute);
        added = true;
      }
    }
    return buf.toString();
  }
}

class _SummaryScoreCard extends StatelessWidget {
  const _SummaryScoreCard({
    required this.report,
    required this.config,
    required this.onToggleEuphony,
  });

  final PoemAnalysisReport report;
  final PoetryTargetConfig config;
  final ValueChanged<bool> onToggleEuphony;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final score = report.theoryComplianceScore;
    final Color scoreColor = score >= 85
        ? Colors.green.shade700
        : (score >= 60 ? Colors.orange.shade800 : cs.error);

    return Card(
      elevation: 0,
      color: cs.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scoreColor.withValues(alpha: 0.14),
                    border: Border.all(color: scoreColor, width: 2),
                  ),
                  child: Text(
                    '$score%',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scoreColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Соблюдение теории поэзии',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Цель: ${config.meter.label}'
                        '${config.targetFeet > 0 && config.meter != PoeticMeter.free ? " (${config.targetFeet}-ст.)" : ""}'
                        ' • ${config.rhymeScheme.label}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                FilterChip(
                  visualDensity: VisualDensity.compact,
                  selected: config.checkEuphony,
                  label: Text(
                    config.checkEuphony
                        ? 'Благозвучие: Вкл'
                        : 'Благозвучие: Выкл',
                  ),
                  onSelected: onToggleEuphony,
                ),
              ],
            ),
            if (report.summaryTips.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              ...report.summaryTips.map(
                (tip) => Text(
                  tip,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({required this.label, required this.isOk});

  final String label;
  final bool isOk;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = isOk
        ? Colors.green.withValues(alpha: 0.13)
        : Colors.orange.withValues(alpha: 0.18);
    final fg = isOk ? Colors.green.shade800 : Colors.orange.shade900;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).brightness == Brightness.dark
                  ? cs.onSurface
                  : fg,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

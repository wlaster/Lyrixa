import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/poem_document.dart';
import '../../poetry/russian_stress_lexicon.dart';
import '../../poetry/synonym_suggester.dart';

class SynonymFinderPanel extends StatefulWidget {
  const SynonymFinderPanel({
    super.key,
    required this.initialQuery,
    required this.activeMeter,
    required this.currentWordGetter,
    required this.onInsertSynonym,
  });

  final String initialQuery;
  final PoeticMeter activeMeter;
  final String? Function() currentWordGetter;
  final ValueChanged<String> onInsertSynonym;

  @override
  State<SynonymFinderPanel> createState() => _SynonymFinderPanelState();
}

class _SynonymFinderPanelState extends State<SynonymFinderPanel> {
  late final TextEditingController _queryController;
  int? _deltaFilter; // null = all, -1 = shorter, 0 = same syllable count, 1 = longer
  bool _onlyFittingMeter = false;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.initialQuery);
  }

  @override
  void didUpdateWidget(covariant SynonymFinderPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery.isNotEmpty &&
        widget.initialQuery != oldWidget.initialQuery &&
        widget.initialQuery != _queryController.text) {
      _queryController.text = widget.initialQuery;
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final query = _queryController.text.trim();
    final querySyllables = RussianStressLexicon.countVowels(
      RussianStressLexicon.stripAccents(query).toLowerCase(),
    );

    final suggestions = SynonymSuggester.suggest(
      query,
      targetMeter: widget.activeMeter,
      deltaFilter: _deltaFilter,
      onlyFittingMeter: _onlyFittingMeter,
    );

    const sampleWords = <String>[
      'дорога',
      'ветер',
      'свет',
      'грусть',
      'любовь',
      'красивый',
      'тихий',
      'гореть',
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        Text(
          'Синонимы по числу слогов и ритму',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Подбирайте замену слову на 1 слог короче, длиннее или ровно в тот же ритмический рисунок.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _queryController,
                decoration: InputDecoration(
                  hintText: 'Например: дорога, грусть, тихий…',
                  prefixIcon: const Icon(Icons.swap_horiz_rounded),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            setState(() => _queryController.clear());
                          },
                        )
                      : null,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Взять слово под курсором из редактора',
              child: IconButton.filledTonal(
                onPressed: () {
                  final w = widget.currentWordGetter();
                  if (w != null && w.isNotEmpty) {
                    setState(() => _queryController.text = w);
                  }
                },
                icon: const Icon(Icons.my_location, size: 18),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              FilterChip(
                label: const Text('Любая длина'),
                selected: _deltaFilter == null,
                onSelected: (_) => setState(() => _deltaFilter = null),
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Короче (−1 сл.)'),
                selected: _deltaFilter == -1,
                onSelected: (_) =>
                    setState(() => _deltaFilter = _deltaFilter == -1 ? null : -1),
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: Text(
                  querySyllables > 0
                      ? 'Тот же (= $querySyllables сл.)'
                      : 'Тот же (= сл.)',
                ),
                selected: _deltaFilter == 0,
                onSelected: (_) =>
                    setState(() => _deltaFilter = _deltaFilter == 0 ? null : 0),
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Длиннее (+1 сл.)'),
                selected: _deltaFilter == 1,
                onSelected: (_) =>
                    setState(() => _deltaFilter = _deltaFilter == 1 ? null : 1),
              ),
              if (widget.activeMeter != PoeticMeter.free) ...<Widget>[
                const SizedBox(width: 6),
                FilterChip(
                  label: Text('Под ${widget.activeMeter.label}'),
                  selected: _onlyFittingMeter,
                  onSelected: (v) => setState(() => _onlyFittingMeter = v),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (query.isEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Попробуйте слова:', style: theme.textTheme.labelMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: sampleWords
                    .map(
                      (w) => ActionChip(
                        label: Text(w),
                        onPressed: () =>
                            setState(() => _queryController.text = w),
                      ),
                    )
                    .toList(),
              ),
            ],
          )
        else if (suggestions.isEmpty)
          Card(
            elevation: 0,
            color: cs.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Синонимов для «$query» с выбранным ограничением по слогам не найдено. '
                'Попробуйте выбрать «Любая длина» или ввести слово в начальной форме.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: suggestions.map((syn) {
              final deltaLabel = syn.syllableDelta == 0
                  ? '='
                  : (syn.syllableDelta > 0
                      ? '+${syn.syllableDelta}'
                      : '${syn.syllableDelta}');
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => widget.onInsertSynonym(syn.word),
                onLongPress: () {
                  Clipboard.setData(ClipboardData(text: syn.word));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Синоним «${syn.word}» скопирован'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 42),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: syn.fitsActiveMeter
                        ? cs.secondaryContainer.withValues(alpha: 0.55)
                        : cs.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            syn.accentedWord,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: cs.surface,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '${syn.syllableCount}сл ($deltaLabel)',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${syn.scansionPattern} • уд. ${syn.stressedSyllableIndex + 1}-й сл.',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

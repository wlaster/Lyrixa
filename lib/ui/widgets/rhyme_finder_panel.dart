import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/poem_document.dart';
import '../../poetry/rhyme_suggester.dart';
import '../../poetry/russian_stress_lexicon.dart';

class RhymeFinderPanel extends StatefulWidget {
  const RhymeFinderPanel({
    super.key,
    required this.initialQuery,
    required this.corpusText,
    required this.currentLineWordGetter,
    required this.onInsertWord,
  });

  final String initialQuery;
  final String corpusText;
  final String? Function() currentLineWordGetter;
  final ValueChanged<String> onInsertWord;

  @override
  State<RhymeFinderPanel> createState() => _RhymeFinderPanelState();
}

class _RhymeFinderPanelState extends State<RhymeFinderPanel> {
  late final TextEditingController _queryController;
  ClauseType? _selectedClause;
  WordPos? _selectedPos;
  bool _hideWeakVerbRhymes = true;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.initialQuery);
  }

  @override
  void didUpdateWidget(covariant RhymeFinderPanel oldWidget) {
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
    final suggestions = RhymeSuggester.suggest(
      query,
      customCorpusText: widget.corpusText,
      filterClause: _selectedClause,
      filterPos: _selectedPos,
      hideWeakVerbRhymes: _hideWeakVerbRhymes,
    );

    final exact = suggestions
        .where((s) => s.kind == RhymeMatchKind.exact)
        .toList(growable: false);
    final slant = suggestions
        .where((s) => s.kind == RhymeMatchKind.slant)
        .toList(growable: false);

    final lexSize = RussianStressLexicon.loadedWordformCount;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Подбор рифм',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'База: ${(lexSize / 1000).round()} тыс. форм',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: cs.onSecondaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Нажмите на рифму, чтобы вставить в текст, или удерживайте для копирования.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            final isCompactBox = box.maxWidth < 340;
            return Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _queryController,
                    decoration: InputDecoration(
                      hintText: 'Слово для рифмы…',
                      prefixIcon: const Icon(Icons.search),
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
                  message: 'Взять последнее слово из строки под курсором',
                  child: isCompactBox
                      ? IconButton.filledTonal(
                          onPressed: () {
                            final word = widget.currentLineWordGetter();
                            if (word != null && word.isNotEmpty) {
                              setState(() => _queryController.text = word);
                            }
                          },
                          icon: const Icon(Icons.my_location, size: 18),
                        )
                      : FilledButton.tonalIcon(
                          onPressed: () {
                            final word = widget.currentLineWordGetter();
                            if (word != null && word.isNotEmpty) {
                              setState(() => _queryController.text = word);
                            }
                          },
                          icon: const Icon(Icons.my_location, size: 18),
                          label: const Text('Из строки'),
                        ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),

        // Clause filter row (horizontally scrollable for effortless thumb use on small phones)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              FilterChip(
                label: const Text('Все кл.'),
                selected: _selectedClause == null,
                onSelected: (_) => setState(() => _selectedClause = null),
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Мужские (М)'),
                selected: _selectedClause == ClauseType.masculine,
                onSelected: (_) =>
                    setState(() => _selectedClause = ClauseType.masculine),
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Женские (Ж)'),
                selected: _selectedClause == ClauseType.feminine,
                onSelected: (_) =>
                    setState(() => _selectedClause = ClauseType.feminine),
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Дактил. (Д)'),
                selected: _selectedClause == ClauseType.dactylic,
                onSelected: (_) =>
                    setState(() => _selectedClause = ClauseType.dactylic),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // Part of Speech & Weak Verb Rhyme filter
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              FilterChip(
                label: const Text('Все ЧР'),
                selected: _selectedPos == null,
                onSelected: (_) => setState(() => _selectedPos = null),
              ),
              const SizedBox(width: 6),
              ...WordPos.values.map(
                (pos) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(pos.shortLabel),
                    selected: _selectedPos == pos,
                    onSelected: (_) => setState(
                      () => _selectedPos = _selectedPos == pos ? null : pos,
                    ),
                  ),
                ),
              ),
              FilterChip(
                label: const Text('Без глагольных штампов'),
                selected: _hideWeakVerbRhymes,
                onSelected: (v) => setState(() => _hideWeakVerbRhymes = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (query.isEmpty)
          _EmptyRhymeHint(
            onQuickPick: (sample) => setState(() {
              _queryController.text = sample;
            }),
          )
        else if (suggestions.isEmpty)
          Card(
            elevation: 0,
            color: cs.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Для слова «$query» с выбранными фильтрами рифм не найдено. '
                'Попробуйте снять фильтр части речи или отключить скрытие глагольных форм.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          )
        else ...<Widget>[
          if (exact.isNotEmpty) ...<Widget>[
            Text(
              'Точные рифмы (${exact.length})',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            _buildSuggestionWrap(context, exact),
            const SizedBox(height: 14),
          ],
          if (slant.isNotEmpty) ...<Widget>[
            Text(
              'Неточные и ассонансные (${slant.length})',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            _buildSuggestionWrap(context, slant),
          ],
        ],
      ],
    );
  }

  Widget _buildSuggestionWrap(
    BuildContext context,
    List<RhymeSuggestion> items,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items.map((item) {
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => widget.onInsertWord(item.word),
          onLongPress: () {
            Clipboard.setData(ClipboardData(text: item.word));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Рифма «${item.word}» скопирована'),
                duration: const Duration(seconds: 2),
              ),
            );
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: item.kind == RhymeMatchKind.exact
                  ? cs.primaryContainer.withValues(alpha: 0.55)
                  : cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  item.accentedWord,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${item.syllableCount}сл·${item.clauseType.shortCode}·${item.pos.shortLabel}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _EmptyRhymeHint extends StatelessWidget {
  const _EmptyRhymeHint({required this.onQuickPick});

  final ValueChanged<String> onQuickPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const examples = <String>[
      'рассвет',
      'дорога',
      'вечер',
      'любовь',
      'тумане',
      'дыхание',
      'птица',
      'нежности',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Быстрые примеры:',
          style: theme.textTheme.labelMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: examples
              .map(
                (w) => ActionChip(
                  label: Text(w),
                  onPressed: () => onQuickPick(w),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

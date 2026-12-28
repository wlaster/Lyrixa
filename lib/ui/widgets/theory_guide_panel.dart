import 'package:flutter/material.dart';

import '../../poetry/theory_guide_data.dart';

class TheoryGuidePanel extends StatefulWidget {
  const TheoryGuidePanel({super.key});

  @override
  State<TheoryGuidePanel> createState() => _TheoryGuidePanelState();
}

class _TheoryGuidePanelState extends State<TheoryGuidePanel> {
  String _selectedCategory = 'Все';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final categories = <String>{
      'Все',
      ...TheoryGuideData.topics.map((t) => t.category),
    }.toList(growable: false);

    final visibleTopics = _selectedCategory == 'Все'
        ? TheoryGuideData.topics
        : TheoryGuideData.topics
            .where((t) => t.category == _selectedCategory)
            .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          'Справочник теории поэзии и песни',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Основы силлабо-тонического стихосложения, рифмовки, клаузул и песенной ритмики.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: categories.map((cat) {
            return ChoiceChip(
              label: Text(cat),
              selected: _selectedCategory == cat,
              onSelected: (_) => setState(() => _selectedCategory = cat),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        ...visibleTopics.map(
          (topic) => Card(
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 10),
            color: cs.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    topic.category.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    topic.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    topic.subtitle,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: cs.secondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    topic.body,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      topic.example,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

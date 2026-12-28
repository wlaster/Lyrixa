import 'package:flutter/material.dart';

import '../../models/poem_document.dart';

class TheorySettingsPanel extends StatelessWidget {
  const TheorySettingsPanel({
    super.key,
    required this.kind,
    required this.config,
    required this.onConfigChanged,
    required this.onInsertFormScaffold,
  });

  final WorkKind kind;
  final PoetryTargetConfig config;
  final ValueChanged<PoetryTargetConfig> onConfigChanged;
  final VoidCallback onInsertFormScaffold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: <Widget>[
        Text(
          'Параметры теории поэзии',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Выберите поэтическую форму, размер, схему рифмовки и включите или отключите проверку благозвучия.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),

        // Point 5: Toggleable Euphony & Repetition Analysis Card (prominent & easy to turn off!)
        Card(
          elevation: 0,
          color: cs.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SwitchListTile.adaptive(
                  key: const Key('euphony_master_switch'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    'Проверка благозвучия и повторов',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'Подсвечивает трудные стыки согласных, шипящие и близкие повторы слов (можно выключить)',
                  ),
                  value: config.checkEuphony,
                  onChanged: (v) {
                    onConfigChanged(config.copyWith(checkEuphony: v));
                  },
                ),
                if (config.checkEuphony) ...<Widget>[
                  const Divider(height: 12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('Стыки 4+ согласных и обилие шипящих'),
                    value: config.checkConsonantClusters,
                    onChanged: (v) {
                      if (v == null) return;
                      onConfigChanged(
                        config.copyWith(checkConsonantClusters: v),
                      );
                    },
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('Лексические повторы в соседних строках'),
                    value: config.checkWordRepetitions,
                    onChanged: (v) {
                      if (v == null) return;
                      onConfigChanged(
                        config.copyWith(checkWordRepetitions: v),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Poetic form preset card
        Card(
          elevation: 0,
          color: cs.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Поэтическая или песенная форма',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<PoeticFormPreset>(
                  initialValue: config.form,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: PoeticFormPreset.values
                      .map(
                        (preset) => DropdownMenuItem<PoeticFormPreset>(
                          value: preset,
                          child: Text(
                            preset.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (preset) {
                    if (preset == null) return;
                    if (preset == PoeticFormPreset.custom) {
                      onConfigChanged(config.copyWith(form: preset));
                    } else {
                      onConfigChanged(
                        PoetryTargetConfig.forPreset(preset).copyWith(
                          bpm: config.bpm,
                          checkEuphony: config.checkEuphony,
                          checkConsonantClusters: config.checkConsonantClusters,
                          checkWordRepetitions: config.checkWordRepetitions,
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  config.form.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: onInsertFormScaffold,
                  icon: const Icon(Icons.playlist_add, size: 18),
                  label: const Text('Вставить шаблон структуры'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Syllabo-tonic meter selector
        Card(
          elevation: 0,
          color: cs.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Стихотворный размер (силлабо-тоника)',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: PoeticMeter.values.map((meter) {
                    final selected = config.meter == meter;
                    final label = meter == PoeticMeter.free
                        ? meter.label
                        : '${meter.label} (${meter.patternSymbol})';
                    return ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) {
                        onConfigChanged(
                          config.copyWith(
                            form: PoeticFormPreset.custom,
                            meter: meter,
                          ),
                        );
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Text(
                  config.meter.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (config.meter != PoeticMeter.free) ...<Widget>[
                  const Divider(height: 20),
                  Text(
                    'Число стоп в строке',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <int>[0, 2, 3, 4, 5, 6].map((feet) {
                      final selected = config.targetFeet == feet;
                      return ChoiceChip(
                        label: Text(feet == 0 ? 'Свободно' : '$feet-стопный'),
                        selected: selected,
                        onSelected: (_) {
                          onConfigChanged(
                            config.copyWith(
                              form: PoeticFormPreset.custom,
                              targetFeet: feet,
                            ),
                          );
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Разрешить пиррихий'),
                    subtitle: const Text(
                      'Пропуск схемного ударения (естественная норма в русском ямбе и хорее)',
                    ),
                    value: config.allowPyrrhic,
                    onChanged: (v) {
                      onConfigChanged(config.copyWith(allowPyrrhic: v));
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Syllable target & equirhythmia
        Card(
          elevation: 0,
          color: cs.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Эталон слогов в строке',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      config.targetSyllables == 0
                          ? 'Авто'
                          : '${config.targetSyllables} сл.',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: config.targetSyllables.toDouble(),
                  min: 0,
                  max: 16,
                  divisions: 16,
                  label: config.targetSyllables == 0
                      ? 'Авто (по стопам)'
                      : '${config.targetSyllables} слогов',
                  onChanged: (val) {
                    onConfigChanged(
                      config.copyWith(targetSyllables: val.round()),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Rhyme scheme & clause alternation
        Card(
          elevation: 0,
          color: cs.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Схема рифмовки и клаузулы',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<RhymeSchemePreset>(
                  initialValue: config.rhymeScheme,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: RhymeSchemePreset.values
                      .map(
                        (scheme) => DropdownMenuItem<RhymeSchemePreset>(
                          value: scheme,
                          child: Text(
                            scheme.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (scheme) {
                    if (scheme == null) return;
                    onConfigChanged(
                      config.copyWith(
                        form: PoeticFormPreset.custom,
                        rhymeScheme: scheme,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 6),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Правило альтернанса клаузул'),
                  subtitle: const Text(
                    'Чередование мужских (М) и женских (Ж) окончаний в нерифмующихся строках',
                  ),
                  value: config.checkClauseAlternation,
                  onChanged: (v) {
                    onConfigChanged(
                      config.copyWith(checkClauseAlternation: v),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Tempo / BPM & Metronome Time Signature card
        Card(
          elevation: 0,
          color: cs.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      kind == WorkKind.song
                          ? 'Темп и размер такта'
                          : 'Темп декламации (BPM)',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${config.bpm} BPM • ${config.timeSignature.label}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: config.bpm.clamp(50, 200).toDouble(),
                  min: 50,
                  max: 200,
                  divisions: 30,
                  label: '${config.bpm} BPM',
                  onChanged: (val) {
                    onConfigChanged(config.copyWith(bpm: val.round()));
                  },
                ),
                Wrap(
                  spacing: 6,
                  children: TimeSignaturePreset.values
                      .map(
                        (sig) => ChoiceChip(
                          label: Text(sig.label),
                          selected: config.timeSignature == sig,
                          onSelected: (_) => onConfigChanged(
                            config.copyWith(timeSignature: sig),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

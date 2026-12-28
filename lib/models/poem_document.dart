enum WorkKind {
  poem('Стихотворение', 'Стих'),
  song('Текст песни', 'Песня');

  const WorkKind(this.label, this.shortLabel);
  final String label;
  final String shortLabel;
}

enum TimeSignaturePreset {
  fourFour('4/4', 4),
  threeFour('3/4', 3),
  sixEight('6/8', 6),
  twoFour('2/4', 2);

  const TimeSignaturePreset(this.label, this.beatsPerBar);
  final String label;
  final int beatsPerBar;
}

enum PoeticMeter {
  free(
    'Свободный',
    'Без жёсткой стопы',
    'Свободный ритм, верлибр или песенная эквиритмия',
    <int>[],
    1,
  ),
  iamb(
    'Ямб',
    '∪ —',
    'Двусложная стопа с ударением на 2-м слоге (2, 4, 6, 8…)',
    <int>[0, 1],
    2,
  ),
  trochee(
    'Хорей',
    '— ∪',
    'Двусложная стопа с ударением на 1-м слоге (1, 3, 5, 7…)',
    <int>[1, 0],
    2,
  ),
  dactyl(
    'Дактиль',
    '— ∪ ∪',
    'Трёхсложная стопа с ударением на 1-м слоге (1, 4, 7, 10…)',
    <int>[1, 0, 0],
    3,
  ),
  amphibrach(
    'Амфибрахий',
    '∪ — ∪',
    'Трёхсложная стопа с ударением на 2-м слоге (2, 5, 8, 11…)',
    <int>[0, 1, 0],
    3,
  ),
  anapest(
    'Анапест',
    '∪ ∪ —',
    'Трёхсложная стопа с ударением на 3-м слоге (3, 6, 9, 12…)',
    <int>[0, 0, 1],
    3,
  );

  const PoeticMeter(
    this.label,
    this.patternSymbol,
    this.description,
    this.footPattern,
    this.footLength,
  );

  final String label;
  final String patternSymbol;
  final String description;
  final List<int> footPattern;
  final int footLength;

  bool isExpectedStressAt(int zeroBasedSyllableIndex) {
    if (footPattern.isEmpty) return false;
    return footPattern[zeroBasedSyllableIndex % footPattern.length] == 1;
  }
}

enum RhymeSchemePreset {
  free('Свободная', '', 'Без фиксированной схемы рифмовки'),
  abab('Перекрёстная (ABAB)', 'ABAB', '1-я строка рифмуется с 3-й, 2-я — с 4-й'),
  aabb('Парная / смежная (AABB)', 'AABB', 'Соседние строки рифмуются попарно'),
  abba('Кольцевая (ABBA)', 'ABBA', '1-я строка рифмуется с 4-й, 2-я — с 3-й'),
  aaaa('Монорим (AAAA)', 'AAAA', 'Все строки строфы на одну рифму'),
  aabba('Лимерик (AABBA)', 'AABBA', 'Пятистишие со схемой AABBA'),
  onegin(
    'Онегинская строфа',
    'ABABCCDDEFFEGG',
    '14 строк: перекрёстная, парная, кольцевая рифмовка и финальное двустишие',
  ),
  sonnetEnglish(
    'Шекспировский сонет',
    'ABABCDCDEFEFGG',
    'Три катрена и заключительный замок-двустишие (14 строк)',
  );

  const RhymeSchemePreset(this.label, this.pattern, this.description);

  final String label;
  final String pattern;
  final String description;

  String normalizedPattern() => pattern;
}

enum PoeticFormPreset {
  custom('Своя настройка', 'Гибкая настройка размера, стоп и рифмовки'),
  classicQuatrain(
    'Классический катрен',
    'Четверостишие 4-стопным ямбом с перекрёстной рифмовкой ABAB',
  ),
  trochaicSong(
    'Песенный хорей',
    '4-стопный хорей (8/7 слогов), часто используемый в песнях и народной лирике',
  ),
  balladAmphibrach(
    'Балладный амфибрахий',
    '3-стопный амфибрахий с плавным повествовательным ритмом',
  ),
  haiku(
    'Хокку (Хайку 5-7-5)',
    'Трёхстишие без рифмы со строгой слоговой формулой 5–7–5',
  ),
  limerick(
    'Лимерик',
    'Шуточное пятистишие (амфибрахий/анапест) со схемой AABBA (3-3-2-2-3 стопы)',
  ),
  sonnet(
    'Английский сонет',
    '14 строк 5-стопного ямба: ABAB CDCD EFEF GG',
  ),
  oneginStanza(
    'Онегинская строфа',
    '14 строк 4-стопного ямба: AbAb CCdd EffE gg',
  ),
  popSongStructure(
    'Современная песня',
    'Структура Куплет – Припев – Бридж с контролем эквиритмии (равенства слогов)',
  );

  const PoeticFormPreset(this.label, this.description);
  final String label;
  final String description;
}

enum ClauseType {
  masculine('Мужская', 'М', 'Ударение на последнем слоге строки'),
  feminine('Женская', 'Ж', 'Ударение на 2-м слоге с конца'),
  dactylic('Дактилическая', 'Д', 'Ударение на 3-м слоге с конца'),
  hyperdactylic(
    'Гипердактилическая',
    'Г',
    'Ударение на 4-м слоге с конца и дальше',
  ),
  unknown('Не определена', '·', 'Ударение в конце строки не определено');

  const ClauseType(this.label, this.shortCode, this.description);
  final String label;
  final String shortCode;
  final String description;
}

class PoetryTargetConfig {
  const PoetryTargetConfig({
    this.form = PoeticFormPreset.classicQuatrain,
    this.meter = PoeticMeter.iamb,
    this.targetFeet = 4,
    this.targetSyllables = 0,
    this.rhymeScheme = RhymeSchemePreset.abab,
    this.allowPyrrhic = true,
    this.checkClauseAlternation = false,
    this.checkEuphony = true,
    this.checkConsonantClusters = true,
    this.checkWordRepetitions = true,
    this.bpm = 110,
    this.timeSignature = TimeSignaturePreset.fourFour,
  });

  final PoeticFormPreset form;
  final PoeticMeter meter;
  final int targetFeet;
  final int targetSyllables;
  final RhymeSchemePreset rhymeScheme;
  final bool allowPyrrhic;
  final bool checkClauseAlternation;
  /// Master toggle for Point 5 (Благозвучие и лексические повторы) — user can turn this off anytime.
  final bool checkEuphony;
  final bool checkConsonantClusters;
  final bool checkWordRepetitions;
  final int bpm;
  final TimeSignaturePreset timeSignature;

  factory PoetryTargetConfig.forPreset(PoeticFormPreset preset) {
    switch (preset) {
      case PoeticFormPreset.classicQuatrain:
        return const PoetryTargetConfig(
          form: PoeticFormPreset.classicQuatrain,
          meter: PoeticMeter.iamb,
          targetFeet: 4,
          targetSyllables: 0,
          rhymeScheme: RhymeSchemePreset.abab,
          allowPyrrhic: true,
          checkClauseAlternation: true,
        );
      case PoeticFormPreset.trochaicSong:
        return const PoetryTargetConfig(
          form: PoeticFormPreset.trochaicSong,
          meter: PoeticMeter.trochee,
          targetFeet: 4,
          targetSyllables: 0,
          rhymeScheme: RhymeSchemePreset.abab,
          allowPyrrhic: true,
          checkClauseAlternation: false,
          bpm: 120,
        );
      case PoeticFormPreset.balladAmphibrach:
        return const PoetryTargetConfig(
          form: PoeticFormPreset.balladAmphibrach,
          meter: PoeticMeter.amphibrach,
          targetFeet: 3,
          targetSyllables: 0,
          rhymeScheme: RhymeSchemePreset.abab,
          allowPyrrhic: false,
          timeSignature: TimeSignaturePreset.threeFour,
        );
      case PoeticFormPreset.haiku:
        return const PoetryTargetConfig(
          form: PoeticFormPreset.haiku,
          meter: PoeticMeter.free,
          targetFeet: 0,
          targetSyllables: 0,
          rhymeScheme: RhymeSchemePreset.free,
          allowPyrrhic: true,
        );
      case PoeticFormPreset.limerick:
        return const PoetryTargetConfig(
          form: PoeticFormPreset.limerick,
          meter: PoeticMeter.amphibrach,
          targetFeet: 0,
          targetSyllables: 0,
          rhymeScheme: RhymeSchemePreset.aabba,
          allowPyrrhic: true,
        );
      case PoeticFormPreset.sonnet:
        return const PoetryTargetConfig(
          form: PoeticFormPreset.sonnet,
          meter: PoeticMeter.iamb,
          targetFeet: 5,
          targetSyllables: 0,
          rhymeScheme: RhymeSchemePreset.sonnetEnglish,
          allowPyrrhic: true,
          checkClauseAlternation: true,
        );
      case PoeticFormPreset.oneginStanza:
        return const PoetryTargetConfig(
          form: PoeticFormPreset.oneginStanza,
          meter: PoeticMeter.iamb,
          targetFeet: 4,
          targetSyllables: 0,
          rhymeScheme: RhymeSchemePreset.onegin,
          allowPyrrhic: true,
          checkClauseAlternation: true,
        );
      case PoeticFormPreset.popSongStructure:
        return const PoetryTargetConfig(
          form: PoeticFormPreset.popSongStructure,
          meter: PoeticMeter.free,
          targetFeet: 0,
          targetSyllables: 8,
          rhymeScheme: RhymeSchemePreset.abab,
          allowPyrrhic: true,
          bpm: 116,
        );
      case PoeticFormPreset.custom:
        return const PoetryTargetConfig(form: PoeticFormPreset.custom);
    }
  }

  PoetryTargetConfig copyWith({
    PoeticFormPreset? form,
    PoeticMeter? meter,
    int? targetFeet,
    int? targetSyllables,
    RhymeSchemePreset? rhymeScheme,
    bool? allowPyrrhic,
    bool? checkClauseAlternation,
    bool? checkEuphony,
    bool? checkConsonantClusters,
    bool? checkWordRepetitions,
    int? bpm,
    TimeSignaturePreset? timeSignature,
  }) {
    return PoetryTargetConfig(
      form: form ?? this.form,
      meter: meter ?? this.meter,
      targetFeet: targetFeet ?? this.targetFeet,
      targetSyllables: targetSyllables ?? this.targetSyllables,
      rhymeScheme: rhymeScheme ?? this.rhymeScheme,
      allowPyrrhic: allowPyrrhic ?? this.allowPyrrhic,
      checkClauseAlternation:
          checkClauseAlternation ?? this.checkClauseAlternation,
      checkEuphony: checkEuphony ?? this.checkEuphony,
      checkConsonantClusters:
          checkConsonantClusters ?? this.checkConsonantClusters,
      checkWordRepetitions: checkWordRepetitions ?? this.checkWordRepetitions,
      bpm: bpm ?? this.bpm,
      timeSignature: timeSignature ?? this.timeSignature,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'form': form.name,
        'meter': meter.name,
        'targetFeet': targetFeet,
        'targetSyllables': targetSyllables,
        'rhymeScheme': rhymeScheme.name,
        'allowPyrrhic': allowPyrrhic,
        'checkClauseAlternation': checkClauseAlternation,
        'checkEuphony': checkEuphony,
        'checkConsonantClusters': checkConsonantClusters,
        'checkWordRepetitions': checkWordRepetitions,
        'bpm': bpm,
        'timeSignature': timeSignature.name,
      };

  factory PoetryTargetConfig.fromJson(Map<String, dynamic> json) {
    T byName<T extends Enum>(List<T> values, Object? raw, T fallback) {
      if (raw is String) {
        for (final value in values) {
          if (value.name == raw) return value;
        }
      }
      return fallback;
    }

    return PoetryTargetConfig(
      form: byName(
        PoeticFormPreset.values,
        json['form'],
        PoeticFormPreset.classicQuatrain,
      ),
      meter: byName(PoeticMeter.values, json['meter'], PoeticMeter.iamb),
      targetFeet: (json['targetFeet'] as num?)?.toInt() ?? 4,
      targetSyllables: (json['targetSyllables'] as num?)?.toInt() ?? 0,
      rhymeScheme: byName(
        RhymeSchemePreset.values,
        json['rhymeScheme'],
        RhymeSchemePreset.abab,
      ),
      allowPyrrhic: json['allowPyrrhic'] as bool? ?? true,
      checkClauseAlternation: json['checkClauseAlternation'] as bool? ?? false,
      checkEuphony: json['checkEuphony'] as bool? ?? true,
      checkConsonantClusters: json['checkConsonantClusters'] as bool? ?? true,
      checkWordRepetitions: json['checkWordRepetitions'] as bool? ?? true,
      bpm: (json['bpm'] as num?)?.toInt() ?? 110,
      timeSignature: byName(
        TimeSignaturePreset.values,
        json['timeSignature'],
        TimeSignaturePreset.fourFour,
      ),
    );
  }
}

class PoemVariantSnapshot {
  const PoemVariantSnapshot({
    required this.id,
    required this.label,
    required this.content,
    required this.savedAt,
  });

  final String id;
  final String label;
  final String content;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'label': label,
        'content': content,
        'savedAt': savedAt.toIso8601String(),
      };

  factory PoemVariantSnapshot.fromJson(Map<String, dynamic> json) {
    return PoemVariantSnapshot(
      id: json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      label: json['label'] as String? ?? 'Вариант',
      content: json['content'] as String? ?? '',
      savedAt: DateTime.tryParse(json['savedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class PoemDocument {
  const PoemDocument({
    required this.id,
    required this.title,
    required this.content,
    required this.kind,
    required this.config,
    required this.updatedAt,
    this.notes = '',
    this.backingTrackPath,
    this.isTrashed = false,
    this.trashedAt,
    this.variants = const <PoemVariantSnapshot>[],
  });

  final String id;
  final String title;
  final String content;
  final WorkKind kind;
  final PoetryTargetConfig config;
  final DateTime updatedAt;
  final String notes;
  final String? backingTrackPath;
  final bool isTrashed;
  final DateTime? trashedAt;
  final List<PoemVariantSnapshot> variants;

  PoemDocument copyWith({
    String? id,
    String? title,
    String? content,
    WorkKind? kind,
    PoetryTargetConfig? config,
    DateTime? updatedAt,
    String? notes,
    String? backingTrackPath,
    bool clearBackingTrack = false,
    bool? isTrashed,
    DateTime? trashedAt,
    bool clearTrashedAt = false,
    List<PoemVariantSnapshot>? variants,
  }) {
    return PoemDocument(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      kind: kind ?? this.kind,
      config: config ?? this.config,
      updatedAt: updatedAt ?? this.updatedAt,
      notes: notes ?? this.notes,
      backingTrackPath: clearBackingTrack
          ? null
          : (backingTrackPath ?? this.backingTrackPath),
      isTrashed: isTrashed ?? this.isTrashed,
      trashedAt: clearTrashedAt ? null : (trashedAt ?? this.trashedAt),
      variants: variants ?? this.variants,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'content': content,
        'kind': kind.name,
        'config': config.toJson(),
        'updatedAt': updatedAt.toIso8601String(),
        'notes': notes,
        'backingTrackPath': backingTrackPath,
        'isTrashed': isTrashed,
        'trashedAt': trashedAt?.toIso8601String(),
        'variants': variants.map((v) => v.toJson()).toList(growable: false),
      };

  factory PoemDocument.fromJson(Map<String, dynamic> json) {
    final rawKind = json['kind'];
    final kind = rawKind == WorkKind.song.name ? WorkKind.song : WorkKind.poem;
    final rawConfig = json['config'];
    final rawVariants = json['variants'];
    return PoemDocument(
      id: json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Без названия',
      content: json['content'] as String? ?? '',
      kind: kind,
      config: rawConfig is Map<String, dynamic>
          ? PoetryTargetConfig.fromJson(rawConfig)
          : const PoetryTargetConfig(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      notes: json['notes'] as String? ?? '',
      backingTrackPath: json['backingTrackPath'] as String?,
      isTrashed: json['isTrashed'] as bool? ?? false,
      trashedAt: json['trashedAt'] is String
          ? DateTime.tryParse(json['trashedAt'] as String)
          : null,
      variants: rawVariants is List
          ? rawVariants
              .whereType<Map<String, dynamic>>()
              .map(PoemVariantSnapshot.fromJson)
              .toList(growable: false)
          : const <PoemVariantSnapshot>[],
    );
  }
}

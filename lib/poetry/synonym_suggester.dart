import '../models/poem_document.dart';
import 'russian_stress_lexicon.dart';

class SynonymSuggestion {
  const SynonymSuggestion({
    required this.word,
    required this.accentedWord,
    required this.syllableCount,
    required this.stressedSyllableIndex,
    required this.scansionPattern,
    required this.syllableDelta,
    required this.fitsActiveMeter,
  });

  final String word;
  final String accentedWord;
  final int syllableCount;
  /// 0-based index of stressed syllable
  final int stressedSyllableIndex;
  /// E.g. "∪ — ∪"
  final String scansionPattern;
  /// Difference vs query word's syllable count (e.g. -1, 0, +1)
  final int syllableDelta;
  final bool fitsActiveMeter;
}

class SynonymSuggester {
  SynonymSuggester._();

  /// Instant built-in fallback synonym groups (supplemented at runtime by 23,685 headwords in `ru_synonyms.txt`).
  static const Map<String, List<String>> _builtinClusters =
      <String, List<String>>{
    'дорога': <String>['путь', 'тропа', 'стезя', 'тропинка', 'маршрут', 'аллея', 'тракт'],
    'путь': <String>['дорога', 'тропа', 'стезя', 'маршрут', 'курс', 'тропинка'],
    'тропа': <String>['дорога', 'путь', 'стезя', 'тропинка', 'дорожка'],
    'ветер': <String>['бриз', 'вихрь', 'буря', 'ветерок', 'сквозняк', 'дуновенье'],
    'свет': <String>['сияние', 'сиянье', 'блеск', 'луч', 'заря', 'мерцанье', 'проблеск'],
    'тьма': <String>['мрак', 'темнота', 'сумрак', 'сумерки', 'мгла', 'ночь', 'тень'],
    'грусть': <String>['печаль', 'тоска', 'скорбь', 'уныние', 'кручина', 'горечь'],
    'печаль': <String>['грусть', 'тоска', 'скорбь', 'уныние', 'горечь', 'кручина'],
    'радость': <String>['счастье', 'восторг', 'отрада', 'веселье', 'блаженство'],
    'любовь': <String>['нежность', 'страсть', 'чувство', 'теплота', 'привязанность'],
    'мечта': <String>['грёза', 'фантазия', 'видение', 'виденье', 'надежда'],
    'судьба': <String>['доля', 'участь', 'жребий', 'рок', 'удел'],
    'глаза': <String>['очи', 'взор', 'взгляд', 'зеницы'],
    'песня': <String>['напев', 'мотив', 'мелодия', 'баллада', 'романс', 'песнь'],
    'тишина': <String>['безмолвие', 'покой', 'молчание', 'молчанье', 'тишь', 'затишье'],
    'красивый': <String>['прекрасный', 'чудесный', 'дивный', 'прелестный', 'изящный'],
    'тихий': <String>['безмолвный', 'немой', 'спокойный', 'кроткий', 'неслышный'],
    'быстрый': <String>['стремительный', 'скорый', 'резвый', 'летучий', 'мгновенный'],
    'гореть': <String>['пылать', 'сиять', 'светить', 'мерцать', 'сверкать', 'блестеть'],
    'идти': <String>['шагать', 'ступать', 'брести', 'двигаться', 'следовать'],
  };

  /// Suggests synonyms for `queryWord`, enriched with exact syllable count, stress position,
  /// scansion pattern (`∪ —`), and compatibility with `targetMeter`.
  static List<SynonymSuggestion> suggest(
    String queryWord, {
    PoeticMeter targetMeter = PoeticMeter.free,
    int? exactSyllableFilter,
    int? deltaFilter, // e.g., -1, 0, +1 relative to queryWord
    bool onlyFittingMeter = false,
  }) {
    final cleanQuery =
        RussianStressLexicon.stripAccents(queryWord).toLowerCase().trim();
    if (cleanQuery.isEmpty) return const <SynonymSuggestion>[];

    final querySyllables = RussianStressLexicon.countVowels(cleanQuery);
    final rawCandidates = _lookupCandidatesWithStemFallback(cleanQuery);
    if (rawCandidates.isEmpty) return const <SynonymSuggestion>[];

    final results = <SynonymSuggestion>[];
    final seen = <String>{cleanQuery};

    for (final word in rawCandidates) {
      final w = word.trim().toLowerCase();
      if (w.isEmpty || !seen.add(w)) continue;

      final sylCount = RussianStressLexicon.countVowels(w);
      if (sylCount == 0) continue;

      int yoIdx = -1;
      int vCounter = 0;
      for (int i = 0; i < w.length; i++) {
        if (RussianStressLexicon.isVowelChar(w[i])) {
          if (w[i] == 'ё' && yoIdx == -1) yoIdx = vCounter;
          vCounter++;
        }
      }

      final stressIdx = yoIdx >= 0
          ? yoIdx
          : RussianStressLexicon.estimateStress(w, sylCount)
              .index
              .clamp(0, sylCount - 1);

      final delta = sylCount - querySyllables;
      if (exactSyllableFilter != null && sylCount != exactSyllableFilter) {
        continue;
      }
      if (deltaFilter != null && delta != deltaFilter) {
        continue;
      }

      final fits = _wordCanFitMeter(sylCount, stressIdx, targetMeter);
      if (onlyFittingMeter && !fits) continue;

      final pattern = List<String>.generate(
        sylCount,
        (i) => i == stressIdx ? '—' : '∪',
      ).join(' ');

      final accented = RussianStressLexicon.applyExplicitStressToWord(
        w,
        sylCount > 1 ? stressIdx : -1,
      );

      results.add(
        SynonymSuggestion(
          word: w,
          accentedWord: accented,
          syllableCount: sylCount,
          stressedSyllableIndex: stressIdx,
          scansionPattern: pattern,
          syllableDelta: delta,
          fitsActiveMeter: fits,
        ),
      );
    }

    // Sort: meter-compatible first, then closest syllable count, then alphabetical
    results.sort((a, b) {
      if (a.fitsActiveMeter != b.fitsActiveMeter) {
        return a.fitsActiveMeter ? -1 : 1;
      }
      final da = a.syllableDelta.abs();
      final db = b.syllableDelta.abs();
      if (da != db) return da.compareTo(db);
      return a.word.compareTo(b.word);
    });

    return results;
  }

  static List<String> _lookupCandidatesWithStemFallback(String cleanQuery) {
    final largeMap = RussianStressLexicon.synonymMap;
    final normalized = cleanQuery.replaceAll('ё', 'е');

    final direct = <String>[
      ...?_builtinClusters[cleanQuery],
      ...?_builtinClusters[normalized],
      ...?largeMap[cleanQuery],
      ...?largeMap[normalized],
    ];
    if (direct.isNotEmpty) return direct;

    // Try common Russian inflectional endings -> base lemma lookup (e.g. дороги -> дорога, печалью -> печаль, красивого -> красивый)
    if (cleanQuery.length >= 4) {
      const candidateEndings = <String>[
        'а',
        'я',
        'ь',
        'о',
        'е',
        'ый',
        'ий',
        'ой',
        'ть',
        'ти',
        '',
      ];
      for (int trimLen = 1; trimLen <= 3; trimLen++) {
        if (cleanQuery.length - trimLen < 3) break;
        final stem = cleanQuery.substring(0, cleanQuery.length - trimLen);
        for (final ending in candidateEndings) {
          final guess = '$stem$ending';
          final hit = largeMap[guess] ?? _builtinClusters[guess];
          if (hit != null && hit.isNotEmpty) {
            return hit;
          }
        }
      }
    }
    return const <String>[];
  }

  /// Checks whether a single word with `sylCount` syllables and stressed index `stressIdx`
  /// can sit cleanly at some rhythmic offset within `meter`.
  /// Note: any single-stress word fits a repeating foot cycle at the offset aligning its stress
  /// with the meter's ictus! What matters practically for the poet is whether the word's length
  /// or edge position matches; for concrete usefulness we check if the word can START a foot
  /// or sit without spanning two mandatory ternary ictuses without stress!
  static bool _wordCanFitMeter(
    int sylCount,
    int stressIdx,
    PoeticMeter meter,
  ) {
    if (meter == PoeticMeter.free || sylCount <= 2) return true;
    // Try placing word at each offset 0 .. footLength - 1 within a line of `meter`
    for (int offset = 0; offset < meter.footLength; offset++) {
      bool stressHitsIctus = meter.isExpectedStressAt(offset + stressIdx);
      if (!stressHitsIctus) continue;

      // In ternary meters (dactyl/amphibrach/anapest), skipping another ictus inside the same long word (4+ syllables) feels heavy
      if (meter.footLength == 3 && sylCount >= 4) {
        bool skippedTernaryIctus = false;
        for (int i = 0; i < sylCount; i++) {
          if (i != stressIdx && meter.isExpectedStressAt(offset + i)) {
            skippedTernaryIctus = true;
            break;
          }
        }
        if (skippedTernaryIctus) continue;
      }
      return true;
    }
    return false;
  }
}

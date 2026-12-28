import '../models/poem_document.dart';
import 'poetry_analyzer.dart';
import 'russian_stress_lexicon.dart';

enum RhymeMatchKind {
  exact('Точная рифма'),
  slant('Неточная / ассонанс');

  const RhymeMatchKind(this.label);
  final String label;
}

class RhymeSuggestion {
  const RhymeSuggestion({
    required this.word,
    required this.accentedWord,
    required this.syllableCount,
    required this.clauseType,
    required this.pos,
    required this.kind,
    required this.score,
    required this.isWeakVerbRhyme,
  });

  final String word;
  final String accentedWord;
  final int syllableCount;
  final ClauseType clauseType;
  final WordPos pos;
  final RhymeMatchKind kind;
  final int score;
  final bool isWeakVerbRhyme;
}

class RhymeSuggester {
  RhymeSuggester._();

  static const List<String> _extraPoeticWords = <String>[
    'свет', 'рассвет', 'ответ', 'привет', 'сюжет', 'портрет', 'секрет', 'билет',
    'букет', 'силуэт', 'поэт', 'куплет', 'сонет', 'берет', 'запрет', 'след',
    'бред', 'плед', 'снег', 'бег', 'век', 'человек', 'берег', 'оберег',
    'день', 'тень', 'сирень', 'ступень', 'мишень', 'олень',
    'ночь', 'прочь', 'дочь', 'помочь',
    'сон', 'звон', 'стон', 'склон', 'перрон', 'балкон', 'закон', 'небосклон',
    'дом', 'гром', 'окном', 'огнём', 'дождём', 'вдвоём', 'кругом', 'потом',
    'сад', 'взгляд', 'назад', 'звездопад', 'листопад', 'снегопад', 'маскарад',
    'путь', 'суть', 'чуть', 'грудь', 'уснуть', 'вздохнуть', 'вернуть', 'взглянуть',
    'час', 'нас', 'вас', 'глаз', 'сейчас', 'рассказ', 'алмаз', 'погас',
    'миг', 'крик', 'лик', 'родник', 'дневник', 'тупик', 'привык', 'возник',
    'край', 'рай', 'май', 'играй', 'прощай', 'встречай', 'летай', 'мечтай',
    'бой', 'прибой', 'судьбой', 'тобой', 'собой', 'луной', 'весной', 'тишиной',
    'кровь', 'любовь', 'вновь', 'бровь',
    'даль', 'печаль', 'жаль', 'февраль', 'хрусталь', 'вуаль', 'рояль', 'спираль',
    'боль', 'соль', 'роль', 'ноль', 'позволь', 'пароль',
    'здесь', 'весь', 'небес', 'лес', 'чудес', 'исчез',
    'мост', 'звёзд', 'рост', 'прост', 'холст',
    'круг', 'друг', 'вдруг', 'звук', 'рук', 'разлук', 'вьюг',
    'ночи', 'очи', 'короче', 'пророчит', 'хочет',
    'ветер', 'вечер', 'встречи', 'плечи', 'свечи', 'речи', 'вечен', 'бесконечен',
    'птица', 'снится', 'страница', 'граница', 'ресницы', 'столица', 'зарница',
    'вьюга', 'подруга', 'друга', 'круга', 'разлука', 'наука', 'звука',
    'дорога', 'тревога', 'порога', 'немного', 'строго',
    'свобода', 'природа', 'погода', 'восхода', 'небосвода', 'года',
    'песня', 'вместе', 'чести', 'вести', 'созвездий',
    'сказка', 'ласка', 'краска', 'маска', 'огласка',
    'небо', 'небыль', 'пепел', 'светел', 'ответил', 'заметил', 'встретил',
    'море', 'горе', 'вскоре', 'просторе', 'узоре', 'взоре', 'авроре',
    'осень', 'просим', 'бросим', 'просинь', 'сосен',
    'лето', 'света', 'рассвета', 'ответа', 'комета', 'планета', 'поэта', 'примета',
    'сердце', 'согреться', 'дверца', 'всмотреться',
    'крылья', 'пылью', 'былью', 'бессилье',
    'тумане', 'обмане', 'океане', 'кармане', 'романе', 'экране',
    'звёзды', 'поздно', 'воздух', 'грёзы', 'слёзы', 'розы', 'морозы', 'грозы',
    'струны', 'лунный', 'юный', 'безумный', 'шумный',
    'слово', 'снова', 'готова', 'покрова', 'основа', 'сурово',
    'нежности', 'вечности', 'бесконечности', 'снежности', 'безмятежности',
    'памяти', 'пламени', 'знамени', 'камени',
    'солнечный', 'облачный', 'сказочный', 'загадочный',
    'улица', 'хмурится', 'сбудется', 'забудется', 'любится',
    'песенка', 'лесенка', 'весело', 'развесила',
    'тихая', 'дикая', 'великая', 'безликая',
    'дыхание', 'свидание', 'молчание', 'сияние', 'желание', 'прощание', 'признание',
    'мгновение', 'вдохновение', 'течение', 'движение', 'отражение', 'кружение',
  ];

  /// Bucketed by first character of `assonanceTail` (normalized stressed vowel)
  /// so searching 135,000+ words stays under ~3ms.
  static Map<String, List<_IndexedLexiconEntry>>? _vowelBuckets;
  static int _indexedWordCount = 0;

  static Map<String, List<_IndexedLexiconEntry>> _getBuckets() {
    final currentLexSize = RussianStressLexicon.allLexiconEntries.length;
    if (_vowelBuckets != null && _indexedWordCount == currentLexSize) {
      return _vowelBuckets!;
    }

    final seen = <String>{};
    final buckets = <String, List<_IndexedLexiconEntry>>{};

    void indexWord(
      String rawWord, {
      int? knownStress,
      WordPos? knownPos,
      int rank = 50000,
    }) {
      final clean =
          RussianStressLexicon.stripAccents(rawWord).toLowerCase().trim();
      if (clean.length < 2 || !seen.add(clean)) return;
      if (RussianStressLexicon.unstressedClitics.contains(clean)) return;

      int vowelCount = 0;
      int yoIdx = -1;
      for (int i = 0; i < clean.length; i++) {
        if (RussianStressLexicon.isVowelChar(clean[i])) {
          if (clean[i] == 'ё' && yoIdx == -1) yoIdx = vowelCount;
          vowelCount++;
        }
      }
      if (vowelCount == 0) return;

      final stress = knownStress ??
          (yoIdx >= 0
              ? yoIdx
              : RussianStressLexicon.estimateStress(clean, vowelCount).index);
      if (stress < 0 || stress >= vowelCount) return;

      final sig = PoetryAnalyzer.phoneticRhymeSignatureForWord(
        clean,
        stressedVowelIndex: stress,
      );
      if (sig.exact.isEmpty || sig.assonance.isEmpty) return;

      final fromEnd = vowelCount - 1 - stress;
      final clause = switch (fromEnd) {
        0 => ClauseType.masculine,
        1 => ClauseType.feminine,
        2 => ClauseType.dactylic,
        _ => ClauseType.hyperdactylic,
      };

      final pos =
          knownPos ?? RussianStressLexicon.lookupPos(clean) ?? WordPos.noun;

      final entry = _IndexedLexiconEntry(
        word: clean,
        stressIndex: stress,
        syllableCount: vowelCount,
        clauseType: clause,
        pos: pos,
        rank: rank,
        exactTail: sig.exact,
        assonanceTail: sig.assonance,
      );

      final bucketKey = sig.assonance[0];
      (buckets[bucketKey] ??= <_IndexedLexiconEntry>[]).add(entry);
    }

    int curatedRank = 0;
    RussianStressLexicon.wordStressIndex.forEach((w, st) {
      indexWord(w, knownStress: st, rank: curatedRank++);
    });
    for (final w in _extraPoeticWords) {
      indexWord(w, rank: curatedRank++);
    }
    for (final entry in RussianStressLexicon.allLexiconEntries) {
      indexWord(
        entry.word,
        knownStress: entry.stressIndex,
        knownPos: entry.pos,
        rank: 1000 + entry.rank,
      );
    }

    _vowelBuckets = buckets;
    _indexedWordCount = currentLexSize;
    return buckets;
  }

  /// Finds rhyme candidates across the 135,000+ Russian wordform lexicon + user's text.
  static List<RhymeSuggestion> suggest(
    String queryWord, {
    String customCorpusText = '',
    ClauseType? filterClause,
    WordPos? filterPos,
    bool hideWeakVerbRhymes = false,
    int maxResults = 60,
  }) {
    final cleanQuery =
        RussianStressLexicon.stripAccents(queryWord).toLowerCase().trim();
    if (cleanQuery.isEmpty) return const <RhymeSuggestion>[];

    int? explicitStress;
    int vIdx = 0;
    for (int i = 0; i < queryWord.length; i++) {
      final ch = queryWord[i];
      if (ch == RussianStressLexicon.combiningAcute && vIdx > 0) {
        explicitStress = vIdx - 1;
        break;
      }
      if (RussianStressLexicon.isVowelChar(ch.toLowerCase())) {
        vIdx++;
      }
    }

    final querySig = PoetryAnalyzer.phoneticRhymeSignatureForWord(
      cleanQuery,
      stressedVowelIndex: explicitStress,
    );
    if (querySig.exact.isEmpty || querySig.assonance.isEmpty) {
      return const <RhymeSuggestion>[];
    }

    final bucketKey = querySig.assonance[0];
    final baseBucket =
        _getBuckets()[bucketKey] ?? const <_IndexedLexiconEntry>[];

    // Supplement with words from user's active poem
    final candidates = <_IndexedLexiconEntry>[...baseBucket];
    if (customCorpusText.isNotEmpty) {
      final seenInPoem = <String>{cleanQuery};
      final reg = RegExp(r'[А-Яа-яЁё]{3,}');
      for (final m in reg.allMatches(customCorpusText)) {
        final w = m.group(0)!.toLowerCase();
        if (!seenInPoem.add(w)) continue;
        final vc = RussianStressLexicon.countVowels(w);
        if (vc == 0) continue;
        final st = RussianStressLexicon.estimateStress(w, vc).index;
        if (st < 0) continue;
        final sig = PoetryAnalyzer.phoneticRhymeSignatureForWord(
          w,
          stressedVowelIndex: st,
        );
        if (sig.assonance.isEmpty || sig.assonance[0] != bucketKey) continue;
        final fromEnd = vc - 1 - st;
        final clause = switch (fromEnd) {
          0 => ClauseType.masculine,
          1 => ClauseType.feminine,
          2 => ClauseType.dactylic,
          _ => ClauseType.hyperdactylic,
        };
        candidates.add(
          _IndexedLexiconEntry(
            word: w,
            stressIndex: st,
            syllableCount: vc,
            clauseType: clause,
            pos: RussianStressLexicon.lookupPos(w) ?? WordPos.other,
            rank: 0,
            exactTail: sig.exact,
            assonanceTail: sig.assonance,
          ),
        );
      }
    }

    final exactMatches = <RhymeSuggestion>[];
    final slantMatches = <RhymeSuggestion>[];
    final seenOut = <String>{cleanQuery};

    for (final entry in candidates) {
      if (!seenOut.add(entry.word)) continue;
      if (filterClause != null &&
          filterClause != ClauseType.unknown &&
          entry.clauseType != filterClause) {
        continue;
      }
      if (filterPos != null && entry.pos != filterPos) {
        continue;
      }

      final isWeakVerb = RussianStressLexicon.isWeakGrammaticalVerbEnding(
        entry.word,
        entry.pos,
      );
      if (hideWeakVerbRhymes && isWeakVerb) {
        continue;
      }

      // Frequency bonus (higher frequency words rank higher: +0..18)
      final freqBonus = entry.rank < 3000
          ? 18
          : (entry.rank < 20000 ? 12 : (entry.rank < 60000 ? 6 : 0));
      final weakPenalty = isWeakVerb ? -14 : 0;

      if (entry.exactTail == querySig.exact) {
        final richBonus =
            _sharesSupportingConsonant(cleanQuery, entry.word) ? 14 : 0;
        exactMatches.add(
          RhymeSuggestion(
            word: entry.word,
            accentedWord: RussianStressLexicon.applyExplicitStressToWord(
              entry.word,
              entry.syllableCount > 1 ? entry.stressIndex : -1,
            ),
            syllableCount: entry.syllableCount,
            clauseType: entry.clauseType,
            pos: entry.pos,
            kind: RhymeMatchKind.exact,
            score: 110 + richBonus + freqBonus + weakPenalty,
            isWeakVerbRhyme: isWeakVerb,
          ),
        );
      } else if ('${entry.exactTail}й' == querySig.exact ||
          '${querySig.exact}й' == entry.exactTail) {
        slantMatches.add(
          RhymeSuggestion(
            word: entry.word,
            accentedWord: RussianStressLexicon.applyExplicitStressToWord(
              entry.word,
              entry.syllableCount > 1 ? entry.stressIndex : -1,
            ),
            syllableCount: entry.syllableCount,
            clauseType: entry.clauseType,
            pos: entry.pos,
            kind: RhymeMatchKind.slant,
            score: 84 + freqBonus + weakPenalty,
            isWeakVerbRhyme: isWeakVerb,
          ),
        );
      } else if (slantMatches.length < maxResults * 2 &&
          entry.assonanceTail == querySig.assonance &&
          entry.assonanceTail.length >= 2) {
        final sameEndConsonant =
            entry.exactTail[entry.exactTail.length - 1] ==
                querySig.exact[querySig.exact.length - 1];
        if (sameEndConsonant || entry.rank < 35000) {
          slantMatches.add(
            RhymeSuggestion(
              word: entry.word,
              accentedWord: RussianStressLexicon.applyExplicitStressToWord(
                entry.word,
                entry.syllableCount > 1 ? entry.stressIndex : -1,
              ),
              syllableCount: entry.syllableCount,
              clauseType: entry.clauseType,
              pos: entry.pos,
              kind: RhymeMatchKind.slant,
              score: 64 + (sameEndConsonant ? 12 : 0) + freqBonus + weakPenalty,
              isWeakVerbRhyme: isWeakVerb,
            ),
          );
        }
      }
    }

    int compareSuggestions(RhymeSuggestion a, RhymeSuggestion b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.word.compareTo(b.word);
    }

    exactMatches.sort(compareSuggestions);
    slantMatches.sort(compareSuggestions);

    final combined = <RhymeSuggestion>[
      ...exactMatches.take(maxResults),
      ...slantMatches.take((maxResults ~/ 2).clamp(12, 30)),
    ];
    return combined;
  }

  static bool _sharesSupportingConsonant(String a, String b) {
    if (a.length < 2 || b.length < 2) return false;
    return a[0] == b[0] && !RussianStressLexicon.isVowelChar(a[0]);
  }
}

class _IndexedLexiconEntry {
  const _IndexedLexiconEntry({
    required this.word,
    required this.stressIndex,
    required this.syllableCount,
    required this.clauseType,
    required this.pos,
    required this.rank,
    required this.exactTail,
    required this.assonanceTail,
  });

  final String word;
  final int stressIndex;
  final int syllableCount;
  final ClauseType clauseType;
  final WordPos pos;
  final int rank;
  final String exactTail;
  final String assonanceTail;
}

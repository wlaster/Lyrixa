import 'package:flutter/services.dart' show rootBundle;

enum WordPos {
  noun('Сущ.', 'Существительные', 'n'),
  adjective('Прил.', 'Прилагательные', 'a'),
  verb('Гл.', 'Глаголы', 'v'),
  other('Др.', 'Наречия и др.', 'o');

  const WordPos(this.shortLabel, this.pluralLabel, this.code);
  final String shortLabel;
  final String pluralLabel;
  final String code;

  static WordPos fromCode(String code) {
    switch (code) {
      case 'n':
        return WordPos.noun;
      case 'a':
        return WordPos.adjective;
      case 'v':
        return WordPos.verb;
      default:
        return WordPos.other;
    }
  }
}

class LexiconWordEntry {
  const LexiconWordEntry({
    required this.word,
    required this.stressIndex,
    required this.pos,
    required this.rank,
  });

  final String word;
  final int stressIndex;
  final WordPos pos;
  final int rank;
}

/// Offline Russian prosody lexicon (135,000+ stressed wordforms + 23,600+ synonym headwords),
/// vowel helpers, stress heuristics, and interactive accent mark utilities.
class RussianStressLexicon {
  RussianStressLexicon._();

  static const String combiningAcute = '\u0301';

  static const Set<String> russianVowels = <String>{
    'а',
    'е',
    'ё',
    'и',
    'о',
    'у',
    'ы',
    'э',
    'ю',
    'я',
  };

  static const Set<String> latinVowels = <String>{
    'a',
    'e',
    'i',
    'o',
    'u',
    'y',
  };

  static const Set<String> russianSibilants = <String>{
    'ж',
    'ш',
    'щ',
    'ч',
  };

  /// Proclitics and enclitics that normally carry no independent rhythmic stress.
  static const Set<String> unstressedClitics = <String>{
    'а',
    'б',
    'бы',
    'в',
    'во',
    'да',
    'до',
    'ж',
    'же',
    'за',
    'и',
    'из',
    'к',
    'ко',
    'ли',
    'ль',
    'на',
    'над',
    'не',
    'ни',
    'но',
    'о',
    'об',
    'от',
    'по',
    'под',
    'при',
    'про',
    'с',
    'со',
    'то',
    'у',
    'уж',
    'иль',
    'аль',
    'али',
    'или',
    'без',
    'для',
    'пред',
    'чрез',
    'сквозь',
    'меж',
  };

  /// Instant built-in core map (available synchronously even before asset load or in unit tests).
  static const Map<String, int> wordStressIndex = <String, int>{
    'мороз': 1,
    'солнце': 0,
    'чудесный': 1,
    'чудесной': 1,
    'прелестный': 1,
    'прекрасный': 1,
    'прекрасной': 1,
    'ненастный': 1,
    'напрасный': 1,
    'опасный': 1,
    'ясный': 0,
    'красный': 0,
    'ветер': 0,
    'вечер': 0,
    'утро': 0,
    'утром': 0,
    'ночью': 0,
    'осень': 0,
    'осени': 0,
    'весна': 1,
    'весны': 1,
    'весной': 1,
    'весною': 1,
    'зима': 1,
    'зимы': 1,
    'зимой': 1,
    'зимою': 1,
    'лето': 0,
    'летом': 0,
    'небо': 0,
    'небе': 0,
    'небеса': 2,
    'небесах': 2,
    'облака': 2,
    'облаках': 2,
    'тучи': 0,
    'туча': 0,
    'звезда': 1,
    'звезды': 0,
    'звездой': 1,
    'луна': 1,
    'луны': 1,
    'луной': 1,
    'месяц': 0,
    'море': 0,
    'моря': 0,
    'океан': 2,
    'волна': 1,
    'волны': 0,
    'берег': 0,
    'берегу': 2,
    'река': 1,
    'реки': 1,
    'рекой': 1,
    'вода': 1,
    'воды': 1,
    'водой': 1,
    'земля': 1,
    'земли': 1,
    'земле': 1,
    'поле': 0,
    'полем': 0,
    'поля': 1,
    'трава': 1,
    'травы': 1,
    'цветы': 1,
    'цветок': 1,
    'роза': 0,
    'розы': 0,
    'деревья': 1,
    'листья': 0,
    'листва': 1,
    'ветка': 0,
    'ветки': 0,
    'птица': 0,
    'птицы': 0,
    'вьюга': 0,
    'метель': 1,
    'капель': 1,
    'апрель': 1,
    'январь': 1,
    'февраль': 1,
    'ноябрь': 1,
    'декабрь': 1,
    'октябрь': 1,
    'сентябрь': 1,
    'июль': 1,
    'июнь': 1,
    'август': 0,
    'туман': 1,
    'тумане': 1,
    'рассвет': 1,
    'рассвете': 1,
    'закат': 1,
    'закате': 1,
    'огонь': 1,
    'огня': 1,
    'огнем': 1,
    'пламя': 0,
    'пепел': 0,
    'искра': 0,
    'искры': 0,
    'холод': 0,
    'стужа': 0,
    'гроза': 1,
    'грозы': 1,
    'снега': 1,
    'снегом': 0,
    'снегу': 1,
    'дожди': 1,
    'дождем': 1,
    'тишина': 2,
    'тишине': 2,
    'тишины': 2,
    'темнота': 2,
    'темноте': 2,
    'высота': 2,
    'высоте': 2,
    'красота': 2,
    'красоте': 2,
    'пустота': 2,
    'пустоте': 2,
    'чистота': 2,
    'теплота': 2,
    'глубина': 2,
    'глубине': 2,
    'ширина': 2,
    'сторона': 2,
    'стороне': 2,
    'тихий': 0,
    'тихо': 0,
    'громко': 0,
    'светлый': 0,
    'светло': 1,
    'темный': 0,
    'темно': 1,
    'белый': 0,
    'черный': 0,
    'синий': 0,
    'золотой': 2,
    'золотая': 2,
    'золото': 0,
    'золотом': 0,
    'молодой': 2,
    'молодая': 2,
    'голубой': 2,
    'голубая': 2,
    'ледяной': 2,
    'неземной': 2,
    'родной': 1,
    'родная': 1,
    'живой': 1,
    'живая': 1,
    'чужой': 1,
    'чужая': 1,
    'пустой': 1,
    'простой': 1,
    'святой': 1,
    'немой': 1,
    'ночной': 1,
    'речной': 1,
    'морской': 1,
    'земной': 1,
    'любовь': 1,
    'любви': 1,
    'любовью': 1,
    'сердце': 0,
    'сердца': 0,
    'душа': 1,
    'души': 1,
    'душой': 1,
    'душе': 1,
    'мечта': 1,
    'мечты': 1,
    'мечтой': 1,
    'судьба': 1,
    'судьбы': 1,
    'судьбой': 1,
    'печаль': 1,
    'печали': 1,
    'тоска': 1,
    'тоски': 1,
    'радость': 0,
    'счастье': 0,
    'счастья': 0,
    'память': 0,
    'вечность': 0,
    'нежность': 0,
    'верность': 0,
    'юность': 0,
    'смелость': 0,
    'гордость': 0,
    'сладость': 0,
    'усталость': 1,
    'тревога': 1,
    'тревоги': 1,
    'дорога': 1,
    'дороги': 1,
    'дороге': 1,
    'порога': 1,
    'немного': 1,
    'надежда': 1,
    'надежды': 1,
    'свобода': 1,
    'свободы': 1,
    'природа': 1,
    'природы': 1,
    'погода': 1,
    'погоды': 1,
    'разлука': 1,
    'разлуки': 1,
    'наука': 1,
    'подруга': 1,
    'подруги': 1,
    'друзья': 1,
    'друзей': 1,
    'песня': 0,
    'песни': 0,
    'песню': 0,
    'слово': 0,
    'слова': 1,
    'стихи': 1,
    'стихов': 1,
    'строка': 1,
    'строки': 1,
    'рифма': 0,
    'рифмы': 0,
    'музыка': 0,
    'музыки': 0,
    'голос': 0,
    'голоса': 2,
    'глаза': 1,
    'глазах': 1,
    'рука': 1,
    'руки': 0,
    'рукой': 1,
    'плечо': 1,
    'плечи': 0,
    'крылья': 0,
    'крыло': 1,
    'взгляд': 0,
    'взглядом': 0,
    'улыбка': 1,
    'ошибка': 1,
    'слеза': 1,
    'слезы': 0,
    'дыханье': 1,
    'дыхание': 1,
    'свиданье': 1,
    'свидание': 1,
    'молчанье': 1,
    'молчание': 1,
    'сиянье': 1,
    'сияние': 1,
    'прощанье': 1,
    'прощание': 1,
    'желанье': 1,
    'желание': 1,
    'признанье': 1,
    'признание': 1,
    'мгновенье': 1,
    'мгновение': 1,
    'вдохновенье': 2,
    'вдохновение': 2,
    'город': 0,
    'города': 2,
    'улица': 0,
    'улицы': 0,
    'фонарь': 1,
    'фонари': 2,
    'аптека': 1,
    'окно': 1,
    'окна': 0,
    'окне': 1,
    'стена': 1,
    'стены': 0,
    'двери': 0,
    'мосты': 1,
    'мостов': 1,
    'вокзал': 1,
    'поезд': 0,
    'самолет': 2,
    'корабль': 1,
    'парус': 0,
    'паруса': 2,
    'маяк': 1,
    'костер': 1,
    'гитара': 1,
    'струна': 1,
    'струны': 0,
    'аккорд': 1,
    'аккорды': 1,
    'припев': 1,
    'куплет': 1,
    'мотив': 1,
    'ритмы': 0,
    'зеркало': 0,
    'стекло': 1,
    'письмо': 1,
    'тепло': 1,
    'число': 1,
    'весло': 1,
    'село': 1,
    'давно': 1,
    'одно': 1,
    'кино': 1,
    'вино': 1,
    'полно': 1,
    'равно': 1,
    'дремлешь': 0,
    'проснись': 1,
    'красавица': 1,
    'сомкнуты': 1,
    'негой': 0,
    'взоры': 0,
    'навстречу': 1,
    'северной': 0,
    'авроры': 1,
    'звездою': 1,
    'севера': 0,
    'явись': 1,
    'белеет': 1,
    'одинокий': 2,
    'голубом': 2,
    'ищет': 0,
    'стране': 1,
    'далекой': 1,
    'кинул': 0,
    'краю': 1,
    'родном': 1,
    'играют': 1,
    'мчится': 0,
    'гнится': 0,
    'скрипит': 1,
    'увы': 1,
    'счастия': 0,
    'бежит': 1,
    'летит': 1,
    'горит': 1,
    'горят': 1,
    'блестят': 1,
    'звучит': 1,
    'молчит': 1,
    'кричит': 1,
    'стучит': 1,
    'болит': 1,
    'хранит': 1,
    'манит': 1,
    'глядит': 1,
    'стоит': 1,
    'спешит': 1,
    'дрожит': 1,
    'звенит': 1,
    'блестит': 1,
    'грустит': 1,
    'простит': 1,
    'живет': 1,
    'поет': 1,
    'зовет': 1,
    'идет': 1,
    'плывет': 1,
    'несет': 1,
    'ведет': 1,
    'найдет': 1,
    'пройдет': 1,
    'уйдет': 1,
    'придет': 1,
    'вернет': 1,
    'уснет': 1,
    'поймет': 1,
    'возьмет': 1,
    'знаю': 0,
    'помню': 0,
    'верю': 0,
    'вижу': 0,
    'слышу': 0,
    'дышу': 1,
    'дышит': 0,
    'люблю': 1,
    'хочу': 1,
    'лечу': 1,
    'молчу': 1,
    'ищу': 1,
    'грущу': 1,
    'прощу': 1,
    'пишу': 1,
    'спешу': 1,
    'смотрю': 1,
    'дарю': 1,
    'горю': 1,
    'творю': 1,
    'говорю': 2,
    'повторю': 2,
    'позови': 2,
    'тысячи': 0,
    'забытых': 1,
    'тихих': 0,
    'парке': 0,
    'арке': 0,
    'носит': 0,
    'гаснет': 0,
    'медленно': 0,
    'меня': 1,
    'тебя': 1,
    'себя': 1,
    'тебе': 1,
    'него': 1,
    'нее': 1,
    'его': 1,
    'ее': 1,
    'моя': 1,
    'мое': 1,
    'мои': 1,
    'твоя': 1,
    'твое': 1,
    'твои': 1,
    'своя': 1,
    'свое': 1,
    'свои': 1,
    'этот': 0,
    'эта': 0,
    'это': 0,
    'эти': 0,
    'когда': 1,
    'тогда': 1,
    'всегда': 1,
    'никогда': 2,
    'иногда': 2,
    'куда': 1,
    'туда': 1,
    'сюда': 1,
    'откуда': 1,
    'почему': 2,
    'потому': 2,
    'сейчас': 1,
    'сегодня': 1,
    'вчера': 1,
    'завтра': 0,
    'снова': 0,
    'опять': 1,
    'вместе': 0,
    'рядом': 0,
    'между': 0,
    'через': 0,
    'перед': 0,
    'около': 0,
    'вокруг': 1,
    'внутри': 1,
    'вдали': 1,
    'навсегда': 2,
    'высоко': 2,
    'далеко': 2,
    'глубоко': 2,
    'легко': 1,
    'быстро': 0,
    'скоро': 0,
    'просто': 0,
    'точно': 0,
    'вечно': 0,
    'бесконечно': 2,
    'старый': 0,
    'пруд': 0,
    'прыгнула': 0,
    'лягушка': 1,
    'всплеск': 0,
    'ночи': 0,
    'волей': 0,
    'родимого': 1,
    'холодные': 1,
    'утреннем': 0,
    'прозрачный': 1,
    'тонкий': 0,
    'чистой': 0,
    'сонный': 0,
    'белым': 0,
    'новый': 0,
    'заря': 1,
  };

  static final Map<String, LexiconWordEntry> _largeLexicon =
      <String, LexiconWordEntry>{};
  static final Map<String, LexiconWordEntry> _normalizedYoLexicon =
      <String, LexiconWordEntry>{};
  static final List<LexiconWordEntry> _allLexiconEntries = <LexiconWordEntry>[];
  static final Map<String, List<String>> _synonymMap = <String, List<String>>{};

  static bool _assetsLoaded = false;
  static Future<void>? _loadingFuture;

  static bool get isLargeLexiconLoaded => _assetsLoaded;
  static int get loadedWordformCount =>
      _allLexiconEntries.isEmpty ? wordStressIndex.length : _allLexiconEntries.length;
  static int get loadedSynonymHeadwordCount => _synonymMap.length;
  static List<LexiconWordEntry> get allLexiconEntries => _allLexiconEntries;
  static Map<String, List<String>> get synonymMap => _synonymMap;

  /// Asynchronously loads the 135,000-wordform stress+POS lexicon and 23,600+ synonym headwords.
  static Future<void> ensureAssetDictionariesLoaded() {
    if (_assetsLoaded) return Future<void>.value();
    if (_loadingFuture != null) return _loadingFuture!;
    _loadingFuture = _loadAssetsInternal();
    return _loadingFuture!;
  }

  static Future<void> _loadAssetsInternal() async {
    try {
      final rawLex =
          await rootBundle.loadString('assets/dictionaries/ru_lexicon.txt');
      final lines = rawLex.split('\n');
      int rank = 0;
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        final tab1 = trimmed.indexOf('\t');
        if (tab1 <= 0) continue;
        final tab2 = trimmed.indexOf('\t', tab1 + 1);
        if (tab2 <= tab1) continue;

        final word = trimmed.substring(0, tab1);
        final stress = int.tryParse(trimmed.substring(tab1 + 1, tab2));
        final posCode = trimmed.substring(tab2 + 1);
        if (stress == null || stress < 0) continue;

        final entry = LexiconWordEntry(
          word: word,
          stressIndex: stress,
          pos: WordPos.fromCode(posCode),
          rank: rank++,
        );
        _largeLexicon.putIfAbsent(word, () => entry);
        if (word.contains('ё')) {
          _normalizedYoLexicon.putIfAbsent(
            word.replaceAll('ё', 'е'),
            () => entry,
          );
        }
        _allLexiconEntries.add(entry);
      }
    } catch (_) {
      // Safe fallback to built-in lexicon in unit tests without asset bundle.
    }

    try {
      final rawSyn =
          await rootBundle.loadString('assets/dictionaries/ru_synonyms.txt');
      for (final line in rawSyn.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        final tab = trimmed.indexOf('\t');
        if (tab <= 0) continue;
        final head = trimmed.substring(0, tab);
        final list = trimmed
            .substring(tab + 1)
            .split(',')
            .where((w) => w.isNotEmpty)
            .toList(growable: false);
        if (list.isNotEmpty) {
          _synonymMap[head] = list;
        }
      }
    } catch (_) {
      // Safe fallback when asset is unavailable.
    }

    _assetsLoaded = true;
  }

  static bool isVowelChar(String lowerChar) {
    return russianVowels.contains(lowerChar) || latinVowels.contains(lowerChar);
  }

  static bool isRussianConsonantChar(String lowerChar) {
    if (lowerChar.isEmpty) return false;
    final code = lowerChar.codeUnitAt(0);
    if (code < 0x0430 || code > 0x044F) return false;
    if (russianVowels.contains(lowerChar)) return false;
    if (lowerChar == 'ь' || lowerChar == 'ъ') return false;
    return true;
  }

  static bool isCyrillicWord(String lowerWord) {
    for (int i = 0; i < lowerWord.length; i++) {
      final code = lowerWord.codeUnitAt(i);
      if ((code >= 0x0410 && code <= 0x044F) ||
          code == 0x0451 ||
          code == 0x0401) {
        return true;
      }
    }
    return false;
  }

  static String stripAccents(String text) {
    return text.replaceAll(combiningAcute, '');
  }

  static int countVowels(String cleanLowerWord) {
    int count = 0;
    for (int i = 0; i < cleanLowerWord.length; i++) {
      if (isVowelChar(cleanLowerWord[i])) count++;
    }
    return count;
  }

  static String applyExplicitStressToWord(
    String rawWord,
    int targetSyllableIndex,
  ) {
    final clean = stripAccents(rawWord);
    if (targetSyllableIndex < 0) return clean;

    final buffer = StringBuffer();
    int vowelIdx = 0;
    for (int i = 0; i < clean.length; i++) {
      final ch = clean[i];
      buffer.write(ch);
      if (isVowelChar(ch.toLowerCase())) {
        if (vowelIdx == targetSyllableIndex && ch.toLowerCase() != 'ё') {
          buffer.write(combiningAcute);
        }
        vowelIdx++;
      }
    }
    return buffer.toString();
  }

  static WordPos? lookupPos(String cleanLowerWord) {
    final normalized = cleanLowerWord.replaceAll('ё', 'е');
    final hit =
        _largeLexicon[cleanLowerWord] ?? _normalizedYoLexicon[normalized];
    if (hit != null) return hit.pos;
    // Heuristic fallback for POS
    if (cleanLowerWord.endsWith('ть') ||
        cleanLowerWord.endsWith('ться') ||
        cleanLowerWord.endsWith('тся')) {
      return WordPos.verb;
    }
    if (cleanLowerWord.endsWith('ый') ||
        cleanLowerWord.endsWith('ий') ||
        cleanLowerWord.endsWith('ая') ||
        cleanLowerWord.endsWith('ое')) {
      return WordPos.adjective;
    }
    return null;
  }

  /// Detects банальные / бедные глагольные окончания (-ал, -ала, -али, -ил, -ила, -или, -ть, -ться, -ет, -ут, -ят...).
  static bool isWeakGrammaticalVerbEnding(String cleanLowerWord, WordPos? pos) {
    if (pos != null && pos != WordPos.verb) return false;
    const weakSuffixes = <String>[
      'ть',
      'ться',
      'тся',
      'ал',
      'ала',
      'ало',
      'али',
      'ял',
      'яла',
      'яли',
      'ил',
      'ила',
      'ило',
      'или',
      'ел',
      'ела',
      'ели',
      'ул',
      'ула',
      'ули',
      'ешь',
      'ет',
      'ем',
      'ете',
      'ут',
      'ют',
      'ишь',
      'ит',
      'им',
      'ите',
      'ат',
      'ят',
      'алсь',
      'алась',
      'ались',
      'ился',
      'илась',
      'ились',
    ];
    for (final s in weakSuffixes) {
      if (cleanLowerWord.length > s.length + 1 && cleanLowerWord.endsWith(s)) {
        // If POS is known to be verb, or suffix is unmistakably verbal (-ться, -тся, -ешь, -ишь)
        if (pos == WordPos.verb ||
            s == 'ть' ||
            s == 'ться' ||
            s == 'тся' ||
            s == 'ешь' ||
            s == 'ишь') {
          return true;
        }
      }
    }
    return false;
  }

  /// Estimates the 0-based stressed syllable index for a lowercase clean Russian word
  /// using the 135,000-wordform lexicon + built-in core dictionary + morphological suffixes.
  static ({int index, bool isKnownOrStrong}) estimateStress(
    String cleanLowerWord,
    int vowelCount,
  ) {
    if (vowelCount <= 0) return (index: -1, isKnownOrStrong: false);
    if (vowelCount == 1) {
      final isClitic = unstressedClitics.contains(cleanLowerWord);
      return (index: isClitic ? -1 : 0, isKnownOrStrong: !isClitic);
    }

    final normalized = cleanLowerWord.replaceAll('ё', 'е');

    // 1. Check large 135k lexicon first, then built-in map
    final largeHit =
        _largeLexicon[cleanLowerWord] ?? _normalizedYoLexicon[normalized];
    if (largeHit != null &&
        largeHit.stressIndex >= 0 &&
        largeHit.stressIndex < vowelCount) {
      return (index: largeHit.stressIndex, isKnownOrStrong: true);
    }

    final dictHit =
        wordStressIndex[cleanLowerWord] ?? wordStressIndex[normalized];
    if (dictHit != null && dictHit >= 0 && dictHit < vowelCount) {
      return (index: dictHit, isKnownOrStrong: true);
    }

    // 2. Morphological suffix rules
    if (cleanLowerWord.endsWith('ция') ||
        cleanLowerWord.endsWith('ции') ||
        cleanLowerWord.endsWith('цию')) {
      return (
        index: (vowelCount - 3).clamp(0, vowelCount - 1),
        isKnownOrStrong: true,
      );
    }
    if (cleanLowerWord.endsWith('ание') ||
        cleanLowerWord.endsWith('ение') ||
        cleanLowerWord.endsWith('яние')) {
      return (
        index: (vowelCount - 3).clamp(0, vowelCount - 1),
        isKnownOrStrong: true,
      );
    }
    if (cleanLowerWord.endsWith('анье') ||
        cleanLowerWord.endsWith('енье') ||
        cleanLowerWord.endsWith('янье')) {
      return (
        index: (vowelCount - 2).clamp(0, vowelCount - 1),
        isKnownOrStrong: true,
      );
    }
    if (cleanLowerWord.endsWith('ость') ||
        cleanLowerWord.endsWith('ости') ||
        cleanLowerWord.endsWith('остью')) {
      return (
        index: (vowelCount - 2).clamp(0, vowelCount - 1),
        isKnownOrStrong: false,
      );
    }
    if (cleanLowerWord.endsWith('ать') ||
        cleanLowerWord.endsWith('ять') ||
        cleanLowerWord.endsWith('ить') ||
        cleanLowerWord.endsWith('еть') ||
        cleanLowerWord.endsWith('уть') ||
        cleanLowerWord.endsWith('ти') ||
        cleanLowerWord.endsWith('чь')) {
      return (index: vowelCount - 1, isKnownOrStrong: false);
    }
    if (cleanLowerWord.endsWith('ого') ||
        cleanLowerWord.endsWith('его') ||
        cleanLowerWord.endsWith('ому') ||
        cleanLowerWord.endsWith('ему') ||
        cleanLowerWord.endsWith('ыми') ||
        cleanLowerWord.endsWith('ими') ||
        cleanLowerWord.endsWith('ая') ||
        cleanLowerWord.endsWith('яя') ||
        cleanLowerWord.endsWith('ое') ||
        cleanLowerWord.endsWith('ее') ||
        cleanLowerWord.endsWith('ые') ||
        cleanLowerWord.endsWith('ие')) {
      return (
        index: (vowelCount - 3).clamp(0, vowelCount - 1),
        isKnownOrStrong: false,
      );
    }
    if (cleanLowerWord.endsWith('ый') ||
        cleanLowerWord.endsWith('ий') ||
        cleanLowerWord.endsWith('ой')) {
      if (cleanLowerWord.endsWith('ой') && vowelCount <= 3) {
        return (index: vowelCount - 1, isKnownOrStrong: false);
      }
      return (
        index: (vowelCount - 2).clamp(0, vowelCount - 1),
        isKnownOrStrong: false,
      );
    }

    final fallback = (vowelCount ~/ 2).clamp(0, vowelCount - 1);
    return (index: fallback, isKnownOrStrong: false);
  }
}

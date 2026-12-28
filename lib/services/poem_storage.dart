import 'dart:convert';

import '../models/poem_document.dart';
import 'poem_storage_io.dart'
    if (dart.library.js_interop) 'poem_storage_stub.dart'
    as platform_store;

class PoemStorage {
  PoemStorage._();

  static Future<List<PoemDocument>> loadDocuments() async {
    try {
      final raw = await platform_store.readStorageJson();
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final docs = decoded
              .whereType<Map<String, dynamic>>()
              .map(PoemDocument.fromJson)
              .toList();
          if (docs.isNotEmpty) {
            return docs;
          }
        }
      }
    } catch (_) {
      // Fall back to starter samples if file does not exist or is corrupted.
    }
    return createStarterDocuments();
  }

  static Future<void> saveDocuments(List<PoemDocument> documents) async {
    try {
      final encoded = jsonEncode(
        documents.map((d) => d.toJson()).toList(growable: false),
      );
      await platform_store.writeStorageJson(encoded);
    } catch (_) {
      // Ignore storage write errors in restricted or test environments.
    }
  }

  static List<PoemDocument> createStarterDocuments() {
    final now = DateTime.now();
    return <PoemDocument>[
      PoemDocument(
        id: 'sample_quatrain',
        title: 'Зимний рассвет (4-ст. ямб)',
        kind: WorkKind.poem,
        config: PoetryTargetConfig.forPreset(PoeticFormPreset.classicQuatrain),
        updatedAt: now,
        notes:
            'Пример классического катрена с перекрёстной рифмовкой AbAb и альтернансом клаузул.',
        content: 'В тума́не у́треннем доро́га\n'
            'Ведёт сквозь ти́хий со́нный сад,\n'
            'И от роди́мого поро́га\n'
            'Лучи́ холо́дные блестя́т.\n'
            '\n'
            'Гори́т заря́ над бе́лым по́лем,\n'
            'Звени́т прозра́чный то́нкий лёд,\n'
            'И се́рдце ды́шит чи́стой во́лей,\n'
            'И но́вый де́нь меня́ зовёт.',
        variants: <PoemVariantSnapshot>[
          PoemVariantSnapshot(
            id: 'v1_quatrain',
            label: 'Ранний набросок (1 строфа)',
            content: 'В тума́не у́треннем доро́га\n'
                'Ведёт сквозь ти́хий ста́рый сад,\n'
                'И у роди́мого поро́га\n'
                'Огни́ далёкие блестя́т.',
            savedAt: now.subtract(const Duration(hours: 2)),
          ),
        ],
      ),
      PoemDocument(
        id: 'sample_song',
        title: 'Огни ночного города',
        kind: WorkKind.song,
        config: const PoetryTargetConfig(
          form: PoeticFormPreset.trochaicSong,
          meter: PoeticMeter.trochee,
          targetFeet: 4,
          targetSyllables: 0,
          rhymeScheme: RhymeSchemePreset.abab,
          allowPyrrhic: true,
          bpm: 118,
        ),
        updatedAt: now.subtract(const Duration(minutes: 10)),
        notes:
            'Песенная структура с аккордами и двумя эквиритмичными куплетами в 4-стопном хорее.',
        content: '[Куплет 1]\n'
            'Am          F\n'
            'Ве́тер но́сит ли́стья в па́рке,\n'
            'C           G\n'
            'Га́снет ме́дленно зака́т,\n'
            'Am          F\n'
            'Фонари́ на ста́рой а́рке\n'
            'C           E7\n'
            'Ти́хо зо́лотом горя́т.\n'
            '\n'
            '[Припев]\n'
            'F           G\n'
            'Позови́ меня́ сквозь ве́чер,\n'
            'C           Am\n'
            'Че́рез ты́сячи мосто́в,\n'
            'Dm          E7\n'
            'Я бегу́ тебе́ навстре́чу\n'
            'Am          G\n'
            'Из забы́тых ти́хих сно́в!\n'
            '\n'
            '[Куплет 2]\n'
            'Am          F\n'
            'Го́род ды́шит тёплым све́том,\n'
            'C           G\n'
            'До́ждь стучи́т в моё окно́,\n'
            'Am          F\n'
            'Мы проща́емся с рассве́том,\n'
            'C           E7\n'
            'Сло́вно в ста́ром не́мом кино́.',
      ),
      PoemDocument(
        id: 'sample_haiku',
        title: 'Тишина у воды (Хокку)',
        kind: WorkKind.poem,
        config: PoetryTargetConfig.forPreset(PoeticFormPreset.haiku),
        updatedAt: now.subtract(const Duration(minutes: 25)),
        notes: 'Строгая слоговая форма 5–7–5 без рифмы.',
        content: 'Ти́хий ста́рый пруд\n'
            'Вдруг пры́гнула лягу́шка\n'
            'Лёгкий всплеск в ночи́',
      ),
    ];
  }
}

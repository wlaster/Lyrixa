/// Recognizes chord lines (like `Am   F   C   G`, `Dm7  E7  Am9`, `| Bm | G | D | A |`)
/// and transposes chords across all 12 chromatic semitones.
class ChordTransposer {
  ChordTransposer._();

  static const List<String> _sharpScale = <String>[
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];

  static const Map<String, int> _noteToSemitone = <String, int>{
    'C': 0,
    'B#': 0,
    'C#': 1,
    'Db': 1,
    'D': 2,
    'D#': 3,
    'Eb': 3,
    'E': 4,
    'Fb': 4,
    'F': 5,
    'E#': 5,
    'F#': 6,
    'Gb': 6,
    'G': 7,
    'G#': 8,
    'Ab': 8,
    'A': 9,
    'A#': 10,
    'Bb': 10,
    'B': 11,
    'H': 11,
    'Cb': 11,
  };

  static final RegExp _singleChordTokenRegex = RegExp(
    r'^([A-GH])([#b]?)(m|maj|min|dim|aug|sus|add)?(2|4|5|6|7|9|11|13)?((?:[#b+-]\d+|sus\d?|add\d+|maj\d?)*)(?:/([A-GH])([#b]?))?$',
  );

  static const List<String> commonSongChords = <String>[
    'Am',
    'Dm',
    'Em',
    'C',
    'F',
    'G',
    'E7',
    'D',
    'Bm',
    'F#m',
    'A',
    'E',
    'Gm',
    'Bb',
  ];

  /// Returns true if a non-empty line consists purely of chord symbols and bar separators (`|`, `/`, `-`, `x2`).
  static bool isChordLine(String rawLine) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) return false;

    // Must not contain Cyrillic letters (except x2/х2 repeat markers)
    final cleanedBars = trimmed
        .replaceAll('|', ' ')
        .replaceAll('(', ' ')
        .replaceAll(')', ' ')
        .trim();
    if (cleanedBars.isEmpty) return false;

    final tokens =
        cleanedBars.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return false;

    int validChords = 0;
    for (final token in tokens) {
      if (RegExp(r'^[xх]\d+$', caseSensitive: false).hasMatch(token) ||
          token == '-' ||
          token == '–' ||
          token == '%') {
        continue;
      }
      if (_singleChordTokenRegex.hasMatch(token)) {
        validChords++;
      } else {
        return false;
      }
    }
    return validChords >= 1;
  }

  /// Transposes all chord lines in `fullText` by `semitones` (e.g., +1 or -1),
  /// preserving column spacing above lyrics.
  static String transposeTextChords(String fullText, int semitones) {
    if (semitones == 0) return fullText;
    final lines = fullText.replaceAll('\r\n', '\n').split('\n');
    final out = <String>[];
    for (final line in lines) {
      if (isChordLine(line)) {
        out.add(transposeChordLine(line, semitones));
      } else {
        out.add(line);
      }
    }
    return out.join('\n');
  }

  static String transposeChordLine(String line, int semitones) {
    return line.replaceAllMapped(
      RegExp(r'(?<![A-Za-zА-Яа-яЁё])([A-GH][#b]?[^\s|()]*)'),
      (match) {
        final token = match.group(1)!;
        return transposeSingleChord(token, semitones);
      },
    );
  }

  static String transposeSingleChord(String chord, int semitones) {
    final m = _singleChordTokenRegex.firstMatch(chord);
    if (m == null) return chord;

    final root = '${m.group(1)!}${m.group(2) ?? ''}';
    final quality = m.group(3) ?? '';
    final ext = m.group(4) ?? '';
    final alt = m.group(5) ?? '';
    final bassNote = m.group(6);
    final bassAcc = m.group(7) ?? '';

    final newRoot = _shiftNote(root, semitones);
    if (bassNote != null) {
      final newBass = _shiftNote('$bassNote$bassAcc', semitones);
      return '$newRoot$quality$ext$alt/$newBass';
    }
    return '$newRoot$quality$ext$alt';
  }

  static String _shiftNote(String note, int semitones) {
    final base = _noteToSemitone[note];
    if (base == null) return note;
    final shifted = ((base + semitones) % 12 + 12) % 12;
    return _sharpScale[shifted];
  }
}

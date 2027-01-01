import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'ui_theme.dart';

/// Pure musical theory, 3-Tier Instrument Notation Policy, fingerings, chords,
/// world scales, pop grooves, and built-in Karaoke songs.
class MusicTheory {
  MusicTheory._();

  static const String instrumentPiano = 'piano';
  static const String instrumentGuitar = 'guitar';
  static const String instrumentUkulele = 'ukulele';
  static const String instrumentViolin = 'violin';
  static const String instrumentCello = 'cello';
  static const String instrumentFlute = 'flute';
  static const String instrumentDizi = 'dizi';
  static const String instrumentTrumpet = 'trumpet';
  static const String instrumentVoice = 'voice';
  static const String instrumentOtamatone = 'otamatone';
  static const String instrumentTheory = 'theory';

  // 3-tier instrument notation policy (invariant across all screens)
  static const String notationStaffOnly = 'staff';
  static const String notationStaffAndThinPitch = 'staff_pitch';
  static const String notationPitchBarOnly = 'pitch_only';

  // Optional registry delegation hooks wired by InstrumentRegistry on init
  static List<String> Function()? _orderProvider;
  static Map<String, dynamic>? Function(String id)? _metadataProvider;
  static String? Function(String id)? _notationProvider;
  static Map<String, dynamic>? Function(
      String id, double centsErr, double tolerance)? _intonationProvider;

  static void attachRegistryHooks({
    required List<String> Function() orderProvider,
    required Map<String, dynamic>? Function(String id) metadataProvider,
    required String? Function(String id) notationProvider,
    required Map<String, dynamic>? Function(
            String id, double centsErr, double tolerance)
        intonationProvider,
  }) {
    _orderProvider = orderProvider;
    _metadataProvider = metadataProvider;
    _notationProvider = notationProvider;
    _intonationProvider = intonationProvider;
  }

  static const List<String> instrumentOrder = [
    instrumentPiano,
    instrumentGuitar,
    instrumentUkulele,
    instrumentViolin,
    instrumentCello,
    instrumentFlute,
    instrumentDizi,
    instrumentTrumpet,
    instrumentVoice,
    instrumentOtamatone,
    instrumentTheory,
  ];

  static const Map<String, Map<String, dynamic>> instruments = {
    instrumentPiano: {
      'id': instrumentPiano,
      'name': 'Piano',
      'tagline': 'Keys, chord combos, scales & sight reading',
      'color': Color(0xFF4E89AE),
      'accent': Color(0xFF356585),
      'timbre': 'piano',
      'category': 'chord',
      'notation_mode': notationStaffOnly,
      'default_clef': 'treble',
    },
    instrumentGuitar: {
      'id': instrumentGuitar,
      'name': 'Guitar',
      'tagline': 'Fretboard, chord combos, strumming & scales',
      'color': Color(0xFFD97E4A),
      'accent': Color(0xFFAD5B2D),
      'timbre': 'guitar',
      'category': 'chord',
      'notation_mode': notationStaffOnly,
      'default_clef': 'treble',
    },
    instrumentUkulele: {
      'id': instrumentUkulele,
      'name': 'Ukulele',
      'tagline': '4 strings, easy island chords, combos & scales',
      'color': Color(0xFF4A9894),
      'accent': Color(0xFF33706D),
      'timbre': 'ukulele',
      'category': 'chord',
      'notation_mode': notationStaffOnly,
      'default_clef': 'treble',
    },
    instrumentViolin: {
      'id': instrumentViolin,
      'name': 'Violin',
      'tagline': 'Intonation tuner, finger tapes & metronome play-along',
      'color': Color(0xFFC84B4B),
      'accent': Color(0xFF9A3232),
      'timbre': 'violin',
      'category': 'bowed',
      'notation_mode': notationStaffAndThinPitch,
      'default_clef': 'treble',
    },
    instrumentCello: {
      'id': instrumentCello,
      'name': 'Cello',
      'tagline': 'Deep strings, intonation coach & bass clef play-along',
      'color': Color(0xFF6D5B8F),
      'accent': Color(0xFF4D3D6C),
      'timbre': 'cello',
      'category': 'bowed',
      'notation_mode': notationStaffAndThinPitch,
      'default_clef': 'bass',
    },
    instrumentFlute: {
      'id': instrumentFlute,
      'name': 'Flute',
      'tagline': 'Silver keys, breath pitch coach & Celtic / world melodies',
      'color': Color(0xFF5B8FA8),
      'accent': Color(0xFF3C6C84),
      'timbre': 'flute',
      'category': 'wind',
      'notation_mode': notationStaffOnly,
      'default_clef': 'treble',
    },
    instrumentDizi: {
      'id': instrumentDizi,
      'name': 'Dizi',
      'tagline': 'Chinese bamboo flute (6 holes), dimo tone & pentatonic music',
      'color': Color(0xFFC28A3A),
      'accent': Color(0xFF8F6220),
      'timbre': 'dizi',
      'category': 'wind',
      'notation_mode': notationStaffOnly,
      'default_clef': 'treble',
    },
    instrumentTrumpet: {
      'id': instrumentTrumpet,
      'name': 'Trumpet',
      'tagline': '3 brass valves, lip partials, pop hooks & blues scales',
      'color': Color(0xFFD4952A),
      'accent': Color(0xFF9E6B15),
      'timbre': 'trumpet',
      'category': 'brass',
      'notation_mode': notationStaffOnly,
      'default_clef': 'treble',
    },
    instrumentVoice: {
      'id': instrumentVoice,
      'name': 'Singing',
      'tagline': 'Karaoke pitch coach, warm-ups & YouTube sing-along',
      'color': Color(0xFFB85D7A),
      'accent': Color(0xFF8D3F58),
      'timbre': 'voice',
      'category': 'voice',
      'notation_mode': notationPitchBarOnly,
      'default_clef': 'treble',
    },
    instrumentOtamatone: {
      'id': instrumentOtamatone,
      'name': 'Otamatone',
      'tagline': 'Slide the stem & squeeze the cheeks for wah-wah melodies!',
      'color': Color(0xFFE06D7A),
      'accent': Color(0xFFB34754),
      'timbre': 'otamatone',
      'category': 'synth',
      'notation_mode': notationStaffAndThinPitch,
      'default_clef': 'treble',
    },
    instrumentTheory: {
      'id': instrumentTheory,
      'name': 'Music Theory',
      'tagline': 'Ear training, staff reading, rhythm, harmony & songwriting',
      'color': Color(0xFF5973A3),
      'accent': Color(0xFF3E537A),
      'timbre': 'piano',
      'category': 'theory',
      'notation_mode': notationStaffOnly,
      'default_clef': 'treble',
    },
  };

  static List<String> getInstrumentOrder() {
    final ids = _orderProvider?.call();
    if (ids != null && ids.isNotEmpty) return List<String>.from(ids);
    return List<String>.from(instrumentOrder);
  }

  static Map<String, dynamic> getInstrumentInfo(String instrumentId) {
    final fromReg = _metadataProvider?.call(instrumentId);
    if (fromReg != null && fromReg.isNotEmpty) return fromReg;
    return instruments[instrumentId] ?? instruments[instrumentPiano]!;
  }

  static String getNotationMode(String instrumentId) {
    final fromReg = _notationProvider?.call(instrumentId);
    if (fromReg != null && fromReg.isNotEmpty) return fromReg;
    if (instrumentId == instrumentVoice) return notationPitchBarOnly;
    if (instrumentId == instrumentViolin || instrumentId == instrumentCello) {
      return notationStaffAndThinPitch;
    }
    return notationStaffOnly;
  }

  static bool usesStaffNotation(String instrumentId) =>
      getNotationMode(instrumentId) != notationPitchBarOnly;

  static bool usesPitchBar(String instrumentId) =>
      getNotationMode(instrumentId) != notationStaffOnly;

  static bool usesThinPitchBar(String instrumentId) =>
      getNotationMode(instrumentId) == notationStaffAndThinPitch;

  static const List<String> noteNames = [
    'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'
  ];
  static const List<String> flatNoteNames = [
    'C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B'
  ];
  static const List<String> solfegeNames = [
    'Do', 'Di', 'Re', 'Ri', 'Mi', 'Fa', 'Fi', 'Sol', 'Si', 'La', 'Li', 'Ti'
  ];

  // Warm watercolor storybook Boomwhacker note colors per pitch class (0=C .. 11=B)
  static const List<Color> noteColors = [
    Color(0xFFC84B4B), // C
    Color(0xFFD2654A), // C#
    Color(0xFFD97E4A), // D
    Color(0xFFDF9446), // D#
    Color(0xFFE3A845), // E
    Color(0xFF5A9367), // F
    Color(0xFF4A9894), // F#
    Color(0xFF4E89AE), // G
    Color(0xFF5973A3), // G#
    Color(0xFF6D5B8F), // A
    Color(0xFF915C86), // A#
    Color(0xFFB85D7A), // B
  ];

  static const List<int> pitchClassToDiatonic = [
    0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6
  ];
  static const List<bool> pitchClassIsSharp = [
    false, true, false, true, false, false, true, false, true, false, true, false
  ];
  static const List<String> diatonicLetters = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
  static const List<int> diatonicNaturalPc = [0, 2, 4, 5, 7, 9, 11];
  static const List<int> pitchClassToDiatonicFlat = [
    0, 1, 1, 2, 2, 3, 4, 4, 5, 5, 6, 6
  ];

  static const Map<String, Map<String, dynamic>> keySignatures = {
    'C': {'id': 'C', 'type': 'none', 'count': 0, 'fifths': 0, 'letters': <String>[], 'accidentals': <String, int>{}, 'prefer_flats': false, 'label': 'C Major (0)'},
    'G': {'id': 'G', 'type': 'sharp', 'count': 1, 'fifths': 1, 'letters': ['F'], 'accidentals': {'F': 1}, 'prefer_flats': false, 'label': 'G Major (1♯)'},
    'D': {'id': 'D', 'type': 'sharp', 'count': 2, 'fifths': 2, 'letters': ['F', 'C'], 'accidentals': {'F': 1, 'C': 1}, 'prefer_flats': false, 'label': 'D Major (2♯)'},
    'A': {'id': 'A', 'type': 'sharp', 'count': 3, 'fifths': 3, 'letters': ['F', 'C', 'G'], 'accidentals': {'F': 1, 'C': 1, 'G': 1}, 'prefer_flats': false, 'label': 'A Major (3♯)'},
    'E': {'id': 'E', 'type': 'sharp', 'count': 4, 'fifths': 4, 'letters': ['F', 'C', 'G', 'D'], 'accidentals': {'F': 1, 'C': 1, 'G': 1, 'D': 1}, 'prefer_flats': false, 'label': 'E Major (4♯)'},
    'B': {'id': 'B', 'type': 'sharp', 'count': 5, 'fifths': 5, 'letters': ['F', 'C', 'G', 'D', 'A'], 'accidentals': {'F': 1, 'C': 1, 'G': 1, 'D': 1, 'A': 1}, 'prefer_flats': false, 'label': 'B Major (5♯)'},
    'F': {'id': 'F', 'type': 'flat', 'count': 1, 'fifths': -1, 'letters': ['B'], 'accidentals': {'B': -1}, 'prefer_flats': true, 'label': 'F Major (1♭)'},
    'Bb': {'id': 'Bb', 'type': 'flat', 'count': 2, 'fifths': -2, 'letters': ['B', 'E'], 'accidentals': {'B': -1, 'E': -1}, 'prefer_flats': true, 'label': 'Bb Major (2♭)'},
    'Eb': {'id': 'Eb', 'type': 'flat', 'count': 3, 'fifths': -3, 'letters': ['B', 'E', 'A'], 'accidentals': {'B': -1, 'E': -1, 'A': -1}, 'prefer_flats': true, 'label': 'Eb Major (3♭)'},
    'Ab': {'id': 'Ab', 'type': 'flat', 'count': 4, 'fifths': -4, 'letters': ['B', 'E', 'A', 'D'], 'accidentals': {'B': -1, 'E': -1, 'A': -1, 'D': -1}, 'prefer_flats': true, 'label': 'Ab Major (4♭)'},
    'Db': {'id': 'Db', 'type': 'flat', 'count': 5, 'fifths': -5, 'letters': ['B', 'E', 'A', 'D', 'G'], 'accidentals': {'B': -1, 'E': -1, 'A': -1, 'D': -1, 'G': -1}, 'prefer_flats': true, 'label': 'Db Major (5♭)'},
    'Am': {'id': 'Am', 'type': 'none', 'count': 0, 'fifths': 0, 'letters': <String>[], 'accidentals': <String, int>{}, 'prefer_flats': false, 'label': 'A Minor (0)'},
    'Em': {'id': 'Em', 'type': 'sharp', 'count': 1, 'fifths': 1, 'letters': ['F'], 'accidentals': {'F': 1}, 'prefer_flats': false, 'label': 'E Minor (1♯)'},
    'Bm': {'id': 'Bm', 'type': 'sharp', 'count': 2, 'fifths': 2, 'letters': ['F', 'C'], 'accidentals': {'F': 1, 'C': 1}, 'prefer_flats': false, 'label': 'B Minor (2♯)'},
    'F#m': {'id': 'F#m', 'type': 'sharp', 'count': 3, 'fifths': 3, 'letters': ['F', 'C', 'G'], 'accidentals': {'F': 1, 'C': 1, 'G': 1}, 'prefer_flats': false, 'label': 'F# Minor (3♯)'},
    'C#m': {'id': 'C#m', 'type': 'sharp', 'count': 4, 'fifths': 4, 'letters': ['F', 'C', 'G', 'D'], 'accidentals': {'F': 1, 'C': 1, 'G': 1, 'D': 1}, 'prefer_flats': false, 'label': 'C# Minor (4♯)'},
    'Dm': {'id': 'Dm', 'type': 'flat', 'count': 1, 'fifths': -1, 'letters': ['B'], 'accidentals': {'B': -1}, 'prefer_flats': true, 'label': 'D Minor (1♭)'},
    'Gm': {'id': 'Gm', 'type': 'flat', 'count': 2, 'fifths': -2, 'letters': ['B', 'E'], 'accidentals': {'B': -1, 'E': -1}, 'prefer_flats': true, 'label': 'G Minor (2♭)'},
    'Cm': {'id': 'Cm', 'type': 'flat', 'count': 3, 'fifths': -3, 'letters': ['B', 'E', 'A'], 'accidentals': {'B': -1, 'E': -1, 'A': -1}, 'prefer_flats': true, 'label': 'C Minor (3♭)'},
    'Fm': {'id': 'Fm', 'type': 'flat', 'count': 4, 'fifths': -4, 'letters': ['B', 'E', 'A', 'D'], 'accidentals': {'B': -1, 'E': -1, 'A': -1, 'D': -1}, 'prefer_flats': true, 'label': 'F Minor (4♭)'},
  };

  static const List<int> keySigSharpStepsTreble = [8, 5, 9, 6, 3, 7, 4];
  static const List<int> keySigSharpStepsBass = [6, 3, 7, 4, 1, 5, 2];
  static const List<int> keySigFlatStepsTreble = [4, 7, 3, 6, 2, 5, 1];
  static const List<int> keySigFlatStepsBass = [2, 5, 1, 4, 0, 3, -1];

  static const Map<int, Map<String, String>> intervals = {
    0: {'name': 'Unison', 'short': 'P1', 'kid_hint': 'Same exact note!'},
    1: {'name': 'Minor 2nd', 'short': 'm2', 'kid_hint': 'Tiny half-step (Jaws!)'},
    2: {'name': 'Major 2nd', 'short': 'M2', 'kid_hint': 'One whole step (Happy Birthday)'},
    3: {'name': 'Minor 3rd', 'short': 'm3', 'kid_hint': 'Cozy / mysterious skip'},
    4: {'name': 'Major 3rd', 'short': 'M3', 'kid_hint': 'Bright happy skip (Oh When the Saints)'},
    5: {'name': 'Perfect 4th', 'short': 'P4', 'kid_hint': 'Here Comes the Bride jump'},
    6: {'name': 'Tritone', 'short': 'TT', 'kid_hint': 'Dramatic cartoon leap (The Simpsons!)'},
    7: {'name': 'Perfect 5th', 'short': 'P5', 'kid_hint': 'Twinkle Twinkle / Star Wars leap!'},
    8: {'name': 'Minor 6th', 'short': 'm6', 'kid_hint': 'Bittersweet soaring leap'},
    9: {'name': 'Major 6th', 'short': 'M6', 'kid_hint': 'My Bonnie wide leap'},
    10: {'name': 'Minor 7th', 'short': 'm7', 'kid_hint': 'Bold Star Trek / jazzy leap'},
    11: {'name': 'Major 7th', 'short': 'M7', 'kid_hint': 'Dreamy wide leap just below the octave!'},
    12: {'name': 'Octave', 'short': 'P8', 'kid_hint': 'Same note name, one floor up!'},
    14: {'name': 'Major 9th', 'short': 'M9', 'kid_hint': 'One octave + one whole step!'},
    16: {'name': 'Major 10th', 'short': 'M10', 'kid_hint': 'One octave + a bright Major 3rd!'},
    19: {'name': 'Perfect 12th', 'short': 'P12', 'kid_hint': 'One octave + a Perfect 5th!'},
    24: {'name': 'Double Octave', 'short': 'P15', 'kid_hint': 'Same note name, TWO full octaves apart!'},
  };

  static const List<Map<String, dynamic>> intervalMnemonics = [
    {'semis': 1, 'name': 'Minor 2nd', 'song': 'Jaws Theme', 'feel': 'Suspenseful tiny half-step'},
    {'semis': 2, 'name': 'Major 2nd', 'song': 'Happy Birthday', 'feel': 'Gentle whole step up'},
    {'semis': 3, 'name': 'Minor 3rd', 'song': 'Greensleeves / Brahms Lullaby', 'feel': 'Cozy minor skip'},
    {'semis': 4, 'name': 'Major 3rd', 'song': 'Oh When the Saints', 'feel': 'Sunny bright skip'},
    {'semis': 5, 'name': 'Perfect 4th', 'song': 'Here Comes the Bride', 'feel': 'Strong heroic step-up'},
    {'semis': 7, 'name': 'Perfect 5th', 'song': 'Twinkle Twinkle / Star Wars', 'feel': 'Wide open soaring leap'},
    {'semis': 9, 'name': 'Major 6th', 'song': 'My Bonnie Lies Over the Ocean', 'feel': 'Warm nostalgic leap'},
    {'semis': 12, 'name': 'Octave', 'song': 'Somewhere Over the Rainbow', 'feel': 'Same note, one floor up'},
  ];

  static const List<Map<String, dynamic>> chordQualityLab = [
    {'id': 'major', 'name': 'Major Triad', 'semis': [0, 4, 7], 'feel': 'Bright, sunny & settled'},
    {'id': 'minor', 'name': 'Minor Triad', 'semis': [0, 3, 7], 'feel': 'Warm, cozy & reflective'},
    {'id': 'sus4', 'name': 'Suspended 4th (sus4)', 'semis': [0, 5, 7], 'feel': 'Floating & eager to resolve'},
    {'id': 'dom7', 'name': 'Dominant 7th (7)', 'semis': [0, 4, 7, 10], 'feel': 'Bluesy pull back home'},
    {'id': 'maj7', 'name': 'Major 7th (maj7)', 'semis': [0, 4, 7, 11], 'feel': 'Dreamy, lush pop ballad'},
  ];

  static const Map<String, Map<String, dynamic>> scales = {
    'major': {
      'name': 'Major Scale',
      'semitones': [0, 2, 4, 5, 7, 9, 11, 12],
      'formula': 'W – W – H – W – W – W – H',
      'mood': 'Bright & Happy',
    },
    'minor': {
      'name': 'Natural Minor Scale',
      'semitones': [0, 2, 3, 5, 7, 8, 10, 12],
      'formula': 'W – H – W – W – H – W – W',
      'mood': 'Dreamy & Moody',
    },
    'pentatonic': {
      'name': 'Major Pentatonic',
      'semitones': [0, 2, 4, 7, 9, 12],
      'formula': '5 joyful notes',
      'mood': 'Playful 5-Note Scale',
    },
  };

  static const List<String> worldScaleOrder = [
    'chinese_gong',
    'japanese_hirajoshi',
    'japanese_yo',
    'indian_bhairav',
    'indian_yaman',
    'arabic_hijaz',
    'spanish_flamenco',
    'blues_scale',
    'celtic_dorian',
  ];

  static const Map<String, Map<String, dynamic>> worldScales = {
    'chinese_gong': {
      'id': 'chinese_gong',
      'name': 'Chinese Gong Pentatonic (五声音阶)',
      'culture': 'China',
      'root_midi': 62,
      'semitones': [0, 2, 4, 7, 9, 12],
      'formula': 'Gong(1) – Shang(2) – Jue(3) – Zhi(5) – Yu(6)',
      'signature_inst': instrumentDizi,
      'color': Color(0xFFC84B4B),
      'story': 'A serene 5-note pentatonic scale with zero half-steps — open whole steps and smooth 3-semitone leaps create a flowing, peaceful garden mood.',
      'sample_melody': [62, 64, 66, 69, 71, 69, 66, 64, 62],
    },
    'japanese_hirajoshi': {
      'id': 'japanese_hirajoshi',
      'name': 'Japanese Hirajoshi (平調子)',
      'culture': 'Japan',
      'root_midi': 62,
      'semitones': [0, 2, 3, 7, 8, 12],
      'formula': 'W – H – Maj3 – H – Maj3',
      'signature_inst': instrumentFlute,
      'color': Color(0xFFB85D7A),
      'story': 'A haunting 5-note scale pairing delicate half-steps with wide open major-3rd leaps — evoking quiet autumn lanterns and misty mountain forests.',
      'sample_melody': [62, 64, 65, 69, 70, 69, 65, 64, 62],
    },
    'japanese_yo': {
      'id': 'japanese_yo',
      'name': 'Japanese Yo Folk Scale (陽音階)',
      'culture': 'Japan',
      'root_midi': 62,
      'semitones': [0, 2, 5, 7, 9, 12],
      'formula': 'W – Min3 – W – W – Min3',
      'signature_inst': instrumentFlute,
      'color': Color(0xFF5A9367),
      'story': 'A bright, joyful 5-note folk scale built from whole steps and minor-3rd leaps with zero half-steps — full of upbeat festival and adventure energy!',
      'sample_melody': [62, 64, 67, 69, 71, 74, 71, 69, 67, 62],
    },
    'indian_bhairav': {
      'id': 'indian_bhairav',
      'name': 'Indian Raga Bhairav (भैरव)',
      'culture': 'India',
      'root_midi': 60,
      'semitones': [0, 1, 4, 5, 7, 8, 11, 12],
      'formula': 'Sa – komal Re – Ga – Ma – Pa – komal Dha – Ni – Sa',
      'signature_inst': instrumentViolin,
      'color': Color(0xFFD97E4A),
      'story': 'A meditative morning scale featuring TWO dramatic 3-semitone augmented-2nd leaps (between degrees 2–3 and 6–7) that evoke a peaceful golden sunrise.',
      'sample_melody': [60, 61, 64, 65, 67, 68, 71, 72, 68, 67, 64, 61, 60],
    },
    'indian_yaman': {
      'id': 'indian_yaman',
      'name': 'Indian Raga Yaman (यमन)',
      'culture': 'India',
      'root_midi': 60,
      'semitones': [0, 2, 4, 6, 7, 9, 11, 12],
      'formula': 'Sa – Re – Ga – tivra Ma(#4) – Pa – Dha – Ni – Sa',
      'signature_inst': instrumentFlute,
      'color': Color(0xFFE3A845),
      'story': 'A serene evening scale sharing notes with Lydian mode — listen for the signature raised #4 degree that gives melodies a radiant, floating, starlit glow.',
      'sample_melody': [60, 62, 64, 66, 67, 69, 71, 72, 69, 66, 64, 60],
    },
    'arabic_hijaz': {
      'id': 'arabic_hijaz',
      'name': 'Middle Eastern Maqam Hijaz (حجاز)',
      'culture': 'Middle East',
      'root_midi': 62,
      'semitones': [0, 1, 4, 5, 7, 8, 10, 12],
      'formula': 'H – Aug2(3H) – H – W – H – W – W',
      'signature_inst': instrumentFlute,
      'color': Color(0xFF6D5B8F),
      'story': 'Listen for the iconic half-step followed by a dramatic 3-semitone leap between degrees 2 and 3, paired with a warm minor-7th upper phrase!',
      'sample_melody': [62, 63, 66, 67, 69, 67, 66, 63, 62],
    },
    'spanish_flamenco': {
      'id': 'spanish_flamenco',
      'name': 'Spanish Flamenco (Phrygian Dominant)',
      'culture': 'Spain',
      'root_midi': 52,
      'semitones': [0, 1, 4, 5, 7, 8, 10, 12],
      'formula': 'E – F – G# – A – B – C – D – E',
      'signature_inst': instrumentGuitar,
      'color': Color(0xFFC84B4B),
      'story': 'Fiery and rhythmic! Built with a spicy half-step right above the home note followed by an expressive 3-semitone leap — classic over alternating I and bII chords.',
      'sample_melody': [52, 53, 56, 57, 59, 60, 59, 57, 56, 53, 52],
    },
    'blues_scale': {
      'id': 'blues_scale',
      'name': 'Blues & Jazz Hexatonic Scale',
      'culture': 'African-American / Jazz',
      'root_midi': 60,
      'semitones': [0, 3, 5, 6, 7, 10, 12],
      'formula': '1 – b3 – 4 – b5(Blue Note!) – 5 – b7 – 8',
      'signature_inst': instrumentTrumpet,
      'color': Color(0xFF4E89AE),
      'story': 'A soulful 6-note hexatonic scale with a minor 3rd, flat 7th, and a crunchy chromatic passing note (b5) right between the 4th and 5th degrees!',
      'sample_melody': [60, 63, 65, 66, 67, 70, 72, 70, 67, 66, 65, 63, 60],
    },
    'celtic_dorian': {
      'id': 'celtic_dorian',
      'name': 'Celtic / Irish Dorian Mode',
      'culture': 'Ireland & Scotland',
      'root_midi': 62,
      'semitones': [0, 2, 3, 5, 7, 9, 10, 12],
      'formula': 'W – H – W – W – W – H – W (Bright 6th!)',
      'signature_inst': instrumentFlute,
      'color': Color(0xFF4A9894),
      'story': 'Spirited and dance-like! Sounds similar to natural minor, except its bright raised 6th degree adds a hopeful, sunlit bounce to lively folk dances.',
      'sample_melody': [62, 64, 65, 67, 69, 71, 72, 74, 71, 69, 67, 65, 62],
    },
  };

  static const Map<String, Map<String, dynamic>> pianoChords = {
    'C': {'name': 'C Major', 'symbol': 'C', 'quality': 'major', 'midis': [60, 64, 67], 'hint': 'C - E - G (all white keys!)'},
    'Dm': {'name': 'D Minor', 'symbol': 'Dm', 'quality': 'minor', 'midis': [62, 65, 69], 'hint': 'D - F - A (cozy minor triad)'},
    'Em': {'name': 'E Minor', 'symbol': 'Em', 'quality': 'minor', 'midis': [64, 67, 71], 'hint': 'E - G - B (all white keys!)'},
    'F': {'name': 'F Major', 'symbol': 'F', 'quality': 'major', 'midis': [65, 69, 72], 'hint': 'F - A - C (bright & strong)'},
    'G': {'name': 'G Major', 'symbol': 'G', 'quality': 'major', 'midis': [67, 71, 74], 'hint': 'G - B - D (wants to go home to C)'},
    'Am': {'name': 'A Minor', 'symbol': 'Am', 'quality': 'minor', 'midis': [69, 72, 76], 'hint': 'A - C - E (relative minor of C)'},
    'D': {'name': 'D Major', 'symbol': 'D', 'quality': 'major', 'midis': [62, 66, 69], 'hint': 'D - F# - A (one black key in the middle!)'},
    'E': {'name': 'E Major', 'symbol': 'E', 'quality': 'major', 'midis': [64, 68, 71], 'hint': 'E - G# - B (one black key in the middle!)'},
    'A': {'name': 'A Major', 'symbol': 'A', 'quality': 'major', 'midis': [69, 73, 76], 'hint': 'A - C# - E (bright pop chord)'},
    'G7': {'name': 'G7 (Pop Dominant)', 'symbol': 'G7', 'quality': 'major', 'midis': [67, 71, 74, 77], 'hint': 'G - B - D - F (classic pop pull back to C!)'},
    'Fmaj7': {'name': 'F Major 7', 'symbol': 'Fmaj7', 'quality': 'major', 'midis': [65, 69, 72, 76], 'hint': 'F - A - C - E (dreamy modern pop ballad chord!)'},
    'Am7': {'name': 'A Minor 7', 'symbol': 'Am7', 'quality': 'minor', 'midis': [69, 72, 76, 79], 'hint': 'A - C - E - G (all white keys — warm pop sound!)'},
    'Em7': {'name': 'E Minor 7', 'symbol': 'Em7', 'quality': 'minor', 'midis': [64, 67, 71, 74], 'hint': 'E - G - B - D (smooth modern pop minor 7th!)'},
    'Cadd9': {'name': 'C add 9', 'symbol': 'Cadd9', 'quality': 'major', 'midis': [60, 64, 67, 74], 'hint': 'C - E - G - D (sparkly acoustic pop color!)'},
    'Dsus4': {'name': 'D sus 4', 'symbol': 'Dsus4', 'quality': 'major', 'midis': [62, 67, 69], 'hint': 'D - G - A (floating suspense that resolves to D!)'},
    'G_inv': {'name': 'G/B (Smooth Inversion)', 'symbol': 'G/B', 'quality': 'major', 'midis': [59, 62, 67], 'hint': 'B - D - G! Just 1-finger move from C Major (C-E-G)!'},
    'F_inv': {'name': 'F/C (Smooth Inversion)', 'symbol': 'F/C', 'quality': 'major', 'midis': [60, 65, 69], 'hint': 'C - F - A! Keep your thumb on C for silky pop transitions!'},
  };

  static const List<int> guitarOpenMidi = [40, 45, 50, 55, 59, 64];
  static const List<String> guitarStringNames = ['E', 'A', 'D', 'G', 'B', 'e'];

  static const Map<String, Map<String, dynamic>> guitarChords = {
    'Em': {'name': 'E Minor', 'symbol': 'Em', 'quality': 'minor', 'frets': [0, 2, 2, 0, 0, 0], 'fingers': [0, 2, 3, 0, 0, 0], 'hint': 'Just 2 fingers on fret 2 — easiest beginner guitar chord!'},
    'C': {'name': 'C Major', 'symbol': 'C', 'quality': 'major', 'frets': [-1, 3, 2, 0, 1, 0], 'fingers': [0, 3, 2, 0, 1, 0], 'hint': 'Diagonal staircase across frets 1, 2, and 3 (skip low E).'},
    'G': {'name': 'G Major', 'symbol': 'G', 'quality': 'major', 'frets': [3, 2, 0, 0, 0, 3], 'fingers': [2, 1, 0, 0, 0, 3], 'hint': 'Big ringing 6-string chord with frets 3, 2, and high 3.'},
    'D': {'name': 'D Major', 'symbol': 'D', 'quality': 'major', 'frets': [-1, -1, 0, 2, 3, 2], 'fingers': [0, 0, 0, 1, 3, 2], 'hint': 'Little triangle on the top 3 strings (strum top 4 strings).'},
    'Am': {'name': 'A Minor', 'symbol': 'Am', 'quality': 'minor', 'frets': [-1, 0, 2, 2, 1, 0], 'fingers': [0, 0, 2, 3, 1, 0], 'hint': 'Warm minor shape on strings 2, 3, and 4 (skip low E).'},
    'E': {'name': 'E Major', 'symbol': 'E', 'quality': 'major', 'frets': [0, 2, 2, 1, 0, 0], 'fingers': [0, 2, 3, 1, 0, 0], 'hint': 'Same as Em, just add your index finger on G string fret 1!'},
    'A': {'name': 'A Major', 'symbol': 'A', 'quality': 'major', 'frets': [-1, 0, 2, 2, 2, 0], 'fingers': [0, 0, 1, 2, 3, 0], 'hint': 'Three fingers lined up together on fret 2.'},
    'Dm': {'name': 'D Minor', 'symbol': 'Dm', 'quality': 'minor', 'frets': [-1, -1, 0, 2, 3, 1], 'fingers': [0, 0, 0, 2, 3, 1], 'hint': 'Strum the top 4 strings for a gentle minor sound.'},
    'F': {'name': 'F Major (Easy)', 'symbol': 'F', 'quality': 'major', 'frets': [-1, -1, 3, 2, 1, 1], 'fingers': [0, 0, 3, 2, 1, 1], 'hint': 'Learner-friendly 4-string F shape — no full barre needed yet!'},
    'Fmaj7': {'name': 'F Major 7 (Pop)', 'symbol': 'Fmaj7', 'quality': 'major', 'frets': [-1, -1, 3, 2, 1, 0], 'fingers': [0, 0, 3, 2, 1, 0], 'hint': 'Easier than F Major — leave the high e string open for a dreamy pop ring!'},
    'Cadd9': {'name': 'C add 9 (Pop)', 'symbol': 'Cadd9', 'quality': 'major', 'frets': [-1, 3, 2, 0, 3, 3], 'fingers': [0, 2, 1, 0, 3, 4], 'hint': 'Move just your top 2 fingers down from G Major — the #1 acoustic pop trick!'},
    'Em7': {'name': 'E Minor 7 (Pop)', 'symbol': 'Em7', 'quality': 'minor', 'frets': [0, 2, 2, 0, 3, 3], 'fingers': [0, 1, 2, 0, 3, 4], 'hint': 'Keep fingers 3 & 4 anchored on fret 3 — switches effortlessly with G & Cadd9!'},
    'Am7': {'name': 'A Minor 7', 'symbol': 'Am7', 'quality': 'minor', 'frets': [-1, 0, 2, 0, 1, 0], 'fingers': [0, 0, 2, 0, 1, 0], 'hint': 'Just 2 fingers! Lift finger 3 off Am for a warm pop ballad vibe!'},
    'G7': {'name': 'G7 (Pop Dominant)', 'symbol': 'G7', 'quality': 'major', 'frets': [3, 2, 0, 0, 0, 1], 'fingers': [3, 2, 0, 0, 0, 1], 'hint': 'Wide stretch from low G (3) to high F (1) — loves resolving to C!'},
    'Dsus4': {'name': 'D sus 4 (Pop)', 'symbol': 'Dsus4', 'quality': 'major', 'frets': [-1, -1, 0, 2, 3, 3], 'fingers': [0, 0, 0, 1, 3, 4], 'hint': 'Add your pinky on high e fret 3 to D Major for instant pop sparkle!'},
    'Bb': {'name': 'Bb Major', 'symbol': 'Bb', 'quality': 'major', 'frets': [-1, 1, 3, 3, 3, 1], 'fingers': [0, 1, 2, 3, 4, 1], 'hint': 'A-shape barre at fret 1 (skip low E) — essential for Key of F & Bb songs!'},
    'Bbm': {'name': 'Bb Minor', 'symbol': 'Bbm', 'quality': 'minor', 'frets': [-1, 1, 3, 3, 2, 1], 'fingers': [0, 1, 3, 4, 2, 1], 'hint': 'Am-shape barre at fret 1 (skip low E) — rich cinematic minor chord!'},
    'Bm': {'name': 'B Minor', 'symbol': 'Bm', 'quality': 'minor', 'frets': [-1, 2, 4, 4, 3, 2], 'fingers': [0, 1, 3, 4, 2, 1], 'hint': 'Am-shape barre at fret 2 (skip low E) — classic Key of D & G minor chord!'},
    'F#m': {'name': 'F# Minor', 'symbol': 'F#m', 'quality': 'minor', 'frets': [2, 4, 4, 2, 2, 2], 'fingers': [1, 3, 4, 1, 1, 1], 'hint': 'Em-shape barre at fret 2 across all 6 strings — lush Key of D & A minor!'},
    'Cmaj7': {'name': 'C Major 7', 'symbol': 'Cmaj7', 'quality': 'major', 'frets': [-1, 3, 2, 0, 0, 0], 'fingers': [0, 3, 2, 0, 0, 0], 'hint': 'Just 2 fingers! Lift finger 1 off C Major so the open B string shimmers!'},
    'Gadd9': {'name': 'G add 9', 'symbol': 'Gadd9', 'quality': 'major', 'frets': [3, 2, 0, 2, 0, 3], 'fingers': [3, 1, 0, 2, 0, 4], 'hint': 'Add G-string fret 2 (A) to G Major for a sparkling acoustic pop ring!'},
    'D7': {'name': 'D7 (Dominant 7)', 'symbol': 'D7', 'quality': 'major', 'frets': [-1, -1, 0, 2, 1, 2], 'fingers': [0, 0, 0, 2, 1, 3], 'hint': 'Reverse triangle on the top 3 strings — loves resolving home to G Major!'},
    'Bm7': {'name': 'B Minor 7', 'symbol': 'Bm7', 'quality': 'minor', 'frets': [-1, 2, 0, 2, 0, 2], 'fingers': [0, 1, 0, 2, 0, 3], 'hint': 'Breezy 3-finger open-position Bm7 across fret 2 (skip low E) — no barre needed!'},
  };

  static const List<int> ukuleleOpenMidi = [67, 60, 64, 69];
  static const List<String> ukuleleStringNames = ['G', 'C', 'E', 'A'];

  static const Map<String, Map<String, dynamic>> ukuleleChords = {
    'C': {'name': 'C Major', 'symbol': 'C', 'quality': 'major', 'frets': [0, 0, 0, 3], 'fingers': [0, 0, 0, 3], 'hint': 'Just 1 finger on fret 3 of the A string — easiest ukulele chord!'},
    'Am': {'name': 'A Minor', 'symbol': 'Am', 'quality': 'minor', 'frets': [2, 0, 0, 0], 'fingers': [2, 0, 0, 0], 'hint': 'Just 1 finger on fret 2 of the top G string!'},
    'F': {'name': 'F Major', 'symbol': 'F', 'quality': 'major', 'frets': [2, 0, 1, 0], 'fingers': [2, 0, 1, 0], 'hint': 'Start with Am (G fret 2) and add finger 1 on E-string fret 1!'},
    'G': {'name': 'G Major', 'symbol': 'G', 'quality': 'major', 'frets': [0, 2, 3, 2], 'fingers': [0, 1, 3, 2], 'hint': 'Cute triangle across C, E, and A strings (G string stays open)!'},
    'G7': {'name': 'G7 Chord', 'symbol': 'G7', 'quality': 'major', 'frets': [0, 2, 1, 2], 'fingers': [0, 2, 1, 3], 'hint': 'Pointy reverse triangle — wants to jump right back to C!'},
    'Dm': {'name': 'D Minor', 'symbol': 'Dm', 'quality': 'minor', 'frets': [2, 2, 1, 0], 'fingers': [2, 3, 1, 0], 'hint': 'Start from F and tuck finger 3 onto C-string fret 2!'},
    'Em': {'name': 'E Minor', 'symbol': 'Em', 'quality': 'minor', 'frets': [0, 4, 3, 2], 'fingers': [0, 3, 2, 1], 'hint': 'Diagonal staircase stepping down frets 2, 3, and 4!'},
    'A': {'name': 'A Major', 'symbol': 'A', 'quality': 'major', 'frets': [2, 1, 0, 0], 'fingers': [2, 1, 0, 0], 'hint': 'Two easy fingers on G fret 2 and C fret 1!'},
    'D': {'name': 'D Major', 'symbol': 'D', 'quality': 'major', 'frets': [2, 2, 2, 0], 'fingers': [1, 2, 3, 0], 'hint': 'Three fingers lined up together on fret 2 (leave A string open)!'},
    'Am7': {'name': 'A Minor 7 (All Open!)', 'symbol': 'Am7', 'quality': 'minor', 'frets': [0, 0, 0, 0], 'fingers': [0, 0, 0, 0], 'hint': 'Zero fingers! Strum all 4 open ukulele strings for an instant pop Am7!'},
    'Em7': {'name': 'E Minor 7 (Easy Pop)', 'symbol': 'Em7', 'quality': 'minor', 'frets': [0, 2, 0, 2], 'fingers': [0, 1, 0, 2], 'hint': 'Just 2 fingers on fret 2 (C & A strings) — way easier than Em!'},
    'Fmaj7': {'name': 'F Major 7 (Dreamy)', 'symbol': 'Fmaj7', 'quality': 'major', 'frets': [2, 4, 1, 3], 'fingers': [2, 4, 1, 3], 'hint': 'Lush, dreamy pop ballad chord!'},
    'Cadd9': {'name': 'C add 9 (Sparkle)', 'symbol': 'Cadd9', 'quality': 'major', 'frets': [0, 2, 0, 3], 'fingers': [0, 1, 0, 3], 'hint': 'Start on C (A fret 3) and add finger 1 on C-string fret 2!'},
    'Dsus4': {'name': 'D sus 4', 'symbol': 'Dsus4', 'quality': 'major', 'frets': [2, 2, 3, 0], 'fingers': [1, 2, 3, 0], 'hint': 'Bright floating acoustic pop suspense!'},
    'E': {'name': 'E Major', 'symbol': 'E', 'quality': 'major', 'frets': [4, 4, 4, 2], 'fingers': [2, 3, 4, 1], 'hint': 'Classic 4-4-4-2 shape: index on A-string fret 2, three fingers stacked on fret 4!'},
    'Bb': {'name': 'Bb Major', 'symbol': 'Bb', 'quality': 'major', 'frets': [3, 2, 1, 1], 'fingers': [3, 2, 1, 1], 'hint': 'Mini-barre fret 1 across E & A strings, then step up C-2 and G-3!'},
    'Bbm': {'name': 'Bb Minor', 'symbol': 'Bbm', 'quality': 'minor', 'frets': [3, 1, 1, 1], 'fingers': [3, 1, 1, 1], 'hint': 'Barre fret 1 across the top 3 strings and add ring finger on G-string fret 3!'},
    'Bm': {'name': 'B Minor', 'symbol': 'Bm', 'quality': 'minor', 'frets': [4, 2, 2, 2], 'fingers': [3, 1, 1, 1], 'hint': 'Slide Bbm up one fret: barre fret 2 across C-E-A and add G-string fret 4!'},
    'F#m': {'name': 'F# Minor', 'symbol': 'F#m', 'quality': 'minor', 'frets': [2, 1, 2, 0], 'fingers': [2, 1, 3, 0], 'hint': 'Start with A Major (2-1-0-0) and tuck finger 3 onto E-string fret 2!'},
    'Cmaj7': {'name': 'C Major 7', 'symbol': 'Cmaj7', 'quality': 'major', 'frets': [0, 0, 0, 2], 'fingers': [0, 0, 0, 2], 'hint': 'Just 1 finger on A-string fret 2 (one fret down from C Major) for a dreamy shimmer!'},
    'Gadd9': {'name': 'G add 9', 'symbol': 'Gadd9', 'quality': 'major', 'frets': [4, 2, 3, 0], 'fingers': [3, 1, 2, 0], 'hint': 'Press C-2, E-3, G-4 and let the open A string ring bright as the sparkling 9th!'},
    'D7': {'name': 'D7 (Dominant 7)', 'symbol': 'D7', 'quality': 'major', 'frets': [2, 2, 2, 3], 'fingers': [1, 1, 1, 2], 'hint': 'Barre fret 2 with finger 1 and add finger 2 on A-string fret 3 — loves resolving home to G!'},
    'Bm7': {'name': 'B Minor 7', 'symbol': 'Bm7', 'quality': 'minor', 'frets': [2, 2, 2, 2], 'fingers': [1, 1, 1, 1], 'hint': 'Easy 1-finger barre across all 4 strings at fret 2 for a silky modern pop Bm7!'},
  };

  static const Map<String, Map<String, dynamic>> chordProgressions = {
    'pop_classic': {
      'id': 'pop_classic',
      'name': 'Pop 4-Chord Classic (I – V – vi – IV)',
      'chords': ['C', 'G', 'Am', 'F'],
      'tip_piano': 'Watch how C and Am share C & E! Smooth small hand moves!',
      'tip_guitar': 'Keep your index finger hovering near B-string fret 1 for C, Am, and F!',
      'tip_ukulele': 'Am -> F only adds 1 finger! This 4-chord combo plays hundreds of songs!',
    },
    'campfire': {
      'id': 'campfire',
      'name': 'Campfire Folk Groove (G – D – Em – C)',
      'chords': ['G', 'D', 'Em', 'C'],
      'tip_piano': 'G and Em share G & B — move just one finger between them!',
      'tip_guitar': 'Move cleanly from G -> D -> Em -> C; try keeping a steady strum!',
      'tip_ukulele': 'End on easy 1-finger C Major — keep your strumming hand breezy!',
    },
    'two_chord_jam': {
      'id': 'two_chord_jam',
      'name': 'Easy Switch Jam (C – Am – F – C)',
      'chords': ['C', 'Am', 'F', 'C'],
      'tip_piano': 'All white keys! Great for building chord memory fast.',
      'tip_guitar': 'Focus on smooth finger landings between C, Am, and F!',
      'tip_ukulele': 'Super beginner-friendly! Only 1 or 2 fingers per chord!',
    },
    'minor_story': {
      'id': 'minor_story',
      'name': 'Cozy Minor Story (Am – Dm – Em – Am)',
      'chords': ['Am', 'Dm', 'Em', 'Am'],
      'tip_piano': 'Every chord here is a natural minor white-key triad!',
      'tip_guitar': 'Notice how Am and Dm move your triangle one string thinner!',
      'tip_ukulele': 'Keep finger 2 anchored on G-string fret 2 when moving Am -> Dm!',
    },
    'rock_power': {
      'id': 'rock_power',
      'name': 'Sunny Rock Combo (A – D – G – C)',
      'chords': ['A', 'D', 'G', 'C'],
      'tip_piano': 'Bright upbeat major chords!',
      'tip_guitar': 'Classic strumming combo — keep your wrist relaxed!',
      'tip_ukulele': 'Cheerful island rhythm — keep all 4 strings ringing bright!',
    },
  };

  static const Map<String, Map<String, dynamic>> popGrooves = {
    'island_strum': {
      'id': 'island_strum',
      'name': 'Island Pop Strum (D – D U – U D U)',
      'slots': ['D', '', 'D', 'U', '', 'U', 'D', 'U'],
      'piano_slots': ['B', '', 'C', 'C', '', 'C', 'B', 'C'],
      'beat_hits': [0.0, 1.0, 1.5, 2.5, 3.0, 3.5],
      'tip': 'The #1 acoustic pop strum! Keep your wrist swinging down-up steadily and skip beat 3!',
    },
    'pop_four': {
      'id': 'pop_four',
      'name': 'Modern Pop Pulse (1 – 2 – 3 – 4 &)',
      'slots': ['D', '', 'D', '', 'D', '', 'D', 'U'],
      'piano_slots': ['B', '', 'C', '', 'B', '', 'C', 'C'],
      'beat_hits': [0.0, 1.0, 2.0, 3.0, 3.5],
      'tip': 'Strong quarter-note pop pulse with an upbeat lift right on 4-and!',
    },
    'ballad_pulse': {
      'id': 'ballad_pulse',
      'name': 'Pop Ballad Groove (1 – 2 – 3 – 4)',
      'slots': ['D', '', 'D', '', 'D', '', 'D', ''],
      'piano_slots': ['B', '', 'C', '', 'C', '', 'C', ''],
      'beat_hits': [0.0, 1.0, 2.0, 3.0],
      'tip': 'Warm, steady pop ballad chords — let each chord ring smoothly!',
    },
    'upbeat_bounce': {
      'id': 'upbeat_bounce',
      'name': 'Upbeat Pop Bounce (1 – 2 & 3 – 4 &)',
      'slots': ['D', '', 'D', 'U', 'D', '', 'D', 'U'],
      'piano_slots': ['B', '', 'C', 'C', 'B', '', 'C', 'C'],
      'beat_hits': [0.0, 1.0, 1.5, 2.0, 3.0, 3.5],
      'tip': 'Energetic synth-pop & rock groove — emphasize beats 2 and 4!',
    },
  };

  static const List<Map<String, dynamic>> popKeys = [
    {'name': 'C', 'semis': 0, 'label': 'Key of C (Original Easy)'},
    {'name': 'D', 'semis': 2, 'label': 'Key of D (+2 / Capo 2)'},
    {'name': 'Eb', 'semis': 3, 'label': 'Key of Eb (+3 / Capo 3)'},
    {'name': 'F', 'semis': 5, 'label': 'Key of F (+5 / Capo 5)'},
    {'name': 'G', 'semis': 7, 'label': 'Key of G (Guitar Favorite)'},
    {'name': 'A', 'semis': 9, 'label': 'Key of A (+2 from G)'},
    {'name': 'Bb', 'semis': 10, 'label': 'Key of Bb (Capo 3 w/ G)'},
  ];

  static const Map<String, Map<String, dynamic>> bowedTunings = {
    instrumentViolin: {
      'open_midis': [55, 62, 69, 76],
      'string_names': ['G', 'D', 'A', 'E'],
      'clef': 'treble',
      'label': 'Violin (G3 – D4 – A4 – E5)',
      'tapes': [2, 4, 5, 7],
    },
    instrumentCello: {
      'open_midis': [36, 43, 50, 57],
      'string_names': ['C', 'G', 'D', 'A'],
      'clef': 'bass',
      'label': 'Cello (C2 – G2 – D3 – A3)',
      'tapes': [2, 3, 4, 5],
    },
  };

  static const Map<String, Map<String, dynamic>> vocalRanges = {
    'soprano': {'id': 'soprano', 'name': 'High / Soprano', 'label': 'C4 – C5', 'min_midi': 60, 'max_midi': 72, 'home_midi': 60},
    'alto': {'id': 'alto', 'name': 'Mid / Alto', 'label': 'G3 – G4', 'min_midi': 55, 'max_midi': 67, 'home_midi': 55},
    'low': {'id': 'low', 'name': 'Low / Tenor-Bass', 'label': 'C3 – C4', 'min_midi': 48, 'max_midi': 60, 'home_midi': 48},
  };

  static const List<String> vocalVoiceTypeOrder = [
    'bass', 'baritone', 'tenor', 'alto', 'mezzo', 'soprano',
  ];

  static const Map<String, Map<String, dynamic>> vocalVoiceTypes = {
    'bass': {
      'id': 'bass',
      'name': 'Bass',
      'typical_low': 40,
      'typical_high': 64,
      'home_midi': 48,
      'bucket_id': 'low',
      'desc': 'Rich, deep low voice (typical E2–E4)',
    },
    'baritone': {
      'id': 'baritone',
      'name': 'Baritone',
      'typical_low': 43,
      'typical_high': 65,
      'home_midi': 50,
      'bucket_id': 'low',
      'desc': 'Warm, resonant mid-low voice (typical G2–F4)',
    },
    'tenor': {
      'id': 'tenor',
      'name': 'Tenor',
      'typical_low': 48,
      'typical_high': 69,
      'home_midi': 55,
      'bucket_id': 'low',
      'desc': 'Bright, expressive upper-low voice (typical C3–A4)',
    },
    'alto': {
      'id': 'alto',
      'name': 'Alto',
      'typical_low': 53,
      'typical_high': 77,
      'home_midi': 60,
      'bucket_id': 'alto',
      'desc': 'Warm, velvety mid-high voice (typical F3–F5)',
    },
    'mezzo': {
      'id': 'mezzo',
      'name': 'Mezzo-Soprano',
      'typical_low': 57,
      'typical_high': 81,
      'home_midi': 62,
      'bucket_id': 'alto',
      'desc': 'Rich, flexible mid-upper voice (typical A3–A5)',
    },
    'soprano': {
      'id': 'soprano',
      'name': 'Soprano',
      'typical_low': 60,
      'typical_high': 84,
      'home_midi': 64,
      'bucket_id': 'soprano',
      'desc': 'Clear, soaring high voice (typical C4–C6)',
    },
  };

  static const List<Map<String, dynamic>> karaokeSongs = [
    {
      'id': 'twinkle',
      'title': 'Twinkle, Twinkle, Little Star',
      'artist': 'Traditional',
      'bpm': 96,
      'tonic_semi': 0,
      'notes': [
        {'semi': 0, 'beats': 1.0, 'lyric': 'Twin-'},
        {'semi': 0, 'beats': 1.0, 'lyric': 'kle'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'twin-'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'kle'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'lit-'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'tle'},
        {'semi': 7, 'beats': 2.0, 'lyric': 'star,'},
        {'semi': 5, 'beats': 1.0, 'lyric': 'how'},
        {'semi': 5, 'beats': 1.0, 'lyric': 'I'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'won-'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'der'},
        {'semi': 2, 'beats': 1.0, 'lyric': 'what'},
        {'semi': 2, 'beats': 1.0, 'lyric': 'you'},
        {'semi': 0, 'beats': 2.0, 'lyric': 'are!'},
      ],
    },
    {
      'id': 'ode_to_joy',
      'title': 'Ode to Joy (Sing-Along)',
      'artist': 'Beethoven',
      'bpm': 100,
      'tonic_semi': 0,
      'notes': [
        {'semi': 4, 'beats': 1.0, 'lyric': 'Joy-'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'ful,'},
        {'semi': 5, 'beats': 1.0, 'lyric': 'joy-'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'ful'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'we'},
        {'semi': 5, 'beats': 1.0, 'lyric': 'sing'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'to-'},
        {'semi': 2, 'beats': 1.0, 'lyric': 'day,'},
        {'semi': 0, 'beats': 1.0, 'lyric': 'mu-'},
        {'semi': 0, 'beats': 1.0, 'lyric': 'sic'},
        {'semi': 2, 'beats': 1.0, 'lyric': 'lights'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'our'},
        {'semi': 4, 'beats': 1.5, 'lyric': 'hap-'},
        {'semi': 2, 'beats': 0.5, 'lyric': 'py'},
        {'semi': 2, 'beats': 2.0, 'lyric': 'way!'},
      ],
    },
    {
      'id': 'row_boat',
      'title': 'Row, Row, Row Your Boat',
      'artist': 'Traditional',
      'bpm': 92,
      'tonic_semi': 0,
      'notes': [
        {'semi': 0, 'beats': 1.5, 'lyric': 'Row,'},
        {'semi': 0, 'beats': 1.5, 'lyric': 'row,'},
        {'semi': 0, 'beats': 1.0, 'lyric': 'row'},
        {'semi': 2, 'beats': 0.5, 'lyric': 'your'},
        {'semi': 4, 'beats': 1.5, 'lyric': 'boat,'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'gent-'},
        {'semi': 2, 'beats': 0.5, 'lyric': 'ly'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'down'},
        {'semi': 5, 'beats': 0.5, 'lyric': 'the'},
        {'semi': 7, 'beats': 2.0, 'lyric': 'stream!'},
      ],
    },
    {
      'id': 'happy_birthday',
      'title': 'Happy Birthday Warm-Up',
      'artist': 'Traditional',
      'bpm': 90,
      'tonic_semi': 5,
      'notes': [
        {'semi': 0, 'beats': 0.75, 'lyric': 'Hap-'},
        {'semi': 0, 'beats': 0.75, 'lyric': 'py'},
        {'semi': 2, 'beats': 1.5, 'lyric': 'birth-'},
        {'semi': 0, 'beats': 1.5, 'lyric': 'day'},
        {'semi': 5, 'beats': 1.5, 'lyric': 'to'},
        {'semi': 4, 'beats': 2.5, 'lyric': 'you!'},
        {'semi': 0, 'beats': 0.75, 'lyric': 'Hap-'},
        {'semi': 0, 'beats': 0.75, 'lyric': 'py'},
        {'semi': 2, 'beats': 1.5, 'lyric': 'birth-'},
        {'semi': 0, 'beats': 1.5, 'lyric': 'day'},
        {'semi': 7, 'beats': 1.5, 'lyric': 'to'},
        {'semi': 5, 'beats': 2.5, 'lyric': 'you!'},
      ],
    },
    {
      'id': 'amazing_grace',
      'title': 'Amazing Grace',
      'artist': 'Traditional (3/4 Soulful)',
      'bpm': 74,
      'tonic_semi': 5,
      'notes': [
        {'semi': 0, 'beats': 1.0, 'lyric': 'A-'},
        {'semi': 5, 'beats': 2.0, 'lyric': 'maz-'},
        {'semi': 9, 'beats': 0.5, 'lyric': 'ing'},
        {'semi': 5, 'beats': 0.5, 'lyric': '~'},
        {'semi': 9, 'beats': 2.0, 'lyric': 'grace,'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'how'},
        {'semi': 5, 'beats': 2.0, 'lyric': 'sweet'},
        {'semi': 2, 'beats': 1.0, 'lyric': 'the'},
        {'semi': 0, 'beats': 2.0, 'lyric': 'sound,'},
        {'semi': 0, 'beats': 1.0, 'lyric': 'that'},
        {'semi': 5, 'beats': 2.0, 'lyric': 'saved'},
        {'semi': 9, 'beats': 0.5, 'lyric': 'a'},
        {'semi': 5, 'beats': 0.5, 'lyric': '~'},
        {'semi': 9, 'beats': 2.0, 'lyric': 'soul'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'like'},
        {'semi': 12, 'beats': 3.0, 'lyric': 'me!'},
      ],
    },
    {
      'id': 'happy_celebration',
      'title': 'Happy Celebration Song',
      'artist': 'Mulingo Original (Octave Leap!)',
      'bpm': 106,
      'tonic_semi': 0,
      'notes': [
        {'semi': 0, 'beats': 1.0, 'lyric': 'Raise'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'your'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'voice'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'and'},
        {'semi': 9, 'beats': 1.5, 'lyric': 'sing'},
        {'semi': 7, 'beats': 0.5, 'lyric': 'out'},
        {'semi': 4, 'beats': 2.0, 'lyric': 'bright!'},
        {'semi': 0, 'beats': 1.0, 'lyric': 'Jump'},
        {'semi': 12, 'beats': 2.0, 'lyric': 'up'},
        {'semi': 11, 'beats': 1.0, 'lyric': 'high'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'in-'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'to'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'the'},
        {'semi': 12, 'beats': 2.0, 'lyric': 'light!'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'Cel-'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'e-'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'brate'},
        {'semi': 2, 'beats': 1.0, 'lyric': 'to-'},
        {'semi': 0, 'beats': 2.0, 'lyric': 'day!'},
      ],
    },
    {
      'id': 'sakura_vocal',
      'title': 'Sakura, Sakura (Vocal)',
      'artist': 'Traditional Japanese',
      'bpm': 80,
      'tonic_semi': 4,
      'notes': [
        {'semi': 9, 'beats': 1.0, 'lyric': 'Sa-'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'ku-'},
        {'semi': 11, 'beats': 2.0, 'lyric': 'ra,'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'sa-'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'ku-'},
        {'semi': 11, 'beats': 2.0, 'lyric': 'ra,'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'ya-'},
        {'semi': 11, 'beats': 1.0, 'lyric': 'yo-'},
        {'semi': 12, 'beats': 1.0, 'lyric': 'i'},
        {'semi': 11, 'beats': 1.0, 'lyric': 'no'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'so-'},
        {'semi': 11, 'beats': 0.5, 'lyric': 'ra'},
        {'semi': 9, 'beats': 0.5, 'lyric': '~'},
        {'semi': 5, 'beats': 2.0, 'lyric': 'wa,'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'mi-'},
        {'semi': 0, 'beats': 1.0, 'lyric': 'wa-'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'ta-'},
        {'semi': 5, 'beats': 1.0, 'lyric': 'su'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'ka-'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'gi-'},
        {'semi': 0, 'beats': 2.0, 'lyric': 'ri!'},
      ],
    },
    {
      'id': 'starlight_chorus',
      'title': 'Starlight Pop Chorus',
      'artist': 'Mulingo Pop Studio',
      'bpm': 110,
      'tonic_semi': 0,
      'notes': [
        {'semi': 4, 'beats': 0.5, 'lyric': "We're"},
        {'semi': 7, 'beats': 1.0, 'lyric': 'chas-'},
        {'semi': 7, 'beats': 0.5, 'lyric': 'ing'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'star-'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'light'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'through'},
        {'semi': 2, 'beats': 1.0, 'lyric': 'the'},
        {'semi': 4, 'beats': 2.0, 'lyric': 'sky,'},
        {'semi': 4, 'beats': 0.5, 'lyric': 'turn'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'up'},
        {'semi': 7, 'beats': 0.5, 'lyric': 'the'},
        {'semi': 12, 'beats': 1.5, 'lyric': 'mu-'},
        {'semi': 11, 'beats': 0.5, 'lyric': 'sic,'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'watch'},
        {'semi': 7, 'beats': 1.0, 'lyric': 'us'},
        {'semi': 7, 'beats': 2.0, 'lyric': 'fly!'},
        {'semi': 9, 'beats': 1.0, 'lyric': 'Ev-'},
        {'semi': 9, 'beats': 0.5, 'lyric': 'ry'},
        {'semi': 7, 'beats': 0.5, 'lyric': 'note'},
        {'semi': 5, 'beats': 1.0, 'lyric': 'we'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'sing'},
        {'semi': 2, 'beats': 1.0, 'lyric': 'shines'},
        {'semi': 4, 'beats': 1.0, 'lyric': 'so'},
        {'semi': 0, 'beats': 2.0, 'lyric': 'bright!'},
      ],
    },
  ];

  // --- Pure Pitch & Naming Helpers ---
  static int posMod(int v, int m) => ((v % m) + m) % m;

  static double fposMod(double v, double m) {
    final r = v % m;
    return r < 0 ? r + m : r;
  }

  static double midiToFreq(num midi) =>
      440.0 * math.pow(2.0, (midi.toDouble() - 69.0) / 12.0);

  static double freqToMidiFloat(double freq) {
    if (freq <= 0.0) return -1.0;
    return 69.0 + 12.0 * (math.log(freq / 440.0) / math.ln2);
  }

  static String midiToNoteName(int midi, {bool preferFlats = false}) =>
      (preferFlats ? flatNoteNames : noteNames)[posMod(midi, 12)];

  static String midiToFullName(int midi, {bool preferFlats = false}) {
    final pc = posMod(midi, 12);
    final octave = (midi / 12.0).floor() - 1;
    final names = preferFlats ? flatNoteNames : noteNames;
    return '${names[pc]}$octave';
  }

  static String midiToSolfege(int midi) => solfegeNames[posMod(midi, 12)];

  static String midiToMovableSolfege(int midi, int tonicMidi) =>
      solfegeNames[posMod(midi - tonicMidi, 12)];

  static Color midiToColor(int midi) => noteColors[posMod(midi, 12)];

  static bool isBlackKey(int midi) => pitchClassIsSharp[posMod(midi, 12)];

  static Map<String, dynamic> freqToNoteInfo(double freq) {
    if (freq <= 0.0) {
      return {
        'valid': false,
        'frequency': 0.0,
        'midi_float': -1.0,
        'midi_nearest': -1,
        'note_name': '',
        'full_name': '',
        'solfege': '',
        'cents': 0.0,
      };
    }
    final midiF = freqToMidiFloat(freq);
    final nearest = midiF.round();
    final cents = (midiF - nearest) * 100.0;
    return {
      'valid': true,
      'frequency': freq,
      'midi_float': midiF,
      'midi_nearest': nearest,
      'note_name': midiToNoteName(nearest),
      'full_name': midiToFullName(nearest),
      'solfege': midiToSolfege(nearest),
      'cents': cents,
    };
  }

  static Map<String, dynamic> midiToStaffStep(int midi, [String clef = 'treble']) {
    final pc = posMod(midi, 12);
    final octave = (midi / 12.0).floor() - 1;
    final diatonicIndex = octave * 7 + pitchClassToDiatonic[pc];
    final bottomLineIndex = clef == 'bass' ? (2 * 7 + 4) : (4 * 7 + 2);
    return {
      'step': diatonicIndex - bottomLineIndex,
      'accidental': pitchClassIsSharp[pc] ? '#' : '',
    };
  }

  static Map<String, dynamic> getKeySignatureInfo(String keySig) {
    final norm = keySig.trim().replaceAll('♯', '#').replaceAll('♭', 'b');
    if (norm.isEmpty) return keySignatures['C']!;
    return keySignatures[norm] ?? keySignatures['C']!;
  }

  static List<Map<String, dynamic>> getKeySignatureSteps(
      String clef, String keySig) {
    final out = <Map<String, dynamic>>[];
    final ks = getKeySignatureInfo(keySig);
    final count = ks['count'] as int? ?? 0;
    if (count <= 0) return out;
    final ksType = ks['type'] as String? ?? 'none';
    final letters = (ks['letters'] as List?)?.cast<String>() ?? const <String>[];
    final isBass = clef == 'bass';
    final accGlyph = ksType == 'sharp' ? '#' : 'b';
    final stepTable = (ksType == 'sharp' && isBass)
        ? keySigSharpStepsBass
        : ksType == 'sharp'
            ? keySigSharpStepsTreble
            : isBass
                ? keySigFlatStepsBass
                : keySigFlatStepsTreble;
    final n = math.min(count, stepTable.length);
    for (int i = 0; i < n; i++) {
      out.add({
        'step': stepTable[i],
        'type': accGlyph,
        'letter': i < letters.length ? letters[i] : '',
      });
    }
    return out;
  }

  static Map<String, dynamic> midiToStaffStepInKey(
    int midi, {
    String clef = 'treble',
    String keySig = 'C',
    bool preferFlats = false,
  }) {
    final ks = getKeySignatureInfo(keySig);
    final ksType = ks['type'] as String? ?? 'none';
    final ksAcc = (ks['accidentals'] as Map?)?.cast<String, int>() ??
        const <String, int>{};
    final pc = posMod(midi, 12);
    final baseOctave = (midi / 12.0).floor() - 1;
    final bottomLineIndex = clef == 'bass' ? (2 * 7 + 4) : (4 * 7 + 2);

    int chosenDiatonic = -1;
    int chosenOctave = baseOctave;
    String accidental = '';
    int soundAlter = 0;

    for (int d = 0; d < 7; d++) {
      final letterD = diatonicLetters[d];
      final sigAlt = ksAcc[letterD] ?? 0;
      final rawPc = diatonicNaturalPc[d] + sigAlt;
      if (posMod(rawPc, 12) == pc) {
        chosenDiatonic = d;
        chosenOctave = baseOctave;
        if (rawPc < 0) {
          chosenOctave += 1;
        } else if (rawPc >= 12) {
          chosenOctave -= 1;
        }
        accidental = '';
        soundAlter = sigAlt;
        break;
      }
    }

    if (chosenDiatonic < 0) {
      for (int d2 = 0; d2 < 7; d2++) {
        if (diatonicNaturalPc[d2] == pc) {
          chosenDiatonic = d2;
          chosenOctave = baseOctave;
          accidental = 'n';
          soundAlter = 0;
          break;
        }
      }
    }

    if (chosenDiatonic < 0) {
      final useFlats = preferFlats || ksType == 'flat';
      if (useFlats) {
        chosenDiatonic = pitchClassToDiatonicFlat[pc];
        chosenOctave = baseOctave;
        accidental = 'b';
        soundAlter = -1;
      } else {
        chosenDiatonic = pitchClassToDiatonic[pc];
        chosenOctave = baseOctave;
        accidental = '#';
        soundAlter = 1;
      }
    }

    final letter = diatonicLetters[chosenDiatonic];
    final diatonicIndex = chosenOctave * 7 + chosenDiatonic;
    final suffix = soundAlter > 0 ? '#' : (soundAlter < 0 ? 'b' : '');
    return {
      'step': diatonicIndex - bottomLineIndex,
      'accidental': accidental,
      'letter': letter,
      'display_name': '$letter$suffix$chosenOctave',
      'diatonic': chosenDiatonic,
    };
  }

  static const Map<String, int> _noteNameToPc = {
    'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4,
    'F': 5, 'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8, 'Ab': 8, 'A': 9,
    'A#': 10, 'Bb': 10, 'B': 11,
  };

  static String transposeChordSymbol(String symbol, int semitones) {
    if (symbol.isEmpty) return '';
    const flatNames = [
      'C', 'Db', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B'
    ];
    final rootLen =
        (symbol.length >= 2 && (symbol[1] == '#' || symbol[1] == 'b')) ? 2 : 1;
    final rootStr = symbol.substring(0, rootLen);
    final suffix = symbol.substring(rootLen);
    final pc = _noteNameToPc[rootStr];
    if (pc == null) return symbol;
    return '${flatNames[posMod(pc + semitones, 12)]}$suffix';
  }

  static Map<String, dynamic> capoSuggestion(
    int targetSemitonesFromC, [
    String instrumentId = instrumentGuitar,
  ]) {
    final t = posMod(targetSemitonesFromC, 12);
    if (t == 0) {
      return {
        'capo': 0,
        'shape_key': 'C',
        'shape_offset': 0,
        'text': 'No Capo needed — play easy Key of C shapes!',
      };
    }
    if (instrumentId == instrumentGuitar ||
        instrumentId == instrumentUkulele) {
      final capoFromG = posMod(t - 7, 12);
      if (capoFromG <= 5) {
        final instLabel =
            instrumentId == instrumentUkulele ? 'Ukulele' : 'Guitar';
        if (capoFromG == 0) {
          return {
            'capo': 0,
            'shape_key': 'G',
            'shape_offset': 7,
            'text': 'No Capo needed — play $instLabel-friendly Key of G shapes!',
          };
        }
        return {
          'capo': capoFromG,
          'shape_key': 'G',
          'shape_offset': 7,
          'text':
              'Capo Fret $capoFromG -> play easy Key of G shapes (G, D, Em, C)!',
        };
      }
    }
    return {
      'capo': t,
      'shape_key': 'C',
      'shape_offset': 0,
      'text': 'Capo Fret $t -> play easy Key of C shapes (C, G, Am, F)!',
    };
  }

  static List<int> chordSymbolToMidis(String symbol, [int baseOctave = 4]) {
    if (pianoChords.containsKey(symbol)) {
      return List<int>.from(pianoChords[symbol]!['midis'] as List);
    }
    final rootLen =
        (symbol.length >= 2 && (symbol[1] == '#' || symbol[1] == 'b')) ? 2 : 1;
    final rootStr = symbol.substring(0, rootLen);
    final suffix = symbol.substring(rootLen);
    final pc = _noteNameToPc[rootStr] ?? 0;
    final root = (baseOctave + 1) * 12 + pc;
    if (suffix.startsWith('m7')) return [root, root + 3, root + 7, root + 10];
    if (suffix.startsWith('maj7')) return [root, root + 4, root + 7, root + 11];
    if (suffix.startsWith('m')) return [root, root + 3, root + 7];
    if (suffix.startsWith('7')) return [root, root + 4, root + 7, root + 10];
    if (suffix.startsWith('sus4')) return [root, root + 5, root + 7];
    if (suffix.startsWith('add9')) return [root, root + 4, root + 7, root + 14];
    return [root, root + 4, root + 7];
  }

  static int guitarMidiAt(int stringIdx, int fret) {
    if (stringIdx < 0 || stringIdx >= guitarOpenMidi.length || fret < 0) {
      return -1;
    }
    return guitarOpenMidi[stringIdx] + fret;
  }

  static List<int> guitarChordMidis(String chordSymbol) {
    final c = guitarChords[chordSymbol];
    if (c == null) return <int>[];
    final frets = (c['frets'] as List).cast<int>();
    final out = <int>[];
    for (int i = 0; i < frets.length; i++) {
      if (frets[i] >= 0) out.add(guitarOpenMidi[i] + frets[i]);
    }
    return out;
  }

  static int ukuleleMidiAt(int stringIdx, int fret) {
    if (stringIdx < 0 || stringIdx >= ukuleleOpenMidi.length || fret < 0) {
      return -1;
    }
    return ukuleleOpenMidi[stringIdx] + fret;
  }

  static List<int> ukuleleChordMidis(String chordSymbol) {
    final c = ukuleleChords[chordSymbol];
    if (c == null) return <int>[];
    final frets = (c['frets'] as List).cast<int>();
    final out = <int>[];
    for (int i = 0; i < frets.length; i++) {
      if (frets[i] >= 0) out.add(ukuleleOpenMidi[i] + frets[i]);
    }
    return out;
  }

  static Map<String, dynamic> bowedFingerPosition(
      String instrumentId, int midi) {
    final tuning = bowedTunings[instrumentId] ?? bowedTunings[instrumentViolin]!;
    final opens = (tuning['open_midis'] as List).cast<int>();
    final names = (tuning['string_names'] as List).cast<String>();

    int chosenS = 0;
    for (int s = 0; s < opens.length; s++) {
      if (midi >= opens[s]) chosenS = s;
    }
    final offset = (midi - opens[chosenS]).clamp(0, 12);
    final sName = names[chosenS];

    int finger = 0;
    String label = 'Open $sName string';
    if (instrumentId == instrumentCello) {
      switch (offset) {
        case 0: finger = 0; label = 'Open $sName';
        case 1: finger = 1; label = 'Low 1st finger ($sName)';
        case 2: finger = 1; label = '1st finger ($sName)';
        case 3: finger = 2; label = '2nd finger ($sName)';
        case 4: finger = 3; label = '3rd finger ($sName)';
        case 5: finger = 4; label = '4th finger ($sName)';
        case 6: finger = 2; label = '3rd pos 2nd finger (or ext.) ($sName)';
        case 7: finger = 1; label = '4th pos 1st finger ($sName)';
        case 8: finger = 2; label = '4th pos 2nd finger ($sName)';
        case 9: finger = 3; label = '4th pos 3rd finger ($sName)';
        case 10: finger = 4; label = '4th pos 4th finger ($sName)';
        default: finger = 3; label = 'High pos ($sName)';
      }
    } else {
      switch (offset) {
        case 0: finger = 0; label = 'Open $sName';
        case 1: finger = 1; label = 'Low 1st finger ($sName)';
        case 2: finger = 1; label = '1st finger ($sName)';
        case 3: finger = 2; label = 'Low 2nd finger ($sName)';
        case 4: finger = 2; label = 'High 2nd finger ($sName)';
        case 5: finger = 3; label = '3rd finger ($sName)';
        case 6: finger = 3; label = 'High 3rd finger ($sName)';
        case 7: finger = 4; label = '4th finger ($sName)';
        case 8: finger = 3; label = '3rd pos 3rd finger ($sName)';
        case 9: finger = 3; label = '3rd pos high 3rd ($sName)';
        case 10: finger = 4; label = '3rd pos 4th finger ($sName)';
        case 11: finger = 4; label = '3rd pos high 4th ($sName)';
        default: finger = 4; label = 'High pos 4th ($sName)';
      }
    }
    return {
      'string_idx': chosenS,
      'string_name': sName,
      'semitone_offset': offset,
      'finger': finger,
      'label': label,
    };
  }

  static List<int> getScaleMidis(
    int rootMidi, {
    String scaleId = 'major',
    bool includeDescending = false,
    int octaves = 1,
  }) {
    final result = <int>[];
    final sc = scales[scaleId] ?? scales['major']!;
    final semis = (sc['semitones'] as List).cast<int>();
    final octCount = octaves.clamp(1, 3);
    for (int oct = 0; oct < octCount; oct++) {
      final startIdx = oct == 0 ? 0 : 1;
      for (int i = startIdx; i < semis.length; i++) {
        result.add(rootMidi + oct * 12 + semis[i]);
      }
    }
    if (includeDescending) {
      for (int i = result.length - 2; i >= 0; i--) {
        result.add(result[i]);
      }
    }
    return result;
  }

  static List<int> getWorldScaleMidis(
    String scaleId, {
    int rootOverride = -1,
    bool includeDescending = false,
  }) {
    final ws = worldScales[scaleId] ?? worldScales['chinese_gong']!;
    final root = rootOverride > 0 ? rootOverride : ws['root_midi'] as int;
    final out = <int>[
      for (final s in (ws['semitones'] as List).cast<int>()) root + s
    ];
    if (includeDescending) {
      for (int i = out.length - 2; i >= 0; i--) {
        out.add(out[i]);
      }
    }
    return out;
  }

  // Authentic Boehm Concert Silver Flute 3rd-octave fingerings (C6=84 .. C7=96).
  static const Map<int, Map<String, dynamic>> _fluteThirdOctaveTable = {
    // C6: vented L1+L2+L3+R1+Eb
    84: {'thumb': false, 'left': [true, true, true], 'right': [true, false, false], 'pinky': true, 'left_pinky_gs': false, 'note': ''},
    // C#6: R1+R2+R3+Eb (stabilized 3rd-octave C#6)
    85: {'thumb': false, 'left': [false, false, false], 'right': [true, true, true], 'pinky': true, 'left_pinky_gs': false, 'note': ''},
    // D6: T+L2+L3 (no R keys, no Eb)
    86: {'thumb': true, 'left': [false, true, true], 'right': [false, false, false], 'pinky': false, 'left_pinky_gs': false, 'note': ''},
    // Eb6: all fingers + G# + Eb
    87: {'thumb': true, 'left': [true, true, true], 'right': [true, true, true], 'pinky': true, 'left_pinky_gs': true, 'note': ' + Left Pinky G# key'},
    // E6: T+L1+L2+R1+R2+Eb
    88: {'thumb': true, 'left': [true, true, false], 'right': [true, true, false], 'pinky': true, 'left_pinky_gs': false, 'note': ''},
    // F6: T+L1+L3+R1+Eb
    89: {'thumb': true, 'left': [true, false, true], 'right': [true, false, false], 'pinky': true, 'left_pinky_gs': false, 'note': ''},
    // F#6: T+L1+L3+R3+Eb
    90: {'thumb': true, 'left': [true, false, true], 'right': [false, false, true], 'pinky': true, 'left_pinky_gs': false, 'note': ''},
    // G6: L1+L2+L3+Eb (thumb off)
    91: {'thumb': false, 'left': [true, true, true], 'right': [false, false, false], 'pinky': true, 'left_pinky_gs': false, 'note': ''},
    // G#6: L2+L3+G#+Eb (thumb off)
    92: {'thumb': false, 'left': [false, true, true], 'right': [false, false, false], 'pinky': true, 'left_pinky_gs': true, 'note': ' + Left Pinky G# key'},
    // A6: T+L2+R1+Eb
    93: {'thumb': true, 'left': [false, true, false], 'right': [true, false, false], 'pinky': true, 'left_pinky_gs': false, 'note': ''},
    // Bb6: T+R1+Eb (+ 1st trill key)
    94: {'thumb': true, 'left': [false, false, false], 'right': [true, false, false], 'pinky': true, 'left_pinky_gs': false, 'note': ' + 1st Trill key'},
    // B6: T+L1+L3+R3 (+ 2nd trill key, no Eb)
    95: {'thumb': true, 'left': [true, false, true], 'right': [false, false, true], 'pinky': false, 'left_pinky_gs': false, 'note': ' + 2nd Trill key'},
    // C7: L1+L2+L3+G#+R1 (no Eb)
    96: {'thumb': false, 'left': [true, true, true], 'right': [true, false, false], 'pinky': false, 'left_pinky_gs': true, 'note': ' + Left Pinky G# key'},
  };

  static Map<String, dynamic> fluteFingering(int midi) {
    if (midi >= 84) {
      final entry = _fluteThirdOctaveTable[midi.clamp(84, 96)]!;
      final leftPinkyGs = entry['left_pinky_gs'] as bool;
      final noteSuffix = entry['note'] as String;
      final octHint = 'Fast supported air$noteSuffix (3rd Octave)';
      return {
        'thumb': entry['thumb'] as bool,
        'left': List<bool>.from(entry['left'] as List),
        'right': List<bool>.from(entry['right'] as List),
        'pinky': entry['pinky'] as bool,
        'foot_c': false,
        'foot_cs': false,
        'left_pinky_gs': leftPinkyGs,
        'high_oct': true,
        'octave_hint': octHint,
        'label': '${midiToFullName(midi)} — $octHint',
      };
    }

    final pc = posMod(midi, 12);
    final highOct = midi >= 74;
    bool thumb = true;
    List<bool> left = [true, true, true];
    List<bool> right = [true, true, true];
    bool pinky = true;
    bool footC = false;
    bool footCs = false;
    bool leftPinkyGs = false;

    switch (pc) {
      case 0:
        if (midi < 72) {
          // Low C4 (60): all main keys closed + footjoint C roller (no Eb).
          thumb = true;
          left = [true, true, true];
          right = [true, true, true];
          pinky = false;
          footC = true;
        } else {
          // Middle C5 (72): L1 + Eb (thumb off).
          thumb = false;
          left = [true, false, false];
          right = [false, false, false];
          pinky = true;
        }
      case 1:
        if (midi < 72) {
          // Low C#4 (61): all main fingers closed + footjoint C# key (no Eb).
          thumb = true;
          left = [true, true, true];
          right = [true, true, true];
          pinky = false;
          footCs = true;
        } else {
          // Middle C#5 (73): all open + Eb.
          thumb = false;
          left = [false, false, false];
          right = [false, false, false];
          pinky = true;
        }
      case 2:
        left = [!highOct, true, true];
        pinky = false;
      case 3:
        left = [!highOct, true, true];
      case 4:
        right = [true, true, false];
      case 5:
        right = [true, false, false];
      case 6:
        right = [false, false, true];
      case 7:
        right = [false, false, false];
      case 8:
        right = [false, false, false];
        leftPinkyGs = true;
      case 9:
        left = [true, true, false];
        right = [false, false, false];
      case 10:
        left = [true, false, false];
        right = [true, false, false];
      case 11:
        left = [true, false, false];
        right = [false, false, false];
    }

    final String octHint;
    if (footC) {
      octHint = 'Warm gentle air + Foot C key (Lower Register)';
    } else if (footCs) {
      octHint = 'Warm gentle air + Foot C# key (Lower Register)';
    } else if (leftPinkyGs) {
      octHint = highOct
          ? 'Focused fast air + Left Pinky G# key (Upper Register)'
          : 'Warm gentle air + Left Pinky G# key (Lower Register)';
    } else {
      octHint = highOct
          ? 'Focused fast air (Upper Register)'
          : 'Warm gentle air (Lower Register)';
    }
    return {
      'thumb': thumb,
      'left': left,
      'right': right,
      'pinky': pinky,
      'foot_c': footC,
      'foot_cs': footCs,
      'left_pinky_gs': leftPinkyGs,
      'high_oct': highOct,
      'octave_hint': octHint,
      'label': '${midiToFullName(midi)} — $octHint',
    };
  }

  static Map<String, dynamic> diziFingering(int midi) {
    // Authentic Key-of-D Dizi (全按作5) physical range is A4 (69) through A6 (93).
    final refM = midi.clamp(69, 93);
    final rel = refM - 69;
    final overblow = refM >= 81;
    List<int> holes = [2, 2, 2, 2, 2, 2];
    String jianpu = '5';

    switch (posMod(rel, 12)) {
      case 0: holes = [2, 2, 2, 2, 2, 2]; jianpu = '5';
      case 1: holes = [2, 2, 2, 2, 2, 1]; jianpu = '#5';
      case 2: holes = [2, 2, 2, 2, 2, 0]; jianpu = '6';
      case 3: holes = [2, 2, 2, 2, 1, 0]; jianpu = 'b7';
      case 4: holes = [2, 2, 2, 2, 0, 0]; jianpu = '7';
      case 5: holes = [2, 2, 2, 0, 0, 0]; jianpu = '1';
      case 6: holes = [2, 2, 1, 0, 0, 0]; jianpu = '#1';
      case 7: holes = [2, 2, 0, 0, 0, 0]; jianpu = '2';
      case 8: holes = [2, 1, 0, 0, 0, 0]; jianpu = 'b3';
      case 9: holes = [2, 0, 0, 0, 0, 0]; jianpu = '3';
      case 10: holes = [0, 2, 2, 0, 0, 0]; jianpu = '4';
      case 11: holes = [0, 0, 0, 0, 0, 0]; jianpu = '#4';
    }
    // Jianpu octave markers anchored at tonic D5 (74):
    //   < 74 -> low dot (5., 6., 7.), 74..85 -> plain (1..7), >= 86 -> high prime (1'..5').
    final jp = refM < 74
        ? '$jianpu.'
        : refM >= 86
            ? "$jianpu'"
            : jianpu;
    final breathTxt = overblow
        ? 'Overblow (Bright High Octave!)'
        : 'Gentle Breath (Warm Middle Octave)';
    return {
      'holes': holes,
      'overblow': overblow,
      'jianpu': jp,
      'breath_hint': breathTxt,
      'label': '${midiToFullName(refM)} (Jianpu $jp) — $breathTxt',
    };
  }

  static Map<String, dynamic> trumpetValves(int concertMidi) {
    final written = (concertMidi + 2).clamp(54, 84);
    const table = <int, List<bool>>{
      54: [true, true, true], 55: [true, false, true], 56: [false, true, true],
      57: [true, true, false], 58: [true, false, false], 59: [false, true, false],
      60: [false, false, false], 61: [true, true, true], 62: [true, false, true],
      63: [false, true, true], 64: [true, true, false], 65: [true, false, false],
      66: [false, true, false], 67: [false, false, false], 68: [false, true, true],
      69: [true, true, false], 70: [true, false, false], 71: [false, true, false],
      72: [false, false, false], 73: [true, true, false], 74: [true, false, false],
      75: [false, true, false], 76: [false, false, false], 77: [true, false, false],
      78: [false, true, false], 79: [false, false, false], 80: [false, true, true],
      81: [true, true, false], 82: [true, false, false], 83: [false, true, false],
      84: [false, false, false],
    };
    final valves = table[written] ?? const [false, false, false];
    final partial = written <= 60
        ? '2nd Partial (Relaxed Low Buzz)'
        : written <= 67
            ? '3rd Partial (Warm Core Buzz)'
            : written <= 72
                ? '4th Partial (Firm Mid-High Buzz)'
                : written <= 76
                    ? '5th Partial (Bright High Buzz)'
                    : '6th+ Partial (Fast Soaring Air!)';
    final pressed = <String>[];
    for (int i = 0; i < 3; i++) {
      if (valves[i]) pressed.add('${i + 1}');
    }
    final combo = pressed.isEmpty ? 'OPEN (0)' : 'Valves ${pressed.join("-")}';
    final concertName = midiToFullName(concertMidi, preferFlats: true);
    final writtenName = midiToFullName(written, preferFlats: true);
    return {
      'valves': List<bool>.from(valves),
      'combo': combo,
      'written_name': writtenName,
      'concert_name': concertName,
      'partial': partial,
      'label':
          'Concert $concertName | Written $writtenName  |  $combo  |  $partial',
    };
  }

  static int _snapWhiteKeyInRange(int midi, int minMidi, int maxMidi) {
    final lo = math.min(minMidi, maxMidi);
    final hi = math.max(minMidi, maxMidi);
    final clamped = midi.clamp(lo, hi);
    if (!isBlackKey(clamped)) return clamped;
    if (clamped + 1 <= hi && !isBlackKey(clamped + 1)) return clamped + 1;
    if (clamped - 1 >= lo && !isBlackKey(clamped - 1)) return clamped - 1;
    return clamped;
  }

  /// Classifies `[lowMidi..highMidi]` into one of the 6 standard voice types
  /// (`bass`, `baritone`, `tenor`, `alto`, `mezzo`, `soprano`) and computes
  /// ergonomic comfort-core, home-note, and register-bridge sub-zones.
  static Map<String, dynamic> classifyVocalRange(
    int lowMidi,
    int highMidi, {
    int? comfortableHome,
  }) {
    final int lo = math.min(lowMidi, highMidi).clamp(36, 84).toInt();
    final int hi = math.max(lowMidi, highMidi).clamp(lo + 5, 96).toInt();
    final int span = hi - lo;
    final double mid = (lo + hi) / 2.0;

    late final String voiceType;
    late final String bucketId;
    if (mid < 53.0 || (lo <= 41 && hi <= 65)) {
      voiceType = 'bass';
      bucketId = 'low';
    } else if (mid < 57.0) {
      voiceType = 'baritone';
      bucketId = 'low';
    } else if (mid < 60.5) {
      voiceType = 'tenor';
      bucketId = mid < 58.0 ? 'low' : 'alto';
    } else if (mid < 65.5 || (lo <= 55 && hi <= 77)) {
      voiceType = 'alto';
      bucketId = 'alto';
    } else if ((mid < 70.0 && lo < 60) || hi < 71) {
      voiceType = 'mezzo';
      bucketId = 'alto';
    } else {
      voiceType = 'soprano';
      bucketId = 'soprano';
    }

    final vt = vocalVoiceTypes[voiceType]!;
    final int margin = (span * 0.15).round();
    final int comfortLow = (lo + margin).clamp(lo, hi).toInt();
    final int comfortHigh = (hi - margin).clamp(comfortLow, hi).toInt();

    final int home;
    if (comfortableHome != null &&
        comfortableHome >= 24 &&
        comfortableHome <= 108) {
      home = comfortableHome.clamp(lo, hi).toInt();
    } else {
      final int headroom = math.max(0, span - 12);
      final int rawHome = lo + math.min((span * 0.32).round(), headroom);
      final int maxHome = span >= 12 ? (hi - 12) : hi;
      home = _snapWhiteKeyInRange(rawHome, lo, maxHome);
    }

    final int bridgeLow = (lo + (span * 0.58).round()).clamp(lo, hi).toInt();
    final int bridgeHigh = (lo + (span * 0.78).round())
        .clamp(math.min(hi, bridgeLow + 2), hi)
        .toInt();

    return {
      'voice_type': voiceType,
      'voice_type_label': vt['name'] as String,
      'desc': vt['desc'] as String,
      'bucket_id': bucketId,
      'low': lo,
      'high': hi,
      'center': mid.round(),
      'semitone_span': span,
      'octave_span': span / 12.0,
      'comfort_low': comfortLow,
      'comfort_high': comfortHigh,
      'comfortable_home': home,
      'bridge_low': bridgeLow,
      'bridge_high': bridgeHigh,
    };
  }

  /// Picks the best white-key-preferred exercise tonic inside `[lowMidi, highMidi]`
  /// that fits [requiredUpwardSpan] semitones above it whenever the span allows.
  static int resolveVocalExerciseRoot(
    int lowMidi,
    int highMidi, {
    int? comfortableHome,
    int requiredUpwardSpan = 7,
  }) {
    final int lo = math.min(lowMidi, highMidi).clamp(36, 84).toInt();
    final int hi = math.max(lowMidi, highMidi).clamp(lo, 96).toInt();
    final int need = math.max(0, requiredUpwardSpan);
    final int maxRoot = (hi - need >= lo) ? (hi - need) : lo;

    final int preferred;
    if (comfortableHome != null &&
        comfortableHome >= 24 &&
        comfortableHome <= 108) {
      preferred = comfortableHome.clamp(lo, maxRoot).toInt();
    } else {
      final info = classifyVocalRange(lo, math.max(hi, lo + 5));
      preferred = (info['comfortable_home'] as int).clamp(lo, maxRoot).toInt();
    }
    return _snapWhiteKeyInRange(preferred, lo, maxRoot);
  }

  /// Human-friendly range string, e.g. `'Baritone · G2–E4 (1.8 oct)'` or
  /// compact `'Baritone · G2–E4'`.
  static String formatVocalRangeSummary(
    Map<String, dynamic> rangeInfo, {
    bool compact = false,
  }) {
    final lo = (rangeInfo['low'] as num?)?.toInt() ?? 60;
    final hi = (rangeInfo['high'] as num?)?.toInt() ?? 72;
    var label = (rangeInfo['voice_type_label'] ?? '').toString().trim();
    if (label.isEmpty) {
      label = (classifyVocalRange(lo, hi)['voice_type_label'] ?? 'Voice')
          .toString();
    }
    final loName = midiToFullName(lo);
    final hiName = midiToFullName(hi);
    if (compact) return '$label · $loName–$hiName';
    final oct = (rangeInfo['octave_span'] as num?)?.toDouble() ??
        ((hi - lo).abs() / 12.0);
    return '$label · $loName–$hiName (${oct.toStringAsFixed(1)} oct)';
  }

  static Map<String, dynamic> getVocalRange(String rangeId) {
    final key = rangeId.trim().toLowerCase();
    if (vocalRanges.containsKey(key)) return vocalRanges[key]!;
    final vt = vocalVoiceTypes[key];
    if (vt != null) {
      final lo = vt['typical_low'] as int;
      final hi = vt['typical_high'] as int;
      return {
        'id': vt['id'],
        'name': vt['name'],
        'label': '${midiToFullName(lo)} – ${midiToFullName(hi)}',
        'min_midi': lo,
        'max_midi': hi,
        'home_midi': vt['home_midi'],
        'bucket_id': vt['bucket_id'],
      };
    }
    return vocalRanges['soprano']!;
  }

  static String detectVocalRangeForMidi(double midiFloat) {
    if (midiFloat <= 0.0) return 'soprano';
    if (midiFloat < 53.5) return 'low';
    if (midiFloat < 59.5) return 'alto';
    return 'soprano';
  }

  static String intervalName(int semitones) {
    final absS = semitones.abs();
    return intervals[absS]?['name'] ?? '$absS semitones';
  }

  static bool pitchMatchesTarget(
    double detectedMidiFloat,
    int targetMidi, {
    double toleranceCents = 45.0,
    bool allowOctaveEquiv = false,
  }) {
    if (detectedMidiFloat < 0.0) return false;
    final diffCents = (detectedMidiFloat - targetMidi).abs() * 100.0;
    if (diffCents <= toleranceCents) return true;
    if (allowOctaveEquiv) {
      final pcDiff = (fposMod(detectedMidiFloat - targetMidi + 6.0, 12.0) - 6.0).abs();
      if (pcDiff * 100.0 <= toleranceCents) return true;
    }
    return false;
  }

  static double signedCentsError(double detectedMidiFloat, int targetMidi) {
    if (detectedMidiFloat < 0.0) return 0.0;
    return (detectedMidiFloat - targetMidi) * 100.0;
  }

  static Map<String, dynamic> getIntonationTip(
    String instrumentId,
    double centsErr, {
    double tolerance = 20.0,
  }) {
    final fromReg = _intonationProvider?.call(instrumentId, centsErr, tolerance);
    if (fromReg != null && fromReg.isNotEmpty) return fromReg;
    if (centsErr.abs() <= tolerance) {
      return {
        'status': 'in_tune',
        'color': UITheme.green,
        'headline': 'IN TUNE! (${centsErr >= 0 ? "+" : ""}${centsErr.round()}c)',
        'tip': 'Lovely clear pitch! Hold it steady!',
      };
    }
    if (centsErr > 0.0) {
      return {
        'status': 'sharp',
        'color': centsErr < 45.0 ? UITheme.orange : UITheme.red,
        'headline': 'Slightly HIGH / Sharp (+${centsErr.round()}c)',
        'tip': 'Relax slightly and aim a touch lower into the green zone.',
      };
    }
    return {
      'status': 'flat',
      'color': centsErr > -45.0 ? UITheme.blue : UITheme.red,
      'headline': 'Slightly LOW / Flat (${centsErr.round()}c)',
      'tip': 'Support your air or finger position and aim a touch higher!',
    };
  }

  static Map<String, dynamic> buildKaraokeChart(
    Map<String, dynamic> songDict, {
    String vocalRangeId = 'soprano',
    int transposeSemis = 0,
    int? homeMidiOverride,
  }) {
    final vr = getVocalRange(vocalRangeId);
    final home = (homeMidiOverride ?? (vr['home_midi'] as int)) + transposeSemis;
    final tonicSemi = (songDict['tonic_semi'] as num? ?? 0).toInt();
    final bpm = (songDict['bpm'] as num? ?? 96.0).toDouble();
    final secPerBeat = 60.0 / math.max(40.0, bpm);
    final events = <Map<String, dynamic>>[];
    double t = 1.0;
    for (final raw in (songDict['notes'] as List? ?? const [])) {
      final item = raw as Map<String, dynamic>;
      final dur = (item['beats'] as num? ?? 1.0).toDouble() * secPerBeat;
      final midi = home + (item['semi'] as num? ?? 0).toInt();
      events.add({
        'start': t,
        'duration': dur,
        'midi': midi,
        'lyric': (item['lyric'] ?? 'La').toString(),
      });
      t += dur;
    }
    return {
      'id': (songDict['id'] ?? 'custom').toString(),
      'title': (songDict['title'] ?? 'Song').toString(),
      'artist': (songDict['artist'] ?? '').toString(),
      'bpm': bpm,
      'tonic_semi': tonicSemi,
      'tonic_midi': home + tonicSemi,
      'total_duration': t + 0.8,
      'events': events,
    };
  }
}

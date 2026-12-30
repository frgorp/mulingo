// Curated Global Songbook: 22 fun playable songs across 4 progressive skill levels,
// authentic key/time signatures, two-hand Piano accompaniment (explicit & auto-synthesized!),
// and diverse world musical traditions (China, Japan, Korea, India, Middle East,
// Spain, Mexico, Ireland/Celtic, France, Germany, England, USA Jazz/Pop & Ghibli-inspired!).
// Designed to break up scale drills with real, joyful music on ALL 9 instruments!

// ignore_for_file: prefer_single_quotes

import 'dart:math' as math;

import '../core/map_utils.dart';
import '../core/music_theory.dart';
import '../instruments/instrument_registry.dart';
import '../services/sheet_music_scanner.dart';

class SongbookCatalog {
  SongbookCatalog._();

  static const Map<int, String> levelNames = <int, String>{
    1: "Lv 1: First Songs",
    2: "Lv 2: Folk & Fun",
    3: "Lv 3: World & Pop",
    4: "Lv 4: Showpieces",
  };

  static const List<Map<String, dynamic>> regionFilters = <Map<String, dynamic>>[
    <String, dynamic>{"id": "all", "label": "All Cultures"},
    <String, dynamic>{"id": "imported", "label": "My Sheet Photos"},
    <String, dynamic>{"id": "east_asia", "label": "East Asia"},
    <String, dynamic>{"id": "europe_celtic", "label": "Europe & Celtic"},
    <String, dynamic>{"id": "latin_spain", "label": "Spain & Latin"},
    <String, dynamic>{"id": "india_mideast", "label": "India & Mid-East"},
    <String, dynamic>{"id": "jazz_pop", "label": "Jazz, Blues & Pop"},
  ];

  /// Built-in read-only song catalog; public accessors ([getAllSongs],
  /// [getSong], [filterSongs]) return mutable deep copies.
  static const List<Map<String, dynamic>> songs = <Map<String, dynamic>>[
    // ==================== LEVEL 1: FIRST SONGS ====================
    <String, dynamic>{
      "id": "hot_cross_groove",
      "title": "Hot Cross Groove",
      "culture": "England / Classic",
      "region": "europe_celtic",
      "level": 1,
      "bpm": 96,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove": "pop_four",
      "scale_tag": "3-Note Major Starter",
      "recommended_inst": MusicTheory.instrumentFlute,
      "story": "The ultimate 3-note beginner classic — jazzed up with a lively pop backing drumbeat!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
      ],
    },
    <String, dynamic>{
      "id": "sakura_blossoms",
      "title": "Sakura, Sakura (さくら)",
      "culture": "Japan",
      "region": "east_asia",
      "level": 1,
      "bpm": 82,
      "beats_per_bar": 4,
      "key_signature": "Am",
      "time_signature": "4/4",
      "groove": "ballad_pulse",
      "scale_tag": "Japanese Hirajoshi / In",
      "recommended_inst": MusicTheory.instrumentFlute,
      "story": "Japan's beloved cherry blossom song! Uses only 5 notes with haunting half-steps — easy and magical on Flute, Dizi, Piano, or Guitar!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 2.0, "chord": "Em"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 2.0, "chord": "Em"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "Em"},
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "Em"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "Em"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 65, "beats": 2.0, "chord": "Dm"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "Em"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "Em"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "Em"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "Em"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 59, "beats": 2.0, "chord": "Em"},
      ],
    },
    <String, dynamic>{
      "id": "twinkle_starlight",
      "title": "Twinkle, Twinkle, Little Star",
      "culture": "France / Traditional",
      "region": "europe_celtic",
      "level": 1,
      "bpm": 96,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove": "pop_four",
      "scale_tag": "C Major (Perfect 5th Leap!)",
      "recommended_inst": MusicTheory.instrumentViolin,
      "story": "The world's favorite first violin & piano tune — teaches that sparkling Do -> Sol Perfect 5th jump!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 2.0, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
      ],
    },
    <String, dynamic>{
      "id": "frere_jacques",
      "title": "Frère Jacques (Brother John)",
      "culture": "France",
      "region": "europe_celtic",
      "level": 1,
      "bpm": 104,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove": "island_strum",
      "scale_tag": "C Major Folk Round",
      "recommended_inst": MusicTheory.instrumentUkulele,
      "story": "Cheerful French folk round — fun and super catchy with steady quarter & eighth notes!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 2.0, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 55, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
      ],
    },

    // ==================== LEVEL 2: FOLK & CULTURAL ADVENTURES ====================
    <String, dynamic>{
      "id": "bach_cello_prelude",
      "title": "Cello Suite No. 1 Prelude (Bach)",
      "culture": "Germany / Baroque Cello",
      "region": "europe_celtic",
      "level": 2,
      "bpm": 86,
      "beats_per_bar": 4,
      "key_signature": "G",
      "time_signature": "4/4",
      "groove": "ballad_pulse",
      "scale_tag": "G Major (1#) · Bass Clef Arpeggios",
      "recommended_inst": MusicTheory.instrumentCello,
      "story": "J.S. Bach's iconic Cello Suite No. 1 Prelude (BWV 1007) — resonant open G-string waves flowing comfortably across Bass Clef (G2–D4)!",
      "notes": <dynamic>[
        // Bar 1 (G): G2 – D3 – B3 – A3 – B3 – D3 – B3 – D3
        <String, dynamic>{"midi": 43, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 50, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 57, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 50, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 50, "beats": 0.5, "chord": "G"},
        // Bar 2 (C/G): G2 – E3 – C4 – B3 – C4 – E3 – C4 – E3
        <String, dynamic>{"midi": 43, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 52, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 52, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 52, "beats": 0.5, "chord": "C"},
        // Bar 3 (D7/G): G2 – F#3 – C4 – B3 – C4 – F#3 – C4 – F#3
        <String, dynamic>{"midi": 43, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 54, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 54, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 54, "beats": 0.5, "chord": "D7"},
        // Bar 4 (G): G2 – G3 – B3 – A3 – B3 – G3 – B3 – G3
        <String, dynamic>{"midi": 43, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 55, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 57, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 55, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 55, "beats": 0.5, "chord": "G"},
        // Bar 5 (Em): G2 – E3 – B3 – A3 – G3 – F#3 – G3 – E3
        <String, dynamic>{"midi": 43, "beats": 0.5, "chord": "Em"},
        <String, dynamic>{"midi": 52, "beats": 0.5, "chord": "Em"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "Em"},
        <String, dynamic>{"midi": 57, "beats": 0.5, "chord": "Em"},
        <String, dynamic>{"midi": 55, "beats": 0.5, "chord": "Em"},
        <String, dynamic>{"midi": 54, "beats": 0.5, "chord": "Em"},
        <String, dynamic>{"midi": 55, "beats": 0.5, "chord": "Em"},
        <String, dynamic>{"midi": 52, "beats": 0.5, "chord": "Em"},
        // Bar 6 (C -> Am): C3 – E3 – G3 – B3 – A3 – G3 – F#3 – E3
        <String, dynamic>{"midi": 48, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 52, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 55, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 57, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 55, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 54, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 52, "beats": 0.5, "chord": "Am"},
        // Bar 7 (D7): D3 – F#3 – A3 – D4 – C4 – B3 – A3 – F#3
        <String, dynamic>{"midi": 50, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 54, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 57, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 59, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 57, "beats": 0.5, "chord": "D7"},
        <String, dynamic>{"midi": 54, "beats": 0.5, "chord": "D7"},
        // Bar 8 (G): G3 – D3 – B2 – D3 – G2 (home resolution)
        <String, dynamic>{"midi": 55, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 50, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 47, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 50, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 43, "beats": 2.0, "chord": "G"},
      ],
    },
    <String, dynamic>{
      "id": "minuet_in_g",
      "title": "Minuet in G (Bach)",
      "culture": "Germany / Baroque Classic",
      "region": "europe_celtic",
      "level": 2,
      "bpm": 104,
      "beats_per_bar": 3,
      "key_signature": "G",
      "time_signature": "3/4",
      "groove": "ballad_pulse",
      "scale_tag": "G Major (1#) · Two-Hand Waltz",
      "recommended_inst": MusicTheory.instrumentPiano,
      "story": "One of the world's most beloved piano melodies from Bach's Notebook for Anna Magdalena — sparkling 3/4 waltz with a real Left-Hand bass accompaniment!",
      "notes": <dynamic>[
        // Bar 1 (G)
        <String, dynamic>{"midi": 74, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "G"},
        // Bar 2 (G)
        <String, dynamic>{"midi": 74, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        // Bar 3 (C)
        <String, dynamic>{"midi": 76, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 74, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 78, "beats": 0.5, "chord": "C"},
        // Bar 4 (G)
        <String, dynamic>{"midi": 79, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        // Bar 5 (C)
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 74, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "C"},
        // Bar 6 (G)
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "G"},
        // Bar 7 (D)
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "D"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 66, "beats": 0.5, "chord": "D"},
        // Bar 8 (G)
        <String, dynamic>{"midi": 67, "beats": 2.0, "chord": "G"},
        <String, dynamic>{"midi": -1, "beats": 1.0, "is_rest": true, "chord": "G"},
      ],
      "lh_notes": <dynamic>[
        // Bar 1: G2+D3 half, E3 quarter
        <String, dynamic>{"midis": <dynamic>[43, 50], "beats": 2.0},
        <String, dynamic>{"midi": 52, "beats": 1.0},
        // Bar 2: B2+G3 half, D3 quarter
        <String, dynamic>{"midis": <dynamic>[47, 55], "beats": 2.0},
        <String, dynamic>{"midi": 50, "beats": 1.0},
        // Bar 3: C3+G3 dotted half
        <String, dynamic>{"midis": <dynamic>[48, 55], "beats": 3.0},
        // Bar 4: B2+G3 half, D3 quarter
        <String, dynamic>{"midis": <dynamic>[47, 55], "beats": 2.0},
        <String, dynamic>{"midi": 50, "beats": 1.0},
        // Bar 5: C3 – E3 – G3 waltz bass
        <String, dynamic>{"midi": 48, "beats": 1.0},
        <String, dynamic>{"midi": 52, "beats": 1.0},
        <String, dynamic>{"midi": 55, "beats": 1.0},
        // Bar 6: G2 – B2 – D3 waltz bass
        <String, dynamic>{"midi": 43, "beats": 1.0},
        <String, dynamic>{"midi": 47, "beats": 1.0},
        <String, dynamic>{"midi": 50, "beats": 1.0},
        // Bar 7: D3 – F#3 – A2 dominant cadence
        <String, dynamic>{"midi": 50, "beats": 1.0},
        <String, dynamic>{"midi": 54, "beats": 1.0},
        <String, dynamic>{"midi": 45, "beats": 1.0},
        // Bar 8: G2+D3+G3 resolving chord + quarter rest
        <String, dynamic>{"midis": <dynamic>[43, 50, 55], "beats": 2.0},
        <String, dynamic>{"midi": -1, "beats": 1.0, "is_rest": true},
      ],
    },
    <String, dynamic>{
      "id": "moonlight_pop_ballad",
      "title": "Moonlight Cinema Ballad",
      "culture": "Modern Pop Ballad",
      "region": "jazz_pop",
      "level": 2,
      "bpm": 88,
      "beats_per_bar": 4,
      "key_signature": "F",
      "time_signature": "4/4",
      "prefer_flats": true,
      "groove": "ballad_pulse",
      "scale_tag": "F Major (1b Bb) · Syncopated Pop Ballad",
      "recommended_inst": MusicTheory.instrumentPiano,
      "story": "A warm cinema pop ballad in Key of F with real flats, beamed eighth-note hooks, breath rests, ties, and a glowing Left-Hand piano accompaniment!",
      "notes": <dynamic>[
        // Bar 1 (F) — tied anticipation into Bar 2
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "F", "tied_to_next": true},
        // Bar 2 (C) — tied landing + crisp eighth rest pickup
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "C"},
        // Bar 3 (Dm) — expressive Bb4 -> A4 -> F4 dotted quarter
        <String, dynamic>{"midi": 70, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 65, "beats": 1.5, "chord": "Dm"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "Dm"},
        // Bar 4 (Bb) — breath quarter rest
        <String, dynamic>{"midi": 67, "beats": 1.5, "chord": "Bb"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "Bb"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "Bb"},
        <String, dynamic>{"midi": -1, "beats": 1.0, "is_rest": true, "chord": "Bb"},
        // Bar 5 (F) — soaring phrase with cross-bar tie
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 74, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "F", "tied_to_next": true},
        // Bar 6 (C)
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 70, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "C"},
        // Bar 7 (Dm -> Bb)
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Dm"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 70, "beats": 1.0, "chord": "Bb"},
        <String, dynamic>{"midi": 74, "beats": 0.5, "chord": "Bb"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "Bb"},
        // Bar 8 (Bbm -> F) — cinematic borrowed minor IV (Db5 flat accidental!) -> F
        <String, dynamic>{"midi": 73, "beats": 1.0, "chord": "Bbm"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "Bbm"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Bbm"},
        <String, dynamic>{"midi": 65, "beats": 2.0, "chord": "F"},
      ],
      "lh_notes": <dynamic>[
        // Bar 1 (F)
        <String, dynamic>{"midi": 41, "beats": 1.0},
        <String, dynamic>{"midi": 48, "beats": 1.0},
        <String, dynamic>{"midis": <dynamic>[53, 57], "beats": 2.0},
        // Bar 2 (C)
        <String, dynamic>{"midi": 48, "beats": 1.0},
        <String, dynamic>{"midi": 55, "beats": 1.0},
        <String, dynamic>{"midis": <dynamic>[52, 55], "beats": 2.0},
        // Bar 3 (Dm)
        <String, dynamic>{"midi": 50, "beats": 1.0},
        <String, dynamic>{"midi": 57, "beats": 1.0},
        <String, dynamic>{"midis": <dynamic>[53, 57], "beats": 2.0},
        // Bar 4 (Bb)
        <String, dynamic>{"midi": 46, "beats": 1.0},
        <String, dynamic>{"midi": 53, "beats": 1.0},
        <String, dynamic>{"midis": <dynamic>[50, 53], "beats": 1.0},
        <String, dynamic>{"midi": -1, "beats": 1.0, "is_rest": true},
        // Bar 5 (F)
        <String, dynamic>{"midi": 41, "beats": 1.0},
        <String, dynamic>{"midi": 48, "beats": 1.0},
        <String, dynamic>{"midis": <dynamic>[53, 57], "beats": 2.0},
        // Bar 6 (C)
        <String, dynamic>{"midi": 48, "beats": 1.0},
        <String, dynamic>{"midi": 55, "beats": 1.0},
        <String, dynamic>{"midis": <dynamic>[52, 55], "beats": 2.0},
        // Bar 7 (Dm -> Bb)
        <String, dynamic>{"midis": <dynamic>[50, 57], "beats": 2.0},
        <String, dynamic>{"midis": <dynamic>[46, 53], "beats": 2.0},
        // Bar 8 (Bbm -> F)
        <String, dynamic>{"midis": <dynamic>[46, 53], "beats": 2.0},
        <String, dynamic>{"midis": <dynamic>[41, 48, 53], "beats": 2.0},
      ],
    },
    <String, dynamic>{
      "id": "mo_li_hua",
      "title": "Mo Li Hua — Jasmine Flower (茉莉花)",
      "culture": "China",
      "region": "east_asia",
      "level": 2,
      "bpm": 88,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove": "ballad_pulse",
      "scale_tag": "Chinese Gong Pentatonic",
      "recommended_inst": MusicTheory.instrumentDizi,
      "story": "One of China's most famous folk melodies! Pure Gong Pentatonic notes that sing effortlessly on Bamboo Dizi, Flute, or Piano!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 67, "beats": 1.5, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
      ],
    },
    <String, dynamic>{
      "id": "ode_to_joy_song",
      "title": "Ode to Joy Anthem",
      "culture": "Germany / Classical Pop",
      "region": "europe_celtic",
      "level": 2,
      "bpm": 106,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove": "pop_four",
      "scale_tag": "C Major Anthem",
      "recommended_inst": MusicTheory.instrumentPiano,
      "story": "Beethoven's joyful melody over a modern pop groove — sounds triumphant on every single instrument!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 64, "beats": 1.5, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 62, "beats": 2.0, "chord": "G"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
      ],
    },
    <String, dynamic>{
      "id": "saints_marching",
      "title": "When the Saints Go Marching In",
      "culture": "USA / New Orleans Jazz",
      "region": "jazz_pop",
      "level": 2,
      "bpm": 116,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove": "upbeat_bounce",
      "scale_tag": "New Orleans Brass Major",
      "recommended_inst": MusicTheory.instrumentTrumpet,
      "story": "The ultimate New Orleans parade classic! Sounds electric on Brass Trumpet, Piano, Guitar, and Ukulele!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 2.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 2.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 2.0, "chord": "G7"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G7"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
      ],
    },
    <String, dynamic>{
      "id": "scarborough_fair",
      "title": "Scarborough Fair",
      "culture": "England / Celtic",
      "region": "europe_celtic",
      "level": 2,
      "bpm": 92,
      "beats_per_bar": 3,
      "key_signature": "C",
      "time_signature": "3/4",
      "groove": "ballad_pulse",
      "scale_tag": "Dorian Folk Mode (3/4)",
      "recommended_inst": MusicTheory.instrumentGuitar,
      "story": "A hauntingly beautiful English folk ballad in Dorian mode — listen for that bright raised 6th note!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 62, "beats": 2.0, "chord": "Dm"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "Dm"},
        <String, dynamic>{"midi": 69, "beats": 2.0, "chord": "Dm"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Dm"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 3.0, "chord": "Dm"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 74, "beats": 1.0, "chord": "Dm"},
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Dm"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 2.0, "chord": "Dm"},
      ],
    },
    <String, dynamic>{
      "id": "la_cucaracha",
      "title": "La Cucaracha Fiesta",
      "culture": "Mexico / Latin Folk",
      "region": "latin_spain",
      "level": 2,
      "bpm": 116,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove": "island_strum",
      "scale_tag": "Sunny Latin Major",
      "recommended_inst": MusicTheory.instrumentTrumpet,
      "story": "Super energetic Mexican folk fiesta favorite — full of snappy rhythms that shine on Trumpet, Guitar & Ukulele!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.5, "chord": "F"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.5, "chord": "F"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 1.5, "chord": "C"},
      ],
    },

    // ==================== LEVEL 3: WORLD & POP CLASSICS ====================
    <String, dynamic>{
      "id": "fur_elise_theme",
      "title": "Für Elise Theme (Beethoven)",
      "culture": "Germany / Classical Favorite",
      "region": "europe_celtic",
      "level": 3,
      "bpm": 112,
      "beats_per_bar": 3,
      "key_signature": "Am",
      "time_signature": "3/4",
      "groove": "ballad_pulse",
      "scale_tag": "A Minor (3/4) · Iconic Two-Hand Piano",
      "recommended_inst": MusicTheory.instrumentPiano,
      "story": "Beethoven's instantly recognizable E–D#–E–D#–E–B–D–C–A melody with authentic rests and flowing Left-Hand bass arpeggios!",
      "notes": <dynamic>[
        // Bar 1: half rest + iconic E5-D#5 pickup
        <String, dynamic>{"midi": -1, "beats": 2.0, "is_rest": true, "chord": "Am"},
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 75, "beats": 0.5, "chord": "Am"},
        // Bar 2: E5-D#5-E5-B4-D5-C5
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 75, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 74, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "Am"},
        // Bar 3: A4 + eighth rest + C4-E4-A4
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "Am"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Am"},
        // Bar 4: B4 + eighth rest + E4-G#4-B4
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "E"},
        <String, dynamic>{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "E"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "E"},
        <String, dynamic>{"midi": 68, "beats": 0.5, "chord": "E"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "E"},
        // Bar 5: C5 + eighth rest + E4-E5-D#5
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "Am"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 75, "beats": 0.5, "chord": "Am"},
        // Bar 6: E5-D#5-E5-B4-D5-C5
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 75, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 74, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "Am"},
        // Bar 7: A4 + eighth rest + C4-E4-A4
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "Am"},
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Am"},
        // Bar 8: B4-E4-C5-B4 -> A4 resolving home
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "E"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "E"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "E"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "E"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
      ],
      "lh_notes": <dynamic>[
        // Bars 1-2: RH solo pickup
        <String, dynamic>{"midi": -1, "beats": 3.0, "is_rest": true},
        <String, dynamic>{"midi": -1, "beats": 3.0, "is_rest": true},
        // Bar 3: A2 – E3 – A3 arpeggio
        <String, dynamic>{"midi": 45, "beats": 0.5},
        <String, dynamic>{"midi": 52, "beats": 0.5},
        <String, dynamic>{"midi": 57, "beats": 0.5},
        <String, dynamic>{"midi": -1, "beats": 1.5, "is_rest": true},
        // Bar 4: E2 – E3 – G#3 arpeggio
        <String, dynamic>{"midi": 40, "beats": 0.5},
        <String, dynamic>{"midi": 52, "beats": 0.5},
        <String, dynamic>{"midi": 56, "beats": 0.5},
        <String, dynamic>{"midi": -1, "beats": 1.5, "is_rest": true},
        // Bar 5: A2 – E3 – A3 arpeggio
        <String, dynamic>{"midi": 45, "beats": 0.5},
        <String, dynamic>{"midi": 52, "beats": 0.5},
        <String, dynamic>{"midi": 57, "beats": 0.5},
        <String, dynamic>{"midi": -1, "beats": 1.5, "is_rest": true},
        // Bar 6: RH motif solo
        <String, dynamic>{"midi": -1, "beats": 3.0, "is_rest": true},
        // Bar 7: A2 – E3 – A3 arpeggio
        <String, dynamic>{"midi": 45, "beats": 0.5},
        <String, dynamic>{"midi": 52, "beats": 0.5},
        <String, dynamic>{"midi": 57, "beats": 0.5},
        <String, dynamic>{"midi": -1, "beats": 1.5, "is_rest": true},
        // Bar 8: E2 – G#2 -> A2+E3 cadence
        <String, dynamic>{"midi": 40, "beats": 1.0},
        <String, dynamic>{"midi": 44, "beats": 1.0},
        <String, dynamic>{"midis": <dynamic>[45, 52], "beats": 1.0},
      ],
    },
    <String, dynamic>{
      "id": "canon_in_d_piano",
      "title": "Canon in D — Pop Piano (Pachelbel)",
      "culture": "Baroque / Pop Piano",
      "region": "jazz_pop",
      "level": 3,
      "bpm": 84,
      "beats_per_bar": 4,
      "key_signature": "D",
      "time_signature": "4/4",
      "groove": "ballad_pulse",
      "scale_tag": "D Major (2# F#, C#) · Two-Hand Canon",
      "recommended_inst": MusicTheory.instrumentPiano,
      "story": "Pachelbel's timeless Canon in its original Key of D — pairing a soaring expressive melody with the legendary descending D–A–B–F#–G–D–G–A Left-Hand bassline!",
      "notes": <dynamic>[
        // Bar 1 (D -> A)
        <String, dynamic>{"midi": 78, "beats": 1.5, "chord": "D"},
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 76, "beats": 1.0, "chord": "A"},
        <String, dynamic>{"midi": 73, "beats": 1.0, "chord": "A"},
        // Bar 2 (Bm -> F#m)
        <String, dynamic>{"midi": 74, "beats": 1.5, "chord": "Bm"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "Bm"},
        <String, dynamic>{"midi": 73, "beats": 1.0, "chord": "F#m"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F#m"},
        // Bar 3 (G -> D)
        <String, dynamic>{"midi": 71, "beats": 1.5, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 1.5, "chord": "D"},
        <String, dynamic>{"midi": 66, "beats": 0.5, "chord": "D"},
        // Bar 4 (G -> A) + breath rest
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 1.5, "chord": "A"},
        <String, dynamic>{"midi": -1, "beats": 0.5, "is_rest": true, "chord": "A"},
        // Bar 5 (D -> A) flowing eighth variation
        <String, dynamic>{"midi": 78, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 78, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 74, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 76, "beats": 0.5, "chord": "A"},
        <String, dynamic>{"midi": 73, "beats": 0.5, "chord": "A"},
        <String, dynamic>{"midi": 76, "beats": 1.0, "chord": "A"},
        // Bar 6 (Bm -> F#m)
        <String, dynamic>{"midi": 74, "beats": 0.5, "chord": "Bm"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "Bm"},
        <String, dynamic>{"midi": 74, "beats": 1.0, "chord": "Bm"},
        <String, dynamic>{"midi": 73, "beats": 0.5, "chord": "F#m"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "F#m"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F#m"},
        // Bar 7 (G -> D)
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 66, "beats": 1.0, "chord": "D"},
        // Bar 8 (G -> A -> D)
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "A"},
        <String, dynamic>{"midi": 73, "beats": 0.5, "chord": "A"},
        <String, dynamic>{"midi": 74, "beats": 2.0, "chord": "D"},
      ],
      "lh_notes": <dynamic>[
        // Iconic descending Canon bass: D – A – B – F# – G – D – G – A
        <String, dynamic>{"midis": <dynamic>[50, 57], "beats": 2.0},
        <String, dynamic>{"midis": <dynamic>[45, 52], "beats": 2.0},
        <String, dynamic>{"midis": <dynamic>[47, 54], "beats": 2.0},
        <String, dynamic>{"midis": <dynamic>[42, 49], "beats": 2.0},
        <String, dynamic>{"midis": <dynamic>[43, 50], "beats": 2.0},
        <String, dynamic>{"midis": <dynamic>[50, 57], "beats": 2.0},
        <String, dynamic>{"midis": <dynamic>[43, 50], "beats": 2.0},
        <String, dynamic>{"midis": <dynamic>[45, 52], "beats": 2.0},
        // Second cycle: moving quarter-note bass accompaniment
        <String, dynamic>{"midi": 50, "beats": 1.0},
        <String, dynamic>{"midi": 57, "beats": 1.0},
        <String, dynamic>{"midi": 45, "beats": 1.0},
        <String, dynamic>{"midi": 52, "beats": 1.0},
        <String, dynamic>{"midi": 47, "beats": 1.0},
        <String, dynamic>{"midi": 54, "beats": 1.0},
        <String, dynamic>{"midi": 42, "beats": 1.0},
        <String, dynamic>{"midi": 49, "beats": 1.0},
        <String, dynamic>{"midi": 43, "beats": 1.0},
        <String, dynamic>{"midi": 50, "beats": 1.0},
        <String, dynamic>{"midi": 50, "beats": 1.0},
        <String, dynamic>{"midi": 54, "beats": 1.0},
        <String, dynamic>{"midi": 43, "beats": 1.0},
        <String, dynamic>{"midi": 45, "beats": 1.0},
        <String, dynamic>{"midis": <dynamic>[50, 54, 57], "beats": 2.0},
      ],
    },
    <String, dynamic>{
      "id": "arirang_korea",
      "title": "Arirang (Korean Folk Anthem)",
      "culture": "Korea",
      "region": "east_asia",
      "level": 3,
      "bpm": 86,
      "beats_per_bar": 3,
      "key_signature": "C",
      "time_signature": "3/4",
      "groove": "ballad_pulse",
      "scale_tag": "Korean Pentatonic Waltz (3/4)",
      "recommended_inst": MusicTheory.instrumentDizi,
      "story": "Korea's cherished folk anthem in gentle 3/4 swaying rhythm — lyrical and heartfelt on Dizi, Flute, Violin, or Singing!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 60, "beats": 1.5, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.5, "chord": "G"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 3.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.5, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
      ],
    },
    <String, dynamic>{
      "id": "andalusian_flamenco",
      "title": "Andalusian Sunset (Flamenco)",
      "culture": "Spain",
      "region": "latin_spain",
      "level": 3,
      "bpm": 106,
      "beats_per_bar": 4,
      "key_signature": "Am",
      "time_signature": "4/4",
      "groove": "island_strum",
      "scale_tag": "Spanish Phrygian Dominant",
      "recommended_inst": MusicTheory.instrumentGuitar,
      "story": "Fiery Andalusian Guitar riff using the signature E – F – G# – A Flamenco scale!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "E"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 68, "beats": 1.0, "chord": "E"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 68, "beats": 1.0, "chord": "E"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "E"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 68, "beats": 1.0, "chord": "E"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "E"},
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "E"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 68, "beats": 1.0, "chord": "E"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 64, "beats": 2.0, "chord": "E"},
      ],
    },
    <String, dynamic>{
      "id": "midnight_hijaz_dance",
      "title": "Midnight Oasis (Maqam Hijaz)",
      "culture": "Middle East",
      "region": "india_mideast",
      "level": 3,
      "bpm": 104,
      "beats_per_bar": 4,
      "key_signature": "Dm",
      "time_signature": "4/4",
      "groove": "upbeat_bounce",
      "scale_tag": "Arabic Maqam Hijaz",
      "recommended_inst": MusicTheory.instrumentFlute,
      "story": "Lively Middle Eastern dance tune built on Maqam Hijaz (D – Eb – F# – G – A) — dramatic, warm, and super fun to groove!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "D"},
        <String, dynamic>{"midi": 63, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 66, "beats": 1.0, "chord": "D"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "D"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 66, "beats": 1.0, "chord": "D"},
        <String, dynamic>{"midi": 63, "beats": 1.0, "chord": "Dm"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "D"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "D"},
        <String, dynamic>{"midi": 70, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "D"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 66, "beats": 1.0, "chord": "D"},
        <String, dynamic>{"midi": 63, "beats": 1.0, "chord": "Dm"},
        <String, dynamic>{"midi": 62, "beats": 2.0, "chord": "D"},
      ],
    },
    <String, dynamic>{
      "id": "koriko_bakery_waltz",
      "title": "Koriko Bakery Waltz",
      "culture": "Storybook Pop Waltz",
      "region": "jazz_pop",
      "level": 3,
      "bpm": 98,
      "beats_per_bar": 3,
      "key_signature": "C",
      "time_signature": "3/4",
      "groove": "ballad_pulse",
      "scale_tag": "Whimsical 3/4 Pop Waltz",
      "recommended_inst": MusicTheory.instrumentPiano,
      "story": "A breezy seaside-bakery 3/4 waltz inspired by animated storybook soundtracks — gliding over C – G – Am – F!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 71, "beats": 2.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 69, "beats": 2.0, "chord": "F"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 60, "beats": 3.0, "chord": "C"},
      ],
    },
    <String, dynamic>{
      "id": "greensleeves_folk",
      "title": "Greensleeves",
      "culture": "England / Renaissance",
      "region": "europe_celtic",
      "level": 3,
      "bpm": 92,
      "beats_per_bar": 3,
      "key_signature": "Am",
      "time_signature": "3/4",
      "groove": "ballad_pulse",
      "scale_tag": "A Minor Melodic Ballad",
      "recommended_inst": MusicTheory.instrumentViolin,
      "story": "Timeless Tudor melody that sounds stunning on Violin, Cello, Flute, Guitar, and Piano!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 72, "beats": 2.0, "chord": "Am"},
        <String, dynamic>{"midi": 74, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 76, "beats": 1.5, "chord": "C"},
        <String, dynamic>{"midi": 77, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 76, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 74, "beats": 2.0, "chord": "G"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 72, "beats": 2.0, "chord": "Am"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 69, "beats": 1.5, "chord": "Am"},
        <String, dynamic>{"midi": 68, "beats": 0.5, "chord": "E"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 71, "beats": 2.0, "chord": "E"},
      ],
    },

    // ==================== LEVEL 4: SHOWPIECES & VIRTUOSO FUN ====================
    <String, dynamic>{
      "id": "celtic_meadow_jig",
      "title": "Swallowtail Meadow (Celtic Jig)",
      "culture": "Ireland & Scotland",
      "region": "europe_celtic",
      "level": 4,
      "bpm": 118,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove": "upbeat_bounce",
      "scale_tag": "Irish Dorian Dance",
      "recommended_inst": MusicTheory.instrumentFlute,
      "story": "Spirited Celtic fiddle & flute dance tune full of bouncing Dorian leaps!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 62, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 74, "beats": 1.5, "chord": "Dm"},
        <String, dynamic>{"midi": 72, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 71, "beats": 0.5, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "Dm"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 62, "beats": 2.0, "chord": "Dm"},
      ],
    },
    <String, dynamic>{
      "id": "raga_bhairav_sunrise",
      "title": "Sunrise Over Jaipur (Raga Bhairav)",
      "culture": "India",
      "region": "india_mideast",
      "level": 4,
      "bpm": 92,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "prefer_flats": true,
      "groove": "ballad_pulse",
      "scale_tag": "Hindustani Raga Bhairav",
      "recommended_inst": MusicTheory.instrumentViolin,
      "story": "An expressive Hindustani dawn melody using Raga Bhairav's signature komal Re (Db) and komal Dha (Ab) intervals!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 61, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 1.5, "chord": "C"},
        <String, dynamic>{"midi": 68, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 72, "beats": 2.0, "chord": "C"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 68, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 64, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 61, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
      ],
    },
    <String, dynamic>{
      "id": "blues_trumpet_shuffle",
      "title": "French Quarter Blues Shuffle",
      "culture": "USA / Jazz-Blues",
      "region": "jazz_pop",
      "level": 4,
      "bpm": 108,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "prefer_flats": true,
      "groove": "upbeat_bounce",
      "scale_tag": "C Blues Hexatonic (b5 Blue Note!)",
      "recommended_inst": MusicTheory.instrumentTrumpet,
      "story": "Funky 12-bar-style Blues hook packing the juicy F# Blue Note — irresistible on Trumpet, Guitar & Piano!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 60, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 63, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 66, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 1.5, "chord": "C"},
        <String, dynamic>{"midi": 63, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 66, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 70, "beats": 1.0, "chord": "G7"},
        <String, dynamic>{"midi": 72, "beats": 1.5, "chord": "C"},
        <String, dynamic>{"midi": 70, "beats": 0.5, "chord": "G7"},
        <String, dynamic>{"midi": 67, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 66, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 65, "beats": 0.5, "chord": "F"},
        <String, dynamic>{"midi": 63, "beats": 0.5, "chord": "C"},
        <String, dynamic>{"midi": 60, "beats": 2.0, "chord": "C"},
      ],
    },
    <String, dynamic>{
      "id": "pachelbel_pop_canon",
      "title": "Pop Canon Crossover (2 Octaves)",
      "culture": "Baroque / Modern Pop",
      "region": "jazz_pop",
      "level": 4,
      "bpm": 92,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove": "pop_four",
      "scale_tag": "2-Octave C Major Pop Crossover",
      "recommended_inst": MusicTheory.instrumentPiano,
      "story": "The famous Canon progression behind dozens of modern pop songs — stretching cleanly across Bass & Treble octaves!",
      "notes": <dynamic>[
        <String, dynamic>{"midi": 72, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 71, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "Am"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "Em"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "Em"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 60, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 64, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 55, "beats": 1.0, "chord": "C"},
        <String, dynamic>{"midi": 65, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 69, "beats": 1.0, "chord": "F"},
        <String, dynamic>{"midi": 67, "beats": 1.0, "chord": "G"},
        <String, dynamic>{"midi": 72, "beats": 2.0, "chord": "C"},
      ],
    },
  ];

  /// Optional override for the imported-songs source (tests / alternate storage).
  /// Defaults to `SheetMusicScanner.loadImportedSongs()` (`imported_songs.json`).
  static List<Map<String, dynamic>> Function()? importedSongsProvider;

  static List<Map<String, dynamic>> _loadImported() {
    try {
      final provider = importedSongsProvider;
      final List<Map<String, dynamic>> raw =
          provider != null ? provider() : SheetMusicScanner.loadImportedSongs();
      return [for (final s in raw) deepCopyMap(s)];
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  static List<Map<String, dynamic>> getAllSongs() {
    final all = <Map<String, dynamic>>[];
    all.addAll(_loadImported());
    for (final s in songs) {
      all.add(deepCopyMap(s));
    }
    return all;
  }

  static Map<String, dynamic> getSong(String songId) {
    for (final s in _loadImported()) {
      if ('${s["id"]}' == songId) return s;
    }
    for (final s in songs) {
      if ('${s["id"]}' == songId) return deepCopyMap(s);
    }
    return deepCopyMap(songs[0]);
  }

  static List<Map<String, dynamic>> filterSongs(
      [int levelFilter = 0, String regionFilter = "all"]) {
    final out = <Map<String, dynamic>>[];
    for (final s in getAllSongs()) {
      if (levelFilter > 0 && _toInt(s["level"]) != levelFilter) continue;
      if (regionFilter != "all" && '${s["region"]}' != regionFilter) continue;
      out.add(s);
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // User-song persistence conveniences (delegated to SheetMusicScanner).
  // ---------------------------------------------------------------------------

  /// Returns a deep copy of [song] whose `lh_events` holds the existing non-empty
  /// `lh_events`, or else [buildLhEventsForSong] (explicit `lh_notes` or auto bass).
  static Map<String, dynamic> ensureLeftHandEvents(Map<String, dynamic> song,
      [String instrumentId = MusicTheory.instrumentPiano]) {
    final out = deepCopyMap(song);
    final existing = out["lh_events"];
    if (existing is List && existing.isNotEmpty) return out;
    out["lh_events"] = buildLhEventsForSong(out, instrumentId);
    return out;
  }

  /// Alias of `SheetMusicScanner.loadImportedSongs([path])`.
  static List<Map<String, dynamic>> loadUserSongs([String? path]) =>
      SheetMusicScanner.loadImportedSongs(path);

  /// Alias of `SheetMusicScanner.saveImportedSong(...)`.
  static Map<String, dynamic> saveUserSong(String title, List notes,
          {int bpm = 96, String clef = "treble", String? path}) =>
      SheetMusicScanner.saveImportedSong(title, notes,
          bpm: bpm, clef: clef, path: path);

  /// Alias of `SheetMusicScanner.deleteImportedSong(songId, [path])`.
  static bool deleteUserSong(String songId, [String? path]) =>
      SheetMusicScanner.deleteImportedSong(songId, path);

  /// Builds a playable timed event array adapted cleanly into the active instrument's natural range!
  /// Preserves rests (midi = -1, is_rest = true), ties (tied_to_next), beats/dur, chords & 0-indexed bars.
  static List<Map<String, dynamic>> buildPlayableEvents(
          String songId, String instrumentId) =>
      buildPlayableEventsForSong(getSong(songId), instrumentId);

  /// Dart convenience: [buildPlayableEvents] for an in-memory song map
  /// (e.g. a freshly composed/imported song that is not in the catalog).
  static List<Map<String, dynamic>> buildPlayableEventsForSong(
      Map<String, dynamic> song, String instrumentId) {
    final List<dynamic> raw = (song["notes"] as List?) ?? <dynamic>[];
    final bpb = math.max(2, _toInt(song["beats_per_bar"] ?? 4));

    // Compute octave shift via active InstrumentModule (skips rests so midi = -1 never biases range!)
    final shift = InstrumentRegistry.getModule(instrumentId).songbookShift(raw);

    final out = <Map<String, dynamic>>[];
    var beatCursor = 0.0;
    for (final rawN in raw) {
      final n = rawN as Map;
      final evBeat = n.containsKey("beat") ? _toDouble(n["beat"]) : beatCursor;
      final dur = _toDouble(n["beats"] ?? n["dur"] ?? 1.0);
      final isRest = _toBool(n["is_rest"] ?? false) ||
          (_toInt(n["midi"] ?? -1) < 0 && !n.containsKey("midis"));
      final barIdx = (math.max(0.0, evBeat) / bpb.toDouble()).floor();
      final chordStr = '${n["chord"] ?? "C"}';
      final tied = _toBool(n["tied_to_next"] ?? false);

      if (isRest) {
        out.add(<String, dynamic>{
          "beat": evBeat,
          "beats": dur,
          "dur": dur,
          "midi": -1,
          "is_rest": true,
          "tied_to_next": false,
          "chord": chordStr,
          "bar": barIdx,
          "label": "Rest",
          "hit": false,
          "missed": false,
          "guide_played": false,
        });
      } else {
        final m = (_toInt(n["midi"] ?? 60) + shift).clamp(36, 86);
        final item = <String, dynamic>{
          "beat": evBeat,
          "beats": dur,
          "dur": dur,
          "midi": m,
          "is_rest": false,
          "tied_to_next": tied,
          "chord": chordStr,
          "bar": barIdx,
          "label": MusicTheory.midiToFullName(m),
          "hit": false,
          "missed": false,
          "guide_played": false,
        };
        if (n.containsKey("midis")) {
          final adaptedMidis = <int>[];
          final List<dynamic> rawMs = (n["midis"] as List?) ?? <dynamic>[];
          for (final rm in rawMs) {
            final mv = _toInt(rm);
            if (mv >= 0) adaptedMidis.add((mv + shift).clamp(36, 86));
          }
          if (adaptedMidis.isNotEmpty) {
            adaptedMidis.sort();
            item["midis"] = adaptedMidis;
            item["midi"] = adaptedMidis[adaptedMidis.length - 1];
            item["label"] = MusicTheory.midiToFullName(item["midi"] as int);
          }
        }
        out.add(item);
      }
      beatCursor = evBeat + dur;
    }
    return out;
  }

  /// Builds Bass-Clef Left-Hand events for Two-Hand Piano Mode!
  /// Uses explicit "lh_notes" when authored (or imported via MusicXML/MIDI), or automatically
  /// synthesizes a musical Bass-Clef accompaniment (C2..G3) from bar-by-bar chord symbols so
  /// EVERY song in Mulingo works seamlessly in Two-Hand Piano Mode!
  static List<Map<String, dynamic>> buildLhEvents(String songId,
          [String instrumentId = MusicTheory.instrumentPiano]) =>
      buildLhEventsForSong(getSong(songId), instrumentId);

  /// Dart convenience: [buildLhEvents] for an in-memory song map.
  static List<Map<String, dynamic>> buildLhEventsForSong(
      Map<String, dynamic> song,
      [String instrumentId = MusicTheory.instrumentPiano]) {
    final bpb = math.max(2, _toInt(song["beats_per_bar"] ?? 4));
    final List<dynamic> rawLh = (song["lh_notes"] as List?) ?? <dynamic>[];
    final out = <Map<String, dynamic>>[];

    if (rawLh.isNotEmpty) {
      var beatCursor = 0.0;
      for (final rawN in rawLh) {
        final n = rawN as Map;
        final evBeat =
            n.containsKey("beat") ? _toDouble(n["beat"]) : beatCursor;
        final dur = _toDouble(n["beats"] ?? n["dur"] ?? 1.0);
        final barIdx = (math.max(0.0, evBeat) / bpb.toDouble()).floor();
        final tied = _toBool(n["tied_to_next"] ?? false);
        var isRest = _toBool(n["is_rest"] ?? false);

        final midis = <int>[];
        if (!isRest) {
          if (n.containsKey("midis")) {
            final List<dynamic> rawMs = (n["midis"] as List?) ?? <dynamic>[];
            for (final rm in rawMs) {
              final mv = _toInt(rm);
              if (mv >= 0) midis.add(mv.clamp(28, 62));
            }
          }
          if (midis.isEmpty) {
            final sm = _toInt(n["midi"] ?? -1);
            if (sm >= 0) midis.add(sm.clamp(28, 62));
          }
          midis.sort();
          if (midis.isEmpty) isRest = true;
        }

        final primaryMidi = isRest ? -1 : midis[0];
        out.add(<String, dynamic>{
          "beat": evBeat,
          "beats": dur,
          "dur": dur,
          "midi": primaryMidi,
          "midis": midis,
          "is_rest": isRest,
          "tied_to_next": isRest ? false : tied,
          "bar": barIdx,
          "label": isRest ? "Rest" : MusicTheory.midiToFullName(primaryMidi),
          "hit": false,
          "missed": false,
          "guide_played": false,
        });
        beatCursor = evBeat + dur;
      }
      return out;
    }

    // Auto-synthesize warm Bass-Clef LH accompaniment (C2=36 .. G3=55) from chord progression!
    final rhEv = buildPlayableEventsForSong(song, instrumentId);
    if (rhEv.isEmpty) return out;

    var maxEnd = 0.0;
    for (final ev in rhEv) {
      maxEnd = math.max(maxEnd, _toDouble(ev["beat"]) + _toDouble(ev["dur"]));
    }
    final totalBars = math.max(
        1, (math.max(0.001, maxEnd - 0.001) / bpb.toDouble()).ceil());

    for (var b = 0; b < totalBars; b++) {
      final barStart = (b * bpb).toDouble();
      final ch0 = _chordAtBeat(rhEv, barStart);
      final v0 = _bassVoicingForChord(ch0);
      final root0 = v0["root"] as int;
      final dyad0 = v0["open_fifth"] as List<int>;
      final upper0 = v0["upper_pair"] as List<int>;

      if (bpb == 3) {
        // Warm 3/4 waltz accompaniment: Bass root on beat 1, chord on beats 2 & 3!
        if (b == totalBars - 1) {
          _appendLhEv(out, barStart, 3.0, dyad0, b);
        } else {
          _appendLhEv(out, barStart, 1.0, <int>[root0], b);
          final ch1 = _chordAtBeat(rhEv, barStart + 1.0);
          final v1 = _bassVoicingForChord(ch1);
          _appendLhEv(out, barStart + 1.0, 1.0, v1["upper_pair"] as List<int>, b);
          final ch2 = _chordAtBeat(rhEv, barStart + 2.0);
          final v2 = _bassVoicingForChord(ch2);
          _appendLhEv(out, barStart + 2.0, 1.0, v2["upper_pair"] as List<int>, b);
        }
      } else if (bpb == 2) {
        _appendLhEv(out, barStart, 1.0, <int>[root0], b);
        final chB1 = _chordAtBeat(rhEv, barStart + 1.0);
        final vB1 = _bassVoicingForChord(chB1);
        _appendLhEv(out, barStart + 1.0, 1.0, vB1["upper_pair"] as List<int>, b);
      } else {
        // Warm 4/4 accompaniment: Bass root+5th on Beat 1 (half), chord/new bass on Beat 3 (half)!
        _appendLhEv(out, barStart, 2.0, dyad0, b);
        final beat3 = barStart + 2.0;
        final chHalf = _chordAtBeat(rhEv, beat3);
        if (chHalf != ch0) {
          final vh = _bassVoicingForChord(chHalf);
          _appendLhEv(out, beat3, 2.0, vh["open_fifth"] as List<int>, b);
        } else {
          _appendLhEv(out, beat3, 2.0, upper0, b);
        }
      }
    }
    return out;
  }

  static void _appendLhEv(List<Map<String, dynamic>> out, double evBeat,
      double dur, List<int> midisIn, int barIdx) {
    final sorted = List<int>.from(midisIn)..sort();
    final primary = sorted.isNotEmpty ? sorted[0] : 48;
    out.add(<String, dynamic>{
      "beat": evBeat,
      "beats": dur,
      "dur": dur,
      "midi": primary,
      "midis": sorted,
      "is_rest": false,
      "tied_to_next": false,
      "bar": barIdx,
      "label": MusicTheory.midiToFullName(primary),
      "hit": false,
      "missed": false,
      "guide_played": false,
    });
  }

  static String _chordAtBeat(
      List<Map<String, dynamic>> eventsList, double targetBeat) {
    var found = "";
    for (final ev in eventsList) {
      final eb = _toDouble(ev["beat"] ?? 0.0);
      final ch = '${ev["chord"] ?? ""}';
      if (eb <= targetBeat + 0.05) {
        if (ch.isNotEmpty) found = ch;
      } else {
        break;
      }
    }
    if (found.isEmpty) {
      for (final ev2 in eventsList) {
        final ch2 = '${ev2["chord"] ?? ""}';
        if (ch2.isNotEmpty) return ch2;
      }
      return "C";
    }
    return found;
  }

  /// Produces comfortable Bass-Clef voicings strictly within C2 (36) .. G3 (55)
  static Map<String, dynamic> _bassVoicingForChord(String chordSym) {
    final rawM = MusicTheory.chordSymbolToMidis(chordSym, 2);
    var root = rawM.isNotEmpty ? rawM[0] : 48;
    while (root > 48) {
      root -= 12;
    }
    while (root < 36) {
      root += 12;
    }

    var thirdIv = 4;
    if (rawM.length >= 2) {
      final diff = MusicTheory.posMod(rawM[1] - rawM[0], 12);
      if (diff == 3 || diff == 4 || diff == 5) thirdIv = diff;
    }

    final fifth = (root + 7).clamp(36, 55);
    final third = (root + thirdIv).clamp(36, 55);
    final openFifth = <int>[root, fifth];
    var upperPair = <int>[root, fifth];
    if (third != fifth) upperPair = <int>[third, fifth];
    return <String, dynamic>{
      "root": root,
      "open_fifth": openFifth,
      "upper_pair": upperPair,
    };
  }

  // ---------------------------------------------------------------------------
  // Internal conversion helpers
  // ---------------------------------------------------------------------------

  static int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is bool) return v ? 1 : 0;
    if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? 0;
    return 0;
  }

  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is bool) return v ? 1.0 : 0.0;
    if (v is String) return double.tryParse(v) ?? 0.0;
    return 0.0;
  }

  static bool _toBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) return v.isNotEmpty;
    return v != null;
  }
}

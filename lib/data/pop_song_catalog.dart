// Dart port of scripts/core/pop_song_catalog.gd
//
// Full Multi-Section Pop Song Blueprints (Verse -> Pre-Chorus -> Chorus)
// built around the real-world chord formulas, grooves, and syncopated pop melodies
// that unlock hundreds of pop hits!
// Every song is authored in Key of C (transposable to ANY key with automatic Capo guidance
// and transposed key signatures + syncopated melody_events with beamed eighths, rests & ties!).

// ignore_for_file: prefer_single_quotes

import '../core/music_theory.dart';

class PopSongCatalog {
  PopSongCatalog._();

  static const List<String> majorKeysByPc = <String>[
    "C", "Db", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B", //
  ];
  static const List<String> minorKeysByPc = <String>[
    "Cm", "C#m", "Dm", "Ebm", "Em", "Fm", "F#m", "Gm", "Abm", "Am", "Bbm", "Bm", //
  ];

  /// Built-in catalog (read-only, like the GDScript `const SONGS`).
  /// [getSong] returns a mutable deep copy.
  static const List<Map<String, dynamic>> songs = <Map<String, dynamic>>[
    <String, dynamic>{
      "id": "starlight_anthem",
      "title": "Starlight Anthem",
      "vibe": "Stadium Pop Hit (I – V – vi – IV)",
      "bpm": 106,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove_id": "pop_four",
      "tip": "The world's most famous 4-chord pop progression! Used in hundreds of pop choruses!",
      "sections": <dynamic>[
        <String, dynamic>{
          "id": "verse",
          "name": "Verse",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "C", "roman": "I", "melody": <dynamic>[64, 64, 67, 64],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 64},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 3.0, "beats": 0.5, "midi": 64, "tied_to_next": true},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": 64},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[62, 62, 67, 62],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.0, "midi": 62},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 62},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 2.0, "beats": 1.0, "midi": 62},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "Am", "roman": "vi", "melody": <dynamic>[64, 64, 69, 67],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 69},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 67},
              ],
            },
            <String, dynamic>{
              "chord": "F", "roman": "IV", "melody": <dynamic>[65, 65, 64, 60],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.0, "midi": 65},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.0, "beats": 1.5, "midi": 60},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
              ],
            },
          ],
        },
        <String, dynamic>{
          "id": "prechorus",
          "name": "Pre-Chorus",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "Dm", "roman": "ii", "melody": <dynamic>[65, 69, 65, 62],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 69},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 2.5, "beats": 1.5, "midi": 62},
              ],
            },
            <String, dynamic>{
              "chord": "Am", "roman": "vi", "melody": <dynamic>[64, 69, 67, 64],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 67},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "F", "roman": "IV", "melody": <dynamic>[65, 69, 72, 69],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 72},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 69},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[67, 71, 74, 71],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 71},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 74},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 71},
                <String, dynamic>{"beat": 3.0, "beats": 0.5, "midi": -1, "is_rest": true},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": 72, "tied_to_next": true},
              ],
            },
          ],
        },
        <String, dynamic>{
          "id": "chorus",
          "name": "Chorus",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "C", "roman": "I", "melody": <dynamic>[72, 72, 74, 72],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 72},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 74},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 72},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[71, 71, 74, 71],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 71},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 71},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 74},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 71},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "Am", "roman": "vi", "melody": <dynamic>[69, 69, 72, 69],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 72},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 69},
              ],
            },
            <String, dynamic>{
              "chord": "F", "roman": "IV", "melody": <dynamic>[69, 67, 65, 64],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 65},
                <String, dynamic>{"beat": 2.0, "beats": 1.5, "midi": 64},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
              ],
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      "id": "seaside_summer",
      "title": "Seaside Summer",
      "vibe": "Acoustic Island Pop (Island Strum D-D-U-U-D-U)",
      "bpm": 98,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove_id": "island_strum",
      "tip": "Master the Island Strum on C – G – Am – Fmaj7 to unlock countless acoustic & ukulele pop hits!",
      "sections": <dynamic>[
        <String, dynamic>{
          "id": "verse",
          "name": "Verse",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "C", "roman": "I", "melody": <dynamic>[64, 67, 64, 60],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.0, "midi": 64},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 64, "tied_to_next": true},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": -1, "is_rest": true},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 60},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[62, 67, 62, 59],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 62},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 62},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 59},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 59},
              ],
            },
            <String, dynamic>{
              "chord": "Am7", "roman": "vi7", "melody": <dynamic>[64, 67, 69, 67],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 69},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 3.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "Fmaj7", "roman": "IVmaj7", "melody": <dynamic>[64, 65, 69, 67],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 69},
                <String, dynamic>{"beat": 2.0, "beats": 1.5, "midi": 67},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
              ],
            },
          ],
        },
        <String, dynamic>{
          "id": "chorus",
          "name": "Chorus",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "Cadd9", "roman": "Iadd9", "melody": <dynamic>[74, 72, 67, 64],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 74},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 64, "tied_to_next": true},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 64},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[71, 69, 67, 62],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 71},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 67},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 62},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "Am", "roman": "vi", "melody": <dynamic>[72, 69, 64, 67],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.0, "midi": 72},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": -1, "is_rest": true},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 67},
              ],
            },
            <String, dynamic>{
              "chord": "F", "roman": "IV", "melody": <dynamic>[69, 65, 64, 60],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 64},
                <String, dynamic>{"beat": 2.0, "beats": 2.0, "midi": 60},
              ],
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      "id": "sunset_boulevard",
      "title": "Sunset Boulevard",
      "vibe": "Emotional Pop Ballad (vi – IV – I – V)",
      "bpm": 82,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove_id": "ballad_pulse",
      "tip": "Starting on the Minor vi chord creates that dramatic, emotional modern pop ballad feel!",
      "sections": <dynamic>[
        <String, dynamic>{
          "id": "verse",
          "name": "Verse",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "Am", "roman": "vi", "melody": <dynamic>[69, 64, 67, 64],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 69},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.0, "beats": 1.0, "midi": 67},
                <String, dynamic>{"beat": 3.0, "beats": 0.5, "midi": 64, "tied_to_next": true},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": 64},
              ],
            },
            <String, dynamic>{
              "chord": "Fmaj7", "roman": "IVmaj7", "melody": <dynamic>[69, 65, 64, 60],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.0, "midi": 69},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.0, "beats": 1.0, "midi": 60},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "C", "roman": "I", "melody": <dynamic>[67, 64, 62, 60],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": -1, "is_rest": true},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 64},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 62},
                <String, dynamic>{"beat": 2.5, "beats": 1.5, "midi": 60},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[67, 62, 64, 62],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 67},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 62},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 62},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
              ],
            },
          ],
        },
        <String, dynamic>{
          "id": "chorus",
          "name": "Chorus",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "Am", "roman": "vi", "melody": <dynamic>[72, 72, 71, 69],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.0, "midi": 72},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 71, "tied_to_next": true},
                <String, dynamic>{"beat": 2.0, "beats": 1.0, "midi": 71},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 69},
              ],
            },
            <String, dynamic>{
              "chord": "F", "roman": "IV", "melody": <dynamic>[72, 72, 69, 65],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 72},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 2.0, "beats": 1.0, "midi": 69},
                <String, dynamic>{"beat": 3.0, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "C", "roman": "I", "melody": <dynamic>[72, 74, 76, 72],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 74},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 76},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 72},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[74, 71, 69, 67],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.0, "midi": 74},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 71},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 2.0, "beats": 2.0, "midi": 67},
              ],
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      "id": "neon_dancefloor",
      "title": "Neon Dancefloor",
      "vibe": "Upbeat Synth-Pop (I – vi – IV – V)",
      "bpm": 114,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove_id": "upbeat_bounce",
      "tip": "The timeless doo-wop & retro-pop groove — super fun on piano, guitar, ukulele, or strings!",
      "sections": <dynamic>[
        <String, dynamic>{
          "id": "verse",
          "name": "Verse",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "C", "roman": "I", "melody": <dynamic>[67, 64, 67, 72],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": -1, "is_rest": true},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 2.5, "beats": 1.5, "midi": 72},
              ],
            },
            <String, dynamic>{
              "chord": "Am", "roman": "vi", "melody": <dynamic>[69, 64, 69, 72],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": -1, "is_rest": true},
                <String, dynamic>{"beat": 2.0, "beats": 1.0, "midi": 69},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 72},
              ],
            },
            <String, dynamic>{
              "chord": "F", "roman": "IV", "melody": <dynamic>[69, 65, 69, 72],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 69},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 72, "tied_to_next": true},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 72},
              ],
            },
            <String, dynamic>{
              "chord": "G7", "roman": "V7", "melody": <dynamic>[71, 67, 71, 74],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 71},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 71},
                <String, dynamic>{"beat": 2.0, "beats": 1.5, "midi": 74},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
              ],
            },
          ],
        },
        <String, dynamic>{
          "id": "chorus",
          "name": "Chorus",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "C", "roman": "I", "melody": <dynamic>[76, 74, 72, 67],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 76},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 74},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 2.0, "beats": 1.5, "midi": 67},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "Am7", "roman": "vi7", "melody": <dynamic>[76, 74, 72, 69],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 76},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 74},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 72},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 69, "tied_to_next": true},
                <String, dynamic>{"beat": 2.5, "beats": 1.5, "midi": 69},
              ],
            },
            <String, dynamic>{
              "chord": "F", "roman": "IV", "melody": <dynamic>[72, 74, 76, 72],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 74},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 76},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 72},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 72},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[74, 74, 71, 67],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 74},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 74},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 71},
                <String, dynamic>{"beat": 2.0, "beats": 1.5, "midi": 67},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
              ],
            },
          ],
        },
      ],
    },
    <String, dynamic>{
      "id": "midnight_rain",
      "title": "Midnight Rain",
      "vibe": "Indie Acoustic Pop (vi – V – IV – V)",
      "bpm": 92,
      "beats_per_bar": 4,
      "key_signature": "C",
      "time_signature": "4/4",
      "groove_id": "island_strum",
      "tip": "Stepping smoothly down from Am -> G -> F -> G gives an effortless indie-pop lift!",
      "sections": <dynamic>[
        <String, dynamic>{
          "id": "verse",
          "name": "Verse",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "Am", "roman": "vi", "melody": <dynamic>[64, 69, 67, 64],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": -1, "is_rest": true},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 69},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 64},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[62, 67, 64, 62],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.0, "midi": 62},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 64, "tied_to_next": true},
                <String, dynamic>{"beat": 2.0, "beats": 1.0, "midi": 64},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 62},
              ],
            },
            <String, dynamic>{
              "chord": "Fmaj7", "roman": "IVmaj7", "melody": <dynamic>[60, 64, 65, 64],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 60},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[62, 67, 71, 67],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 62},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 1.0, "beats": 1.5, "midi": 71},
                <String, dynamic>{"beat": 2.5, "beats": 1.5, "midi": 67},
              ],
            },
          ],
        },
        <String, dynamic>{
          "id": "chorus",
          "name": "Chorus",
          "bars": <dynamic>[
            <String, dynamic>{
              "chord": "Am7", "roman": "vi7", "melody": <dynamic>[72, 69, 67, 69],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 72},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 69},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 69, "tied_to_next": true},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": 69},
              ],
            },
            <String, dynamic>{
              "chord": "Em7", "roman": "iii7", "melody": <dynamic>[71, 67, 64, 67],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.5, "midi": 71},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 2.0, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.5, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 3.0, "beats": 1.0, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "F", "roman": "IV", "melody": <dynamic>[69, 65, 64, 65],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 1.0, "midi": 69},
                <String, dynamic>{"beat": 1.0, "beats": 0.5, "midi": 65},
                <String, dynamic>{"beat": 1.5, "beats": 0.5, "midi": 64},
                <String, dynamic>{"beat": 2.0, "beats": 1.5, "midi": 65},
                <String, dynamic>{"beat": 3.5, "beats": 0.5, "midi": -1, "is_rest": true},
              ],
            },
            <String, dynamic>{
              "chord": "G", "roman": "V", "melody": <dynamic>[67, 71, 74, 71],
              "melody_events": <dynamic>[
                <String, dynamic>{"beat": 0.0, "beats": 0.5, "midi": 67},
                <String, dynamic>{"beat": 0.5, "beats": 0.5, "midi": 71},
                <String, dynamic>{"beat": 1.0, "beats": 1.0, "midi": 74},
                <String, dynamic>{"beat": 2.0, "beats": 2.0, "midi": 71},
              ],
            },
          ],
        },
      ],
    },
  ];

  static Map<String, dynamic> getSong(String songId) {
    for (final s in songs) {
      if ('${s["id"]}' == songId) return _deepCopyMap(s);
    }
    return _deepCopyMap(songs[0]);
  }

  static String getTransposedKeySignature(String baseKey, int transposeSemis) {
    var clean = baseKey.trim();
    if (clean.isEmpty) clean = "C";
    final isMinor = clean.endsWith("m");
    final rootPart = isMinor ? clean.substring(0, clean.length - 1) : clean;
    const pcMap = <String, int>{
      "C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, //
      "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10,
      "Bb": 10, "B": 11,
    };
    final basePc = pcMap[rootPart] ?? 0;
    final newPc = _posmod(basePc + transposeSemis, 12);
    return isMinor ? minorKeysByPc[newPc] : majorKeysByPc[newPc];
  }

  /// Flattens the selected song (or a single looped section) into transposed playable bars!
  /// 100% backward-compatible ("melody": `List<int>` preserved) + transposed syncopated
  /// "melody_events" (preserving rests, ties & beamed eighths) + "transposed_key_signature"!
  static List<Map<String, dynamic>> buildChart(String songId,
      [int transposeSemis = 0, String sectionFilter = "all"]) {
    final song = getSong(songId);
    final baseKey = '${song["key_signature"] ?? "C"}';
    final transposedKey = getTransposedKeySignature(baseKey, transposeSemis);
    final out = <Map<String, dynamic>>[];

    for (final rawSec in (song["sections"] as List?) ?? <dynamic>[]) {
      final sec = rawSec as Map;
      final secId = '${sec["id"]}';
      if (sectionFilter != "all" && secId != sectionFilter) continue;
      final secName = '${sec["name"]}';
      for (final rawBar in (sec["bars"] as List?) ?? <dynamic>[]) {
        final bar = rawBar as Map;
        final baseChord = '${bar["chord"]}';
        final displayChord =
            MusicTheory.transposeChordSymbol(baseChord, transposeSemis);
        final mel = <int>[];
        for (final m in (bar["melody"] as List?) ?? <dynamic>[]) {
          mel.add(_toInt(m) + transposeSemis);
        }

        final melEvents = <Map<String, dynamic>>[];
        final List<dynamic> rawEvents =
            (bar["melody_events"] as List?) ?? <dynamic>[];
        if (rawEvents.isNotEmpty) {
          var beatCursor = 0.0;
          for (final rawEv in rawEvents) {
            final ev = rawEv as Map;
            final evBeat =
                ev.containsKey("beat") ? _toDouble(ev["beat"]) : beatCursor;
            final dur = _toDouble(ev["beats"] ?? ev["dur"] ?? 1.0);
            final isRest =
                _toBool(ev["is_rest"] ?? false) || _toInt(ev["midi"] ?? -1) < 0;
            final evMidi = isRest ? -1 : (_toInt(ev["midi"]) + transposeSemis);
            melEvents.add(<String, dynamic>{
              "beat": evBeat,
              "beats": dur,
              "dur": dur,
              "midi": evMidi,
              "is_rest": isRest,
              "tied_to_next":
                  isRest ? false : _toBool(ev["tied_to_next"] ?? false),
              "chord": displayChord,
            });
            beatCursor = evBeat + dur;
          }
        } else {
          for (var i = 0; i < mel.length; i++) {
            melEvents.add(<String, dynamic>{
              "beat": i.toDouble(),
              "beats": 1.0,
              "dur": 1.0,
              "midi": mel[i],
              "is_rest": false,
              "tied_to_next": false,
              "chord": displayChord,
            });
          }
        }

        out.add(<String, dynamic>{
          "section_id": secId,
          "section_name": secName,
          "base_chord": baseChord,
          "chord": displayChord,
          "roman": '${bar["roman"]}',
          "melody": mel,
          "melody_events": melEvents,
          "transposed_key_signature": transposedKey,
          "hit": false,
        });
      }
    }
    return out;
  }

  /// Convenience helper: flattens all bars' transposed syncopated melody_events with global beats & bar indices!
  static List<Map<String, dynamic>> buildMelodyEvents(String songId,
      [int transposeSemis = 0, String sectionFilter = "all"]) {
    final chart = buildChart(songId, transposeSemis, sectionFilter);
    final out = <Map<String, dynamic>>[];
    for (var barI = 0; barI < chart.length; barI++) {
      final bar = chart[barI];
      final barOffset = (barI * 4).toDouble();
      final List<dynamic> evs = (bar["melody_events"] as List?) ?? <dynamic>[];
      for (final rawEv in evs) {
        final ev = rawEv as Map;
        final isRest =
            _toBool(ev["is_rest"] ?? false) || _toInt(ev["midi"] ?? -1) < 0;
        final mv = isRest ? -1 : _toInt(ev["midi"]);
        out.add(<String, dynamic>{
          "beat": barOffset + _toDouble(ev["beat"] ?? 0.0),
          "beats": _toDouble(ev["beats"] ?? 1.0),
          "dur": _toDouble(ev["dur"] ?? ev["beats"] ?? 1.0),
          "midi": mv,
          "is_rest": isRest,
          "tied_to_next": isRest ? false : _toBool(ev["tied_to_next"] ?? false),
          "chord": '${ev["chord"] ?? bar["chord"] ?? "C"}',
          "bar": barI,
          "label": isRest ? "Rest" : MusicTheory.midiToFullName(mv),
          "hit": false,
          "missed": false,
        });
      }
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // GDScript-style helpers
  // ---------------------------------------------------------------------------

  static int _posmod(int a, int b) => ((a % b) + b) % b;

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

  static Map<String, dynamic> _deepCopyMap(Map src) => <String, dynamic>{
        for (final e in src.entries) '${e.key}': _deepCopy(e.value),
      };

  static dynamic _deepCopy(dynamic v) {
    if (v is Map) return _deepCopyMap(v);
    if (v is List) return <dynamic>[for (final x in v) _deepCopy(x)];
    return v;
  }
}

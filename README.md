# Mulingo

> **Note: AI-Generated Project** — This project (code, procedural audio synthesis, custom UI widgets, curriculum, tests, and documentation) was designed and built with AI assistance.

**Gamified music theory, daily pitch training, karaoke vocal coaching, and instrument lessons for kids** — built in **Godot 4** (4.3+) with a **tablet-first landscape layout (1280×800)** (plus desktop & graceful phone scrolling fallback) for **Linux, Windows, macOS, and Android**.

## Screenshots

| Pop Song Workshop (Guitar + Capo Transposer + Island Strum) | Pop Backing Band (2-Octave Piano + Bass/Chord Comping) |
| :---: | :---: |
| ![Pop Songs Guitar Capo](docs/screenshots/21_pop_songs_guitar_capo.png) | ![Pop Songs Piano Band](docs/screenshots/22_pop_songs_piano_band.png) |

| Split-Screen Duet Mode (2 Instruments, Per-Player Difficulty) | Sight-Reading Mode (Hide Keyboard / Read Staff!) |
| :---: | :---: |
| ![Duet Mode](docs/screenshots/16_duet_mode.png) | ![Duet Sight Reading](docs/screenshots/17_duet_sight_reading.png) |

| Learn Path (6 Instruments + Winding Map) | Violin & Cello Teacher Play-Along (Intonation + Metronome) |
| :---: | :---: |
| ![Learn Path](docs/screenshots/01_learn_path.png) | ![Violin Teacher Play-Along](docs/screenshots/08_violin_teacher_play_along.png) |

| Singing Karaoke Mode (Live Pitch Lane + Precision Pitch Meter) | Guitar Chord Combinations (`C → G → Am → F`) |
| :---: | :---: |
| ![Karaoke Pitch Coach](docs/screenshots/09_karaoke_pitch_coach.png) | ![Guitar Chord Combos](docs/screenshots/10_chord_combos_guitar.png) |

| 2-Octave Scales & Grand Staff (`C3 → C5`) | 2-Octave Piano Studio (`C2 – C7` Octave Shift) |
| :---: | :---: |
| ![2-Octave Scale](docs/screenshots/19_multi_octave_2oct_scale.png) | ![2-Octave Piano Studio](docs/screenshots/20_piano_studio_2oct.png) |

| Major & Minor Scale Workout (Staff + Rainbow Keys) | Music Theory & Melody Composer ("Sad / Happy / Festive") |
| :---: | :---: |
| ![Major Scale Piano](docs/screenshots/11_major_scale_piano.png) | ![Melody Composer](docs/screenshots/14_theory_composer_sad.png) |

<details>
<summary>More Screenshots (Theory -> Songwriter Path, Daily Pitch, Ukulele, Piano/Guitar Chords, Singing & Badges)</summary>

| Theory -> Songwriter Path | Family Cloud Sync & Sight-Reading Settings |
| :---: | :---: |
| ![Theory Path](docs/screenshots/15_theory_songwriter_path.png) | ![Profile & Cloud Sync](docs/screenshots/18_profile_cloud_sync.png) |

| Daily Pitch Training Hub | Piano Chord Lesson |
| :---: | :---: |
| ![Daily Pitch Training](docs/screenshots/02_daily_pitch.png) | ![Piano Chord Lesson](docs/screenshots/04_lesson_piano_chords.png) |

| Guitar Chord Lesson | Ukulele Chord Lesson |
| :---: | :---: |
| ![Guitar Chord Lesson](docs/screenshots/05_lesson_guitar_chords.png) | ![Ukulele Chord Lesson](docs/screenshots/13_lesson_ukulele_chords.png) |

| Compact Instrument Switcher | Singing Lesson Pitch Lane |
| :---: | :---: |
| ![Instrument Switcher](docs/screenshots/12_instrument_picker.png) | ![Singing Pitch Lane](docs/screenshots/06_lesson_singing_pitch.png) |

| Tablet Practice Studio (2-Column Ukulele) | Badges & Trophy Shelf |
| :---: | :---: |
| ![Practice Studio](docs/screenshots/03_studio_piano.png) | ![Badges & Trophy Shelf](docs/screenshots/07_badges.png) |

</details>

## What's Included

- **6 Selectable Instruments with Dedicated Components** (compact Duolingo-flag top-bar switcher):
  - **Piano:** Interactive keyboard (`PianoWidget`) with rainbow Boomwhacker note colors, desktop keyboard shortcuts (`A–K`), live musical staff, triad builders, **Chord Combinations** (`C–G–Am–F`, `G–D–Em–C`, `Am–Dm–Em–Am`), and **Major & Minor Scales**.
  - **Guitar:** Interactive 6-string fretboard & chord diagrams (`GuitarFretboardWidget`), Karplus-Strong plucked & strummed acoustic guitar synthesis, open chords (`Em, C, G, D, Am, E, A, Dm, F`), **Chord Combinations** transition trainer with optional metronome, and scales.
  - **Ukulele:** Interactive 4-string Hawaiian koa fretboard (`UkuleleFretboardWidget`, re-entrant `G4–C4–E4–A4` tuning), bright nylon-string Karplus-Strong pluck & strum synthesis, easy 1- & 2-finger open chords (`C, Am, F, G, G7, Dm, Em, A, D`), **Chord Combinations**, and scales.
  - **Violin & Cello:** Custom ebony fingerboards (`BowedStringWidget`) with Suzuki-style colored 1st-position finger tapes (`F1–F4`), bowed string synthesis, Treble/Bass staff reading, **Precision Intonation Pitch Meter** (`PitchMeterWidget`) showing exact cents sharp/flat with teacher-style finger tips (*"slide slightly back toward scroll"* / *"roll forward toward bridge"*), and **Play-Along Mode** with an optional **Metronome toggle** (`48–120 BPM`) plus an end-of-piece Teacher Intonation Report.
  - **Singing (Voice):** Dedicated **Singing Lessons**, live **Vocal Pitch Lane**, precision **Pitch Meter**, vocal range presets (*Kids/Soprano C4–C5*, *Mid/Alto G3–G4*, *Low/Tenor-Bass C3–C4*), and full **Karaoke Mode**.
- **Singing Karaoke Mode, Pitch Meter & YouTube URL Importer:**
  - Scrolling pitch bars + synchronized sing-along lyrics + real-time **Pitch Meter** (`-50c Flat` ← `0c IN TUNE` → `+50c Sharp`).
  - **Automatic Trouble-Note Vocal Coach:** Tracks which lyrics/notes the singer went sharp, flat, or missed, and launches a slowed-down looping coaching drill with a louder guide tone to nail tricky notes.
  - **YouTube URL & Lyrics Import:** Paste a YouTube URL on desktop (uses `yt-dlp` + optional `ffmpeg` + built-in YIN pitch scanner to extract timed lyrics and/or melody pitch contours offline to `user://karaoke_songs/`), paste LRC/WebVTT/plain lyrics directly on any platform (including Android), or use the companion CLI script [tools/import_youtube_song.py](tools/import_youtube_song.py).
- **Dedicated Music Theory & Composition Section (`Theory & Compose` tab):**
  - **Theory -> Songwriter Curriculum:** Guided lessons progressing from *Whole Steps, Half Steps & `#`/`b`* → *Major vs. Minor Moods* → *Tension & Coming Home (`Do–Sol–Do`)* → *Chords & Progressions (`I–IV–V–vi`)* → hands-on composition lessons.
  - **Interactive Melody Composer Lab (`MelodyComposerWidget` & `CompositionEvaluator`):** Rainbow 8-beat piano-roll grid + live Musical Staff + optional backing chords + instrument sound switcher. Includes guided composition challenges (**"Create a Happy Melody!"**, **"Create a Sad Melody!"**, **"Create a Festive Melody!"**, **"Create a Spooky Melody!"**, and **Free Songwriter**), music-theory evaluation feedback, and local song saving (`user://compositions/`).
- **Original Ghibli-Inspired Companions & Warm Storybook Theme:**
  - Warm hand-painted **Koriko seaside-bakery storybook color palette** (parchment cream `#F7F1E3`, Kiki-bow crimson `#C84B4B`, Koriko sky `#4E89AE`, meadow sage `#5A9367`, honey gold `#E3A845`, twilight plum `#6D5B8F`).
  - Ships with two original illustrated storybook companions — **Pip** the Little Black Music Cat (`assets/mascot/pip_*.png`) and **Bramble** the Woodland Melody Spirit (`assets/mascot/bramble_*.png`) — tap the mascot anytime to swap companions with a hop and chime! Also supports drop-in custom PNGs in `user://custom_mascot/`.
- **Pop Song Workshop, Backing Band & Pop Music Bootcamp (`Pop Songs` tab + `Pop Bootcamp` unit):**
  - Designed specifically to take beginners to playing real pop songs across all 6 instruments:
    - **5 Multi-Section Pop Song Charts** (*Starlight Anthem* `I–V–vi–IV`, *Seaside Summer* Island Strum, *Sunset Boulevard* `vi–IV–I–V` Ballad, *Neon Dancefloor* `I–vi–IV–V`, *Midnight Rain* Indie Pop) with **Verse → Pre-Chorus → Chorus**, **Nashville Roman Numerals**, and **Section Looping** (`Full Song` / `Loop Verse` / `Loop Chorus`).
    - **Procedural Pop Backing Band (`AudioEngine`):** Live synthesized **Kick, Snare, Hi-Hat, and Warm Pop Bassline** plus an animated 8-slot eighth-note groove coach (`↓ DOWN / ↑ UP` Island Strum for Guitar/Ukulele, `BASS / CHORD` comping for Piano).
    - **Key Transposer & Automatic Capo Calculator:** Transpose any song to `C, D, Eb, F, G, A, Bb` and instantly see the easiest Guitar/Ukulele Capo fret & open chord shapes (e.g., *Key of Bb → Capo Fret 3 + play easy G, D, Em, C shapes*).
    - **Pop Color Chords & Smooth Inversions:** Learn modern pop staples (`Fmaj7`, `Am7`, `Em7`, `Cadd9`, `G7`, `Dsus4`) plus 1-finger-move Piano inversions (`G/B`, `F/C`) inside the dedicated **Pop Music Bootcamp** unit!
- **Standalone 2-Player Duet Mode (`Duet` tab):**
  - Separate from the lesson plans: **two instruments play simultaneously side-by-side** (e.g., Piano + Ukulele, Violin + Cello, Piano + Guitar) with synchronized 2-lane scrolling notes (`DuetTimelineWidget`) and a live **Harmony!** sync indicator.
  - **Independent Per-Player Instrument & Difficulty (`Easy` / `Medium` / `Hard`):** A beginner can play Easy chord accompaniment while a more advanced partner plays Hard ornamented melody on any of the 6 instruments!
  - Includes 4 arranged duet pieces (*Koriko Seaside Waltz*, *Twinkle Twinkle Harmony*, *Ode to Joy Duet*, *Sunny Canon in C*) plus **Free Jam Duet**, adjustable BPM, optional metronome & guide audio, tablet split-screen touch, dual PC keyboard mappings (`Z–,` for P1 and `Q–I` for P2), live mic support, and an unlockable **Duet Harmony** badge.
- **Multi-Octave Progression & Extended Range Mastery (`Unit: Multi-Octave Mastery`):**
  - Progresses learners well beyond a single octave across every instrument:
    - **Piano:** Full **2-octave interactive keyboard (`C3–C5` / `C4–C6`)** with crimson octave landmarks (`C2–C6`), exact-octave exercises, **2-octave scales & arpeggios**, **Grand Staff (Treble + Bass)** sight-reading, and a 5-octave (`C2–C7`) shifter in the Piano Studio.
    - **Violin & Cello:** Full 4-string crossings spanning **2+ octaves** (`G3–B5` / `C6` on Violin, `C2–D4` / `F4` on Cello), **2-octave scales** (`G Major` / `A Minor` on Violin; `C Major` / `G Major` on Cello), and **3rd/4th position fingerboard expansion** (`BowedStringWidget`).
    - **Guitar & Ukulele:** Dynamic fretboard neck windows (**Frets 1–7** and **Frets 5–11/12**) for **2-octave scales** across all 6 guitar strings (`E2–E4`, `G2–G4`) and up-the-neck ukulele melodies (`C4–A5`).
    - **Singing & Theory:** Extended 1.5-octave vocal register bridges, **Ledger Lines & Grand Staff** lessons, **Wide & Compound Intervals** (`6ths`, `7ths`, `Major 9th`, `Major 10th`, `Perfect 12th`, `Double Octave`), a 3-octave shifter (`C3–C6`) in the Melody Composer, and an unlockable **Multi-Octave Explorer (`2X8`)** badge.
- **Sight-Reading Mode (Hide Keyboard & Visual Cues):**
  - Learners can graduate from visual guides to reading real notes! Toggle **"Hide Keys & Cues (Read Staff)"** directly inside lessons, per-player in **Duet Mode** (`Hide Keys` → `Staff Only`), or globally per kid profile in **Kid Profiles & Settings**.
  - Hides the on-screen keyboard, fretboard guides, note-name labels, and Suzuki finger tapes, replacing them with crisp black-ink sheet music (`StaffWidget`) + live microphone pitch listening (or blind PC key input) so learners read straight from the staff!
- **Offline-First Family Cloud Sync (Google Sign-In + Firebase Firestore):**
  - Always works 100% offline with local `user://mulingo_save.json`.
  - Optionally sign in with a Google account (via Firebase Auth + Firestore REST in `scripts/autoload/cloud_sync.gd` — zero native C++ plugins required) to merge kid profiles, XP, gems, streaks, badges, and settings across tablets and desktops without losing offline progress. See [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md) and [firebase_config.example.json](firebase_config.example.json).
- **Daily Pitch Training:**
  - Three modes: **Daily Mix (Ear + Mic)**, **Live Mic & Singing/Intonation Challenge**, and **Quiet Ear Training** (no mic needed).
  - Every microphone exercise includes a 1-tap quiet-room tap fallback.
- **Progressive Duolingo-Style Curriculum & Gamification:**
  - Sound & Pitch Explorer → Instrument Spotlight Lab → **Major & Minor Scales + Chords** → Reading Sheet Music (Treble & Bass) → Rhythm & Beat Lab (interactive tap-the-beat drum pad) → Intervals & Super Ears.
  - Offline-first multi-profile local save (`user://mulingo_save.json`) with optional Google / Firebase cloud sync, daily streaks, XP & levels, gems, 1–3 star ratings, combos, friendly hearts, original Ghibli-inspired companions (**Pip** & **Bramble**), watercolor confetti bursts, and 20 unlockable badges.

## Running the Project

1. Install **Godot 4.3 or newer** (Standard edition — no .NET required) from [godotengine.org](https://godotengine.org/).
2. Open Godot → **Import** → select `project.godot` in this repository.
3. Press **F5** (Play) to run Mulingo!

> **Optional YouTube Karaoke Import on Desktop:** Install [`yt-dlp`](https://github.com/yt-dlp/yt-dlp) (for captions/lyrics) and `ffmpeg` (for melody pitch contour extraction) on your system `PATH`. On Android or offline, paste timestamped LRC/VTT or plain lyrics right inside the Karaoke tab, or convert a video on desktop with `python3 tools/import_youtube_song.py "<YOUTUBE_URL>"`.

## Running Automated Headless Tests

Mulingo includes a 1,174-assertion headless Godot test suite covering music theory math (including 2-octave scales, compound intervals, pop chords/inversions, key transposition, Capo calculation, and 3rd/4th string positions), YIN pitch accuracy across Cello/Guitar/Voice/Violin frequencies, YouTube VTT/LRC/pitch merging, melody composition mood evaluation, offline-first CloudSync conflict-free merges, Pop Song Workshop & backing band, Duet Mode song/difficulty/instrument generation, Sight-Reading hide-cues mode, multi-octave & Pop Bootcamp curriculum generation across all 6 instruments, multi-profile streak/badge persistence, audio/mic autoloads, and UI/lesson instantiation:

```bash
godot --headless --path . res://tests/test_runner.tscn
```

## Exporting for Linux, Windows, macOS, and Android

Pre-configured export presets are included in `export_presets.cfg`:

- **Linux/X11 (Native Binary):** Install Godot 4.3+ Export Templates → **Project → Export → Linux/X11 → Export Project** (`builds/linux/Mulingo.x86_64`), or from the CLI:
  ```bash
  mkdir -p builds/linux
  godot --headless --path . --export-release "Linux/X11" builds/linux/Mulingo.x86_64
  ./builds/linux/Mulingo.x86_64
  ```
- **Windows Desktop:** Install Godot Export Templates → **Project → Export → Windows Desktop → Export Project** (`builds/windows/Mulingo.exe`).
- **macOS:** Includes `NSMicrophoneUsageDescription` in `export_presets.cfg` → **Project → Export → macOS → Export Project** (`builds/macos/Mulingo.dmg`).
- **Android:** Includes `RECORD_AUDIO` and `MODIFY_AUDIO_SETTINGS` permissions in `export_presets.cfg`. Install Android SDK + OpenJDK 17 and configure paths under **Editor → Editor Settings → Export → Android**, then **Project → Export → Android → Export Project** (`builds/android/Mulingo.apk`).

## Project Layout

```text
mulingo/
├── project.godot
├── default_bus_layout.tres               # Master + Record bus (AudioEffectCapture + silent pass)
├── export_presets.cfg                    # Windows, macOS, and Android export presets
├── scenes/
│   └── main.tscn                         # Main entry scene
├── scripts/
│   ├── autoload/
│   │   ├── app_state.gd                  # Multi-profile save, streaks, XP, gems, badges, sight-reading pref
│   │   ├── audio_engine.gd               # Procedural Piano/Guitar/Ukulele/Violin/Cello/Voice/SFX synth
│   │   ├── cloud_sync.gd                 # Offline-first Google Sign-In + Firebase Firestore REST sync
│   │   └── mic_pitch_engine.gd           # Live mic capture + YIN pitch tracking
│   ├── core/
│   │   ├── music_theory.gd               # Notes, scales, chords, progressions, Violin/Cello fingerings, Karaoke songs
│   │   ├── yin_detector.gd               # Stateless YIN fundamental frequency estimator
│   │   ├── youtube_importer.gd           # YouTube URL (yt-dlp), VTT/LRC & WAV pitch contour importer
│   │   ├── composition_evaluator.gd      # Happy/Sad/Festive/Spooky melody evaluator & local song save
│   │   ├── duet_catalog.gd               # 2-player duet songs & Easy/Medium/Hard per-instrument parts
│   │   ├── pop_song_catalog.gd           # Multi-section pop song charts (Verse/Pre-Chorus/Chorus) & melodies
│   │   ├── curriculum.gd                 # Progressive & instrument-specific units/lessons (6 instruments)
│   │   ├── exercise_generator.gd         # Exercises for theory, combos, scales, play-along & daily pitch
│   │   └── ui_theme.gd                   # Warm Studio Ghibli storybook theme helpers
│   ├── widgets/
│   │   ├── piano_widget.gd               # Interactive Piano keyboard
│   │   ├── guitar_fretboard_widget.gd    # Interactive 6-string Guitar fretboard & chord diagrams
│   │   ├── ukulele_fretboard_widget.gd   # Interactive 4-string Ukulele fretboard & chord diagrams
│   │   ├── bowed_string_widget.gd        # Violin & Cello fingerboard with Suzuki tapes & live pitch dot
│   │   ├── pitch_meter_widget.gd         # Precision cents pitch meter (-50c Flat ... 0c ... +50c Sharp)
│   │   ├── vocal_pitch_lane_widget.gd    # Real-time singing pitch ribbon & target lane
│   │   ├── duet_timeline_widget.gd       # Synchronized 2-lane Duet Mode scrolling note/harmony canvas
│   │   ├── pop_band_stage_widget.gd      # Live Pop chord chart, Nashville numbers & 8-slot groove strip
│   │   ├── staff_widget.gd               # Treble/Bass/Grand musical staff & rhythm symbols
│   │   ├── rhythm_pad_widget.gd          # Count-in & tap-the-beat drum pad
│   │   ├── mascot_widget.gd              # Original Ghibli-inspired companions (Pip & Bramble)
│   │   ├── melody_composer_widget.gd     # Interactive rainbow piano-roll + live staff melody composer
│   │   ├── instrument_icon_widget.gd     # Compact Duolingo-style miniature instrument flag icons
│   │   └── celebration_particles.gd      # Procedural confetti bursts
│   └── screens/
│       ├── main.gd                       # Responsive shell, HUD bar, 8-tab navigation
│       ├── learn_path_screen.gd          # Winding Duolingo-style lesson map
│       ├── pop_stage_screen.gd           # Pop Song Workshop, Backing Band, Key/Capo Transposer & Looper
│       ├── daily_pitch_screen.gd         # Daily Pitch Training hub & mic tester
│       ├── theory_screen.gd              # Dedicated Music Theory -> Songwriter & Melody Composer hub
│       ├── duet_screen.gd                # Standalone 2-player split-screen Duet Mode
│       ├── karaoke_screen.gd             # Singing Karaoke mode, trouble-note coach & YouTube import
│       ├── practice_studio_screen.gd     # 6-instrument free-play & tuner studio
│       ├── lesson_session_screen.gd      # Interactive exercise runner (12 exercise types + Sight-Reading toggle)
│       ├── badges_screen.gd              # Level bar, stats & trophy shelf
│       └── profile_screen.gd             # Kid profile picker, Sight-Reading pref & Family Cloud Sync
├── docs/FIREBASE_SETUP.md                # Step-by-step guide to optional Google / Firebase sync
├── firebase_config.example.json          # Template config for Firebase Auth & Firestore
├── tools/
│   └── import_youtube_song.py            # Companion CLI helper for YouTube -> Karaoke JSON charts
└── tests/
    ├── test_runner.tscn
    └── run_tests.gd
```

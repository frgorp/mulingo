# Mulingo

> **Note: AI-Generated Project** — This project (code, procedural audio synthesis, custom UI widgets, curriculum, tests, and documentation) was designed and built with AI assistance.

**Gamified music theory, daily pitch training, karaoke vocal coaching, and instrument lessons for kids** — built in **Godot 4** (4.3+) with a **tablet-first landscape layout (1280×800)** (plus desktop & graceful phone scrolling fallback) for **Linux, Windows, macOS, and Android**.

## Screenshots

| Learn Path (6 Instruments + Winding Map) | Violin & Cello Teacher Play-Along (Intonation + Metronome) |
| :---: | :---: |
| ![Learn Path](docs/screenshots/01_learn_path.png) | ![Violin Teacher Play-Along](docs/screenshots/08_violin_teacher_play_along.png) |

| Singing Karaoke Mode (Live Pitch Lane + Precision Pitch Meter) | Guitar Chord Combinations (`C → G → Am → F`) |
| :---: | :---: |
| ![Karaoke Pitch Coach](docs/screenshots/09_karaoke_pitch_coach.png) | ![Guitar Chord Combos](docs/screenshots/10_chord_combos_guitar.png) |

| Major & Minor Scale Workout (Staff + Rainbow Keys) | Music Theory & Melody Composer ("Sad / Happy / Festive") |
| :---: | :---: |
| ![Major Scale Piano](docs/screenshots/11_major_scale_piano.png) | ![Melody Composer](docs/screenshots/14_theory_composer_sad.png) |

<details>
<summary>More Screenshots (Theory -> Songwriter Path, Daily Pitch, Ukulele, Piano/Guitar Chords, Singing & Badges)</summary>

| Theory -> Songwriter Path | Daily Pitch Training Hub |
| :---: | :---: |
| ![Theory Path](docs/screenshots/15_theory_songwriter_path.png) | ![Daily Pitch Training](docs/screenshots/02_daily_pitch.png) |

| Piano Chord Lesson | Guitar Chord Lesson |
| :---: | :---: |
| ![Piano Chord Lesson](docs/screenshots/04_lesson_piano_chords.png) | ![Guitar Chord Lesson](docs/screenshots/05_lesson_guitar_chords.png) |

| Ukulele Chord Lesson | Compact Instrument Switcher |
| :---: | :---: |
| ![Ukulele Chord Lesson](docs/screenshots/13_lesson_ukulele_chords.png) | ![Instrument Switcher](docs/screenshots/12_instrument_picker.png) |

| Singing Lesson Pitch Lane | Tablet Practice Studio (2-Column Ukulele) |
| :---: | :---: |
| ![Singing Pitch Lane](docs/screenshots/06_lesson_singing_pitch.png) | ![Practice Studio](docs/screenshots/03_studio_piano.png) |

![Badges & Trophy Shelf](docs/screenshots/07_badges.png)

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
- **Daily Pitch Training:**
  - Three modes: **Daily Mix (Ear + Mic)**, **Live Mic & Singing/Intonation Challenge**, and **Quiet Ear Training** (no mic needed).
  - Every microphone exercise includes a 1-tap quiet-room tap fallback.
- **Progressive Duolingo-Style Curriculum & Gamification:**
  - Sound & Pitch Explorer → Instrument Spotlight Lab → **Major & Minor Scales + Chords** → Reading Sheet Music (Treble & Bass) → Rhythm & Beat Lab (interactive tap-the-beat drum pad) → Intervals & Super Ears.
  - Offline-first multi-profile local save (`user://mulingo_save.json`) with daily streaks, XP & levels, gems, 1–3 star ratings, combos, friendly hearts, original Ghibli-inspired companions (**Pip** & **Bramble**), watercolor confetti bursts, and 17 unlockable badges.

## Running the Project

1. Install **Godot 4.3 or newer** (Standard edition — no .NET required) from [godotengine.org](https://godotengine.org/).
2. Open Godot → **Import** → select `project.godot` in this repository.
3. Press **F5** (Play) to run Mulingo!

> **Optional YouTube Karaoke Import on Desktop:** Install [`yt-dlp`](https://github.com/yt-dlp/yt-dlp) (for captions/lyrics) and `ffmpeg` (for melody pitch contour extraction) on your system `PATH`. On Android or offline, paste timestamped LRC/VTT or plain lyrics right inside the Karaoke tab, or convert a video on desktop with `python3 tools/import_youtube_song.py "<YOUTUBE_URL>"`.

## Running Automated Headless Tests

Mulingo includes a 756-assertion headless Godot test suite covering music theory math, YIN pitch accuracy across Cello/Guitar/Voice/Violin frequencies, YouTube VTT/LRC/pitch merging, melody composition mood evaluation, curriculum generation across all 6 instruments, multi-profile streak/badge persistence, audio/mic autoloads, and UI/lesson instantiation:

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
│   │   ├── app_state.gd                  # Multi-profile save, streaks, XP, gems, badges
│   │   ├── audio_engine.gd               # Procedural Piano/Guitar/Violin/Cello/Voice/SFX synth
│   │   └── mic_pitch_engine.gd           # Live mic capture + YIN pitch tracking
│   ├── core/
│   │   ├── music_theory.gd               # Notes, scales, chords, progressions, Violin/Cello fingerings, Karaoke songs
│   │   ├── yin_detector.gd               # Stateless YIN fundamental frequency estimator
│   │   ├── youtube_importer.gd           # YouTube URL (yt-dlp), VTT/LRC & WAV pitch contour importer
│   │   ├── composition_evaluator.gd      # Happy/Sad/Festive/Spooky melody evaluator & local song save
│   │   ├── curriculum.gd                 # Progressive & instrument-specific units/lessons (5 instruments)
│   │   ├── exercise_generator.gd         # Exercises for theory, combos, scales, play-along & daily pitch
│   │   └── ui_theme.gd                   # Kid-friendly Duolingo-style theme helpers
│   ├── widgets/
│   │   ├── piano_widget.gd               # Interactive Piano keyboard
│   │   ├── guitar_fretboard_widget.gd    # Interactive 6-string Guitar fretboard & chord diagrams
│   │   ├── ukulele_fretboard_widget.gd   # Interactive 4-string Ukulele fretboard & chord diagrams
│   │   ├── bowed_string_widget.gd        # Violin & Cello fingerboard with Suzuki tapes & live pitch dot
│   │   ├── pitch_meter_widget.gd         # Precision cents pitch meter (-50c Flat ... 0c ... +50c Sharp)
│   │   ├── vocal_pitch_lane_widget.gd    # Real-time singing pitch ribbon & target lane
│   │   ├── staff_widget.gd               # Treble/Bass musical staff & rhythm symbols
│   │   ├── rhythm_pad_widget.gd          # Count-in & tap-the-beat drum pad
│   │   ├── mascot_widget.gd              # Original Ghibli-inspired companions (Pip & Bramble)
│   │   ├── melody_composer_widget.gd     # Interactive rainbow piano-roll + live staff melody composer
│   │   ├── instrument_icon_widget.gd     # Compact Duolingo-style miniature instrument flag icons
│   │   └── celebration_particles.gd      # Procedural confetti bursts
│   └── screens/
│       ├── main.gd                       # Responsive shell, HUD bar, 5-tab navigation
│       ├── learn_path_screen.gd          # Winding Duolingo-style lesson map
│       ├── daily_pitch_screen.gd         # Daily Pitch Training hub & mic tester
│       ├── theory_screen.gd              # Dedicated Music Theory -> Songwriter & Melody Composer hub
│       ├── karaoke_screen.gd             # Singing Karaoke mode, trouble-note coach & YouTube import
│       ├── practice_studio_screen.gd     # 5-instrument free-play & tuner studio
│       ├── lesson_session_screen.gd      # Interactive exercise runner (11 exercise types)
│       ├── badges_screen.gd              # Level bar, stats & trophy shelf
│       └── profile_screen.gd             # Kid profile picker & creator
├── tools/
│   └── import_youtube_song.py            # Companion CLI helper for YouTube -> Karaoke JSON charts
└── tests/
    ├── test_runner.tscn
    └── run_tests.gd
```

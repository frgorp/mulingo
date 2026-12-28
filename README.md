# Mulingo

**Gamified music theory, daily pitch training, and instrument lessons for kids** — built in **Godot 4** (4.3+) for **Windows, macOS, and Android**.

## Screenshots

| Learn Path (Winding Duolingo-Style Map) | Daily Pitch Training Hub |
| :---: | :---: |
| ![Learn Path](docs/screenshots/01_learn_path.png) | ![Daily Pitch Training](docs/screenshots/02_daily_pitch.png) |

| Piano Chord Lesson (Staff + Rainbow Keys) | Guitar Open Chord Lesson (Fretboard + Strum) |
| :---: | :---: |
| ![Piano Chord Lesson](docs/screenshots/04_lesson_piano_chords.png) | ![Guitar Chord Lesson](docs/screenshots/05_lesson_guitar_chords.png) |

| Singing Lesson (Live Vocal Pitch Lane) | Practice Studio & Trophy Badges |
| :---: | :---: |
| ![Singing Pitch Lane](docs/screenshots/06_lesson_singing_pitch.png) | ![Badges](docs/screenshots/07_badges.png) |

<details>
<summary>Practice Studio (Piano + Live Staff + Chord Library)</summary>

![Piano Practice Studio](docs/screenshots/03_studio_piano.png)

</details>

## What's Included

- **Instrument Selection & Instrument-Specific Components** (switchable anytime per kid profile):
  - **Piano:** Custom interactive keyboard (`PianoWidget`) with optional rainbow Boomwhacker note colors, desktop keyboard shortcuts (`A–K`), musical staff display, and interactive **Piano Chord Building** (`C, F, G, Am, Dm, Em, D, A`).
  - **Guitar:** Custom 6-string interactive fretboard & chord diagram (`GuitarFretboardWidget`), open-string plucking, Karplus-Strong plucked acoustic guitar synthesis, and interactive **Guitar Open Chord Building & Strumming** (`Em, C, G, D, Am, E, A, Dm, F`).
  - **Singing (Voice):** Dedicated **Singing Lessons** track + live scrolling **Vocal Pitch Lane** (`VocalPitchLaneWidget`) with Pitch Buddy feedback, vocal range presets (*Kids/Soprano C4–C5*, *Mid/Alto G3–G4*, *Low/Tenor-Bass C3–C4*), warm-ups, solfège steps, vocal intervals, and mini song sing-alongs.
- **Daily Pitch Training:**
  - Three modes: **Daily Mix (Ear + Mic)**, **Live Mic & Singing Challenge**, and **Quiet Ear Training** (no mic needed).
  - Every microphone exercise includes a 1-tap **"Use Piano Tap Mode"** fallback for noisy rooms or devices without a mic.
- **Real-Time Audio & Pitch Engine (Zero External Assets Required):**
  - Procedural polyphonic synthesizer (`AudioStreamGenerator`) for Piano, Guitar (Karplus-Strong), Singing/Flute reference tones, Marimba, metronome clicks, and celebratory SFX.
  - Built-in microphone pitch detector (`AudioStreamMicrophone` + `AudioEffectCapture` + YIN fundamental frequency estimator with parabolic interpolation & median smoothing).
- **Progressive Duolingo-Style Curriculum:**
  - Sound & Pitch Explorer → Instrument Spotlight Lab (Piano / Guitar / Singing) → Reading Sheet Music (Treble & Bass staves) → Rhythm & Beat Lab (interactive tap-the-beat drum pad) → Intervals & Super Ears → Scales & Chords Mastery.
- **Kid-Friendly Gamification & Offline-First Multi-Profile Save:**
  - Multiple kid profiles (name, avatar, starting instrument, vocal range) saved locally in `user://mulingo_save.json`.
  - Daily streaks, XP & musician levels, gems, 1–3 star lesson ratings, combo multipliers, friendly hearts, mascot reactions ("Melo"), confetti bursts, and unlockable badges.

## Running the Project

1. Install **Godot 4.3 or newer** (Standard edition — no .NET required) from [godotengine.org](https://godotengine.org/).
2. Open Godot → **Import** → select `project.godot` in this repository.
3. Press **F5** (Play) to run Mulingo!

> **Microphone permissions:** When prompted by macOS, Windows, or Android, allow microphone access to use live pitch matching and singing lessons.

## Running Automated Headless Tests

Mulingo includes a headless Godot test suite covering music theory math, YIN pitch detection accuracy across voice/guitar frequencies, curriculum generation across all instruments, multi-profile streak/badge persistence, audio/mic autoloads, and UI/scene instantiation:

```bash
godot --headless --path . res://tests/test_runner.tscn
```

## Exporting for Windows, macOS, and Android

Pre-configured export presets are included in `export_presets.cfg`:

- **Windows Desktop:** Install Godot Export Templates → **Project → Export → Windows Desktop → Export Project** (`builds/windows/Mulingo.exe`).
- **macOS:** Includes `NSMicrophoneUsageDescription` in `export_presets.cfg` → **Project → Export → macOS → Export Project** (`builds/macos/Mulingo.dmg`).
- **Android:** Includes `RECORD_AUDIO` and `MODIFY_AUDIO_SETTINGS` permissions in `export_presets.cfg`. Install Android SDK + OpenJDK 17 and configure paths under **Editor → Editor Settings → Export → Android**, then **Project → Export → Android → Export Project** (`builds/android/Mulingo.apk`).

## Project Layout

```text
mulingo/
├── project.godot
├── default_bus_layout.tres          # Master + Record bus (AudioEffectCapture + silent pass)
├── export_presets.cfg               # Windows, macOS, and Android export presets
├── scenes/
│   └── main.tscn                    # Main entry scene
├── scripts/
│   ├── autoload/
│   │   ├── app_state.gd             # Multi-profile save, streaks, XP, gems, badges
│   │   ├── audio_engine.gd          # Procedural Piano / Guitar / Voice / SFX synth
│   │   └── mic_pitch_engine.gd      # Live mic capture + YIN pitch tracking
│   ├── core/
│   │   ├── music_theory.gd          # Notes, intervals, scales, piano & guitar chords, vocal ranges
│   │   ├── yin_detector.gd          # Stateless YIN fundamental frequency estimator
│   │   ├── curriculum.gd            # Progressive & instrument-specific units/lessons
│   │   ├── exercise_generator.gd    # Exercise & Daily Pitch workout builders
│   │   └── ui_theme.gd              # Kid-friendly Duolingo-style theme helpers
│   ├── widgets/
│   │   ├── piano_widget.gd          # Interactive Piano keyboard
│   │   ├── guitar_fretboard_widget.gd # Interactive 6-string Guitar fretboard & chord diagrams
│   │   ├── vocal_pitch_lane_widget.gd # Real-time singing pitch ribbon & target lane
│   │   ├── staff_widget.gd          # Treble/Bass musical staff & rhythm symbols
│   │   ├── rhythm_pad_widget.gd     # Count-in & tap-the-beat drum pad
│   │   ├── mascot_widget.gd         # Animated musical owl mascot ("Melo")
│   │   └── celebration_particles.gd # Procedural confetti bursts
│   └── screens/
│       ├── main.gd                  # Responsive shell, HUD bar, navigation
│       ├── learn_path_screen.gd     # Winding Duolingo-style lesson map
│       ├── daily_pitch_screen.gd    # Daily Pitch Training hub & mic tester
│       ├── practice_studio_screen.gd # Piano, Guitar & Singing free-play studio
│       ├── lesson_session_screen.gd # Interactive exercise runner & summary
│       ├── badges_screen.gd         # Level bar, stats & trophy shelf
│       └── profile_screen.gd        # Kid profile picker & creator
└── tests/
    ├── test_runner.tscn
    └── run_tests.gd
```

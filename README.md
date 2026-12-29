# Mulingo

> **Note: AI-Generated Project** — This project (code, procedural audio synthesis, custom UI widgets, curriculum, tests, and documentation) was designed and built with AI assistance.

**Gamified music theory, daily pitch training, live acoustic tone coaching, karaoke vocal coaching, and instrument lessons for kids** — built in **Godot 4** (4.3+) with a **responsive tablet-first Left Rail (1280×800), Desktop (1440×900+), and Mobile Portrait 5-tab Bottom Bar** for **Linux, Windows, macOS, and Android**.

## Screenshots

| Guided Learn Path (Tablet Left Rail, Daily Goal & Progression) | Progress & Mastery Hub (7-Day Rhythm, Instrument Ranks & Trophies) |
| :---: | :---: |
| ![Learn Path](docs/screenshots/01_learn_path.png) | ![Progress & Trophies](docs/screenshots/07_badges.png) |

| 6 Original Storybook Companions & Daily Goal Onboarding | Mobile Portrait (`412×915` — 5-Tab Bottom Bar & Fluid Sheet Music) |
| :---: | :---: |
| ![6 Storybook Companions](docs/screenshots/32_onboarding_companions.png) | <img src="docs/screenshots/33_mobile_learn_path.png" width="215" /> <img src="docs/screenshots/34_mobile_songbook_piano.png" width="215" /> |

| Clean Song Picker Modal (Levels, Cultures & My Sheet Photos) | Import Sheet Music Photo (Built-In Offline OMR Scanner) |
| :---: | :---: |
| ![Song Picker Dialog](docs/screenshots/28_song_picker_dialog.png) | ![Sheet Music Import Dialog](docs/screenshots/29_sheet_music_import_dialog.png) |

| Global Songbook — Piano (Normal Scrolling Sheet Music Notation) | Global Songbook — Bamboo Dizi (Scrolling Treble Sheet Music) |
| :---: | :---: |
| ![Songbook Sakura Piano](docs/screenshots/27_songbook_sakura_piano.png) | ![Songbook Jasmine Dizi](docs/screenshots/26_songbook_jasmine_dizi.png) |

| Variable Strings — Cello (Bass Clef Sheet Music + Thin Pitch Bar) | Singing Only — Vocal Pitch Bar + Note Display (No Staff) |
| :---: | :---: |
| ![Songbook Cello Thin Pitch](docs/screenshots/30_songbook_cello_staff_thin_pitch.png) | ![Songbook Singing Pitch Bar](docs/screenshots/31_songbook_singing_pitch_bar.png) |

| World Cultural Scales & Chinese Bamboo Dizi (`五声音阶`) | Trumpet Brass Studio (3 Interactive Piston Valves + Pitch Meter) |
| :---: | :---: |
| ![World Scales Dizi](docs/screenshots/23_world_scales_dizi.png) | ![Trumpet Valves Lesson](docs/screenshots/24_trumpet_valves_lesson.png) |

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

| Concert Silver Flute Studio & 9-Instrument Switcher | Compact Instrument Switcher |
| :---: | :---: |
| ![Flute and 9 Instruments](docs/screenshots/25_flute_and_9_instruments.png) | ![Instrument Switcher](docs/screenshots/12_instrument_picker.png) |

| Tablet Practice Studio (2-Column Ukulele) | Badges & Trophy Shelf |
| :---: | :---: |
| ![Practice Studio](docs/screenshots/03_studio_piano.png) | ![Badges & Trophy Shelf](docs/screenshots/07_badges.png) |

</details>

## What's Included

- **9 Selectable Instruments with Dedicated Components** (compact 2-column Duolingo-flag top-bar switcher):
  - **Piano:** Interactive 2-octave keyboard (`PianoWidget`) with rainbow Boomwhacker note colors, octave shift (`C2–C7`), Grand Staff, triad & pop 7th/inversion builders, **Chord Combinations**, and **2-Octave Major & Minor Scales**.
  - **Guitar:** Interactive 6-string fretboard & chord diagrams (`GuitarFretboardWidget`, open & upper-neck frets `1–12`), Karplus-Strong plucked & strummed acoustic guitar synthesis, open & pop color chords (`Fmaj7`, `Cadd9`, `Em7`, `Dsus4`), **Island Strum**, **Capo Transposer**, and **Spanish Flamenco & Blues Guitar Scales**.
  - **Ukulele:** Interactive 4-string Hawaiian koa fretboard (`UkuleleFretboardWidget`, re-entrant `G4–C4–E4–A4` tuning), bright nylon-string Karplus-Strong pluck & strum synthesis, easy open & pop chords (`C, Am, Am7, F, G, G7, Cadd9, Dm, Em, A, D`), **Chord Combinations**, and upper-neck scales.
  - **Violin & Cello:** Custom ebony fingerboards (`BowedStringWidget`) with Suzuki-style colored 1st-position finger tapes (`F1–F4`) + dynamic 3rd/4th-position expansion, bowed string synthesis, Treble/Bass staff reading, **Precision Intonation Pitch Meter** (`PitchMeterWidget`) with teacher finger tips, and **Play-Along Mode** with optional **Metronome (`48–120 BPM`)**.
  - **Concert Flute (`Flute`):** Airy silver concert flute synthesis, interactive **Silver Flute Key Fingering Diagram** (`WindFingeringWidget` showing Thumb, `L1–L3`, `R1–R3`, and `Eb` pinky keys across 2 octaves + breath register hints), live pitch meter, and Celtic & Japanese folk melodies!
  - **Chinese Bamboo Dizi (`Dizi` / 笛子):** Authentic bright reedy bamboo + *dimo* membrane synthesis, custom-drawn **6-Hole Bamboo Dizi** with crimson silk tassel, blow hole, shimmering *dimo* hole, traditional Key-of-D fingerings (`全按作5` closed/half/open holes + Jianpu notation `1 2 3 5 6`), Overblow high-octave training, and Chinese Gong pentatonic melodies!
  - **Brass Trumpet (`Trumpet`):** Bold brass synthesis with crisp harmonic bloom, custom-drawn **Interactive 3-Valve Bb Trumpet** (`TrumpetValveWidget` with clickable piston valves `1`, `2`, `3`), authentic written/concert valve combos + lip-buzz harmonic partials, brass fanfares, pop hooks, and Blues scales!
  - **Singing (Voice):** Dedicated **Singing Lessons**, live **Vocal Pitch Lane**, precision **Pitch Meter**, vocal range presets (*Kids/Soprano*, *Mid/Alto*, *Low/Tenor-Bass*), and full **Karaoke Mode**.
- **World Scales & Cultural Music Explorer (`Theory -> World Scales` + `World Scales` Curriculum Unit):**
  - Explore, hear, and play **9 authentic cultural scale traditions**: **Chinese Gong Pentatonic (`五声音阶`)**, **Japanese Hirajoshi (`平調子`)**, **Japanese Yo Folk (`陽音階`)**, **Indian Raga Bhairav (`भैरव`)**, **Indian Raga Yaman (`यमन`)**, **Middle Eastern Maqam Hijaz (`حجاز`)**, **Spanish Flamenco Phrygian Dominant**, **Blues & Jazz Hexatonic**, and **Celtic / Irish Dorian Mode**!
  - Audition any cultural scale on its signature instrument (**Dizi**, **Flute**, **Guitar**, **Trumpet**, **Violin**, or **Piano**), inspect live fingerings & staff notation, play cultural phrases, and take the **Global Scales Ear Quiz**!
- **Singing Karaoke Mode, Pitch Meter & YouTube URL Importer:**
  - Scrolling pitch bars + synchronized sing-along lyrics + real-time **Pitch Meter** (`-50c Flat` ← `0c IN TUNE` → `+50c Sharp`).
  - **Automatic Trouble-Note Vocal Coach:** Tracks which lyrics/notes the singer went sharp, flat, or missed, and launches a slowed-down looping coaching drill with a louder guide tone to nail tricky notes.
  - **YouTube URL & Lyrics Import:** Paste a YouTube URL on desktop (uses `yt-dlp` + optional `ffmpeg` + built-in YIN pitch scanner to extract timed lyrics and/or melody pitch contours offline to `user://karaoke_songs/`), paste LRC/WebVTT/plain lyrics directly on any platform (including Android), or use the companion CLI script [tools/import_youtube_song.py](tools/import_youtube_song.py).
- **Dedicated Music Theory & Composition Section (`Theory & Compose` tab):**
  - **Theory -> Songwriter Curriculum:** Guided lessons progressing from *Whole Steps, Half Steps & `#`/`b`* → *Major vs. Minor Moods* → *Tension & Coming Home (`Do–Sol–Do`)* → *Chords & Progressions (`I–IV–V–vi`)* → hands-on composition lessons.
  - **Interactive Melody Composer Lab (`MelodyComposerWidget` & `CompositionEvaluator`):** Rainbow 8-beat piano-roll grid + live Musical Staff + optional backing chords + instrument sound switcher. Includes guided composition challenges (**"Create a Happy Melody!"**, **"Create a Sad Melody!"**, **"Create a Festive Melody!"**, **"Create a Spooky Melody!"**, and **Free Songwriter**), music-theory evaluation feedback, and local song saving (`user://compositions/`).
- **6 Original Ghibli-Inspired Companions & Bundled Storybook Typography:**
  - Warm hand-painted **Koriko seaside-bakery storybook palette** paired with bundled OFL **Quicksand** display headings & **Lato** body typography (with automatic multi-script fallbacks for Japanese, Chinese, Hindi, Arabic & musical symbols), crisp procedural vector icons (`NavIconWidget`), and circular illustrated portraits (`AvatarBadgeWidget`).
  - Ships with **6 original copyright-safe hand-painted watercolor companions** (4 moods each: `idle`, `excited`, `singing`, `thinking`) — **Pip** (Music Cat), **Bramble** (Woodland Spirit), **Sootie** (Star-Dust Sprite), **Ember** (Hearth Flame), **Mochi** (Rain-Leaf Guardian), and **Koda** (Forest Echo Spirit) — tap any mascot to cycle companions with a playful chime, or choose your favorite in Onboarding or Profile! Also supports drop-in custom PNGs in `user://custom_mascot/`.
- **Responsive Tablet-First Shell (Tablet · Desktop · Mobile) & Guided Progression:**
  - **5 Clean Destinations (`Learn · Songs · Practice · Create · Progress`)**: Uses a sleek **Left Navigation Rail** on Tablet Landscape (`1280×800`) and Desktop (`1440×900+`, with `1–5` keyboard shortcuts) and automatically switches to a compact **5-Tab Bottom Bar** on Mobile Portrait (`412×915`) with zero horizontal overflow across all screens and modals.
  - **Guided Learning Journey:** "Up Next" Continue Hero Card, configurable **Daily XP Goal** (`30 / 50 / 100 XP`), **7-Day Practice Rhythm** calendar, per-instrument **Mastery Ranks** (`Starter → Explorer → Apprentice → Performer → Virtuoso → Maestro`), sequential unit unlocking with a 1-tap parent/teacher **Free Explore** toggle, skippable 2-step **Welcome Onboarding**, and a post-lesson **`NEXT LESSON →`** flow!
- **Real-Time Acoustic Tone & Technique Coach (`AcousticCoach`):**
  - Pure-GDScript time-domain + Goertzel harmonic DSP (`< 1 ms` per 2048-sample frame) running alongside YIN in `MicPitchEngine` — gives gentle, smoothed technique hints based on how you sound: Violin/Cello bow pressure (`LIGHTER BOW` / `SINK BOW` / `STEADY BOW`), Flute/Dizi overblowing octave cracks & breathiness (`SOFTER AIR` / `GENTLER BREATH` / `FOCUS AIR`), Trumpet high partials (`RELAX LIPS` / `EASE UP`), Guitar/Ukulele fret buzz & squeezing sharp (`FRET BUZZ` / `LIGHTER FINGER`), and Singing strain/breathiness/wobble (`EASY BREATH` / `DEEPER BREATH` / `STEADY TONE`). Surfaced in `PitchMeterWidget` and via the subtle warm-parchment `ToneCoachPill` (respecting the 3-tier notation policy).
- **Sheet Music Photo Import (Built-In Offline OMR Scanner):**
  - Take a photo of printed sheet music or pick any PNG/JPG/WebP image right inside Mulingo (`+ Import Sheet Photo`) — works **100% offline** with zero cloud APIs or external dependencies!
  - Pure GDScript Optical Music Recognition (`SheetMusicScanner`): adaptive luminance thresholding → 5-line horizontal projection staff detection → staff-line suppression & notehead blob detection → Treble/Bass Clef & Key Signature (`C / G / D / F / Bb`) pitch mapping → green detection overlay preview.
  - Fine-tune any scanned note (`▲ +1`, `▼ -1`, `1b / 2b` beat duration, `+ Add Note`, `Delete`), preview the melody on live audio, and save directly into `user://imported_songs.json` so your sheet music plays across **all 9 instruments** in the **Global Songbook** (`My Sheet Photos` filter)!
- **Instrument-Authentic 3-Tier Notation Display (`MusicTheory.get_notation_mode`):**
  - **Set-Pitch Instruments (`Piano`, `Guitar`, `Ukulele`, `Flute`, `Dizi`, `Trumpet`):** Use **real scrolling sheet music notation** (Treble, Bass, or automatic Grand Staff with duration-accurate hollow half/whole notes, filled quarter/eighth notes, stems, flags, augmentation dots, ledger lines, sharp accidentals, barlines, and chord symbols) — **no pitch bar**.
  - **Variable String Instruments (`Violin`, `Cello`):** Display **both** normal sheet music notation (Treble / Bass clef) **and** a sleek **thin pitch bar** (`PitchMeterWidget.thin_mode`) for live intonation guidance.
  - **Singing (`Voice`) Only:** Uses the **vocal pitch bar** (no sheet music staff) while always prominently displaying the current target note, solfège, and heard note.
- **De-Cluttered Tablet UI with Modal Pickers:**
  - Keeps the playing stage spacious and distraction-free: song selection (`Choose Song`), Pop Band charts (`Choose Pop Song`), Duet arrangements (`Choose Duet`), and the 9 World Cultural Scales (`Choose Cultural Scale`) open in clean full-screen modal dialogs (`SongPickerDialog`), while secondary controls (instruments, sections, keys, audition timbres) use warm storybook dropdowns.
- **Global Songbook — 18 Fun Songs Across 4 Levels & 8+ World Cultures (`Songs` tab):**
  - Breaks up scale practice with real, recognizable songs across every level (`Lv 1: First Songs` → `Lv 2: Folk & Fun` → `Lv 3: World & Pop` → `Lv 4: Showpieces`) and culture:
    - **East Asia:** *Sakura, Sakura* (Japan), *Mo Li Hua / Jasmine Flower* (China), *Arirang* (Korea)
    - **Europe & Celtic:** *Hot Cross Groove*, *Twinkle Starlight*, *Frère Jacques*, *Ode to Joy*, *Scarborough Fair*, *Greensleeves*, *Swallowtail Meadow Celtic Jig*
    - **Spain & Latin:** *La Cucaracha Fiesta* (Mexico), *Andalusian Sunset Flamenco* (Spain)
    - **India & Middle East:** *Midnight Oasis Maqam Hijaz* (Middle East), *Sunrise Over Jaipur Raga Bhairav* (India)
    - **Jazz, Blues & Pop:** *When the Saints Go Marching In* (New Orleans), *Koriko Bakery Waltz*, *French Quarter Blues Shuffle*, *Pop Canon Crossover (2 Octaves)*
  - **Wait-For-Me Mode** (waits calmly for each note while you learn) OR **Play Along with Backing Band** (`65% / 85% / 100%` speed + drums & bass!), **Sight-Reading `Hide Cues`**, works on **all 9 instruments**, tracks per-song 1–3 star ratings, and unlocks the **`songbook_star`** badge!
  - Plus **2 new cultural Duets** (*Sakura Blossom Duet* & *Jasmine Flower Duet*) added to **Duet Mode**!
- **Pop Song Workshop, Backing Band & Pop Music Bootcamp (`Songs -> Pop Band & Capo Jam` + `Pop Bootcamp` unit):**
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
  - Offline-first multi-profile local save (`user://mulingo_save.json`) with optional Google / Firebase cloud sync, daily streaks, XP & levels, gems, 1–3 star ratings, combos, friendly hearts, original Ghibli-inspired companions (**Pip** & **Bramble**), watercolor confetti bursts, and 24 unlockable badges.

## Running the Project

1. Install **Godot 4.3 or newer** (Standard edition — no .NET required) from [godotengine.org](https://godotengine.org/).
2. Open Godot → **Import** → select `project.godot` in this repository.
3. Press **F5** (Play) to run Mulingo!

> **Optional YouTube Karaoke Import on Desktop:** Install [`yt-dlp`](https://github.com/yt-dlp/yt-dlp) (for captions/lyrics) and `ffmpeg` (for melody pitch contour extraction) on your system `PATH`. On Android or offline, paste timestamped LRC/VTT or plain lyrics right inside the Karaoke tab, or convert a video on desktop with `python3 tools/import_youtube_song.py "<YOUTUBE_URL>"`.

## Running Automated Headless Tests

Mulingo includes a **2,243-assertion** headless Godot test suite covering music theory math (including 2-octave scales, 9 cultural world scales, compound intervals, pop chords/inversions, key transposition, Capo calculation, Flute/Dizi/Trumpet fingerings, 3rd/4th string positions, and the 3-tier instrument notation policy), real-time **AcousticCoach** DSP waveform analysis (bow pressure, overblowing, breathiness, fret buzz, brass partials, vocal strain), design system widgets (`UITheme`, 14 `NavIconWidget` icons, 6 illustrated companions in `MascotWidget` & `AvatarBadgeWidget`), guided progression (daily XP goals, 7-day history, mastery ranks, sequential unlocking, `OnboardingOverlay`), responsive 5-tab shell & narrow-mobile sheet spacing, built-in offline Sheet Music Photo OMR scanning & persistence, YIN pitch accuracy across Cello/Guitar/Voice/Violin frequencies, YouTube VTT/LRC/pitch merging, melody composition mood evaluation, offline-first CloudSync conflict-free merges, the 18-song Global Songbook, Pop Song Workshop & backing band, Duet Mode song/difficulty/instrument generation, Sight-Reading hide-cues mode, multi-octave, World Scales & Pop Bootcamp curriculum generation across all 9 instruments, multi-profile streak/badge persistence, audio/mic autoloads, and UI/dialog/lesson instantiation:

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
│   │   ├── acoustic_coach.gd             # Real-time DSP tone & technique coach (bow/breath/buzz/strain)
│   │   ├── youtube_importer.gd           # YouTube URL (yt-dlp), VTT/LRC & WAV pitch contour importer
│   │   ├── composition_evaluator.gd      # Happy/Sad/Festive/Spooky melody evaluator & local song save
│   │   ├── duet_catalog.gd               # 2-player duet songs & Easy/Medium/Hard per-instrument parts
│   │   ├── pop_song_catalog.gd           # Multi-section pop song charts (Verse/Pre-Chorus/Chorus) & melodies
│   │   ├── songbook_catalog.gd           # 18 fun songs across 4 skill levels, 8+ cultures & imported photos
│   │   ├── sheet_music_scanner.gd        # Pure GDScript offline OMR sheet-music photo scanner & persistence
│   │   ├── curriculum.gd                 # Progressive & instrument-specific units/lessons (9 instruments)
│   │   ├── exercise_generator.gd         # Exercises for theory, combos, scales, play-along & daily pitch
│   │   └── ui_theme.gd                   # Warm Studio Ghibli storybook theme helpers
│   ├── widgets/
│   │   ├── piano_widget.gd               # Interactive Piano keyboard
│   │   ├── guitar_fretboard_widget.gd    # Interactive 6-string Guitar fretboard & chord diagrams
│   │   ├── ukulele_fretboard_widget.gd   # Interactive 4-string Ukulele fretboard & chord diagrams
│   │   ├── bowed_string_widget.gd        # Violin & Cello fingerboard with Suzuki tapes & live pitch dot
│   │   ├── wind_fingering_widget.gd      # Concert Silver Flute & 6-Hole Chinese Bamboo Dizi fingerings
│   │   ├── trumpet_valve_widget.gd       # Interactive 3-Valve Brass Bb Trumpet & lip-partial trainer
│   │   ├── pitch_meter_widget.gd         # Precision cents pitch meter + 44px thin mode + live acoustic tips
│   │   ├── tone_coach_pill.gd            # Calm warm-parchment live acoustic technique coaching pill
│   │   ├── vocal_pitch_lane_widget.gd    # Real-time singing pitch ribbon & target lane
│   │   ├── duet_timeline_widget.gd       # Synchronized 2-lane Duet Mode scrolling note/harmony canvas
│   │   ├── pop_band_stage_widget.gd      # Live Pop chord chart, Nashville numbers & 8-slot groove strip
│   │   ├── song_play_along_widget.gd     # Scrolling Songbook note/chord ribbon (Wait Mode & Band Mode)
│   │   ├── song_picker_dialog.gd         # Clean full-screen modal picker for Songbook, Pop, Duets & World Scales
│   │   ├── sheet_music_import_dialog.gd  # Photo picker, OMR detection overlay & interactive note editor modal
│   │   ├── staff_widget.gd               # Treble/Bass/Grand musical staff & rhythm symbols
│   │   ├── rhythm_pad_widget.gd          # Count-in & tap-the-beat drum pad
│   │   ├── mascot_widget.gd              # 6 original Ghibli-inspired companions (Pip, Bramble, Sootie, Ember, Mochi, Koda)
│   │   ├── nav_icon_widget.gd            # 14 procedural antialiased vector icons (nav, HUD, badges)
│   │   ├── avatar_badge_widget.gd        # Circular illustrated mascot portraits & storybook emblems
│   │   ├── onboarding_overlay.gd         # Skippable 2-step first-run instrument, companion & goal modal
│   │   ├── melody_composer_widget.gd     # Interactive rainbow piano-roll + live staff melody composer
│   │   ├── instrument_icon_widget.gd     # Compact Duolingo-style miniature instrument flag icons
│   │   └── celebration_particles.gd      # Procedural confetti bursts
│   └── screens/
│       ├── main.gd                       # Responsive 5-tab shell (Left Rail tablet/desktop, Bottom Bar mobile)
│       ├── learn_path_screen.gd          # Continue Hero, Daily Goal, 7-day dots & guided progression path
│       ├── songs_hub_screen.gd           # Unified 4-mode Songs Hub (Songbook, Pop Band, Karaoke, Duet)
│       ├── practice_hub_screen.gd        # Unified 2-mode Practice Hub (Daily Pitch, Free Studio)
│       ├── songbook_screen.gd            # 18-song interactive Global Songbook (Lv 1–4 & World Cultures)
│       ├── pop_stage_screen.gd           # Pop Song Workshop, Backing Band, Key/Capo Transposer & Looper
│       ├── daily_pitch_screen.gd         # Daily Pitch Training hub & mic tester
│       ├── theory_screen.gd              # Create Hub: Melody Composer, World Cultural Scales & Theory Path
│       ├── duet_screen.gd                # Standalone 2-player split-screen Duet Mode
│       ├── karaoke_screen.gd             # Singing Karaoke mode, trouble-note coach & YouTube import
│       ├── practice_studio_screen.gd     # 9-instrument free-play & tuner studio (compact dropdown)
│       ├── lesson_session_screen.gd      # Interactive exercise runner + post-lesson Next Lesson loop
│       ├── badges_screen.gd              # Progress & Trophies Hub (7-day calendar, instrument mastery, badges)
│       └── profile_screen.gd             # Kid profile picker, Daily Goal, 6 Companions, Free Explore & Cloud Sync
├── assets/
│   ├── fonts/                            # Bundled OFL Quicksand & Lato fonts + LICENSES.txt
│   └── mascot/                           # 6 original storybook companions x 4 moods (24 RGBA sprites)
├── docs/FIREBASE_SETUP.md                # Step-by-step guide to optional Google / Firebase sync
├── firebase_config.example.json          # Template config for Firebase Auth & Firestore
├── tools/
│   ├── capture_screenshots.tscn          # Automated multi-device screenshot & layout audit scene
│   ├── capture_screenshots.gd            # Tablet / Desktop / Mobile capture & overflow auditor
│   └── import_youtube_song.py            # Companion CLI helper for YouTube -> Karaoke JSON charts
└── tests/
    ├── test_runner.tscn
    └── run_tests.gd
```

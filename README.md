# Mulingo

> **Note: AI-Generated Project** — This project (code, procedural audio synthesis, custom UI widgets, curriculum, tests, and documentation) was designed and built with AI assistance.

**Open-source (MIT) gamified music theory, flagship Singing & personalized vocal range training, real sheet-music sight-reading, daily pitch training, live acoustic tone coaching, karaoke vocal coaching, and 11 modular instrument courses (including Music Theory & Otamatone) for learners and beginners** — built in **Flutter 3.50+ (Dart + Impeller)** with MIT-licensed multisampled OGG Vorbis audio, native Android edge-to-edge rendering, `< 0.1 ms` background Isolate YIN pitch detection, and a **responsive tablet-first 4-destination Left Rail (`1280×800`), Desktop (`1440×900+`), and small-phone-optimized Mobile Portrait 4-tab Bottom Bar (`360×740`–`412×915`)** for **Android, Linux, Windows, macOS, and Web** (with turnkey **`make apk`** sideload builds!).

> **Note:** The previous Godot 4.3 implementation is permanently archived under the git tag [`godot-final`](https://github.com/frgorp/mulingo/tree/godot-final).

## Screenshots

| 4-Step Interactive Vocal Range Finder (Live Mic & Quiet Room · 6 Voice Types) | Flagship Singing Course (6-Unit Adaptive Path · Calibrated `Baritone · G2–E4`) |
| :---: | :---: |
| ![Vocal Range Finder](docs/screenshots/47_vocal_range_finder.png) | ![Flagship Singing Course](docs/screenshots/42_singing_course_path.png) |

| Music Theory Instrument in Learn Path (5 Theory Labs · 4-Tab Nav Shell) | My Instruments Catalog (11 Modular Instruments · Toggle ON/OFF) |
| :---: | :---: |
| ![Music Theory Path](docs/screenshots/15_theory_songwriter_path.png) | ![My Instruments Catalog](docs/screenshots/12_instrument_picker.png) |

| Mobile Phone Redesign (`360×740` · Vocal Range Finder · Vocal Siren · Karaoke · 1-Octave Piano) |
| :---: |
| <img src="docs/screenshots/48_mobile_360_vocal_range_finder.png" width="210" /> <img src="docs/screenshots/44_mobile_360_vocal_siren.png" width="210" /> <img src="docs/screenshots/45_mobile_360_karaoke.png" width="210" /> <img src="docs/screenshots/34_mobile_songbook_piano.png" width="210" /> |

| Parabolic Vocal Siren Glides (`Start → Peak → Home` Live Pitch Trace!) | Guided Learn Path (4-Tab Left Rail, Reading Mode & Milestones) |
| :---: | :---: |
| ![Vocal Siren Glide Lesson](docs/screenshots/43_vocal_siren_glide_lesson.png) | ![Learn Path](docs/screenshots/01_learn_path.png) |

| Printed Page View & Two-Hand Grand Staff (`Minuet in G` · `RH/LH/Both` · A–B Loop) | 60-Second Sight-Reading Sprint (Note Pad & Instrument Toggle) |
| :---: | :---: |
| ![Printed Page View Two-Hand](docs/screenshots/35_songbook_page_view_twohand.png) | ![Sight-Reading Sprint](docs/screenshots/36_sight_reading_sprint.png) |

| Early-Unit Dizi Lesson (6-Hole Vector Guide · Mic Listening · On-Demand Virtual Dizi) | Record a Melody (Mic) → Auto-Generated Sheet Music & Chords! |
| :---: | :---: |
| ![Sight-Reading Dizi Holes](docs/screenshots/41_sight_reading_dizi_holes.png) | ![Record Melody Transcriber](docs/screenshots/40_record_melody_transcriber.png) |

| Offline MusicXML (`.musicxml`/`.mxl`) & MIDI (`.mid`) Importer | Teach-First Micro-Card (`Keys ✓` · `C4–G4` `RH 1–5` · Key-Position Mini Keyboard!) |
| :---: | :---: |
| ![MusicXML & MIDI Importer](docs/screenshots/39_import_musicxml_midi.png) | ![Lesson Teach First](docs/screenshots/37_lesson_teach_first.png) |

| Play-From-Staff Black-Ink Phrase Lessons | Singing Karaoke — Live Rising/Falling Voice Line & Glowing Dot |
| :---: | :---: |
| ![Lesson Play From Staff](docs/screenshots/38_lesson_staff_phrase.png) | ![Karaoke Pitch Coach](docs/screenshots/09_karaoke_pitch_coach.png) |

| Songbook Singing — Voice Pitch Curve + Target Note & Solfège | Global Songbook — Two-Hand Piano (`● Record`, Scroll & Page View) |
| :---: | :---: |
| ![Songbook Singing Pitch Bar](docs/screenshots/31_songbook_singing_pitch_bar.png) | ![Songbook Two-Hand Piano](docs/screenshots/27_songbook_sakura_piano.png) |

| 6 Original Storybook Companions & Daily Goal Onboarding | Clean Song Picker Modal (22+ Songs, Key/2-Hand Hints & My Sheets) |
| :---: | :---: |
| ![6 Storybook Companions](docs/screenshots/32_onboarding_companions.png) | ![Song Picker Dialog](docs/screenshots/28_song_picker_dialog.png) |

| Mobile Portrait (`360×740` — 4-Tab Bottom Bar · Adaptive Singing · Singing Songbook) | Pop Song Workshop (Guitar + Syncopated Staff + Capo Transposer) |
| :---: | :---: |
| <img src="docs/screenshots/33_mobile_learn_path.png" width="190" /> <img src="docs/screenshots/46_mobile_360_singing_songbook.png" width="190" /> | ![Pop Songs Guitar Capo](docs/screenshots/21_pop_songs_guitar_capo.png) |

| Variable Strings — Cello (Bass Clef Sheet Music + Thin Pitch Bar) | Import Sheet Music Photo (Built-In Offline OMR Scanner) |
| :---: | :---: |
| ![Songbook Cello Thin Pitch](docs/screenshots/30_songbook_cello_staff_thin_pitch.png) | ![Sheet Music Import Dialog](docs/screenshots/29_sheet_music_import_dialog.png) |

| Practice → Compose: World Cultural Scales & Bamboo Dizi (`五声音阶`) | Practice → Compose: Melody Composer ("Sad / Happy / Festive") |
| :---: | :---: |
| ![World Scales Dizi](docs/screenshots/23_world_scales_dizi.png) | ![Melody Composer](docs/screenshots/14_theory_composer_sad.png) |

| Trumpet Unit 1 Lesson (Vector 3-Valve Guide · Mic Listening · On-Demand Virtual Trumpet) | Pop Backing Band (2-Octave Piano + Bass/Chord Comping) |
| :---: | :---: |
| ![Trumpet Valves Lesson](docs/screenshots/24_trumpet_valves_lesson.png) | ![Pop Songs Piano Band](docs/screenshots/22_pop_songs_piano_band.png) |

| Split-Screen Duet Mode (2 Instruments, Per-Player Difficulty) | Sight-Reading Mode (Hide Keyboard / Read Staff!) |
| :---: | :---: |
| ![Duet Mode](docs/screenshots/16_duet_mode.png) | ![Duet Sight Reading](docs/screenshots/17_duet_sight_reading.png) |

| Violin & Cello Teacher Play-Along (Intonation + Metronome) | Guitar Chord Combinations (`C → G → Am → F`) |
| :---: | :---: |
| ![Violin Teacher Play-Along](docs/screenshots/08_violin_teacher_play_along.png) | ![Guitar Chord Combos](docs/screenshots/10_chord_combos_guitar.png) |

| 2-Octave Scales & Grand Staff (`C3 → C5`) | 2-Octave Piano Studio (`C2 – C7` Octave Shift) |
| :---: | :---: |
| ![2-Octave Scale](docs/screenshots/19_multi_octave_2oct_scale.png) | ![2-Octave Piano Studio](docs/screenshots/20_piano_studio_2oct.png) |

<details>
<summary>More Screenshots (Daily Pitch & Range Finder CTA, Profiles & Keep Screen Awake, Progress Hub, Major Scales, Piano/Guitar/Ukulele Chords, Flute & Studio)</summary>

| Practice Hub (Daily Pitch · Sight-Read · Free Studio · Compose) | Profiles, Keep Screen Awake, Vocal Range, Audio Mix & Cloud Sync |
| :---: | :---: |
| ![Daily Pitch Training](docs/screenshots/02_daily_pitch.png) | ![Profile & Cloud Sync](docs/screenshots/18_profile_cloud_sync.png) |

| Progress & Trophy Shelf (4-Tab Shell · 7-Day Rhythm · 11 Instruments) | Major & Minor Scale Workout (Staff + Rainbow Keys) |
| :---: | :---: |
| ![Badges & Trophy Shelf](docs/screenshots/07_badges.png) | ![Major Scale Piano](docs/screenshots/11_major_scale_piano.png) |

| Piano Chord Lesson | Guitar Chord Lesson |
| :---: | :---: |
| ![Piano Chord Lesson](docs/screenshots/04_lesson_piano_chords.png) | ![Guitar Chord Lesson](docs/screenshots/05_lesson_guitar_chords.png) |

| Ukulele Chord Lesson | Concert Silver Flute Studio |
| :---: | :---: |
| ![Ukulele Chord Lesson](docs/screenshots/13_lesson_ukulele_chords.png) | ![Flute Studio](docs/screenshots/25_flute_and_9_instruments.png) |

| Tablet Practice Studio (2-Column Piano) |
| :---: |
| ![Practice Studio](docs/screenshots/03_studio_piano.png) |

</details>

## What's Included

- **Early-Unit Fingering & Key-Position Guides + On-Demand Virtual Instruments + Hands-Free Screen Wake Lock:**
  - **Progressive Fingering & Key-Position Guides (`FingeringGuide` & `FingeringGuideStrip`):** Early units (**Units 1–2**) automatically show compact, zero-tofu per-note guides on both Teach-First cards and active exercises — **6-hole vector Dizi diagrams** (`DiziHolesMiniWidget`), **3-valve vector Trumpet diagrams** (`TrumpetValvesMiniWidget`), **Piano key-position mini keyboards** (`KeyPositionMiniKeyboard` preserving 2- & 3-black-key landmarks + automatic `RH 1–5` fingerings), Flute key combos, Violin/Cello string+finger cues, Guitar/Ukulele frets, and Otamatone positions. Later units (**Units 3–6**), Daily Pitch, Smart Review, and Bridge mode fade guides OFF by default so learners build real literacy — with a 1-tap **`Fingering` / `Valves` / `Keys`** toggle and live **`Hear Piece`** note-by-note illumination (never spoiling blind ear quizzes or cluttering Voice).
  - **Sheet-First Lessons with On-Demand Virtual Instruments:** Acoustic instruments (**Dizi, Flute, Trumpet, Violin, Cello**) and **Mic / MIDI** practice modes keep lessons calm and sheet-music-first with live **`Mic Listening`** status and compact read-only fingering strips — hiding the large interactive virtual instrument until you tap **`Virtual <Instrument>`** (or `Quiet Room`) when practicing without your instrument.
  - **Hands-Free Screen Wake Lock (`WakeLockService`):** Automatically keeps your screen awake while reading sheet music or playing across **Android** (`FLAG_KEEP_SCREEN_ON`), **Web** (`navigator.wakeLock`), **Linux** (GTK idle inhibit), **macOS** (IOKit power assertion), and **Windows** (`SetThreadExecutionState`), safely releasing when backgrounded — configurable per profile via **Profile → Preferences → `Keep Screen Awake`**.
- **Playable Multi-Touch Chords, Practice Input Modes (`Touch · Real Mic · MIDI`), Spaced Repetition & Step-by-Step Song Chunking:**
  - **Chords That Actually Feel Great on Touchscreens & Real Instruments:** True multi-touch (`Listener` pointer tracking) on tablets, automatic mobile wide-chord framing (`G4–B4–D5` / `A4–C5–E5` visible together with zero octave-flipping!), standard **`1–5` piano finger numbers**, live **Chord Slot Strip** (`[ C4 ✓ ] [ E4 ✓ ] [ G4 ? ]`) with auto-advance on match, Guitar/Ukulele **Swipe-to-Strum** (drag left↔right across strings for live Down/Up strums in Pop Band!) + **Anchor-Finger transition tips**, **1-Tap Smart Chord Pads** (plus validated chord-tone piano scoring) in Pop Band, and **Mic Arpeggio Chord Check** (roll chord notes sequentially into the mic on a real piano/guitar/ukulele — fixing Sight-Reading Mode too!).
  - **Spaced Repetition (`Smart Review`), Embedded `Echo Play` & Combined Pitch + Rhythm Timing Grading:** Tracks per-instrument concept strength & forgetting curves (`skill_memory`, synced from Lessons, Karaoke & Sight-Reading Sprint and merged conflict-free in Cloud Sync v2), embeds **"Ear-to-Instrument Echo"** lessons directly into all 9 guided paths, displays **"Skills Strengthened"** after lessons & a **"Memory Strength & Smart Review"** dashboard on Progress, adds **`ON BEAT! / EARLY / LATE` Rhythm Precision** grading in Songbook Tempo mode & Play-From-Staff **`Beat Guide`**, and puts a 1-tap **`Key Anchor`** right inside Singing lessons!
  - **Guided Step-by-Step Song Chunking, Karaoke Phrase Looper, Composer-to-Songbook & Studio Metronome + Tonic Drone:** Breaks any Songbook piece into **2-bar chunks** (`70% → 85% → 100%` auto-speed ramp) + **Mic Stand Mode**; adds **Karaoke Phrase Looping** (`◀ ▶` phrase stepper) & a **3-Step Guided Vocal Warm-Up** (`+25 XP`); upgrades the **Melody Composer** with warm-parchment **Scale Guide glow**, **`Snap to Key`**, and 1-tap **`Practice in Songbook →`**; adds a **Studio Metronome (Tap Tempo) + Tonic Intonation Drone (`C / D / G / A`)**; and makes **Teach-First** note pills interactively clickable!
- **4-Step Interactive Vocal Range Finder & Per-Singer Adaptive Singing Course (`VocalRangeFinderDialog` + `VoiceModule` + `VocalCoachAnalyzer`):**
  - **Guided 4-Step Vocal Range Finder (Live Mic + Quiet Room):** Launches in 1 tap from the Singing Learn Path (`Test My Range`), Daily Pitch, Voice Studio, Profile Settings, or Onboarding! Walk smoothly through **Step 1: Easy Home Hum** → **Step 2: Gentle Low Walk-Down (down to `C2` / `60 Hz`)** → **Step 3: Comfortable High Walk-Up (up to `C6`)** → **Step 4: Range Summary & Fine-Tune** — classifying your voice across **6 voice types** (*Bass · Baritone · Tenor · Alto · Mezzo-Soprano · Soprano*), visualizing your **Comfort Core** & **Chest-to-Head Bridge** on a Koriko Range Bar, letting you audition **`Play My Range`** or tweak `-1 / +1` semitones, and syncing your range across devices via Firebase v2!
  - **Full Per-Singer Range Adaptation:** Every single Singing exercise across all **6 vocal units**, **Vocal Sirens**, **Register Bridges**, **Daily Pitch**, **3-Step Guided Warm-Up**, **Smart Review**, **Karaoke (`maxShift: ±24` semitones)**, **Songbook**, **Pop Band**, **Sight-Reading Sprint**, **Voice Studio**, and **Duet Mode** adapts automatically and stays strictly inside your personal comfortable `[low, high]` range!
  - **Vocal Stability Coach, Key Anchor & Personal Key Auto-Transpose (`VocalCoachAnalyzer`):** Detects **onset scoop**, **sustain pitch drift** (breath support!), and **leap overshoot** with live lane badges & post-Karaoke breath/stability coaching; plays a 1-second home-key **Tonal Anchor (`Do–Mi–Sol–Do`)** cadence; and auto-transposes Karaoke & Songbook songs (**`Key: Auto`**) right into your personal vocal sweet spot!
  - **Vocal-First 6-Unit Curriculum:** Tailored exclusively for singers (zero Guitar Capo or staff-reading clutter!) — progressing through *Breath, Sirens & Find Your Voice*, *Solfège & Vocal Leaps*, *Vocal Agility, Scales & Pentatonic Runs*, *Pop Chorus Hooks & Vocal Groove*, *Global Folk Vocals*, and *Chest-to-Head Register Bridges (Passaggio)* with embedded **Karaoke Milestones** (`twinkle`, `ode_to_joy`, `starlight_chorus`).
  - **Parabolic Vocal Siren Glides (`VocalPitchLaneWidget`):** Trace smooth glowing parabolic glide arcs (`Start → Peak → Home`) with live voice contour feedback, pulsing milestone rings, and a 1-tap **`Quiet Room: Simulate Glide`** fallback — unlocking the **`vocal_glide_pro` (Siren Glider)** badge!
  - **8 Built-In Karaoke Songs + Quick Voice Presets & 60s Siren Warm-Up:** Sing 8 built-in songs (*Twinkle*, *Ode to Joy*, *Mary Had a Little Lamb*, *Happy Birthday*, *Amazing Grace*, *Happy Celebration*, *Sakura Vocal*, *Starlight Pop Chorus*), run the timed **60s Siren Warm-Up**, or switch coarse voice presets (*Soprano / Alto / Low*) anytime!
- **Mobile-First Phone Redesign, Native Edge-to-Edge Rendering & Safe Area Insets:**
  - **Crisp Native Edge-to-Edge Display:** Uses Flutter's native DPI scaling, Impeller vector rendering, Android edge-to-edge system bars (`WindowCompat` + `shortEdges` cutout mode with zero white top bar), and a 1-tap **Display & Text Size (`Auto · Large · XL`)** picker in Profile Settings!
  - **Big, Thumb-Friendly Mobile Ergonomics:** `46px` 4-control Top HUD, spacious `64px` **4-tab Bottom Bar (`Learn · Songs · Practice · Progress`)**, `48–56px` touch targets, `15–22px` readable mobile typography, `54px` thin pitch gauge, `215–220px` bold Vocal Pitch Lane & Siren Glide, finger-playable **1-octave mobile Piano (`◀ Oct | C4 – C5 | Oct ▶`, auto-centering on active notes!)**, 3-tab `Songbook | Karaoke | Pop` bar, 4-tab `Daily | Sprint | Studio | Compose` Practice bar, collapsible `⚙ Options ▾` drawer, and live-searchable Song Picker — verified with **0 overflows and 0 clipped texts** down to `360×740`.
  - **Zero-Lag Full-Track Audio Pre-Caching, Companion ADPCM Bank, Shared Web Audio & Progress/Cancel Loading Banner (`AudioTrackRenderer` + `AudioEngine`):** Before beat 0 across Songbook, Pop Band, Karaoke, Duet, Lessons, Teach Cards, Melody Composer, World Scales, Daily Pitch, Practice Studio, and Vocal Range Finder, Mulingo pre-renders full songs, backing tracks, and previews in a background `Isolate` (or 8 ms async chunks on Web) from **36 companion 4-bit IMA ADPCM samples** (`~741 KB`) + procedural drums/bass with an `80 ms` DAC/Bluetooth silent lead-in, `tanh` soft-limiter, and an **8-track / 16 MB LRU cache** (backed by a single shared **`window.mulingoWebAudio` `AudioContext`** on Web). Displays a warm Koriko **loading banner with live progress bar & 1-tap `Cancel`** only on cold cache (skipping instantaneously on cached replays), warms up the microphone during load on mic-driven modes, and locks visual playheads & fingering highlights to the real hardware playback clock (`activeTrackPositionSec`) while preserving per-headset Bluetooth sync calibration!
  - **Studio Multisampled OGG Audio, Isolate Early-Exit YIN & Zero Idle Frames:** Ships **36 original MIT-licensed `64k` mono OGG Vorbis multisamples** (`478 KB`, paired with the 36 companion `.adpcm` pre-render samples and procedural PCM WAV fallback for percussion, SFX, and synth instruments like Otamatone), **Early-Exit 2×-decimated YIN pitch detection** (`~0.07 ms/frame` in Dart, extended down to `60 Hz` for Bass `C2`) running on a **background `Isolate`** (`0 ms` main-thread UI stalls!), and on-demand animations with **0 idle ticker frames** + `TickerMode` tab pausing for cool, battery-friendly phone & tablet sessions.
  - **Optional `✨ AI Scan (Gemini)` Multimodal Sheet OMR + Offline Save Backup & Restore:** Add `GEMINI_API_KEY` in `.env` (`make initenv`) to unlock 1-tap multimodal AI sheet-music scanning right beside the always-working offline OMR scanner — and use **Profile → Copy Backup Code / Restore Backup** for 1-tap offline JSON save transfer & conflict-free merging even without Firebase!
- **Real Sheet-Music Literacy Track, 3-Stage Scaffolding & Authentic Vector Engraving:**
  - **Literacy-First Curriculum:** Reading Sheet Music (Unit 3) and Rhythm, Rests & Ties (Unit 4) come right up front — complete with **Teach-First Micro-Cards** (hear & learn each concept before being quizzed!), interactive **Play-From-Staff** black-ink phrase lessons, **Quick Review** end-of-lesson mistake re-queue, and embedded **Play a Real Song Milestone** cards inside Units 2, 3, and 6.
  - **Graduated 3-Stage Scaffolding:** Smoothly fade out visual crutches as you improve — **Guided** (rainbow note colors & guides) → **Bridge** (classic black-ink sheet music while keeping your instrument visible) → **Sight-Read** (black-ink staff only via mic, USB/Bluetooth MIDI, or blind keys).
  - **True Vector Music Notation (`StaffWidget`, `SongPlayAlongWidget`, `SheetPageWidget`):** Zero-tofu procedural vector engraving for key signatures (`C/G/D/A/F/Bb/Eb` + relative minors), time signatures (`4/4`, `3/4`, `6/8`), sharps `♯`, flats `♭`, naturals `♮`, quarter/half/whole/eighth rests, curved ties, beamed eighth-note groups, ledger lines, and simultaneous **Two-Hand Grand Staff** notation.
- **Printed Multi-System Page View, Two-Hand Piano (`RH / LH / Both`), A–B Looper & Trouble-Bars Coach (22+ Songs):**
  - Switch any song between **Scroll View** and printed **Multi-System Page View** (`SheetPageWidget`) with crisp measure numbers and tap-to-set **A–B Bar Loops**.
  - **Two-Hand Piano Mastery:** Every song includes a musical Bass-Clef Left-Hand accompaniment (`build_lh_events`) with **`Hands: Both | RH | LH`** isolation — plus 4 new classical & cinematic showcase arrangements (*Minuet in G (Bach)*, *Für Elise Theme (Beethoven)*, *Canon in D — Two-Hand Piano*, and *Moonlight Cinema Ballad*).
  - **Post-Song Trouble-Bars Coach:** Automatically flags your 1–2 trickiest measures in coral on Page View and offers a 1-tap **`Drill Bars X–Y at 75% Speed`** loop!
- **60-Second Sight-Reading Sprint & Weak-Notes Focus (`Practice → Sight-Read`):**
  - High-energy 60-second note-reading sprint + untimed **Weak Notes Focus** powered by per-note mastery tracking (`AppState.note_mastery`). Answer via 7-letter Note Pad (`♭ / Natural / ♯`), Piano Keys, PC keyboard (`A–G`), live Microphone, or USB/Bluetooth MIDI — while strictly respecting the 3-tier instrument notation policy!
- **Record Any Melody → Auto-Generated Playable Sheet Music (`● Record` / `Record Melody (Mic)`):**
  - Hum, sing, or play a tune into your microphone (or USB/Bluetooth MIDI keyboard) — **100% offline**!
  - `MelodyTranscriber` tracks your live rising/falling pitch contour, segments individual notes & repeated syllables, quantizes rhythms and rests (`1/8` or `1/4` grid at `72–128 BPM` with optional metronome count-in), auto-detects the **Key Signature**, and auto-harmonizes **diatonic chords** (which automatically unlocks **Two-Hand Bass-Clef Piano accompaniment**!).
  - Preview the freshly engraved sheet music on `SheetPageWidget`, audition with **`▶ Hear Melody`**, shift octaves (`-1 Oct / +1 Oct`), or tap **`Try Sample Hum`** in a quiet room — then hit **`Save & Learn in Songbook!`** to practice your own melody on any instrument!
- **Modular Pluggable Instrument Architecture (`lib/instruments/`) & Modular Firebase v2 Schema:**
  - Every instrument lives in its own self-contained `InstrumentModule` file registered in `InstrumentRegistry` (encapsulating metadata, 3-tier notation policy, miniature icon, real-time `AcousticCoach` DSP rules, intonation tips, spotlight unit, badges, and interactive stage builders). Adding a new instrument (e.g., Saxophone, Clarinet, Erhu, Harp) takes **1 new module file + 1 registry line** — and works automatically across every screen and in the modular **Firebase Firestore v2** schema (`instrument_progress.<instrument_id>` with forward-compatible conflict-free merges across devices)!
- **USB/Bluetooth MIDI Keyboard Input & Offline MusicXML (`.musicxml`/`.mxl`) + MIDI (`.mid`) + Photo OMR Importer:**
  - Plug in any class-compliant USB or Bluetooth MIDI piano/controller (`MidiInputEngine`) for instant zero-latency polyphonic detection across Lessons, Songbook, Pop Band, Record Melody, and Sight-Reading Sprint — with a live **`MIDI`** badge in the top HUD.
  - Import your own real sheet music **100% offline** in the 3-tab **`+ Import Sheet`** modal (`SheetMusicImportDialog`): load **MusicXML (`.musicxml`/`.xml`/`.mxl`)** or **Standard MIDI (`.mid`)** files, scan printed sheet-music photos via the built-in pure-Dart **Photo OMR Scanner** (`SheetMusicScanner`), or **Record Melody (Mic)**!
- **Live Rising & Falling Voice Pitch Curve + Glowing Dot Across Every Singing Mode:**
  - Every singing view (**Karaoke**, **Songbook Singing**, **Singing Lessons**, **Daily Pitch**, **Sight-Reading Sprint**, **Practice Studio**, **Pop Band**, and **Duet Mode**) displays a smooth 60fps **glowing live voice pitch curve and luminous Voice Dot** that visibly rises and lowers as you sing, breaks cleanly across silence/breaths, adds a subtle horizontal voice-level guide line + `▲`/`▼` directional cues, and always shows the target note & solfège.
- **Audio Balance Mix (`Profile → Audio Balance Mix`):**
  - Independently adjust **Melody**, **Backing Band**, and **Metronome** volumes so learners can hear their own playing clearly or fade out guide melodies.
- **Scalable "My Instruments" Catalog (`InstrumentCatalogDialog` — Turn Instruments On/Off):**
  - Keep your learning space focused and clutter-free even as new instrument modules are added! First-run setup and new learner profiles start cleanly with just your chosen starter instrument enabled, while **Top Bar → `+ Add / Manage Instruments`** and **Profile → My Instruments** open a fast, searchable, family-filtered (`Keys · Strings · Winds & Brass · Voice · Fun & Synth · Theory & Ear` + any future module family) virtualized catalog where you can toggle any instrument **ON or OFF** anytime without losing XP, stars, or progress (synced across devices via Firebase v2).
- **11 Selectable Modular Instruments with Dedicated Components** (searchable, family-filtered catalog + compact top-bar switcher):
  - **Piano:** Interactive 2-octave keyboard (`PianoWidget`) with rainbow Boomwhacker note colors, octave shift (`C2–C7`), Grand Staff, triad & pop 7th/inversion builders, **Chord Combinations**, and **2-Octave Major & Minor Scales**.
  - **Guitar:** Interactive 6-string fretboard & chord diagrams (`GuitarFretboardWidget`, open & upper-neck frets `1–12`), Karplus-Strong plucked & strummed acoustic guitar synthesis, open & pop color chords (`Fmaj7`, `Cadd9`, `Em7`, `Dsus4`), **Island Strum**, **Capo Transposer**, and **Spanish Flamenco & Blues Guitar Scales**.
  - **Ukulele:** Interactive 4-string Hawaiian koa fretboard (`UkuleleFretboardWidget`, re-entrant `G4–C4–E4–A4` tuning), bright nylon-string Karplus-Strong pluck & strum synthesis, easy open & pop chords (`C, Am, Am7, F, G, G7, Cadd9, Dm, Em, A, D`), **Chord Combinations**, and upper-neck scales.
  - **Violin & Cello:** Custom ebony fingerboards (`BowedStringWidget`) with Suzuki-style colored 1st-position finger tapes (`F1–F4`) + dynamic 3rd/4th-position expansion, bowed string synthesis, Treble/Bass staff reading, **Precision Intonation Pitch Meter** (`PitchMeterWidget`) with teacher finger tips, and **Play-Along Mode** with optional **Metronome (`48–120 BPM`)**.
  - **Concert Flute (`Flute`):** Airy silver concert flute synthesis, interactive **Silver Flute Key Fingering Diagram** (`WindFingeringWidget` showing Thumb, `L1–L3`, `R1–R3`, and `Eb` pinky keys across 2 octaves + breath register hints), live pitch meter, and Celtic & Japanese folk melodies!
  - **Chinese Bamboo Dizi (`Dizi` / 笛子):** Authentic bright reedy bamboo + *dimo* membrane synthesis, custom-drawn **6-Hole Bamboo Dizi** with crimson silk tassel, blow hole, shimmering *dimo* hole, traditional Key-of-D fingerings (`全按作5` closed/half/open holes + Jianpu notation `1 2 3 5 6`), Overblow high-octave training, and Chinese Gong pentatonic melodies!
  - **Brass Trumpet (`Trumpet`):** Bold brass synthesis with crisp harmonic bloom, custom-drawn **Interactive 3-Valve Bb Trumpet** (`TrumpetValveWidget` with clickable piston valves `1`, `2`, `3`), authentic written/concert valve combos + lip-buzz harmonic partials, brass fanfares, pop hooks, and Blues scales!
  - **Singing (Voice):** Dedicated **6-Unit Adaptive Singing Course**, **4-Step Interactive Vocal Range Finder** (6 voice types), live **Vocal Pitch Lane**, **Parabolic Vocal Siren Glides**, precision **Pitch Meter**, and full **Karaoke Mode**.
  - **Otamatone (`Fun & Synth`):** Playful interactive glissando touch-ribbon & squeeze-cheek `OtamatoneWidget` with `'otamatone'`/`'otamatone_wah'` synth timbres, compact **Otamatone Fun Lab**, and full Songbook/Pop Band/Studio/Sprint/Duet/Composer support!
  - **Music Theory (`Theory & Ear`):** First-class toggleable instrument module (`TheoryModule`) placing all **5 Music Theory Labs** (*Ear Training & Intervals*, *Reading Sheet Music & Notation*, *Rhythm, Rests & Grooves*, *Harmony & World Ears*, and *Compose Your Own Music*) directly inside the **Learn** guided path with 1-tap `Melody Composer` & `World Scales` shortcuts, piano-keyboard play-along (no forced mic), Grand Staff support, and the unlockable **`Music Theory Scholar`** badge!
- **World Scales & Cultural Music Explorer (`Practice → Compose → World Scales` + `World Scales` Curriculum Unit):**
  - Explore, hear, and play **9 authentic cultural scale traditions**: **Chinese Gong Pentatonic (`五声音阶`)**, **Japanese Hirajoshi (`平調子`)**, **Japanese Yo Folk (`陽音階`)**, **Indian Raga Bhairav (`भैरव`)**, **Indian Raga Yaman (`यमन`)**, **Middle Eastern Maqam Hijaz (`حجاز`)**, **Spanish Flamenco Phrygian Dominant**, **Blues & Jazz Hexatonic**, and **Celtic / Irish Dorian Mode**!
  - Audition any cultural scale on its signature instrument (**Dizi**, **Flute**, **Guitar**, **Trumpet**, **Violin**, or **Piano**), inspect live fingerings & staff notation, play cultural phrases, and take the **Global Scales Ear Quiz**!
- **Singing Karaoke Mode, Pitch Meter & YouTube URL Importer:**
  - Scrolling pitch bars + synchronized sing-along lyrics + real-time **Pitch Meter** (`-50c Flat` ← `0c IN TUNE` → `+50c Sharp`).
  - **Automatic Trouble-Note Vocal Coach:** Tracks which lyrics/notes the singer went sharp, flat, or missed, and launches a slowed-down looping coaching drill with a louder guide tone to nail tricky notes.
  - **YouTube URL & Lyrics Import:** Paste a YouTube URL on desktop (uses `yt-dlp` + optional `ffmpeg` + built-in YIN pitch scanner to extract timed lyrics and/or melody pitch contours offline to local app storage `karaoke_songs/`), paste LRC/WebVTT/plain lyrics directly on any platform (including Android), or use the companion CLI script [tools/import_youtube_song.py](tools/import_youtube_song.py).
- **Melody Composer & World Scales Lab (`Practice → Compose`):**
  - **Interactive Melody Composer Lab (`MelodyComposerWidget` & `CompositionEvaluator`):** Rainbow 8-beat piano-roll grid + live Musical Staff + optional backing chords + 10-timbre instrument switcher. Includes guided composition challenges (**"Create a Happy Melody!"**, **"Create a Sad Melody!"**, **"Create a Festive Melody!"**, **"Create a Spooky Melody!"**, and **Free Songwriter**), warm-parchment **Scale Guide** glow, **`Snap to Key`**, music-theory evaluation feedback, local song saving (`compositions/`), and 1-tap **`Practice in Songbook →`**!
- **6 Original Ghibli-Inspired Companions & Bundled Storybook Typography:**
  - Warm hand-painted **Koriko seaside-bakery storybook palette** paired with bundled OFL **Quicksand** display headings & **Lato** body typography (with automatic multi-script fallbacks for Japanese, Chinese, Hindi, Arabic & musical symbols), crisp procedural vector icons (`NavIconWidget`), and circular illustrated portraits (`AvatarBadgeWidget`).
  - Ships with **6 original copyright-safe hand-painted watercolor companions** (4 moods each: `idle`, `excited`, `singing`, `thinking`) — **Pip** (Music Cat), **Bramble** (Woodland Spirit), **Sootie** (Star-Dust Sprite), **Ember** (Hearth Flame), **Mochi** (Rain-Leaf Guardian), and **Koda** (Forest Echo Spirit) — tap any mascot to cycle companions with a playful chime, or choose your favorite in Onboarding or Profile!
- **Streamlined 4-Destination Shell (Tablet · Desktop · Mobile) & Guided Progression:**
  - **4 Clean Destinations (`Learn · Songs · Practice · Progress`)**: Uses a sleek **Left Navigation Rail** on Tablet Landscape (`1280×800`) and Desktop (`1440×900+`, with `1–4` keyboard shortcuts) and automatically switches to a spacious **4-Tab Bottom Bar** on Mobile Portrait (`360×740`–`412×915`) — with **Melody Composer & World Scales** tucked cleanly inside **Practice → Compose** and **Music Theory Labs 1–5** integrated natively as a toggleable instrument inside **Learn**!
  - **Guided Learning Journey:** "Up Next" Continue Hero Card, configurable **Daily XP Goal** (`30 / 50 / 100 XP`), **7-Day Practice Rhythm** calendar, per-instrument **Mastery Ranks** (`Starter → Explorer → Apprentice → Performer → Virtuoso → Maestro`), sequential unit unlocking with a 1-tap parent/teacher **Free Explore** toggle, skippable 2-step **Welcome Onboarding**, and a post-lesson **`NEXT LESSON →`** flow!
- **Real-Time Acoustic Tone & Technique Coach (`AcousticCoach`):**
  - Pure-Dart time-domain + Goertzel harmonic DSP (`< 1 ms` per 2048-sample frame) running alongside YIN in `MicPitchEngine` — gives gentle, smoothed technique hints based on how you sound: Violin/Cello bow pressure (`LIGHTER BOW` / `SINK BOW` / `STEADY BOW`), Flute/Dizi overblowing octave cracks & breathiness (`SOFTER AIR` / `GENTLER BREATH` / `FOCUS AIR`), Trumpet high partials (`RELAX LIPS` / `EASE UP`), Guitar/Ukulele fret buzz & squeezing sharp (`FRET BUZZ` / `LIGHTER FINGER`), and Singing strain/breathiness/wobble (`EASY BREATH` / `DEEPER BREATH` / `STEADY TONE`). Surfaced in `PitchMeterWidget` and via the subtle warm-parchment `ToneCoachPill` (respecting the 3-tier notation policy).
- **Sheet Music Photo Import (Built-In Offline OMR Scanner):**
  - Take a photo of printed sheet music or pick any PNG/JPG/WebP image right inside Mulingo (`+ Import Sheet Photo`) — works **100% offline** with zero cloud APIs or external dependencies!
  - Pure-Dart Optical Music Recognition (`SheetMusicScanner`): adaptive luminance thresholding → 5-line horizontal projection staff detection → staff-line suppression & notehead blob detection → Treble/Bass Clef & Key Signature (`C / G / D / F / Bb`) pitch mapping → green detection overlay preview.
  - Fine-tune any scanned note (`▲ +1`, `▼ -1`, `1b / 2b` beat duration, `+ Add Note`, `Delete`), preview the melody on live audio, and save directly into local app storage (`imported_songs.json`) so your sheet music plays across **all 11 instruments** in the **Global Songbook** (`My Sheet Photos` filter)!
- **Instrument-Authentic 3-Tier Notation Display (`MusicTheory.get_notation_mode`):**
  - **Set-Pitch Instruments (`Piano`, `Guitar`, `Ukulele`, `Flute`, `Dizi`, `Trumpet`, `Music Theory`):** Use **real scrolling sheet music notation** (Treble, Bass, or automatic Grand Staff with duration-accurate hollow half/whole notes, filled quarter/eighth notes, stems, flags, augmentation dots, ledger lines, sharp accidentals, barlines, and chord symbols) — **no pitch bar**.
  - **Variable String & Fretless Instruments (`Violin`, `Cello`, `Otamatone`):** Display **both** normal sheet music notation (Treble / Bass clef) **and** a sleek **thin pitch bar** (`PitchMeterWidget.thin_mode`) for live intonation guidance.
  - **Singing (`Voice`) Only:** Uses the **vocal pitch bar** (no sheet music staff) while always prominently displaying the current target note, solfège, and heard note.
- **De-Cluttered Tablet UI with Modal Pickers:**
  - Keeps the playing stage spacious and distraction-free: song selection (`Choose Song`), Pop Band charts (`Choose Pop Song`), Duet arrangements (`Choose Duet`), and the 9 World Cultural Scales (`Choose Cultural Scale`) open in clean full-screen modal dialogs (`SongPickerDialog`), while secondary controls (instruments, sections, keys, audition timbres) use warm storybook dropdowns.
- **Global Songbook — 22+ Fun Songs Across 4 Levels & 8+ World Cultures (`Songs` tab):**
  - Breaks up scale practice with real, recognizable songs across every level (`Lv 1: First Songs` → `Lv 2: Folk & Fun` → `Lv 3: World & Pop` → `Lv 4: Showpieces`) and culture — now including **Two-Hand Piano**, **Scroll ↔ Printed Page View**, **A–B Bar Looper**, and **Trouble-Bars Coach**:
    - **Classical & Cinematic Showcase:** *Minuet in G (Bach)*, *Für Elise Theme (Beethoven)*, *Canon in D — Two-Hand Piano*, *Moonlight Cinema Ballad*
    - **East Asia:** *Sakura, Sakura* (Japan), *Mo Li Hua / Jasmine Flower* (China), *Arirang* (Korea)
    - **Europe & Celtic:** *Hot Cross Groove*, *Twinkle Starlight*, *Frère Jacques*, *Ode to Joy*, *Scarborough Fair*, *Greensleeves*, *Swallowtail Meadow Celtic Jig*
    - **Spain & Latin:** *La Cucaracha Fiesta* (Mexico), *Andalusian Sunset Flamenco* (Spain)
    - **India & Middle East:** *Midnight Oasis Maqam Hijaz* (Middle East), *Sunrise Over Jaipur Raga Bhairav* (India)
    - **Jazz, Blues & Pop:** *When the Saints Go Marching In* (New Orleans), *Koriko Bakery Waltz*, *French Quarter Blues Shuffle*, *Pop Canon Crossover (2 Octaves)*
  - **Wait-For-Me Mode** (waits calmly for each note while you learn) OR **Play Along with Backing Band** (`65% / 75% / 85% / 100%` speed + drums & bass!), **3-Stage Reading Cues**, works on **all 11 instruments**, tracks per-song 1–3 star ratings, and unlocks the **`songbook_star`** badge!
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
  - Learners can graduate from visual guides to reading real notes! Toggle **"Hide Keys & Cues (Read Staff)"** directly inside lessons, per-player in **Duet Mode** (`Hide Keys` → `Staff Only`), or globally per learner profile in **Learner Profiles & Settings**.
  - Hides the on-screen keyboard, fretboard guides, note-name labels, and Suzuki finger tapes, replacing them with crisp black-ink sheet music (`StaffWidget`) + live microphone pitch listening (or blind PC key input) so learners read straight from the staff!
- **Offline-First Family Cloud Sync (100% Pure Firebase Google Sign-In + Firestore):**
  - Always works 100% offline with local app-support JSON persistence (`mulingo_save.json`).
  - Optionally sign in with **Google Sign-In only** (no email/password!) directly through **Firebase Auth REST API** (`accounts:createAuthUri` → `accounts:signInWithIdp` + Firestore REST in `lib/services/cloud_sync.dart` — **zero Google Cloud Console OAuth client keys**) to merge learner profiles, XP, gems, streaks, badges, and settings across devices without losing offline progress. All optional API keys (Gemini + per-platform Firebase) live in gitignored `.env` (`make initenv`) — see [.env.example](.env.example) and [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).
- **Daily Pitch Training:**
  - Three modes: **Daily Mix (Ear + Mic)**, **Live Mic & Singing/Intonation Challenge**, and **Quiet Ear Training** (no mic needed).
  - Every microphone exercise includes a 1-tap quiet-room tap fallback.
- **Progressive Duolingo-Style Curriculum & Gamification:**
  - Sound & Pitch Explorer → Instrument Spotlight Lab → **Major & Minor Scales + Chords** → Reading Sheet Music (Treble & Bass) → Rhythm & Beat Lab (interactive tap-the-beat drum pad) → Intervals & Super Ears.
  - Offline-first multi-profile local save (`mulingo_save.json`) with optional Google / Firebase cloud sync, daily streaks, XP & levels, gems, 1–3 star ratings, combos, friendly hearts, 6 original Ghibli-inspired companions, watercolor confetti bursts, and 24 unlockable badges.

## Running the Project

1. Install **Flutter 3.27+ (recommended 3.50+)** from [flutter.dev](https://flutter.dev/) — or let `make run` / `make test` / `make apk` auto-bootstrap Flutter `3.50.4` into `~/.cache/mulingo-toolchain/flutter`.
2. Run `make run` (or `flutter pub get && flutter run`) to launch Mulingo on Android, Linux, Windows, macOS, or Web!

> **Optional YouTube Karaoke Import on Desktop:** Install [`yt-dlp`](https://github.com/yt-dlp/yt-dlp) (for captions/lyrics) and `ffmpeg` (for melody pitch contour extraction) on your system `PATH`. On Android or offline, paste timestamped LRC/VTT or plain lyrics right inside the Karaoke tab, or convert a video on desktop with `python3 tools/import_youtube_song.py "<YOUTUBE_URL>"`.

## Local Configuration & API Keys (`.env` + `make initenv`)

Mulingo runs **100% offline by default** with zero keys required. When you want to configure a **Gemini API key** (unlocking `✨ AI Scan (Gemini)`) and/or **Pure Firebase Cloud Sync**, **all local configs live in ONE single gitignored `.env` file** at the repository root:

1. Create your gitignored `.env` from [`.env.example`](.env.example) (listed in `.gitignore` so secrets are never committed):
   ```bash
   make initenv
   ```
2. Fill in any variables you need in `.env` (**pure Firebase** — shared defaults plus optional per-platform `FIREBASE_<PLATFORM>_*` overrides for `ANDROID`, `WINDOWS`, `LINUX`, `MACOS`, `WEB`, or optional separate gitignored `.env.<platform>` files!):
   ```dotenv
   GEMINI_API_KEY=
   GEMINI_MODEL=gemini-3.8-flash
   FIREBASE_API_KEY=
   FIREBASE_PROJECT_ID=
   # Optional per-platform Firebase overrides (ANDROID, WINDOWS, LINUX, MACOS, WEB):
   FIREBASE_ANDROID_API_KEY=
   FIREBASE_ANDROID_PROJECT_ID=
   FIREBASE_WINDOWS_API_KEY=
   FIREBASE_WINDOWS_PROJECT_ID=
   ```
3. **Automatic Build Injection & Precedence (`lib/services/local_secrets.dart`):**
   - Running `make apk` forwards `.env` plus `.env.android` keys via `--dart-define` inside `tools/build_apk.sh` and prints **redacted** status lines (raw secret values are never logged).
   - At runtime, `LocalSecrets.getFirebaseConfig()` automatically detects the active platform (`android` / `windows` / `linux` / `macos` / `web` / `ios`) and overlays platform-specific `FIREBASE_<PLATFORM>_*` values (or `.env.<platform>`) on top of shared `FIREBASE_*` defaults, resolving: **OS env vars → local/app-data `.env.<platform>` → `.env` → compile-time `--dart-define`** (with legacy `secrets.json` fallback).
   - Full variable reference & per-platform pure Firebase walkthrough: [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).

## Hosting on GitHub Pages (Hybrid Web Storage + Firebase Sync)

Mulingo compiles cleanly to a static Flutter Web bundle (`.github/workflows/pages.yml` + `make web`) that runs directly on **GitHub Pages** with free HTTPS (enabling live browser microphone pitch detection):

1. **Enable GitHub Pages:** In your GitHub repo go to **Settings → Pages → Source** and select **GitHub Actions**. Pushing to `main` automatically runs `flutter analyze`, `flutter test`, `flutter build web --release --base-href /<repo>/`, and publishes to `https://<user>.github.io/<repo>/`.
2. **Hybrid Persistence (`localStorage` + Firebase Cloud Sync):**
   - Visitors can start learning immediately with zero login — progress, imported sheets, compositions, and custom karaoke charts persist locally in browser `localStorage`.
   - To enable cross-device **Google Sign-In + Firestore sync** on GitHub Pages:
     1. Add your public Firebase Web config (`FIREBASE_WEB_API_KEY`, `FIREBASE_WEB_PROJECT_ID`, `FIREBASE_WEB_APP_ID`, `FIREBASE_WEB_AUTH_DOMAIN` — or shared `FIREBASE_*`) under **GitHub Repo → Settings → Secrets and variables → Actions**.
     2. Add `<your-username>.github.io` to **Firebase Console → Authentication → Settings → Authorized domains**.
     3. Ensure Firestore Security Rules restrict `users/{uid}/**` to `request.auth.uid == uid` (see [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md)).
3. **Bring Your Own Gemini API Key (Optional):** Public GitHub Pages builds never embed `GEMINI_API_KEY`. Offline Sheet Photo OMR & MusicXML/MIDI always work free, and learners can optionally paste their own Gemini API key in **Profile → Settings** (or inline inside **Import Sheet → Enter My Gemini Key**) — stored solely in their own browser's `localStorage`.

## Running Automated Tests

Mulingo includes **514+ automated Flutter unit, widget, and visual parity tests** (`0` analyzer warnings, `0` RenderFlex overflows across `360×740` mobile & `1280×800` tablet) covering **Early-Exit YIN pitch detection (`0.07 ms/frame`, down to `60 Hz` Bass `C2`)**, **pure-Dart full-track PCM pre-rendering (`AudioTrackRenderer`, 4-bit IMA ADPCM decoding, LRU track caching & Koriko `audioLoadingBanner` progress/cancel across all playback screens)**, real-time **AcousticCoach** & **VocalCoachAnalyzer**, **4-step `VocalRangeFinderDialog` & full per-singer range adaptation across Bass/Baritone/Tenor/Alto/Mezzo/Soprano**, **cross-platform `WakeLockService` & Profile toggle**, **early-vs-late `FingeringGuide` / `FingeringGuideStrip` & on-demand virtual instruments**, offline **MelodyTranscriber**, hybrid multisampled OGG + ADPCM/WAV + shared Web Audio **AudioEngine**, Isolate **MicPitchEngine** & **MidiInputEngine**, all **11 pluggable `InstrumentModule`s** (including **Music Theory** & playable **Otamatone** + 35-module scalable **My Instruments** catalog stress tests), full **Curriculum** (including the adaptive 6-unit Flagship Singing Course + 5 Music Theory Labs + `ear_echo_play` + Otamatone Fun Lab), **22+ Songbook songs + Two-Hand LH**, **5 Pop songs**, **7 Duets**, **8 Karaoke songs**, **Hear Piece live fingering highlights**, hybrid **Web `localStorage` + Firebase Web Auth + BYO Gemini key**, offline **Photo OMR / MusicXML / `.mxl` / MIDI / Gemini AI Scan / YouTube LRC-VTT**, true multi-touch **PianoWidget**, Swipe-to-Strum **Guitar/Ukulele**, **Strings/Winds/Trumpet/Otamatone** technique cues, **Scroll ↔ Page View**, **4-tab `MainShell`**, **3-Tier Notation Policy**, **SM-2 SRS `Smart Review`**, and **Firebase Firestore v2** conflict-free merge (including timestamped vocal-range & enabled-instrument merges):

```bash
make test
# or directly:
flutter analyze && flutter test
```

## Exporting & One-Command Android Sideload (`make apk`)

### Instant Sideloadable Android APK (`make apk` & `make apk-release`, powered by `mcj`)
Build a signed, immediately sideloadable Android APK (`builds/android/Mulingo.apk`) with a single command:
- Auto-bootstraps **Flutter `3.50.4`** into `~/.cache/mulingo-toolchain/flutter` if `flutter` is not already on `PATH`.
- Depends on upstream **[`mcj`](https://github.com/frgorp/mcj)** (auto-checked out and built in gitignored `.mcj/` on first build; requires `cmake`, `g++`/`clang++`, `zlib1g-dev`, and Android SDK `build-tools`).
- **Fast zero-Gradle APK packaging:** Compiles Dart & Flutter assets via `flutter assemble` (forwarding `.env` / `.env.android` keys via `--dart-define`) and uses **`mcj repack`** to inject fresh `lib/<abi>/libapp.so` + `assets/flutter_assets/**` into the cached native plugin shell (`.mcj-apk-cache/`), stamp `versionCode`/`versionName`, 16 KiB page-align (`zipalign -P 16 4`), and sign via `mcj`'s native AOT `apksigner`. Gradle (`flutter build apk`) runs only once when native plugins (`pubspec.lock`) or `android/app/src/` change (or via `make apk-shell-rebuild`).

```bash
make apk                           # Debug APK via flutter assemble + mcj repack
make apk-release                   # Universal release APK via flutter assemble + mcj repack
make apk-release ABI=arm64-v8a     # Single-ABI arm64-v8a release APK (~26 MiB)
adb install -r builds/android/Mulingo.apk
```

- Also includes `make mcj`, `make apk-shell-rebuild`, **`make distribute` / `make distribute-release`** (build & upload Android APK to **Firebase App Distribution**; run `make firebase-login` once — see [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md)), `make linux`, `make win64`, `make web`, `make run`, `make test`, `make clean`, `make clean-all`, and `make help`.

## Project Layout

```text
mulingo/
├── LICENSE                               # MIT License
├── Makefile                              # Turnkey make initenv, make test, make apk, make distribute, make linux, make win64, make web, make run
├── pubspec.yaml                          # Flutter 3.50+ dependencies, bundled Quicksand/Lato fonts & shared audio/mascot assets
├── .env.example                          # Unified .env secret template (`make initenv` -> gitignored .env)
├── android/                              # Native Android edge-to-edge (shortEdges, #F7F1E3 launch bg, RECORD_AUDIO)
├── lib/
│   ├── main.dart                         # Edge-to-edge SystemChrome entry point & MulingoApp
│   ├── core/                             # ui_theme.dart, music_theory.dart, fingering_guide.dart, bootstrap.dart, map_utils.dart, canvas_text.dart, platform_io.dart, web_bridge.dart
│   ├── state/                            # app_state.dart (SAVE_VERSION=2, strict per-instrument progress & SM-2 SRS)
│   ├── dsp/                              # yin_detector.dart (0.07 ms), acoustic_coach.dart, vocal_coach_analyzer.dart, melody_transcriber.dart
│   ├── instruments/                      # instrument_module.dart, instrument_registry.dart + 11 modular instrument plugins (incl. Music Theory & Otamatone)
│   ├── data/                             # curriculum.dart, exercise_generator.dart, songbook/pop/duet catalogs, composition_evaluator.dart
│   ├── services/                         # audio_engine.dart, audio_track_renderer.dart, mic_pitch_engine.dart, midi_input_engine.dart, wake_lock_service.dart, cloud_sync.dart, local_secrets.dart, sheet_music_scanner.dart, sheet_file_importer.dart, gemini_omr_client.dart, youtube_importer.dart
│   ├── widgets/                          # 31 Koriko storybook widgets (StaffWidget, FingeringGuideStrip, VocalPitchLane, VocalRangeFinderDialog, InstrumentCatalogDialog, PitchMeter, multi-touch Piano, Swipe-to-Strum Guitar/Uke, Otamatone, SheetPage, SongPlayAlong, MelodyComposer, dialogs, Mascot, NavIcon, etc.)
│   └── screens/                          # main_shell.dart + 4 streamlined hubs (Learn, Songs, Practice [incl. Compose & World Scales], Progress), LessonSessionScreen, ProfileScreen
├── assets/
│   ├── audio/samples/                    # 36 MIT-licensed studio 64k mono OGG Vorbis multisamples (478 KB) + 36 companion 4-bit IMA ADPCM (.adpcm, ~741 KB) + manifest.json
│   ├── fonts/                            # Bundled SIL OFL 1.1 Quicksand & Lato fonts + LICENSES.txt
│   ├── icons/                            # App icons (PNG, ICO, Android adaptive layers)
│   └── mascot/                           # 6 original storybook companions x 4 moods (24 PNG sprites)
├── test/                                 # 514+ unit, widget, overflow & visual parity tests across 360x740 & 1280x800
├── docs/FIREBASE_SETUP.md                # Unified .env (Gemini AI Scan + Pure Firebase) + Modular Firestore v2 guide
└── tools/
    ├── build_apk.sh                      # Turnkey Flutter Android APK builder (auto-bootstraps Flutter 3.50.4)
    ├── distribute_firebase.sh            # Build & upload Android APK to Firebase App Distribution (`make distribute`)
    ├── generate_instrument_samples.py    # Deterministic MIT-licensed Python+NumPy+ffmpeg OGG multisample bank generator
    ├── generate_sample_pcm.py            # Companion 4-bit IMA ADPCM sample bank generator for full-track pre-rendering
    └── import_youtube_song.py            # Companion CLI helper for YouTube -> Karaoke JSON charts
```

## License

Mulingo's source code and original artwork are released under the **MIT License** — see [LICENSE](LICENSE). Bundled typography (**Quicksand** and **Lato**) is distributed under the **SIL Open Font License 1.1** — see [assets/fonts/LICENSES.txt](assets/fonts/LICENSES.txt).

# Mulingo

> **Note: AI-Generated Project** — This project (code, procedural audio synthesis, custom UI widgets, curriculum, tests, and documentation) was designed and built with AI assistance.

**Open-source (MIT) gamified music theory, flagship Singing & vocal training, real sheet-music sight-reading, daily pitch training, live acoustic tone coaching, karaoke vocal coaching, and 9-instrument lessons for learners and beginners** — built in **Godot 4** (4.3+, `low_processor_mode` + MIT-licensed multisampled OGG Vorbis audio) with a **responsive tablet-first Left Rail (1280×800), Desktop (1440×900+), and small-phone-optimized Mobile Portrait 5-tab Bottom Bar (`360×740`–`412×915`)** for **Linux, Windows, macOS, and Android** (with turnkey **`make apk`** sideload builds!).

## Screenshots

| Flagship Singing Course (6-Unit Vocal Path & 1-Tap Voice Range Pill) | Parabolic Vocal Siren Glides (`Start → Peak → Home` Live Pitch Trace!) |
| :---: | :---: |
| ![Flagship Singing Course](docs/screenshots/42_singing_course_path.png) | ![Vocal Siren Glide Lesson](docs/screenshots/43_vocal_siren_glide_lesson.png) |

| Mobile Phone Redesign (Android HiDPI Auto-Scale · 1-Octave Playable Piano · Singing Vocal Siren · Karaoke) |
| :---: |
| <img src="docs/screenshots/44_mobile_360_vocal_siren.png" width="210" /> <img src="docs/screenshots/45_mobile_360_karaoke.png" width="210" /> <img src="docs/screenshots/46_mobile_360_singing_songbook.png" width="210" /> <img src="docs/screenshots/34_mobile_songbook_piano.png" width="210" /> |

| Guided Learn Path (Tablet Left Rail, Reading Mode & Milestones) | Printed Page View & Two-Hand Grand Staff (`Minuet in G` · `RH/LH/Both` · A–B Loop) |
| :---: | :---: |
| ![Learn Path](docs/screenshots/01_learn_path.png) | ![Printed Page View Two-Hand](docs/screenshots/35_songbook_page_view_twohand.png) |

| 60-Second Sight-Reading Sprint (Note Pad & Instrument Toggle) | Sight-Reading with Interactive Instrument Underneath (Clickable Dizi Holes!) |
| :---: | :---: |
| ![Sight-Reading Sprint](docs/screenshots/36_sight_reading_sprint.png) | ![Sight-Reading Dizi Holes](docs/screenshots/41_sight_reading_dizi_holes.png) |

| Record a Melody (Mic) → Auto-Generated Sheet Music & Chords! | Offline MusicXML (`.musicxml`/`.mxl`) & MIDI (`.mid`) Importer |
| :---: | :---: |
| ![Record Melody Transcriber](docs/screenshots/40_record_melody_transcriber.png) | ![MusicXML & MIDI Importer](docs/screenshots/39_import_musicxml_midi.png) |

| Teach-First Micro-Card (Learn Before Testing!) | Play-From-Staff Black-Ink Phrase Lessons |
| :---: | :---: |
| ![Lesson Teach First](docs/screenshots/37_lesson_teach_first.png) | ![Lesson Play From Staff](docs/screenshots/38_lesson_staff_phrase.png) |

| Singing Karaoke — Live Rising/Falling Voice Line & Glowing Dot | Songbook Singing — Voice Pitch Curve + Target Note & Solfège |
| :---: | :---: |
| ![Karaoke Pitch Coach](docs/screenshots/09_karaoke_pitch_coach.png) | ![Songbook Singing Pitch Bar](docs/screenshots/31_songbook_singing_pitch_bar.png) |

| Global Songbook — Two-Hand Piano (`● Record`, Scroll & Page View) | 6 Original Storybook Companions & Daily Goal Onboarding |
| :---: | :---: |
| ![Songbook Two-Hand Piano](docs/screenshots/27_songbook_sakura_piano.png) | ![6 Storybook Companions](docs/screenshots/32_onboarding_companions.png) |

| Clean Song Picker Modal (22+ Songs, Key/2-Hand Hints & My Sheets) | Mobile Portrait (`412×915` — 5-Tab Bottom Bar & Two-Hand Grand Staff) |
| :---: | :---: |
| ![Song Picker Dialog](docs/screenshots/28_song_picker_dialog.png) | <img src="docs/screenshots/33_mobile_learn_path.png" width="215" /> <img src="docs/screenshots/34_mobile_songbook_piano.png" width="215" /> |

| Pop Song Workshop (Guitar + Syncopated Staff + Capo Transposer) | Variable Strings — Cello (Bass Clef Sheet Music + Thin Pitch Bar) |
| :---: | :---: |
| ![Pop Songs Guitar Capo](docs/screenshots/21_pop_songs_guitar_capo.png) | ![Songbook Cello Thin Pitch](docs/screenshots/30_songbook_cello_staff_thin_pitch.png) |

| Import Sheet Music Photo (Built-In Offline OMR Scanner) | World Cultural Scales & Chinese Bamboo Dizi (`五声音阶`) |
| :---: | :---: |
| ![Sheet Music Import Dialog](docs/screenshots/29_sheet_music_import_dialog.png) | ![World Scales Dizi](docs/screenshots/23_world_scales_dizi.png) |

| Trumpet Brass Studio (3 Interactive Piston Valves + Pitch Meter) | Pop Backing Band (2-Octave Piano + Bass/Chord Comping) |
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

| Major & Minor Scale Workout (Staff + Rainbow Keys) | Music Theory & Melody Composer ("Sad / Happy / Festive") |
| :---: | :---: |
| ![Major Scale Piano](docs/screenshots/11_major_scale_piano.png) | ![Melody Composer](docs/screenshots/14_theory_composer_sad.png) |

<details>
<summary>More Screenshots (Theory -> Songwriter Path, Practice Hub, Ukulele, Piano/Guitar Chords, Profile Settings & Instrument Switcher)</summary>

| Theory -> Songwriter Path | Profiles, 3-Stage Scaffolding, Audio Mix & Cloud Sync |
| :---: | :---: |
| ![Theory Path](docs/screenshots/15_theory_songwriter_path.png) | ![Profile & Cloud Sync](docs/screenshots/18_profile_cloud_sync.png) |

| Practice Hub (Daily Pitch · Sight-Read · Free Studio) | Piano Chord Lesson |
| :---: | :---: |
| ![Daily Pitch Training](docs/screenshots/02_daily_pitch.png) | ![Piano Chord Lesson](docs/screenshots/04_lesson_piano_chords.png) |

| Guitar Chord Lesson | Ukulele Chord Lesson |
| :---: | :---: |
| ![Guitar Chord Lesson](docs/screenshots/05_lesson_guitar_chords.png) | ![Ukulele Chord Lesson](docs/screenshots/13_lesson_ukulele_chords.png) |

| Concert Silver Flute Studio & 9-Instrument Switcher | Compact Instrument Switcher |
| :---: | :---: |
| ![Flute and 9 Instruments](docs/screenshots/25_flute_and_9_instruments.png) | ![Instrument Switcher](docs/screenshots/12_instrument_picker.png) |

| Tablet Practice Studio (2-Column Piano) | Badges & Trophy Shelf |
| :---: | :---: |
| ![Practice Studio](docs/screenshots/03_studio_piano.png) | ![Badges & Trophy Shelf](docs/screenshots/07_badges.png) |

</details>

## What's Included

- **Playable Multi-Touch Chords, Practice Input Modes (`Touch · Real Mic · MIDI`), Spaced Repetition & Step-by-Step Song Chunking:**
  - **Chords That Actually Feel Great on Touchscreens & Real Instruments:** True multi-touch (`InputEventScreenTouch`) on tablets, automatic mobile wide-chord framing (`G4–B4–D5` / `A4–C5–E5` visible together with zero octave-flipping!), standard **`1–5` piano finger numbers**, live **Chord Slot Strip** (`[ C4 ✓ ] [ E4 ✓ ] [ G4 ? ]`) with auto-advance on match, Guitar/Ukulele **Swipe-to-Strum** (drag left↔right across strings for live Down/Up strums in Pop Band!) + **Anchor-Finger transition tips**, **1-Tap Smart Chord Pads** (plus validated chord-tone piano scoring) in Pop Band, and **Mic Arpeggio Chord Check** (roll chord notes sequentially into the mic on a real piano/guitar/ukulele — fixing Sight-Reading Mode too!).
  - **Spaced Repetition (`Smart Review`), Embedded `Echo Play` & Combined Pitch + Rhythm Timing Grading:** Tracks per-instrument concept strength & forgetting curves (`skill_memory`, synced from Lessons, Karaoke & Sight-Reading Sprint and merged conflict-free in Cloud Sync v2), embeds **"Ear-to-Instrument Echo"** lessons directly into all 9 guided paths, displays **"Skills Strengthened"** after lessons & a **"Memory Strength & Smart Review"** dashboard on Progress, adds **`ON BEAT! / EARLY / LATE` Rhythm Precision** grading in Songbook Tempo mode & Play-From-Staff **`Beat Guide`**, and puts a 1-tap **`Key Anchor`** right inside Singing lessons!
  - **Guided Step-by-Step Song Chunking, Karaoke Phrase Looper, Composer-to-Songbook & Studio Metronome + Tonic Drone:** Breaks any Songbook piece into **2-bar chunks** (`70% → 85% → 100%` auto-speed ramp) + **Mic Stand Mode**; adds **Karaoke Phrase Looping** (`◀ ▶` phrase stepper) & a **3-Step Guided Vocal Warm-Up** (`+25 XP`); upgrades the **Melody Composer** with warm-parchment **Scale Guide glow**, **`Snap to Key`**, and 1-tap **`Practice in Songbook →`**; adds a **Studio Metronome (Tap Tempo) + Tonic Intonation Drone (`C / D / G / A`)**; and makes **Teach-First** note pills interactively clickable!
- **Flagship Singing Course (Tailored 6-Unit Vocal Path, Vocal Coach Diagnostics, Personal Key Auto-Transpose, Vocal Sirens & 8 Karaoke Songs):**
  - **Vocal Stability Coach, Key Anchor & Personal Key Auto-Transpose (`VocalCoachAnalyzer`):** Detects **onset scoop**, **sustain pitch drift** (breath support!), and **leap overshoot** with live lane badges & post-Karaoke breath/stability coaching; plays a 1-second home-key **Tonal Anchor (`Do–Mi–Sol–Do`)** cadence; calibrates your exact Low→High comfortable range in 2 steps; and auto-transposes Karaoke songs (**`Key: Auto`**) right into your personal vocal sweet spot!
  - **Vocal-First 6-Unit Curriculum:** Tailored exclusively for singers (zero Guitar Capo or staff-reading clutter!) — progressing through *Breath, Sirens & Find Your Voice*, *Solfège & Vocal Leaps*, *Vocal Agility, Scales & Pentatonic Runs*, *Pop Chorus Hooks & Vocal Groove*, *Global Folk Vocals*, and *Chest-to-Head Register Bridges (Passaggio)* with embedded **Karaoke Milestones** (`twinkle`, `ode_to_joy`, `starlight_chorus`).
  - **Parabolic Vocal Siren Glides (`VocalPitchLaneWidget`):** Trace smooth glowing parabolic glide arcs (`Start → Peak → Home`) with live voice contour feedback, pulsing milestone rings, and a 1-tap **`Quiet Room: Simulate Glide`** fallback — unlocking the **`vocal_glide_pro` (Siren Glider)** badge!
  - **8 Built-In Karaoke Songs + 1-Tap Auto-Detect Range & 60s Siren Warm-Up:** Sing 8 built-in songs (*Twinkle*, *Ode to Joy*, *Mary Had a Little Lamb*, *Happy Birthday*, *Amazing Grace*, *Happy Celebration*, *Sakura Vocal*, *Starlight Pop Chorus*), auto-detect your comfortable voice range (*Soprano / Alto / Low*) from a relaxed hum in `Daily Pitch`, warm up with a timed **60s Siren Warm-Up**, or switch vocal range in 1 tap directly on the Learn Path header!
- **Mobile-First Phone Redesign, Automatic Android HiDPI Scaling & Safe Area Insets:**
  - **Crisp Native-Resolution Density Scaling:** Automatically scales `Window.content_scale_factor` to match your phone or tablet's hardware DPI (e.g., `2.89×` on 1080p phones, `3.69×` on 1440p phones, `1.4–1.7×` on HiDPI tablets) so fonts and buttons render razor-sharp at comfortable physical `dp` sizes — plus Android notch/camera-cutout & gesture-bar **Safe Area insets** and a 1-tap **Display & Text Size (`Auto · Large · XL`)** picker in Profile Settings!
  - **Big, Thumb-Friendly Mobile Ergonomics:** `46px` 4-control Top HUD, `64px` 5-tab Bottom Bar, `48–56px` touch targets, `15–22px` readable mobile typography, `54px` thin pitch gauge, `215–220px` bold Vocal Pitch Lane & Siren Glide, finger-playable **1-octave mobile Piano (`◀ Oct | C4 – C5 | Oct ▶`, auto-centering on active notes!)**, 3-tab `Songbook | Karaoke | Pop` bar, collapsible `⚙ Options ▾` drawer, and live-searchable Song Picker — verified with **0 overflows and 0 clipped texts** down to `360dp` and `1080×2400 @ 2.89×`.
  - **Studio Multisampled OGG Audio, Threaded Early-Exit YIN & True 0-Draw Idle Sleep:** Ships **36 original MIT-licensed `64k` mono OGG Vorbis multisamples** (`478 KB` total across all 9 instruments, played via a native C++ 16-voice `AudioStreamPlayer` pool with seamless procedural fallback for percussion, SFX, and custom 10th instruments), **Early-Exit 2×-decimated YIN pitch detection** (`48 ms → 3.0 ms` on Singing `E4`) running on a **persistent background DSP worker `Thread`** (`0 ms` main-thread UI stalls!), Lossy WebP mascot compression, and `low_processor_mode=true` with **0 GPU redraws/sec at idle** for cool, battery-friendly phone & tablet sessions.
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
- **Modular Pluggable Instrument Architecture (`scripts/instruments/`) & Modular Firebase v2 Schema:**
  - Every instrument lives in its own self-contained `InstrumentModule` file registered in `InstrumentRegistry` (encapsulating metadata, 3-tier notation policy, miniature icon, procedural audio synth, real-time `AcousticCoach` DSP rules, intonation tips, spotlight unit, badges, and interactive stage builders). Adding a new instrument (e.g., Saxophone, Clarinet, Erhu, Harp) takes **1 new module file + 1 registry line** — and works automatically across every screen and in the modular **Firebase Firestore v2** schema (`instrument_progress.<instrument_id>` with forward-compatible conflict-free merges across devices)!
- **USB/Bluetooth MIDI Keyboard Input & Offline MusicXML (`.musicxml`/`.mxl`) + MIDI (`.mid`) + Photo OMR Importer:**
  - Plug in any class-compliant USB or Bluetooth MIDI piano/controller (`MidiInputEngine`) for instant zero-latency polyphonic detection across Lessons, Songbook, Pop Band, Record Melody, and Sight-Reading Sprint — with a live **`MIDI`** badge in the top HUD.
  - Import your own real sheet music **100% offline** in the 3-tab **`+ Import Sheet`** modal (`SheetMusicImportDialog`): load **MusicXML (`.musicxml`/`.xml`/`.mxl`)** or **Standard MIDI (`.mid`)** files, scan printed sheet-music photos via the built-in pure-GDScript **Photo OMR Scanner** (`SheetMusicScanner`), or **Record Melody (Mic)**!
- **Live Rising & Falling Voice Pitch Curve + Glowing Dot Across Every Singing Mode:**
  - Every singing view (**Karaoke**, **Songbook Singing**, **Singing Lessons**, **Daily Pitch**, **Sight-Reading Sprint**, **Practice Studio**, **Pop Band**, and **Duet Mode**) displays a smooth 60fps **glowing live voice pitch curve and luminous Voice Dot** that visibly rises and lowers as you sing, breaks cleanly across silence/breaths, adds a subtle horizontal voice-level guide line + `▲`/`▼` directional cues, and always shows the target note & solfège.
- **Audio Balance Mix (`Profile → Audio Balance Mix`):**
  - Independently adjust **Melody**, **Backing Band**, and **Metronome** volumes so learners can hear their own playing clearly or fade out guide melodies.
- **9 Selectable Instruments with Dedicated Components** (compact 2-column Duolingo-flag top-bar switcher):
  - **Piano:** Interactive 2-octave keyboard (`PianoWidget`) with rainbow Boomwhacker note colors, octave shift (`C2–C7`), Grand Staff, triad & pop 7th/inversion builders, **Chord Combinations**, and **2-Octave Major & Minor Scales**.
  - **Guitar:** Interactive 6-string fretboard & chord diagrams (`GuitarFretboardWidget`, open & upper-neck frets `1–12`), Karplus-Strong plucked & strummed acoustic guitar synthesis, open & pop color chords (`Fmaj7`, `Cadd9`, `Em7`, `Dsus4`), **Island Strum**, **Capo Transposer**, and **Spanish Flamenco & Blues Guitar Scales**.
  - **Ukulele:** Interactive 4-string Hawaiian koa fretboard (`UkuleleFretboardWidget`, re-entrant `G4–C4–E4–A4` tuning), bright nylon-string Karplus-Strong pluck & strum synthesis, easy open & pop chords (`C, Am, Am7, F, G, G7, Cadd9, Dm, Em, A, D`), **Chord Combinations**, and upper-neck scales.
  - **Violin & Cello:** Custom ebony fingerboards (`BowedStringWidget`) with Suzuki-style colored 1st-position finger tapes (`F1–F4`) + dynamic 3rd/4th-position expansion, bowed string synthesis, Treble/Bass staff reading, **Precision Intonation Pitch Meter** (`PitchMeterWidget`) with teacher finger tips, and **Play-Along Mode** with optional **Metronome (`48–120 BPM`)**.
  - **Concert Flute (`Flute`):** Airy silver concert flute synthesis, interactive **Silver Flute Key Fingering Diagram** (`WindFingeringWidget` showing Thumb, `L1–L3`, `R1–R3`, and `Eb` pinky keys across 2 octaves + breath register hints), live pitch meter, and Celtic & Japanese folk melodies!
  - **Chinese Bamboo Dizi (`Dizi` / 笛子):** Authentic bright reedy bamboo + *dimo* membrane synthesis, custom-drawn **6-Hole Bamboo Dizi** with crimson silk tassel, blow hole, shimmering *dimo* hole, traditional Key-of-D fingerings (`全按作5` closed/half/open holes + Jianpu notation `1 2 3 5 6`), Overblow high-octave training, and Chinese Gong pentatonic melodies!
  - **Brass Trumpet (`Trumpet`):** Bold brass synthesis with crisp harmonic bloom, custom-drawn **Interactive 3-Valve Bb Trumpet** (`TrumpetValveWidget` with clickable piston valves `1`, `2`, `3`), authentic written/concert valve combos + lip-buzz harmonic partials, brass fanfares, pop hooks, and Blues scales!
  - **Singing (Voice):** Dedicated **Singing Lessons**, live **Vocal Pitch Lane**, precision **Pitch Meter**, vocal range presets (*High/Soprano*, *Mid/Alto*, *Low/Tenor-Bass*), and full **Karaoke Mode**.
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
- **Global Songbook — 22+ Fun Songs Across 4 Levels & 8+ World Cultures (`Songs` tab):**
  - Breaks up scale practice with real, recognizable songs across every level (`Lv 1: First Songs` → `Lv 2: Folk & Fun` → `Lv 3: World & Pop` → `Lv 4: Showpieces`) and culture — now including **Two-Hand Piano**, **Scroll ↔ Printed Page View**, **A–B Bar Looper**, and **Trouble-Bars Coach**:
    - **Classical & Cinematic Showcase:** *Minuet in G (Bach)*, *Für Elise Theme (Beethoven)*, *Canon in D — Two-Hand Piano*, *Moonlight Cinema Ballad*
    - **East Asia:** *Sakura, Sakura* (Japan), *Mo Li Hua / Jasmine Flower* (China), *Arirang* (Korea)
    - **Europe & Celtic:** *Hot Cross Groove*, *Twinkle Starlight*, *Frère Jacques*, *Ode to Joy*, *Scarborough Fair*, *Greensleeves*, *Swallowtail Meadow Celtic Jig*
    - **Spain & Latin:** *La Cucaracha Fiesta* (Mexico), *Andalusian Sunset Flamenco* (Spain)
    - **India & Middle East:** *Midnight Oasis Maqam Hijaz* (Middle East), *Sunrise Over Jaipur Raga Bhairav* (India)
    - **Jazz, Blues & Pop:** *When the Saints Go Marching In* (New Orleans), *Koriko Bakery Waltz*, *French Quarter Blues Shuffle*, *Pop Canon Crossover (2 Octaves)*
  - **Wait-For-Me Mode** (waits calmly for each note while you learn) OR **Play Along with Backing Band** (`65% / 75% / 85% / 100%` speed + drums & bass!), **3-Stage Reading Cues**, works on **all 9 instruments**, tracks per-song 1–3 star ratings, and unlocks the **`songbook_star`** badge!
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
  - Always works 100% offline with local `user://mulingo_save.json`.
  - Optionally sign in with **Google Sign-In only** (no email/password!) directly through **Firebase Auth REST API** (`accounts:createAuthUri` → `accounts:signInWithIdp` + Firestore REST in `scripts/autoload/cloud_sync.gd` — **zero Google Cloud Console OAuth client keys** and zero native C++ plugins) to merge learner profiles, XP, gems, streaks, badges, and settings across devices without losing offline progress. All optional API keys (Gemini + per-platform Firebase) live in gitignored `.env` (`make initenv`) — see [.env.example](.env.example) and [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).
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

## Local Configuration & API Keys (`.env` + `make initenv`)

Mulingo runs **100% offline by default** with zero keys required. When you want to configure a **Gemini API key** (for future AI-powered builds/features) and/or **Pure Firebase Cloud Sync**, **all local configs live in ONE single gitignored `.env` file** at the repository root:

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
3. **Automatic Build Bundling & Precedence (`scripts/core/local_secrets.gd`):**
   - Running `make apk`, `make win64`, or `make linux` automatically packages `.env` plus only that target's optional `.env.<platform>` (e.g., `.env.android` for APK, `.env.windows` for Win64, `.env.linux` for Linux) via `export_presets.cfg` and prints **redacted** per-platform status lines (raw secret values are never logged).
   - At runtime, `LocalSecrets.get_firebase_config()` automatically detects the active platform (`android` / `windows` / `linux` / `macos` / `web`) and overlays platform-specific `FIREBASE_<PLATFORM>_*` values (or `.env.<platform>`) on top of shared `FIREBASE_*` defaults, resolving: **OS env vars → `user://.env.<platform>` → `user://.env` → `res://.env.<platform>` → `res://.env`** (with legacy `secrets.json` fallback).
   - Full variable reference & per-platform pure Firebase walkthrough: [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).

## Running Automated Headless Tests

Mulingo includes a **2,280-assertion** headless Godot test suite (0 failures, 0 script errors) covering **Karaoke Phrase Looper, 3-Step Guided Vocal Warm-Up, Melody Composer Scale-Lock + Songbook bridge, AudioEngine Tonic Intonation Drone & Studio Metronome, and interactive clickable Teach-First note pills**, **Android non-immersive safe-area overlap guards & swipe-down touch recovery, Guitar/Ukulele Swipe-to-Strum, Songbook & Play-From-Staff Rhythm Timing Grading, embedded `ear_echo_play` curriculum, Singing lesson Key Anchor, post-lesson Skills Strengthened & Progress Memory Strength dashboard**, **multi-touch/auto-framed virtual chords, `1–5` finger hints, Mic Arpeggio Chord Check, validated Pop Band scoring & Smart Chord Pads, `VocalCoachAnalyzer` (onset scoop, sustain drift, optimal range transpose & tonal anchor), Karaoke `Key: Auto`, per-instrument SRS `skill_memory` & Smart Review + `echo_play`, and Step-by-Step 2-bar Songbook chunking**, **Android HiDPI auto-scaling, Safe Area insets, Display & Text Size (`Auto/Large/XL`), and finger-playable 1-octave mobile Piano**, **true 0-draw idle sleep, Early-Exit 2×-decimated YIN + background DSP worker `Thread` lifecycle, WebP mascot & icon asset diet, and the 36-sample `478 KB` MIT-licensed OGG multisample audio bank** (plus procedural fallback for custom 10th instruments), the **Flagship 6-Unit Singing Course** (parabolic Vocal Siren Glide progression, 5 new vocal generators, 8 built-in Karaoke songs, `detect_vocal_range_for_midi()`, and strict 3-tier Singing Teach-First policy), **small-mobile `360×740` progressive disclosure** & extracted `LessonTeachCard`/`LessonSummaryView` widgets, **Gemini Multimodal OMR (`GeminiOmrClient`)** JSON/envelope parser & **Offline Save Backup/Restore**, the pluggable **InstrumentModule / InstrumentRegistry** plugin system, **Modular Firebase Firestore v2** schema & forward-compatible unknown-instrument merges, **100% pure Firebase Auth** REST helpers (zero Google Cloud OAuth) & active `gemini-3.8-flash` model guards, offline **Record Melody → Sheet Music (`MelodyTranscriber`)** & 3-tab import dialog, music theory math (key signatures, flat/natural spelling, 2-octave scales, 9 cultural world scales, compound intervals, pop chords/inversions, key transposition, Capo calculation, Flute/Dizi/Trumpet fingerings, 3rd/4th string positions, and the 3-tier instrument notation policy), procedural sheet-music engraving (`StaffWidget`, `SongPlayAlongWidget`, `SheetPageWidget` Page View, Two-Hand LH bass, A–B loops, trouble bars, syncopated Pop rhythms), live rising/falling vocal pitch contours & dots across all singing modes, real-time **AcousticCoach** DSP waveform analysis, native USB/Bluetooth **MidiInputEngine**, offline **MusicXML/MIDI** `SheetFileImporter`, offline Photo OMR `SheetMusicScanner`, **60-Second Sight-Reading Sprint & Weak-Notes Trainer** (with interactive instruments underneath), **Audio Balance Mix** channels, literacy-first Teach-First & Play-From-Staff curriculum, unified gitignored `.env` (`LocalSecrets`), design system widgets, guided progression, responsive 5-tab shell, YIN pitch accuracy, YouTube VTT/LRC/pitch merging, melody composition evaluation, all 22+ Global Songbook songs, Pop Song Workshop, Duet Mode, multi-profile persistence, and MIT `LICENSE` verification:

```bash
make test
# or directly:
godot --headless --path . res://tests/test_runner.tscn
```

## Exporting & One-Command Android Sideload (`make apk`)

### Instant Sideloadable Android APK (`make apk`)
Build a signed, verified, immediately sideloadable Android APK (`builds/android/Mulingo.apk`) with a single command — no manual Godot Editor or Android Studio setup required:

```bash
make apk
adb install -r builds/android/Mulingo.apk
```

- Automatically downloads & caches Godot 4.3, official export templates, Android `build-tools` (`apksigner` / `zipalign`), and a local debug keystore in `~/.cache/mulingo-toolchain` (keeping the repo clean).
- Also includes `make apk-release` (supports `KEYSTORE`, `KEYSTORE_USER`, `KEYSTORE_PASS` env vars), **`make distribute` / `make distribute-release`** (build & upload Android APK to **Firebase App Distribution**; run `make firebase-login` once — see [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md)), `make win64` (native Windows x86_64 `.exe`), `make linux`, `make test`, `make clean`, and `make help`.

### Other Targets (`export_presets.cfg`)

- **Windows 64-bit (`win64` Native Executable):** Run `make win64` (outputs self-contained `builds/windows/Mulingo.exe` with embedded `.pck` — cross-builds cleanly from Linux/macOS or natively on Windows Git Bash/MSYS2, and bundles `secrets.json` automatically when present!), or from Godot: **Project → Export → Windows Desktop → Export Project**.
- **Linux/X11 (Native Binary):** Run `make linux` (outputs `builds/linux/Mulingo.x86_64`), or from Godot: **Project → Export → Linux/X11 → Export Project**.
- **macOS:** Includes `NSMicrophoneUsageDescription` in `export_presets.cfg` → **Project → Export → macOS → Export Project** (`builds/macos/Mulingo.dmg`).
- **Android (via Godot Editor):** Includes `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, and `INTERNET` permissions in `export_presets.cfg`.

## Project Layout

```text
mulingo/
├── LICENSE                               # MIT License
├── Makefile                              # Turnkey make initenv, make apk, make apk-release, make distribute, make win64, make linux, make test, make clean
├── .env.example                          # Unified .env secret template (`make initenv` -> gitignored .env)
├── secrets.example.json                  # Legacy JSON secret template (optional fallback)
├── project.godot
├── default_bus_layout.tres               # Master + Record bus (AudioEffectCapture + silent pass)
├── export_presets.cfg                    # Linux/X11, Windows, macOS, and Android export presets
├── scenes/
│   └── main.tscn                         # Main entry scene
├── scripts/
│   ├── instruments/                      # Pluggable Instrument Modules (1 file per instrument + central registry!)
│   │   ├── instrument_module.gd          # Base plugin contract (metadata, DSP, coaching, curriculum, badges, UI stages)
│   │   ├── instrument_registry.gd        # Central registry (add new instruments in 1 line!)
│   │   ├── piano_module.gd               # Piano module (hammer synth, 2-oct keys, chords, Two-Hand Grand Staff)
│   │   ├── guitar_module.gd              # Guitar module (Karplus-Strong synth, 6-str fretboard, Capo, fret buzz coach)
│   │   ├── ukulele_module.gd             # Ukulele module (Koa Karplus-Strong synth, 4-str fretboard, Capo, fret buzz coach)
│   │   ├── violin_module.gd              # Violin module (bowed synth, Treble + 44px thin pitch, Suzuki tapes, bow coach)
│   │   ├── cello_module.gd               # Cello module (deep bowed synth, Bass + 44px thin pitch, Suzuki tapes, bow coach)
│   │   ├── flute_module.gd               # Concert Flute module (breath-chiff synth, silver keys, overblow coach)
│   │   ├── dizi_module.gd                # Bamboo Dizi module (dimo membrane synth, 6-hole Jianpu, overblow coach)
│   │   ├── trumpet_module.gd             # 3-Valve Trumpet module (brass bloom synth, piston valves, partial coach)
│   │   └── voice_module.gd               # Singing module (vocal synth, pitch-bar-only rising/falling curve & dot)
│   ├── autoload/
│   │   ├── app_state.gd                  # SAVE_VERSION=2 multi-profile save, modular instrument_progress & badges
│   │   ├── audio_engine.gd               # Polyphonic synth delegating instrument timbres to InstrumentRegistry + drums/bass
│   │   ├── cloud_sync.gd                 # Offline-first 100% Pure Firebase Auth + Modular Firestore v2 REST sync
│   │   ├── mic_pitch_engine.gd           # Live mic capture + background DSP worker Thread (YIN + AcousticCoach) + idle sleep
│   │   └── midi_input_engine.gd          # Native USB/Bluetooth MIDI keyboard input (InputEventMIDI)
│   ├── core/
│   │   ├── local_secrets.gd              # Single-file gitignored secrets.json + env var loader (Gemini + Firebase)
│   │   ├── melody_transcriber.gd         # Offline mic/MIDI pitch-to-sheet-music transcriber (keys, rhythms, rests, chords)
│   │   ├── music_theory.gd               # Notes, key signatures, flats/naturals, scales, chords & registry facade
│   │   ├── yin_detector.gd               # Early-Exit + 2x-decimated YIN fundamental frequency estimator (<3 ms Singing E4)
│   │   ├── vocal_coach_analyzer.gd       # Vocal onset scoop/drift/overshoot diagnostics, tonal anchor & range transposer
│   │   ├── acoustic_coach.gd             # Real-time DSP tone & technique coach (bow/breath/buzz/strain)
│   │   ├── youtube_importer.gd           # YouTube URL (yt-dlp), VTT/LRC & WAV pitch contour importer
│   │   ├── composition_evaluator.gd      # Happy/Sad/Festive/Spooky melody evaluator & local song save
│   │   ├── duet_catalog.gd               # 2-player duet songs & Easy/Medium/Hard per-instrument parts
│   │   ├── pop_song_catalog.gd           # Multi-section pop song charts & syncopated melodies
│   │   ├── songbook_catalog.gd           # 22+ songs across 4 levels, cultures, Two-Hand LH & imported sheets
│   │   ├── sheet_music_scanner.gd        # Pure GDScript offline OMR sheet-music photo scanner & persistence
│   │   ├── gemini_omr_client.gd          # Optional Gemini Multimodal Sheet Photo OMR REST client (.env GEMINI_API_KEY)
│   │   ├── sheet_file_importer.gd        # Pure GDScript offline MusicXML (.musicxml/.mxl) & MIDI (.mid) parser
│   │   ├── curriculum.gd                 # Literacy-first units (Staff & Rhythm in Units 3-4) + Song Milestones
│   │   ├── exercise_generator.gd         # Teach-First cards, Play-From-Staff, Keys/Rests, Sprint & Daily Pitch
│   │   └── ui_theme.gd                   # Warm Studio Ghibli storybook theme helpers
│   ├── widgets/
│   │   ├── piano_widget.gd               # Interactive 2-octave Piano keyboard
│   │   ├── guitar_fretboard_widget.gd    # Interactive 6-string Guitar fretboard & chord diagrams
│   │   ├── ukulele_fretboard_widget.gd   # Interactive 4-string Ukulele fretboard & chord diagrams
│   │   ├── bowed_string_widget.gd        # Violin & Cello fingerboard with Suzuki tapes & live pitch dot
│   │   ├── wind_fingering_widget.gd      # Concert Silver Flute & 6-Hole Chinese Bamboo Dizi fingerings
│   │   ├── trumpet_valve_widget.gd       # Interactive 3-Valve Brass Bb Trumpet & lip-partial trainer
│   │   ├── pitch_meter_widget.gd         # Precision cents pitch meter + 44px thin mode + live acoustic tips
│   │   ├── tone_coach_pill.gd            # Calm warm-parchment live acoustic technique coaching pill
│   │   ├── vocal_pitch_lane_widget.gd    # Smooth 60fps rising/falling voice pitch line, glowing dot & target bars
│   │   ├── duet_timeline_widget.gd       # Synchronized 2-lane Duet Mode scrolling note/harmony canvas
│   │   ├── pop_band_stage_widget.gd      # Live Pop chord chart, Nashville numbers & 8-slot groove strip
│   │   ├── song_play_along_widget.gd     # Scrolling Sheet Music (keys/rests/beams/2-hand) OR Vocal Pitch Curve
│   │   ├── sheet_page_widget.gd          # Printed multi-system Page View (Two-Hand, A-B loop, trouble bars)
│   │   ├── song_picker_dialog.gd         # Clean full-screen modal picker (22+ songs, Key/2-Hand hints)
│   │   ├── sheet_music_import_dialog.gd  # 3-tab importer: Photo OMR (+ optional Gemini AI Scan) + MusicXML/MIDI + Record Mic
│   │   ├── lesson_teach_card.gd          # Extracted responsive Teach-First card (strict 3-tier Singing vocal journey)
│   │   ├── lesson_summary_view.gd        # Extracted responsive post-lesson celebration & Next Lesson summary overlay
│   │   ├── staff_widget.gd               # Treble/Bass/Grand staff, keys, flats/naturals, rests, ties, beams
│   │   ├── rhythm_pad_widget.gd          # Count-in & tap-the-beat drum pad
│   │   ├── mascot_widget.gd              # 6 original Ghibli-inspired companions (Pip, Bramble, Sootie, Ember, Mochi, Koda)
│   │   ├── nav_icon_widget.gd            # 14 procedural antialiased vector icons (nav, HUD, badges)
│   │   ├── avatar_badge_widget.gd        # Circular illustrated mascot portraits & storybook emblems
│   │   ├── onboarding_overlay.gd         # Skippable 2-step first-run instrument, companion & goal modal
│   │   ├── melody_composer_widget.gd     # Interactive rainbow piano-roll + live staff melody composer
│   │   ├── instrument_icon_widget.gd     # Compact Duolingo-style miniature instrument flag icons
│   │   └── celebration_particles.gd      # Procedural confetti bursts
│   └── screens/
│       ├── main.gd                       # Responsive 5-tab shell, milestone routing & live MIDI HUD pill
│       ├── learn_path_screen.gd          # Continue Hero, Daily Goal, Reading Mode pill, Milestones & path
│       ├── songs_hub_screen.gd           # Unified 4-mode Songs Hub (Songbook, Pop Band, Karaoke, Duet)
│       ├── practice_hub_screen.gd        # Unified 3-mode Practice Hub (Daily Pitch, Sight-Read, Free Studio)
│       ├── sight_reading_sprint_screen.gd # 60s Sight-Reading Sprint & Weak-Notes Trainer (Note Pad, Piano, Mic, MIDI)
│       ├── songbook_screen.gd            # 22+ Songbook: Scroll/Page View, Two-Hand Both/RH/LH, A-B Loop, Trouble Bars
│       ├── pop_stage_screen.gd           # Pop Song Workshop, Syncopated Staff, Backing Band, Capo & Voice Lane
│       ├── daily_pitch_screen.gd         # Daily Pitch Training hub & live rising/falling vocal mic tester
│       ├── theory_screen.gd              # Create Hub: Melody Composer, World Cultural Scales & Theory Path
│       ├── duet_screen.gd                # Standalone 2-player split-screen Duet Mode (incl. Voice Pitch Lane)
│       ├── karaoke_screen.gd             # Singing Karaoke with glowing pitch line/dot, Coach & YouTube import
│       ├── practice_studio_screen.gd     # 9-instrument free-play & tuner studio (compact dropdown)
│       ├── lesson_session_screen.gd      # Teach-First cards, Play-From-Staff, Mistake Re-Queue & Next Lesson
│       ├── badges_screen.gd              # Progress & Trophies Hub (7-day calendar, instrument mastery, badges)
│       └── profile_screen.gd             # Profiles, Daily Goal, 6 Companions, 3-Stage Cues, Audio Mix, MIDI & Sync
├── assets/
│   ├── audio/samples/                    # 36 MIT-licensed studio 64k mono OGG Vorbis multisamples (478 KB) + manifest.json
│   ├── fonts/                            # Bundled OFL Quicksand & Lato fonts + LICENSES.txt
│   └── mascot/                           # 6 original storybook companions x 4 moods (24 Lossy WebP-imported sprites)
├── docs/FIREBASE_SETUP.md                # Unified .env (Gemini AI Scan + Pure Firebase) + Modular Firestore v2 guide
├── tools/
│   ├── build_apk.sh                      # Turnkey sideloadable Android APK & Win64/Linux builder (~/.cache/mulingo-toolchain)
│   ├── generate_instrument_samples.py    # Deterministic MIT-licensed Python+NumPy+ffmpeg OGG multisample bank generator
│   ├── capture_screenshots.tscn          # Automated multi-device screenshot & layout audit scene
│   ├── capture_screenshots.gd            # Tablet / Desktop / Mobile capture & overflow auditor
│   └── import_youtube_song.py            # Companion CLI helper for YouTube -> Karaoke JSON charts
└── tests/
    ├── test_runner.tscn
    └── run_tests.gd
```

## License

Mulingo's source code and original artwork are released under the **MIT License** — see [LICENSE](LICENSE). Bundled typography (**Quicksand** and **Lato**) is distributed under the **SIL Open Font License 1.1** — see [assets/fonts/LICENSES.txt](assets/fonts/LICENSES.txt).

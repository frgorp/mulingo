# AGENTS.md — Mulingo Maintainer & Contributor Guide

This file provides essential context, product principles, visual design guidelines, architectural invariants, and verification workflows for AI agents and developers maintaining **Mulingo**.

> **Living Design Doc Rule:** Whenever product, UX, layout, audio/DSP, or architectural decisions are made or changed, **update `AGENTS.md` in the same change/milestone** so all contributors and agents stay aligned on the current source of truth.

---

## 1. App Purpose & Product Vision

**Mulingo** is an AI-generated, open-source (**MIT License**, designed with commercial-grade polish & usability), learner-friendly, gamified **"Duolingo for music theory"** built in **Flutter 3.50+ (Dart + Impeller)** using pure Dart, MIT-licensed multisampled OGG Vorbis audio + procedural PCM WAV synthesis, native Android edge-to-edge rendering (`SafeArea` + `shortEdges`), `< 0.1 ms` background Isolate YIN pitch detection, and custom Koriko storybook `CustomPainter` UI.

> **Historical Archive:** The legacy Godot 4.3 implementation is permanently archived under git tag `godot-final` (`b08a19f`). All active development is in Flutter (`lib/`, `test/`, `android/`, `pubspec.yaml`).

> **Required Attribution:** Always preserve the `> **Note: AI-Generated Project**` callout at the top of `README.md`.
> **License:** Root [`LICENSE`](LICENSE) is **MIT License** (bundled Quicksand & Lato fonts remain under SIL OFL 1.1 in `assets/fonts/LICENSES.txt`).

### Core Mission
Take beginners and self-learners from zero musical background all the way to reading real sheet music and playing popular songs:
1. **Flagship Singing Course & Daily Pitch Training:** Dedicated 6-unit vocal-first Singing curriculum (breath & posture Teach-First cards, curved parabolic **Vocal Siren Glides**, **Vocal Agility Runs**, **Pop Chorus Hooks**, **Vocal Groove & Phrasing**, **Chest-to-Head Register Bridges**, and embedded **Karaoke Milestones**), **8 built-in Karaoke songs**, 1-tap **Auto-Detect My Range** + **60s Siren Warm-Up**, quick Voice Range switcher pill, and quiet-room tap fallbacks so vocal & ear practice works anywhere — optimized down to `360×740` phones!
2. **Reading Real Sheet Music (Literacy-First, Multi-Octave & Sight-Reading):** Teach-First micro-cards, Units 3–4 staff & rhythm literacy, Play-From-Staff black-ink phrases, mistake re-queue, 3-stage cue scaffolding (`Guided → Bridge → Sight-Read`), 60-second **Sight-Reading Sprint & Weak-Notes Focus**, and authentic vector engraving (key/time signatures, flats, naturals, rests, ties, beamed eighths, ledger lines, Grand/Treble/Bass staffs).
3. **Playing Real Pop Music, Classical Repertoire & Global Songs:** Break up scale drills with a **22+ song Global Songbook** across 4 skill levels and 8+ cultures (Scroll ↔ Printed Multi-System **Page View**, **Two-Hand Piano `Both / RH / LH`**, **A–B Bar Looper**, Post-Song **Trouble-Bars Coach**), a **Pop Song Workshop** (Verse/Pre-Chorus/Chorus lead sheets, syncopated Pop rhythms, live synthesized backing drums/bass, Island Strum & Piano comping grooves, Key Transposer & Capo calculator), native **USB/Bluetooth MIDI keyboard** input, and an offline **Sheet Music Photo OMR + optional Gemini Multimodal AI Scan (`✨ AI Scan (Gemini)`) + MusicXML/MIDI (`.musicxml`/`.mxl`/`.mid`) + Record Melody (Mic)** importer.
4. **Instrument-Specific Mastery (10 Instruments):** Tailored interactive widgets, fingerings, chord combos, live acoustic tone coaching, and synthesized audio for **Piano, Guitar, Ukulele, Violin, Cello, Concert Flute, Chinese Bamboo Dizi, 3-Valve Bb Trumpet, Singing (Voice)**, plus a playful **Otamatone** (`OtamatoneModule` + interactive glissando & cheek-squeeze `OtamatoneWidget` with compact 1-unit **Otamatone Fun Lab**, `'otamatone'`/`'otamatone_wah'` synth timbres, and full Songbook/Pop Band/Studio/Sprint/Duet/Composer support).
5. **Music Theory → Composition & 2-Player Duets:** Guided theory lessons leading to hands-on melody composition (*Happy / Sad / Festive / Spooky*), cultural world scales (9 traditions), Singing Karaoke with live rising/falling pitch contour + trouble-note coaching & YouTube/lyrics import, and standalone split-screen 2-player Duet Mode with independent per-player instrument and difficulty.
6. **Offline-First & Learner-Safe Gamification:** Works 100% offline by default (local `mulingo_save.json` in app support storage) with optional **100% pure Firebase Google Sign-In only** (no email/password, zero Google Cloud Console OAuth client setup!) + Firestore REST sync (`lib/services/cloud_sync.dart`) and unified gitignored `.env` (`LocalSecrets`, defaulting to active `gemini-3.8-flash`), streaks, XP, gems, 1–3 star ratings, friendly hearts, confetti celebrations, and unlockable badges.

---

## 2. Art Style, Color Palette & Companions

Mulingo's visual identity is inspired by **Studio Ghibli / *Kiki's Delivery Service*** — a warm, hand-painted **Koriko seaside-bakery storybook** aesthetic.

### Visual Design Principles
- **Warm Parchment Over Dark Spreadsheets:** Primary surfaces use sunlit parchment (`#F7F1E3`) and soft cream ivory paper (`#FFFDF7` / `BG_SURFACE` `#FFFDF9`) with warm sandstone hairline borders (`BORDER_HAIRLINE` `#E7DCC8`, `BORDER_SOFT` `#DDD0B8`), soft warm elevation shadows (`SHADOW_WARM`), and warm espresso ink (`#3A2D28`). Avoid harsh neon colors, heavy competing borders, cold sterile grays, or video-game dark spreadsheets on standard notation screens.
- **Bundled Typography (`assets/fonts/`):** Display headings and buttons use bundled OFL **Quicksand** (`Quicksand-Bold.ttf`, `Quicksand-Medium.ttf`) and body text uses **Lato** (`Lato-Regular.ttf`, `Lato-Bold.ttf`), automatically wired in `UITheme` with ordered `fontFallbacks` (`UITheme.fontFallbacks`) for CJK (`さくら`, `茉莉花`), Devanagari, Arabic, stars, arrows, and music symbols.
- **Crisp Vector Icons & Illustrated Avatars:** Use `NavIconWidget` (`lib/widgets/nav_icon_widget.dart`) for navigation/HUD/progression icons instead of system emoji or raw 3-letter codes, and `AvatarBadgeWidget` (`lib/widgets/avatar_badge_widget.dart`) for circular illustrated portraits/emblems instead of `[PIP]` text.
- **Sheet Music Feels Like Paper:** All scrolling sheet music (`SongPlayAlongWidget`), static staffs (`StaffWidget`), and Pop Lead Sheets (`PopBandStageWidget`) render on warm ivory parchment (`#FFFDF7` / `#FFFBF2`) with crisp dark ink (`#2E3545`), clean barlines, and warm honey/sage highlights. Dark twilight backdrops (`#262233` / `#262D40`) are reserved ONLY for live vocal pitch bars (`VocalPitchLaneWidget`, Karaoke, Singing pitch lane) and thin intonation gauges (`PitchMeterWidget`).
- **Centralized Theme (`lib/core/ui_theme.dart`) & Canvas Text (`lib/core/canvas_text.dart`):** Always reuse `UITheme` tokens and storybook widget primitives (`StorybookCard`, `StorybookButton`, `StorybookOutlineButton`, `StorybookSoftButton`, `StorybookSegmentedButton`, `StorybookPill`, `StorybookDropdown`, `StorybookProgressBar`, `UITheme.displayStyle`, `UITheme.bodyStyle`, `UITheme.bodyBoldStyle`) and `CanvasText` (`CanvasText.paintInRect` / `CanvasText.paintCentered` instead of raw baseline-offset math) for all `CustomPainter` text rendering so typography, fallbacks, and disposal stay consistent across every canvas.
  - **Primitive Sizing & Alignment Invariants (`test/ui_alignment_test.dart`):** All button variants (`StorybookButton`, `StorybookOutlineButton`, `StorybookSoftButton`, `StorybookSegmentedButton`) and `StorybookDropdown` apply `minHeight: height` to the outer decorated box (so side-by-side controls of the same `height` always render at identical outer height), omit leading/trailing spacers when `label.isEmpty` (icon-only buttons dead-center), compensate 3D bottom lips vertically, and use `Center(widthFactor: expand ? null : 1.0, heightFactor: 1.0)` (never `Container(alignment: Alignment.center)` without width) so non-expanded controls stay compact inside `Wrap` while still centering inside fixed `minWidth` wrappers. `StaffWidget` automatically fits high/low ledger lines and places `TREBLE`/`BASS` captions cleanly above shortened clef spines.

### Exact Storybook Palette (`UITheme`)
| Token | Hex | Role |
| :--- | :--- | :--- |
| `BG_MAIN` | `#F7F1E3` | Warm sunlit parchment app background |
| `BG_CARD` | `#FFFDF7` | Soft cream ivory cards & sheet music |
| `BORDER_SOFT` | `#DDD0B8` | Warm sandstone linen borders |
| `TEXT_DARK` | `#3A2D28` | Warm espresso primary text |
| `TEXT_MUTED` | `#7B6B60` | Warm toasted walnut secondary text |
| `RED` / `RED_SHADOW` | `#C84B4B` / `#9A3232` | Kiki's bow crimson (primary accents, Violin, Chorus) |
| `BLUE` / `BLUE_SHADOW` | `#4E89AE` / `#356585` | Koriko seaside sky blue (Piano, Verse, actions) |
| `GREEN` / `GREEN_SHADOW` | `#5A9367` / `#3F6F4A` | Meadow sage green (Play, Correct, In-Tune) |
| `ORANGE` / `ORANGE_SHADOW` | `#D97E4A` / `#AD5B2D` | Bakery terracotta (Guitar, Streaks, Down Strum) |
| `YELLOW` / `YELLOW_SHADOW` | `#E3A845` / `#B67F24` | Sunlit honey gold (Playhead, Stars, XP) |
| `PURPLE` / `PURPLE_SHADOW` | `#6D5B8F` / `#4D3D6C` | Twilight indigo-plum (Cello, Sight-Reading, Import) |
| `TEAL` / `TEAL_SHADOW` | `#4A9894` / `#33706D` | Mediterranean seafoam teal (Ukulele, Wait Mode) |
| `ROSE` / `ROSE_SHADOW` | `#B85D7A` / `#8D3F58` | Dusty storybook rose (Singing, Karaoke) |

### Original Copyright-Safe Companions (6 Storybook Friends)
- **Pip** the Little Black Music Cat (`assets/mascot/pip_{idle,excited,singing,thinking}.png`)
- **Bramble** the Woodland Melody Spirit (`assets/mascot/bramble_{idle,excited,singing,thinking}.png`)
- **Sootie** the Star-Dust Sprite (`assets/mascot/sootie_{idle,excited,singing,thinking}.png`)
- **Ember** the Hearth Flame (`assets/mascot/ember_{idle,excited,singing,thinking}.png`)
- **Mochi** the Rain-Leaf Guardian (`assets/mascot/mochi_{idle,excited,singing,thinking}.png`)
- **Koda** the Forest Echo Spirit (`assets/mascot/koda_{idle,excited,singing,thinking}.png`)
- **Copyright rule:** Never re-introduce copyrighted characters (e.g., Duolingo owl, Invader Zim / GIR, or copyrighted Ghibli names/designs). Keep mascots original, warm, friendly, and storybook-illustrated (never uncanny/creepy). Users can tap `MascotWidget` to cycle through all 6 companions or pick them in Onboarding or Profile.

---

## 3. Target Platforms & UI Layout Guidelines

- **Targets:** Android (`make apk` → `builds/android/Mulingo.apk`), Linux (`make linux`), Windows x64 (`make win64`), macOS, and Web (`make web`) via Flutter `3.50+`.
- **Responsive 5-Destination Navigation Shell (`lib/screens/main_shell.dart`):**
  - Consolidates all modes into 5 clear primary destinations (**Learn · Songs · Practice · Create · Progress**):
    - **Learn:** Instrument-first guided path with "Up Next" Continue hero card, Daily XP Goal bar, 7-day dots, unit progress bars, sequential unlocking + 1-tap `Free Explore` toggle, and post-lesson `NEXT LESSON →` flow. Separated from abstract music theory quizzes: Unit 1 on every instrument builds hands-on fundamentals (`basics_notes` → `basics_first_octave` → `basics_simple_melodies`), followed by Instrument Technique, First-Octave Scales & Songs, Pop Bootcamp, World Melodies, and Multi-Octave Mastery.
    - **Songs (`SongsHubScreen`):** Unified 4-mode segmented hub (**Songbook · Pop Band · Karaoke · Duet (2P)**).
    - **Practice (`PracticeHubScreen`):** Unified 3-mode segmented hub (**Daily Pitch · Sight-Read · Free Studio**), including the 60-Second Sight-Reading Sprint & Weak-Notes Trainer (`SightReadingSprintScreen`).
    - **Create (`TheoryScreen`):** **Melody Composer · World Scales · Theory Path** (5 dedicated Music Theory Labs: Ear Training & Intervals, Reading Sheet Music & Notation, Rhythm/Rests/Grooves, Harmony & World Ears, and Compose Your Own Music).
    - **Progress (`BadgesScreen`):** Musician level, 7-day practice rhythm calendar, per-instrument mastery cards, and responsive trophy grid.
  - **Tablet Landscape & Desktop (`width >= 880`):** Displays a sleek **Left Navigation Rail** (`172px` tablet / `196px` desktop) with `NavIconWidget` icons and bottom Profile shortcut (`AvatarBadgeWidget`), hiding the bottom nav bar to reclaim vertical space on `1280×800` tablets. Supports Desktop `1–5` keyboard tab shortcuts.
  - **Mobile Portrait (`width < 880`):** Automatically hides the Left Rail and shows a compact **5-tab Bottom Navigation Bar** + slim single-row Top HUD with zero horizontal overflow down to `360px` width.
- **Responsive Multi-Device Breakpoints (`UITheme` + `MainShell`):**
  - **Tablet Landscape (`1280×800`, primary target, `width >= 880`):** Design every primary screen to fit cleanly **above the fold at `1280×800`** without awkward scrolling or clipped action buttons. Use generous touch targets (`>= 44–48px`).
  - **Desktop (`1440×900+`, `width >= 1240`):** Centered max-width content column (`<= 1160px`) with generous breathing room and `1–5` keyboard shortcuts.
  - **Native DPI, Edge-to-Edge Safe Area Insets & Display Scale (`lib/main.dart`, `MainActivity.kt`, `AppState.uiScaleMultiplier`):**
    - Flutter renders natively at full hardware DPI across phones, tablets, and desktops (`SafeArea` inside warm parchment surfaces + `WindowCompat.setDecorFitsSystemWindows(window, false)` + `shortEdges` cutout mode -> **zero white top bar on Android**).
    - **User Display & Text Size (`AppState.ui_scale_mode`):** Configurable right in `ProfileScreen` (`Auto 1.0× | Large 1.12× | XL 1.22×`), applied cleanly via `MediaQuery.textScaler` in `MulingoApp`.
  - **Mobile-First Redesign (`360–430dp` wide, `width < 560` / compact `< 880`):** Designed with bold typography (`15–22px` floor, `48–56px` touch targets) and progressive disclosure — **zero horizontal overflow and zero clipped text down to `360×740`**:
    - Top HUD shows only **4 chunky controls** on `< 560dp` (`46px` Avatar · expanding `46px` `16px`-bold Instrument Switcher · `42px` Streak pill · `46px` Mute button; hiding both XP & Gems pills since Daily XP lives prominently on Learn & Progress). Bottom Nav Bar uses `64px` buttons (`24px` icons, `12–13px` bold labels).
    - `SongsHubScreen` & `PracticeHubScreen` use `48px`-tall `15–16px` bold 3-tab mobile pill bars (hiding 2P Duet tab on `< 560dp` with safe programmatic fallback).
    - **Finger-Playable 1-Octave Mobile Piano (`PianoWidget`):** When `1 < size.x < 480` and the range spans `> 14` semitones, switches automatically to a 1-octave finger-playable viewport (`~42dp`-wide white keys, `14–15px` bold labels, `◀ Oct | C4 – C5 | Oct ▶` switcher) that auto-centers around the active guide/target note!
    - **Bold Mobile Singing & Lessons:** `VocalPitchLaneWidget` (`215–220px` tall, `14–16px` bold labels, `12px` glowing Voice Dot, `5px` parabolic siren curve), `PitchMeterWidget.thin_mode` (`54px` tall, `15–16px` bold target pill & `IN TUNE / ▲ / ▼`), stacked mobile `LearnPathScreen` lesson cards with `50px` full-width `PLAY` buttons, single-column `54px` (`17px` bold) multiple-choice buttons, `56px` full-width primary CTAs (`START LESSON`, `SING KARAOKE`, `CONTINUE`), collapsed `⚙ Options ▾` Songbook drawer, `54px` (`18px` bold) Sight-Reading Sprint Note Pad, and live-searchable `SongPickerDialog`.
- **Progression & Onboarding Principles:**
  - Profiles track `daily_xp_goal` (`30 / 50 / 100 XP`), `daily_xp_by_date` (7-day calendar strip), per-instrument mastery & rank (`Starter → Explorer → Apprentice → Performer → Virtuoso → Maestro`), sequential lesson states (`completed / current / unlocked / locked`) with an optional `free_explore_mode` parent/teacher unlock toggle, and a skippable 2-step first-run `OnboardingOverlay`.
- **Anti-Clutter Rules:**
  - **No top-level song/scale/instrument button walls.** Song selection (`Global Songbook`, `Pop Songs`, `Duet Mode`) and World Cultural Scale selection live inside the full-screen modal `SongPickerDialog` (`lib/widgets/song_picker_dialog.dart`).
  - **Compact, Scalable Instrument Switcher & "My Instruments" Catalog (`MainShell` + `InstrumentCatalogDialog` + `AppState.enabledInstruments`):**
    - Per-profile `enabled_instruments` (plus `enabled_instruments_updated_at` timestamp synced across devices in `CloudSync.mergeSaveData`) lets each student turn instruments ON/OFF without ever deleting saved XP/stars (guarding against disabling the last remaining instrument and auto-switching if the active instrument is turned off).
    - First-run `OnboardingOverlay` and newly created profiles start cleanly focused on the student's chosen starter instrument (`enabled_instruments = [starter]`), keeping the top-bar switcher (`MainShell`), Progress Mastery cards (`BadgesScreen`), Free-Play Studio dropdown (`PracticeStudioScreen`), and Duet dropdowns (`DuetScreen`) completely clutter-free.
    - All instrument discovery and ON/OFF management funnels through the reusable, virtualized, searchable, dynamically family-filtered **`InstrumentCatalogDialog`** (`lib/widgets/instrument_catalog_dialog.dart`, dynamically populated from `InstrumentRegistry.getFamilies()` via `InstrumentModule.familyId`/`familyLabel`), while `ProfileScreen` displays a constant-height `My Instruments` preview (capped at 5 chips + `+N more` pill) + `Manage Instruments` CTA — scaling smoothly from 10 to 100+ instrument modules.
  - **Compact Secondary Controls:** Use warm parchment-styled dropdowns and soft pill controls (`StorybookPill` / `StorybookButton`) rather than multi-row heavy-bordered chip walls.
  - **Single-Card Stages:** Keep Songbook and Pop Workshop inside a unified cream stage card rather than stacking disconnected floating boxes.

---

## 4. Core Architectural Invariants (DO NOT BREAK)

### A. 3-Tier Instrument Notation Policy (`MusicTheory.get_notation_mode`)
This rule is enforced across `SongbookScreen`, `PopStageScreen`, `DuetScreen`, `LessonSessionScreen`, and `PracticeStudioScreen`:
1. **Set-Pitch Instruments (`Piano`, `Guitar`, `Ukulele`, `Flute`, `Dizi`, `Trumpet`) → `NOTATION_STAFF_ONLY`:**
   - Display **normal sheet music notation** (Treble, Bass, or automatic Grand Staff with real noteheads, stems, flags, dots, ledger lines, accidentals, barlines).
   - **NEVER display a pitch bar or chunky `PitchMeterWidget`** for set-pitch instruments (even in Sight-Reading mode — keep mic listening active silently in the background).
2. **Variable String & Fretless Instruments (`Violin`, `Cello`, `Otamatone`) → `NOTATION_STAFF_AND_THIN_PITCH`:**
   - Display **BOTH** normal sheet music notation (Treble for Violin/Otamatone, Bass for Cello) **AND** a sleek **thin pitch bar** (`PitchMeterWidget.set_thin_mode(true)`, `54px` tall single-row gauge with bold readable target note & cents feedback).
3. **Singing (`Voice`) ONLY → `NOTATION_PITCH_BAR_ONLY`:**
   - Display **ONLY the pitch bar / live voice pitch lane** (`SongPlayAlongWidget` vocal lane, `VocalPitchLaneWidget`, Karaoke lane, and/or `PitchMeterWidget`) — **NO sheet music staff**.
   - **MUST always show a live rising-and-falling voice pitch line (curve) AND glowing Voice Dot** tracking the singer's voice smoothly at 60fps (breaking cleanly across silence gaps, with a subtle horizontal voice-level guide line, directional `▲`/`▼` cues when off-pitch, and pixel-accurate alignment with target bars) across **all** singing modes (Songbook, Karaoke, Lessons, Daily Pitch, Sight-Reading Sprint, Practice Studio, Pop Band, and Duet Mode).
   - **MUST always clearly display the target note name & solfège** (e.g., `NOTE: G4 (Sol)`) and heard note somewhere prominent inside the pitch bar view.

### B. 3-Stage Reading Scaffolding (`cue_stage`) & Sight-Reading Mode (`hide_visual_cues`)
- **Graduated 3-Stage Scaffolding (`AppState.cue_stage`):** `0 = Guided` (rainbow note colors + note labels + instrument guides) → `1 = Bridge` (classic black-ink sheet music without color/letter crutches while keeping the instrument visible) → `2 = Sight-Read` (`hide_visual_cues = true`, hiding keyboards/fretboards/finger tapes so learners read straight from black-ink sheet music via microphone, USB/Bluetooth MIDI keyboard, or blind PC keyboard input).
- Staff-reading lessons set `"force_black_ink": true` so beginners read staff line/space positions rather than matching Boomwhacker colors, and `AppState` tracks per-note accuracy (`note_mastery`) to target weak notes in the Sight-Reading Sprint.
- **Authentic Vector Sheet Engraving (`StaffWidget`, `SongPlayAlongWidget`, `SheetPageWidget`):** Uses 100% procedural vector primitives (zero Unicode glyph tofu risk) for key signatures (`C/G/D/A/F/Bb/Eb` + relative minors), time signatures (`4/4`, `3/4`, `6/8`), sharps/flats/naturals (`MusicTheory.midi_to_staff_step_in_key`), quarter/half/whole/eighth rests, curved ties, beamed eighth-note groups, simultaneous two-hand Grand Staff notation (`lh_events` with `RH / LH / Both` focus), and printed-style multi-system **Page View** (`SheetPageWidget`) with measure numbers, A–B bar loops, and trouble-bar highlights.

### C. Offline-First & Hybrid Web Persistence, Pure-Dart Services & GitHub Pages
- **Hybrid Storage (Native Disk + Browser `localStorage` + Firebase Firestore):**
  - Native app-support storage paths (`path_provider` via conditional `lib/core/platform_io.dart`, `testMode` in-memory):
    - `mulingo_save.json` — multi-profile progress, XP, gems, streaks, badges, settings (`AppState`).
    - `imported_songs.json` — songs scanned/imported via offline OMR, MusicXML/MIDI, or Record Melody (`SheetMusicScanner`).
    - `compositions/` — user-composed melodies (`CompositionEvaluator`).
    - `karaoke_songs/` — imported YouTube/LRC/VTT karaoke charts (`YouTubeImporter`).
  - **Flutter Web / GitHub Pages (`lib/core/web_bridge.dart` + `web/index.html` + `.github/workflows/pages.yml`):**
    - All `dart:io` and `dart:isolate` code is isolated behind conditional imports (`platform_io.dart`, `dsp_worker.dart`) so `flutter build web --release --base-href /mulingo/` (including Wasm dry-run) compiles cleanly with zero native blockers.
    - Guest learners get instant offline browser persistence via `window.localStorage` (`mulingo_save_v2`, `mulingo_auth_v1`, `mulingo_imported_songs_v1`, `mulingo_compositions_v1`, `mulingo_karaoke_songs_v1`), and signing in with Google via Firebase Auth JS (`signInWithPopup` with automatic `signInWithRedirect` fallback on mobile browsers) merges conflict-free with Firestore and schedules debounced background sync (`CloudSync.scheduleDebouncedAutoSync`).
- Optional **100% pure Firebase Google Sign-In ONLY** (`CloudSync` using Firebase Auth REST API / Web Firebase JS popup-redirect — **zero email/password, zero anonymous auth, and zero Google Cloud Console OAuth client keys**, supporting both shared defaults and **per-platform Firebase setups** via `FIREBASE_<PLATFORM>_*` or optional `.env.<platform>` files for `android`, `windows`, `linux`, `macos`, `web`, `ios`) and Gemini API integrations (defaulting to supported `gemini-3.8-flash` with automatic deprecation upgrade from `1.x`/`2.0`/`2.5` model strings) read from gitignored `.env` (`make initenv` copies `.env.example` → `.env`, with legacy `secrets.json` fallback) via `LocalSecrets` (`lib/services/local_secrets.dart`).
- **BYO User Gemini API Key (Safe for Static Web Hosting):** Public GitHub Pages builds (`make web` & `.github/workflows/pages.yml`) intentionally **never** bundle `GEMINI_API_KEY`. Learners who want optional **`✨ AI Scan (Gemini)`** can paste their own Gemini API key in **Profile → Settings** (`gemini_key_input`) or inline inside `SheetMusicImportDialog` (`Enter My Gemini Key`); `LocalSecrets.setUserGeminiApiKey(...)` persists it strictly locally (`window.localStorage` on Web or `<appDocs>/mulingo_user_secrets.json` on native), displays only a masked preview (`AIza••••1234`), and never uploads or logs raw keys.
- Built-in Sheet Music Photo OMR (`SheetMusicScanner`), offline **MusicXML (`.musicxml` / `.mxl`) + Standard MIDI (`.mid`)** parser (`SheetFileImporter`), and **Offline Save Backup & Restore** (`ProfileScreen` 1-tap clipboard JSON export + conflict-free `CloudSync.mergeSaveData` merge) are 100% pure Dart with zero external network APIs.
- USB/Bluetooth MIDI keyboard input (`MidiInputEngine`) provides zero-latency polyphonic note/chord detection safely guarded for headless test environments.

### D. Hybrid Multisampled OGG Audio, Zero Idle Frames, Isolate YIN Pitch Engine & Acoustic Tone Coach
- **Zero Idle Ticker Frames:**
  - `MascotWidget`, `CelebrationParticles`, `VocalPitchLaneWidget`, `PitchMeterWidget`, `SongPlayAlongWidget`, `SheetPageWidget`, `PopBandStageWidget`, and `DuetTimelineWidget` run tickers ONLY during active playback/animations and settle cleanly to 0 frames at idle.
  - `MainShell`, `SongsHubScreen`, and `PracticeHubScreen` wrap off-screen `IndexedStack` tabs in `TickerMode(enabled: isActive)` so hidden tabs consume zero CPU.
- **Low-Latency Headset & Polyphonic Chord Audio (`AudioEngine` + `MicPitchEngine`):**
  - Ships **36 original MIT-licensed `64k` mono OGG Vorbis multisamples** (`477.6 KB` total across all 9 built-in instruments, max `189 KB` decoded PCM per sample, deterministically generated via `tools/generate_instrument_samples.py`, indexed by `assets/audio/samples/manifest.json`).
  - **Android `SoundPool` (`PlayerMode.lowLatency`) + Non-Exclusive Focus:** Configures `AudioEngine.mixAudioContext` (`AndroidAudioFocus.none`, `AndroidUsageType.game`, `AndroidContentType.sonification`; iOS `mixWithOthers` + `allowBluetoothA2DP`) so simultaneous chord voices, backing tracks, and the tonic drone never steal audio focus from one another. On Android, sampled OGG notes (`rate` in `[0.5, 2.0]`), canonical repitched procedural bass roots (`[36, 43, 50]`), and short procedural clicks/drums/SFX all run through a 16-voice `SoundPool` pool (`10` prewarmed voices) with pinned sample preloading (`preparePlayback`), delivering true hardware pitch resampling (avoiding Android `MediaPlayer.setSpeed`'s pitch-preserving time-stretch) and `< 5 ms` trigger latency.
  - **Pre-Cached Playback, Loading Toast & Audio–Visual Synchronization:** Before starting the visual playhead in `SongbookScreen`, `PopStageScreen`, `KaraokeScreen`, `DuetScreen`, and `LessonSessionScreen`, each screen checks `AudioEngine.isPlaybackPrepared(...)` and — whenever any required OGG timbre, drum, click, or bass root is not yet cached/pinned in memory — displays the warm Koriko storybook `audioLoadingBanner` (`Key('audio_loading_banner')`) with a `Loading…` state while awaiting `AudioEngine.preparePlayback(...)` (skipping the banner synchronously once cached, and cancelling cleanly if Stop or tab switch is tapped mid-load). During playback, audio triggers lead the visual playhead by `AudioEngine.outputLatencySec` (`audioBeat` / `audioTime` vs. latency-compensated `visualBeat` / `visualTime`, with drift-free monotonic clocks) so the playhead crosses every notehead at the exact instant sound reaches the learner's ears; persisted per-profile via `AppState.audioSyncOffsetMs` (`-1` Auto = `100 ms` on Android / `0 ms` desktop & tests, configurable via `ProfileScreen` **Audio–Visual Sync (Headsets)** presets `Auto · Wired 60ms · BT 180ms · Off 0ms` and `0–350 ms` fine slider).
  - **Bluetooth Headset Protection:** `MicPitchEngine.buildRecordConfig()` sets `AndroidRecordConfig(manageBluetooth: false, audioSource: AndroidAudioSource.mic, audioManagerMode: AudioManagerMode.modeNormal)` so opening a lesson never forces Bluetooth headsets out of A2DP stereo into laggy 8 kHz mono HFP/SCO telephony mode.
  - **Persistent Lesson Quiet Mode:** Enabling Quiet Room mode (`fallback_toggle_btn` or any `quiet_room_btn`) persists across every remaining exercise in `LessonSessionScreen` (keeping the mic off and the fallback piano open, with a tappable `Quiet` pill in the top bar to switch back to Live Mic anytime).
- **Early-Exit 2×-Decimated YIN, Serialized Mic Lifecycle & Live `MicStatusPill` (`YinDetector` + `MicPitchEngine` + `MicStatusPill`):**
  - `YinDetector.detectPitch()` applies adaptive 2× box-filter decimation for `maxFreq <= 1650 Hz` (`~0.07 ms/frame`) and preserves full sample-rate lag precision for high-register instruments (`Flute` / `Dizi` up to `2400 Hz`, `Violin` up to `2200 Hz`) so upper-octave Dizi notes (`D6–A6`) lock accurately alongside a `0.008` RMS sensitivity floor.
  - `MicPitchEngine` runs both `YinDetector.detectPitch()` and `AcousticCoach.analyzeFrame()` on a **background `Isolate`** (`0.00 ms` main UI thread DSP blocking!), **serializes all hardware `stop()` / `startStream()` lifecycle operations** so rapid exercise/screen switches (`stopListening()` followed immediately by `startListening()`) never let an old `recorder.stop()` kill a fresh stream, resets `isListening = false` on permission denials or unexpected stream `onDone` closures so retries always succeed, and clears stale self-listening suppression on `stopListening()`. Every mic exercise still preserves a quiet-room tap/key fallback (including `"Quiet Room: Simulate Glide"` for `mic_vocal_glide` Vocal Sirens).
  - **`MicStatusPill` (`lib/widgets/mic_status_pill.dart`):** Strictly 3-Tier compliant (never renders a cents gauge or pitch bar!) live microphone status banner surfaced across `LessonSessionScreen`, `SongbookScreen`, `PopStageScreen`, `PracticeStudioScreen`, `DailyPitchScreen`, and `SightReadingSprintScreen` — displaying live 5-bar RMS loudness activity, heard note name, hold-lock progress bar, a **`Demo playing… [Play Now]`** instant-unmute CTA during prompt playback, and a 1-tap **`Enable Mic` / `Retry Mic`** recovery button whenever permission is blocked or the stream stops. Wind/brass lessons (`Dizi`, `Flute`, `Trumpet`) use learner-friendly `45c` tolerance and `0.28s` hold lock (`0.25s` on phrases/scales/echoes), and `DailyPitchScreen` range calibration uses generous `14.0s` / `4.0s` timeouts.
- **Real-Time Acoustic Tone & Technique Coach (`AcousticCoach`):** Pure-Dart time-domain + Goertzel harmonic extractor (`< 1 ms` per 2048-sample frame) running alongside YIN inside `MicPitchEngine`, delegating per-instrument technique rules directly to `InstrumentRegistry` (`InstrumentModule.evaluateTechnique`). Gives gentle, smoothed coaching hints (Violin/Cello bow pressure, Flute/Dizi overblowing/breathiness, Trumpet high partials, Guitar/Ukulele fret buzz/squeezing sharp, Singing strain/breathiness/wobble) surfaced inside `PitchMeterWidget` and `ToneCoachPill` (never adding a pitch bar to set-pitch instruments).

### G. Flagship Singing Course & Vocal Coach Architecture (`VoiceModule` + `VocalCoachAnalyzer` + `Curriculum` + `VocalPitchLaneWidget`)
- **Dedicated 6-Unit Vocal-First Path (`Curriculum.get_units_for_instrument(INSTRUMENT_VOICE)`):** Removes instrument-specific clutter (Guitar Capo/Strumming, staff-only drills) and guides singers through: Unit 1 (*Breath, Sirens & Find Your Voice* → `twinkle` Karaoke milestone), Unit 2 (*Voice Spotlight: Solfège, Intervals & Mini Songs*), Unit 3 (*Vocal Agility, Scales & Harmony* → `ode_to_joy` Karaoke milestone), Unit 4 (*Pop Vocals, Hooks & Karaoke Phrasing* → `starlight_chorus` Karaoke milestone), Unit 5 (*Global Folk Vocals & World Scales*), and Unit 6 (*Extended Vocal Range & Chest-to-Head Register Bridges*).
- **Parabolic Vocal Siren Glide Mode & Progress-Tracking Target Cursor (`VocalPitchLaneWidget`):** Renders a glowing parabolic arc with 3 pulsing milestone rings (`Start → Peak → Home`), traces live voice glide progress, emits `target_note_locked` / `all_targets_completed`, and powers `"mic_vocal_glide"` exercises in `LessonSessionScreen`, the `60s Siren Warm-Up` in `DailyPitchScreen`, and `Siren Glide Warm-Up` in `VoiceModule.build_studio_pane()`. In target-bar singing mode (single notes & multi-note vocal melodies), the vertical cursor line, luminous Voice Dot, and sung pitch contour track the active target bar left-to-right in lockstep with `holdProgress` (`cursorNormalizedX()`), while Free Tuner oscilloscope mode keeps its right-side anchor and Karaoke mode anchors to the left-side scrolling `NOW` playhead.
- **Real-Time Vocal Diagnostics, Tonal Anchor & Personal Key Auto-Transpose (`VocalCoachAnalyzer`):** Pure-Dart vocal contour analyzer (`lib/dsp/vocal_coach_analyzer.dart`) detects **onset scoop** (`>30c` flat entry rising in `0.25s`), **sustain pitch drift** (first-half vs. second-half hold drift), **leap overshoot**, and steadiness — displaying live lane badges (`STEADY ✓`, `SAGGING FLAT`, `BIT FLAT ▲`) and post-Karaoke **Vocal Stability & Breath Coaching** cards. Includes a 1-second home-key **Tonal Anchor (`Do–Mi–Sol–Do`)** cadence (`Key Anchor` in Daily Pitch, Karaoke & Voice Studio), 2-step **Personal Vocal Range Calibration** (`AppState.setPersonalVocalRange(lo, hi)`), and 1-tap **`Key: Auto`** Karaoke transposition (`computeOptimalTranspose()`) into the singer's exact comfortable range!
- **8 Built-In Karaoke Songs, Phrase Looper, 3-Step Vocal Warm-Up & Auto-Range Detector:** `MusicTheory.KARAOKE_SONGS` ships 8 full vocal charts (`twinkle`, `ode_to_joy`, `mary_lamb`, `happy_birthday`, `amazing_grace`, `happy_celebration`, `sakura_vocal`, `starlight_chorus`). `KaraokeScreen` auto-splits songs into 3–6 note musical phrases with a 1-tap **`Loop Phrase`** + `◀ ▶` stepper & silent 0.6s count-in; `DailyPitchScreen` includes a **3-Step Guided Vocal Warm-Up** (Siren Glide → 5-Note Solfège → Sol Resonance Hold, `+25 XP`) tuned to `AppState.get_personal_vocal_range()`; `LearnPathScreen` displays a 1-tap cycling Voice Range pill (`Soprano → Alto → Low`).

### H. Playable Multi-Touch Chords, Practice Input Modes, Spaced Repetition & Step-by-Step Song Chunking
- **3-Mode Practice Input Setup (`AppState.practice_input_mode`: `"touch" | "mic" | "midi"`):** Switchable in 1 tap on `LearnPathScreen` (`Mode: Touch ▾`) and in `ProfileScreen`:
  - **On-Screen Touch:** `PianoWidget` supports true **multi-touch (`Listener` pointer tracking)** per finger pointer, **auto-frames wide chords** on `< 480dp` phones (`G4–B4–D5`, `A4–C5–E5`) so all triad notes appear simultaneously with zero octave flipping, renders standard **`1–5` piano finger numbers**, and plays soft debounced harmony rolls as chords build. `LessonSessionScreen` shows a **Live Chord Slot Strip** (`[ C4 ✓ ] [ E4 ✓ ] [ G4 ? ]`) with **0.22s auto-advance on exact match**, Guitar/Ukulele **Anchor-Finger transition tips**, and **1-Tap Smart Chord Pads** (with validated chord-tone piano scoring!) in `PopStageScreen`.
  - **Real Instrument (Mic):** Unlocks **Mic Arpeggio Chord Check** across all 4 chord lesson types (and fixes Sight-Reading Mode!) — roll/arpeggiate chord notes sequentially (`low → high`) into `MicPitchEngine` to lock each chord slot cleanly (with self-listening guard during prompt playback). In `SongbookScreen`, automatically enables **Mic Stand Mode** (auto-starts mic + collapses redundant on-screen piano/fretboard with a 1-tap reveal toggle so Sheet Music gets extra vertical room).
  - **MIDI Keyboard:** Instant polyphonic chord grading & velocity-sensitive play-along via `MidiInputEngine`.
- **Per-Instrument Spaced Repetition (`AppState.skill_memory`) & Call-and-Response `"echo_play"`:** Every lesson answer (plus Sight-Reading Sprint & Karaoke) feeds SM-2-style decaying `skill_memory` (strictly isolated per instrument and merged conflict-free in `CloudSync` v2). `Curriculum` embeds dedicated **"Ear-to-Instrument Echo"** (`ear_echo_play`) lessons across all 9 instruments, `ExerciseGenerator.generate_smart_review_session()` builds 5-card **Smart Review** sessions (launched from Learn Path & Progress Hub), `LessonSummaryView` displays **"Skills Strengthened"** chips, and `BadgesScreen` surfaces a **"Memory Strength & Smart Review"** forecast dashboard.
- **Physical Swipe-to-Strum & Combined Pitch + Rhythm Timing Grading:**
  - `GuitarFretboardWidget` and `UkuleleFretboardWidget` support natural touch/mouse **Swipe-to-Strum** (`strummed("D" | "U")`), plucking each crossed string live while suppressing accidental fret toggles and wiring straight into `PopStageScreen` Island Strum grooves.
  - `SongbookScreen` (Tempo mode) grades every hit's beat offset (`ON BEAT!`, `EARLY`, `LATE` within `±0.18` beat, with live fading pill on `SongPlayAlongWidget` and post-song **Rhythm Precision** summary); `LessonSessionScreen` adds an optional **`Beat Guide`** metronome toggle inside `staff_play_phrase` and a 1-tap **`Key Anchor`** button inside Singing lessons.
- **Guided Step-by-Step Song Chunking (`SongbookScreen`), "Hear Piece" Previews with Live Fingering Highlights Everywhere, Composer-to-Songbook Bridge & Studio Practice Tools:**
  - Every play-music practice mode (`SongbookScreen`, `PopStageScreen`, `KaraokeScreen`, `DuetScreen`, and play-music exercises in `LessonSessionScreen`) provides a prominent **`Hear Piece` / `Stop Preview`** button (surfaced directly beside the primary Play CTA on mobile & tablet, never hidden in an options drawer) that plays the piece AND **highlights the exact instrument fingering note-by-note in latency-compensated sync** (Piano RH/LH keys, Guitar/Ukulele frets & chords, Violin/Cello finger tapes, Flute/Dizi key & hole charts, Trumpet valves, and Otamatone touch-ribbon targets — even in Bridge mode!) before cleanly restoring the learner's normal step on stop/completion.
  - All 9 instrument curricula and practice modes strictly enforce per-instrument authenticity: distinct Day-1 `basics_notes` onboarding lessons (never duplicating Unit 2 spotlight lessons), distinct Unit 2/5/6 Songbook milestones (including Bach Cello Suite No. 1 Prelude `bach_cello_prelude`), playable MIDI floors (`C4` Flute with `foot_c` / `G#` / Boehm 3rd-octave fingerings, Ukulele with full Pop chords `Cmaj7/Gadd9/D7/Bm7` for invariant Capo, `A4–A6` Key-of-D Dizi with D5-anchored Jianpu & auto `+12` World Scales range shift, `E3–Bb5` flat-spelled Bb Trumpet, `G3` Violin & `C2–A4` Bass-clef Cello with `D`/`G` key signatures and `CelloModule.duetRange(36, 59)`, 8vb Treble `displayOctaveShift: 12` Guitar across both Teach Cards & Play Stages, Piano Bass-clef `staff_play_phrase` + per-pitch 2-hand `Hands: Both` chord grading with 180 ms grace window), finger-matched `anchorStringsBetween` chord transitions, interactive Guided wind/dizi hole tapping, Movable-Do unified across Karaoke/Teach Cards/Pitch Meter, spoiler-free `hideTargetName`/`blindMode` sight-reading & echo modes, and strict 3-Tier Notation compliance.
  - **Mobile (`360×740`) Above-the-Fold Design:** Active `SightReadingSprintScreen` collapses to a 1-row `60s · Score · STOP` bar so Note Pad/Piano stay visible; `PopStageScreen` collapses secondary controls into `⚙ Options ▾` with stacked Roman numerals under `Am7/Fmaj7` chords; `PracticeStudioScreen` collapses Metronome (`4/4 · 3/4 · 6/8`) & Drone (up to `A4`) into `⚙ Tools ▾` and hides duplicate mobile dropdown/subtitle; `DailyPitchScreen` renders active Warm-Up & Range Calibration status/lane above buttons; `SongbookScreen` uses compact `155px` Grand Scroll / 1-system `170px` Page View and defaults 2-hand mobile touch to `Hands: RH`; `LessonSessionScreen` hides the redundant Quick Guide card during Teach Cards (with inline `Center(widthFactor: 1)` arrows), hides bowed BPM controls in Wait mode, and windows long vocal/scale phrases; `MainShell` attaches a persistent `GlobalKey<TheoryScreenState>` so resizing across `880px` preserves unsaved melodies.
  - `SongbookScreen` `Step-by-Step: ON` partitions any song into **2-bar chunks**, starts Chunk 1 in Wait Mode at `70%` speed, and auto-ramps `70% → 85% → 100%` before advancing once pass accuracy hits `≥ 85%`.
  - `MelodyComposerWidget` defaults to a spacious **diatonic 8-row view (`Snap to Key: ON`)** with a 1-tap `Chromatic` toggle, BPM stepper, all 9 instrument timbres, **Scale Guide** honey-gold in-key glow, and **`Practice in Songbook →`** (`CompositionEvaluator.build_songbook_song()` saves auto-harmonized compositions directly into Songbook and opens them via `TheoryScreen.open_composed_song_requested`).
  - `PracticeStudioScreen` provides a built-in **Metronome (`40–208 BPM`, `4/4 · 3/4 · 6/8`, Tap Tempo)** and warm **Tonic Intonation Drone** (`C3–A4`, preserving `0`-voice idle sleep when off), `PitchMeterWidget.thinMode` prints compact numeric cents (`+18c`/`-7c`), `ProfileScreen` includes an inline 4-beat **`Test Sync`** calibrator, and `LessonTeachCard` renders clickable note pills that audition each individual pitch & highlight the staff.

### E. Modular Instrument Plugin Architecture (`lib/instruments/`)
- Every instrument is a self-contained subclass of `InstrumentModule` (`lib/instruments/instrument_module.dart`) registered in `InstrumentRegistry` (`lib/instruments/instrument_registry.dart`).
- Adding a brand-new instrument (e.g., Saxophone, Clarinet, Erhu, Banjo, Harp) takes **1 new file + 1 line in `InstrumentRegistry.initialize()`** (or dynamic `InstrumentRegistry.registerModule(mod)` at runtime).
- Each module encapsulates: identity/metadata, 3-tier notation policy (`getNotationMode`), default clef/ranges/capo/two-hand capabilities, real-time `AcousticCoach` technique rules (`evaluateTechnique`), intonation tips (`getIntonationTip`), Curriculum spotlight unit + lesson generators, and dynamic badges with shared defaults & helpers on `InstrumentModule`.
- **Modular Persistence, Strict Per-Instrument Isolation & Firebase Firestore v2 Schema (`saveVersion = 2`):** `AppState` stores dynamic per-instrument progress (`instrument_progress[instrument_id]` with `xp`, `sessions`, `last_played_date`, `completed_lessons`, per-instrument `note_mastery`, and arbitrary `custom_settings`) alongside backward-compatible v1 fields. **Progress is strictly isolated per instrument (NEVER shared across instruments):** `getLessonStars`, `isLessonCompleted`, `getUnitProgress`, `getInstrumentMastery`, `getLessonProgressionState`, `getNextRecommendedLesson`, `getNoteAccuracy`, `getWeakNotes`, and `getMasteredNoteCount` all read exclusively from `instrument_progress[instrument_id]` (defaulting to the active instrument). `CloudSync` writes structured Firestore metadata (`schema_version: 2`, `registered_instruments`, `instrument_summaries`, and lossless `payload_json`) at `users/{uid}/mulingo/save_v1` and merges `instrument_progress` conflict-free across the union of all local and remote instrument IDs — preserving unknown/future instrument modules with zero data loss.

### F. Offline Record Melody → Auto-Transcribe Sheet Music (`MelodyTranscriber`)
- Pure-Dart offline pitch-to-notation engine (`lib/dsp/melody_transcriber.dart`) exposed as the 3rd tab (`Record Melody (Mic)`) of `SheetMusicImportDialog` and via the `● Record` button in `SongbookScreen`.
- Records live `MicPitchEngine` (YIN) frames or `MidiInputEngine` notes with optional metronome count-in and live rising/falling `VocalPitchLaneWidget` feedback, segments notes via pitch hysteresis + RMS re-articulation dips (detecting repeated same-pitch notes), quantizes rhythms & rests, auto-detects key signature, auto-harmonizes diatonic chords (enabling instant Two-Hand Bass-Clef piano accompaniment), previews on `SheetPageWidget`, and saves into local `imported_songs.json` so learners immediately practice their recorded melody on any instrument.

---

## 5. Flutter Codebase Map

```text
mulingo/
├── LICENSE                               # MIT License (code & original artwork)
├── Makefile                              # Turnkey make initenv, make test, make analyze, make apk, make apk-release, make distribute, make linux, make win64, make web, make run, make clean
├── pubspec.yaml                          # Flutter 3.50+ dependencies, bundled Quicksand/Lato fonts & shared audio/mascot assets
├── analysis_options.yaml                 # flutter_lints + Flutter 3.27–3.50 material.dart compatibility
├── .env.example                          # Single unified .env template (`make initenv` -> gitignored .env for Gemini & Firebase)
├── android/                              # Native Android edge-to-edge (WindowCompat, shortEdges cutout mode, #F7F1E3 launch bg, RECORD_AUDIO)
├── assets/
│   ├── audio/samples/                    # 36 MIT-licensed studio 64k mono OGG Vorbis multisamples (478 KB) + manifest.json across all 9 instruments
│   ├── fonts/                            # Bundled OFL Quicksand & Lato fonts + LICENSES.txt
│   ├── icons/                            # Storybook Pip + Piano app icons (PNG, ICO, Android adaptive fg/bg)
│   └── mascot/                           # 6 original Ghibli-inspired companions x 4 moods (24 PNG sprites)
├── docs/
│   ├── FIREBASE_SETUP.md                 # Unified .env (Gemini AI Scan + Pure Firebase) + Modular Firestore v2 Schema guide
│   └── screenshots/                      # Up-to-date 1280x800 & 360x740 UI screenshots linked in README.md
├── tools/
│   ├── build_apk.sh                      # One-command Flutter + mcj Android APK builder (auto-bootstraps Flutter 3.50.4 & upstream mcj into .mcj/)
│   ├── distribute_firebase.sh            # Build & upload Android APK to Firebase App Distribution (`make distribute`)
│   ├── generate_instrument_samples.py    # Deterministic MIT-licensed Python+NumPy+ffmpeg OGG multisample bank generator
│   └── import_youtube_song.py            # Desktop CLI helper for YouTube -> Karaoke JSON
├── test/                                 # 315 unit, widget, overflow & visual parity tests (`flutter test`)
└── lib/
    ├── main.dart                         # Edge-to-edge SystemChrome entry point & MulingoApp
    ├── core/
    │   ├── bootstrap.dart                # Wires InstrumentRegistry, AudioEngine, AppState & CloudSync
    │   ├── canvas_text.dart              # Shared TextPainter layout/measure/paint helper with UITheme.fontFallbacks
    │   ├── map_utils.dart                # Shared recursive deepCopy / deepCopyMap utilities
    │   ├── music_theory.dart             # Notes, key signatures, flats/naturals, scales, chords, fingerings & 3-tier notation policy
    │   └── ui_theme.dart                 # Koriko storybook palette, Quicksand/Lato + fontFallbacks, StorybookCard/Button/Pill/ProgressBar
    ├── state/
    │   └── app_state.dart                # SAVE_VERSION=2 multi-profile persistence, strict per-instrument progress & SM-2 SRS skill_memory
    ├── dsp/
    │   ├── yin_detector.dart             # Early-Exit + 2x-decimated YIN (~0.07 ms/frame in Dart!)
    │   ├── acoustic_coach.dart           # Real-time Goertzel harmonic + spectral flatness tone & technique coach
    │   ├── vocal_coach_analyzer.dart     # Vocal onset scoop/drift/overshoot diagnostics, Key Anchor & optimal range transpose
    │   └── melody_transcriber.dart       # Offline mic/MIDI pitch-to-sheet-music transcriber
    ├── instruments/                      # Pluggable InstrumentModule + InstrumentRegistry + all 9 modular instrument plugins
    ├── data/                             # Curriculum, ExerciseGenerator, SongbookCatalog (22+), PopSongCatalog (5), DuetCatalog (7), CompositionEvaluator
    ├── services/                         # AudioEngine (OGG pool + WAV synth + Drone), MicPitchEngine (Isolate), MidiInputEngine, CloudSync, LocalSecrets, SheetMusicScanner, SheetFileImporter, GeminiOmrClient, YouTubeImporter
    ├── widgets/                          # 27 Koriko storybook widgets (StaffWidget/StaffEngraving, VocalPitchLaneWidget, PitchMeterWidget, MicStatusPill, multi-touch PianoWidget, Swipe-to-Strum Guitar/Uke, Bowed/Wind/Trumpet, SongPlayAlong, SheetPage, PopBandStage, DuetTimeline, MelodyComposer, dialogs, Mascot, NavIcon, AvatarBadge, InstrumentIcon)
    └── screens/                          # main_shell.dart, screen_helpers.dart + LearnPathScreen, LessonSessionScreen, ProfileScreen, SongsHubScreen (Songbook/Pop/Karaoke/Duet), PracticeHubScreen (DailyPitch/SightReadingSprint/PracticeStudio), TheoryScreen, BadgesScreen
```

---

## 6. Flutter 3.50+ Coding Conventions & Invariants

1. **Zero White Top Bar & Instant Tab Switching on Android:**
   - `MainActivity.kt` calls `WindowCompat.setDecorFitsSystemWindows(window, false)`, `values-v28/styles.xml` sets `android:windowLayoutInDisplayCutoutMode="shortEdges"` with `#F7F1E3` launch background, and `lib/main.dart` / `MainShell` enforce transparent status bar + dark icons + `SafeArea` inside warm surfaces.
   - `MainShell`, `SongsHubScreen`, and `PracticeHubScreen` mount sub-screens inside `IndexedStack` wrapped with per-tab `TickerMode(enabled: isActive)` so switching tabs takes `< 5 ms` with **zero idle CPU** on hidden tabs.
2. **Zero Idle Ticker Frames:**
   - Never run unconditional `AnimationController.repeat()` on idle widgets (`MascotWidget`, `CelebrationParticles`, `VocalPitchLaneWidget`, `PitchMeterWidget`, `SongPlayAlongWidget`, `SheetPageWidget`, `PopBandStageWidget`, `DuetTimelineWidget`). Tickers must start on demand and stop when settled so `pumpAndSettle()` and mobile battery life stay clean.
3. **Font Fallbacks & Zero Tofu:**
   - Always use `UITheme.displayStyle` / `bodyStyle` / `bodyBoldStyle` (or include `fontFamilyFallback: UITheme.fontFallbacks` on `CustomPainter` `TextPainter`s) so arrows, stars, accidentals, and CJK/Devanagari/Arabic render crisply across all platforms.
4. **Universal Flutter 3.27–3.50 Compatibility:**
   - Keep `package:flutter/material.dart` (with `deprecated_member_use: ignore` in `analysis_options.yaml`) and `sdk: '>=3.6.0 <4.0.0'` so Mulingo builds cleanly on both Flutter 3.50+ and earlier 3.27+ environments.

---

## 7. Testing, Visual QA & Release Workflow

### 1. Run Static Analysis & Full Automated Test Suite
```bash
make test
# or directly:
flutter analyze && flutter test
```
- Must pass with **0 analyzer issues**, **0 failed tests**, and **0 RenderFlex overflows** across `360×740` (mobile) and `1280×800` (tablet).

### 2. Visual Parity Golden Screenshot Verification
```bash
MULINGO_CAPTURE_GOLDENS=1 flutter test --update-goldens test/visual_parity_test.dart
```
- Renders full-color real-font PNG screenshots headlessly (`test/goldens/`) without needing Xvfb, CMake, or an Android emulator. Visually inspect PNGs whenever changing UI layouts, refresh `docs/screenshots/`, and remove temporary `test/goldens/` before committing.

### 3. One-Command Sideloadable Android APK (`make apk` + `mcj` Dependency) & Distribution
```bash
make mcj                            # Checkout & build upstream mcj (https://github.com/frgorp/mcj.git) into .mcj/
make apk                            # Debug APK via flutter assemble + mcj repack -> builds/android/Mulingo.apk
adb install -r builds/android/Mulingo.apk
make apk-release                    # Release APK via flutter assemble + mcj repack (optional ABI=arm64-v8a)
make apk-shell-rebuild              # Force Gradle rebuild of cached native Android plugin shell (.mcj-apk-cache/)
make distribute                     # Build & upload APK to Firebase App Distribution
```
- **External toolchain dependency (`mcj`):** Android APK packaging depends on upstream **[`frgorp/mcj`](https://github.com/frgorp/mcj)** (`MCJ_REPO=https://github.com/frgorp/mcj.git`, auto-checked out and built in gitignored `.mcj/` on first run; override with `MCJ_REPO`/`MCJ_REF`/`MCJ_DIR` or explicit `MCJ=/path/to/mcj`). `tools/build_apk.sh` compiles Dart via `flutter assemble` and repacks/aligns (16 KiB `zipalign -P 16 4`)/signs (native AOT `apksigner`) via `mcj repack` — bypassing Gradle on Dart/asset/`.env` edits while falling back to `flutter build apk` automatically when `pubspec.lock` or `android/app/src/` native files change.
- `tools/build_apk.sh` forwards optional `.env` / `.env.android` keys via `--dart-define` (never logging secrets) and caches the Flutter SDK outside the repo in `~/.cache/mulingo-toolchain`.
- **Keep `README.md` & `AGENTS.md` current:** Whenever you add features, change UI layouts, or grow the test suite, refresh affected screenshots in `docs/screenshots/` and update `AGENTS.md` and `README.md`.

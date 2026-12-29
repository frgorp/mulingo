# AGENTS.md — Mulingo Maintainer & Contributor Guide

This file provides essential context, product principles, visual design guidelines, architectural invariants, and verification workflows for AI agents and developers maintaining **Mulingo**.

> **Living Design Doc Rule:** Whenever product, UX, layout, audio/DSP, or architectural decisions are made or changed, **update `AGENTS.md` in the same change/milestone** so all contributors and agents stay aligned on the current source of truth.

---

## 1. App Purpose & Product Vision

**Mulingo** is an AI-generated, open-source (**MIT License**, designed with commercial-grade polish & usability), learner-friendly, gamified **"Duolingo for music theory"** built in **Godot 4.3+ (`GL Compatibility` + `low_processor_mode`)** using pure GDScript, MIT-licensed multisampled OGG Vorbis audio + procedural fallback DSP, and custom storybook vector UI.

> **Required Attribution:** Always preserve the `> **Note: AI-Generated Project**` callout at the top of `README.md`.
> **License:** Root [`LICENSE`](LICENSE) is **MIT License** (bundled Quicksand & Lato fonts remain under SIL OFL 1.1 in `assets/fonts/LICENSES.txt`).

### Core Mission
Take beginners and self-learners from zero musical background all the way to reading real sheet music and playing popular songs:
1. **Flagship Singing Course & Daily Pitch Training:** Dedicated 6-unit vocal-first Singing curriculum (breath & posture Teach-First cards, curved parabolic **Vocal Siren Glides**, **Vocal Agility Runs**, **Pop Chorus Hooks**, **Vocal Groove & Phrasing**, **Chest-to-Head Register Bridges**, and embedded **Karaoke Milestones**), **8 built-in Karaoke songs**, 1-tap **Auto-Detect My Range** + **60s Siren Warm-Up**, quick Voice Range switcher pill, and quiet-room tap fallbacks so vocal & ear practice works anywhere — optimized down to `360×740` phones!
2. **Reading Real Sheet Music (Literacy-First, Multi-Octave & Sight-Reading):** Teach-First micro-cards, Units 3–4 staff & rhythm literacy, Play-From-Staff black-ink phrases, mistake re-queue, 3-stage cue scaffolding (`Guided → Bridge → Sight-Read`), 60-second **Sight-Reading Sprint & Weak-Notes Focus**, and authentic vector engraving (key/time signatures, flats, naturals, rests, ties, beamed eighths, ledger lines, Grand/Treble/Bass staffs).
3. **Playing Real Pop Music, Classical Repertoire & Global Songs:** Break up scale drills with a **22+ song Global Songbook** across 4 skill levels and 8+ cultures (Scroll ↔ Printed Multi-System **Page View**, **Two-Hand Piano `Both / RH / LH`**, **A–B Bar Looper**, Post-Song **Trouble-Bars Coach**), a **Pop Song Workshop** (Verse/Pre-Chorus/Chorus lead sheets, syncopated Pop rhythms, live synthesized backing drums/bass, Island Strum & Piano comping grooves, Key Transposer & Capo calculator), native **USB/Bluetooth MIDI keyboard** input, and an offline **Sheet Music Photo OMR + optional Gemini Multimodal AI Scan (`✨ AI Scan (Gemini)`) + MusicXML/MIDI (`.musicxml`/`.mxl`/`.mid`) + Record Melody (Mic)** importer.
4. **Instrument-Specific Mastery (9 Instruments):** Tailored interactive widgets, fingerings, chord combos, live acoustic tone coaching, and synthesized audio for **Piano, Guitar, Ukulele, Violin, Cello, Concert Flute, Chinese Bamboo Dizi, 3-Valve Bb Trumpet, and Singing (Voice)**.
5. **Music Theory → Composition & 2-Player Duets:** Guided theory lessons leading to hands-on melody composition (*Happy / Sad / Festive / Spooky*), cultural world scales (9 traditions), Singing Karaoke with live rising/falling pitch contour + trouble-note coaching & YouTube/lyrics import, and standalone split-screen 2-player Duet Mode with independent per-player instrument and difficulty.
6. **Offline-First & Learner-Safe Gamification:** Works 100% offline by default (`user://mulingo_save.json`) with optional **100% pure Firebase Google Sign-In only** (no email/password, zero Google Cloud Console OAuth client setup!) + Firestore REST sync (`cloud_sync.gd`) and unified gitignored `.env` (`LocalSecrets`, defaulting to active `gemini-3.8-flash`), streaks, XP, gems, 1–3 star ratings, friendly hearts, confetti celebrations, and unlockable badges.

---

## 2. Art Style, Color Palette & Companions

Mulingo's visual identity is inspired by **Studio Ghibli / *Kiki's Delivery Service*** — a warm, hand-painted **Koriko seaside-bakery storybook** aesthetic.

### Visual Design Principles
- **Warm Parchment Over Dark Spreadsheets:** Primary surfaces use sunlit parchment (`#F7F1E3`) and soft cream ivory paper (`#FFFDF7` / `BG_SURFACE` `#FFFDF9`) with warm sandstone hairline borders (`BORDER_HAIRLINE` `#E7DCC8`, `BORDER_SOFT` `#DDD0B8`), soft warm elevation shadows (`SHADOW_WARM`), and warm espresso ink (`#3A2D28`). Avoid harsh neon colors, heavy competing borders, cold sterile grays, or video-game dark spreadsheets on standard notation screens.
- **Bundled Typography (`assets/fonts/`):** Display headings and buttons use bundled OFL **Quicksand** (`Quicksand-Bold.ttf`, `Quicksand-Medium.ttf`) and body text uses **Lato** (`Lato-Regular.ttf`, `Lato-Bold.ttf`), automatically wired in `UITheme` with ordered `SystemFont` fallbacks for CJK (`さくら`, `茉莉花`), Devanagari, Arabic, stars, arrows, and music symbols.
- **Crisp Vector Icons & Illustrated Avatars:** Use `NavIconWidget` (`scripts/widgets/nav_icon_widget.gd`) for navigation/HUD/progression icons instead of system emoji or raw 3-letter codes, and `AvatarBadgeWidget` (`scripts/widgets/avatar_badge_widget.gd`) for circular illustrated portraits/emblems instead of `[PIP]` text.
- **Sheet Music Feels Like Paper:** All scrolling sheet music (`SongPlayAlongWidget`), static staffs (`StaffWidget`), and Pop Lead Sheets (`PopBandStageWidget`) render on warm ivory parchment (`#FFFDF7` / `#FFFBF2`) with crisp dark ink (`#2E3545`), clean barlines, and warm honey/sage highlights. Dark twilight backdrops (`#262233` / `#262D40`) are reserved ONLY for live vocal pitch bars (`VocalPitchLaneWidget`, Karaoke, Singing pitch lane) and thin intonation gauges (`PitchMeterWidget`).
- **Centralized Theme (`scripts/core/ui_theme.gd`):** Always reuse `UITheme` constants and helpers (`make_panel_style`, `make_card_style`, `make_heading`, `style_button`, `style_outline_button`, `style_soft_button`, `style_segmented_button`, `style_nav_button`, `style_option_button`, `style_check_button`, `style_progress_bar`, `make_label`, `make_pill`). Never leave raw Godot default gray `OptionButton` or invisible-when-checked `CheckButton` styling.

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
- **Copyright rule:** Never re-introduce copyrighted characters (e.g., Duolingo owl, Invader Zim / GIR, or copyrighted Ghibli names/designs). Keep mascots original, warm, friendly, and storybook-illustrated (never uncanny/creepy). Users can tap `MascotWidget` to cycle through all 6 companions, pick them in Onboarding or Profile, or drop custom PNGs into `user://custom_mascot/`.

---

## 3. Target Platforms & UI Layout Guidelines

- **Targets:** Linux/X11 (`make linux`), **Native Windows x86_64 (`make win64` → `builds/windows/Mulingo.exe`)**, macOS, and Android (`make apk` → `builds/android/Mulingo.apk`) via `export_presets.cfg`.
- **Responsive 5-Destination Navigation Shell (`main.gd`):**
  - Consolidates all modes into 5 clear primary destinations (**Learn · Songs · Practice · Create · Progress**):
    - **Learn:** Instrument-first guided path with "Up Next" Continue hero card, Daily XP Goal bar, 7-day dots, unit progress bars, sequential unlocking + 1-tap `Free Explore` toggle, and post-lesson `NEXT LESSON →` flow. Separated from abstract music theory quizzes: Unit 1 on every instrument builds hands-on fundamentals (`basics_notes` → `basics_first_octave` → `basics_simple_melodies`), followed by Instrument Technique, First-Octave Scales & Songs, Pop Bootcamp, World Melodies, and Multi-Octave Mastery.
    - **Songs (`SongsHubScreen`):** Unified 4-mode segmented hub (**Songbook · Pop Band · Karaoke · Duet (2P)**).
    - **Practice (`PracticeHubScreen`):** Unified 3-mode segmented hub (**Daily Pitch · Sight-Read · Free Studio**), including the 60-Second Sight-Reading Sprint & Weak-Notes Trainer (`SightReadingSprintScreen`).
    - **Create (`TheoryScreen`):** **Melody Composer · World Scales · Theory Path** (5 dedicated Music Theory Labs: Ear Training & Intervals, Reading Sheet Music & Notation, Rhythm/Rests/Grooves, Harmony & World Ears, and Compose Your Own Music).
    - **Progress (`BadgesScreen`):** Musician level, 7-day practice rhythm calendar, per-instrument mastery cards, and responsive trophy grid.
  - **Tablet Landscape & Desktop (`width >= 880`):** Displays a sleek **Left Navigation Rail** (`172px` tablet / `196px` desktop) with `NavIconWidget` icons and bottom Profile shortcut (`AvatarBadgeWidget`), hiding the bottom nav bar to reclaim vertical space on `1280×800` tablets. Supports Desktop `1–5` keyboard tab shortcuts.
  - **Mobile Portrait (`width < 880`):** Automatically hides the Left Rail and shows a compact **5-tab Bottom Navigation Bar** + slim single-row Top HUD with zero horizontal overflow down to `360px` width.
- **Responsive Multi-Device Breakpoints (`project.godot` uses `window/stretch/mode="disabled"` for true 1:1 logical pixels):**
  - **Tablet Landscape (`1280×800`, primary target, `width >= 880`):** Design every primary screen to fit cleanly **above the fold at `1280×800`** without awkward scrolling or clipped action buttons. Use generous touch targets (`>= 44–48px`).
  - **Desktop (`1440×900+`, `width >= 1240`):** Centered max-width content column (`<= 1160px`) with generous breathing room and keyboard shortcuts.
  - **Automatic HiDPI Density Scaling & Safe Area Insets (`UITheme.compute_auto_scale_factor` + `UITheme.compute_safe_area_insets` + `main.gd`):**
    - Because `project.godot` uses `window/stretch/mode="disabled"` for crisp native rendering, `main.gd` computes and applies `Window.content_scale_factor` automatically on startup, orientation/resize, and `AppState` scale updates:
      - **Android/iOS Phones** (`short_in < 4.5"` or `diag < 7.2"`, with aspect-ratio fallback when ROM DPI `< 120`) automatically scale to **~`365–395 dp` logical short edge** (e.g. `2.89×` on `1080×2400` 428-DPI Pixel 8, `3.69×` on `1440×3120` 505-DPI QHD+ phones, `1.89×` on `720×1600` 280-DPI phones) so text & buttons render at crisp native full resolution AND physically comfortable `dp` size instead of raw physical pixels!
      - **Android/iOS Tablets** scale via `dpi / 160` capped so logical landscape width stays `>= 960dp` (preserving the Left Navigation Rail).
      - **Desktop & Xvfb** stay `1.0` unless HiDPI OS scaling (`>= 1.25`) is active on large displays.
      - **User Display & Text Size (`AppState.ui_scale_mode`):** Configurable right in `ProfileScreen` (`Auto 1.0× | Large 1.12× | XL 1.22×`, clamped so logical phone width stays `>= 348dp`).
      - **Android Safe Area Insets & Swipe-Down Stability (`MulingoAndroidAuthPlugin.java` + `UITheme` + `main.gd`):**
        - `MulingoAndroidAuthPlugin.get_window_safe_insets()` computes the **exact pixel overlap** between Android's system bars/display cutout and Godot's actual `android.R.id.content` view (with a pure-GDScript `window_size < screen_size - 8` fallback in `UITheme.compute_safe_area_insets`), avoiding Godot 4.3's double-counted `get_display_safe_area()` bug (#105462) that created a blank white top band when `screen/immersive_mode=false` already positioned the window below the status bar; `style_system_bars()` tints Android system bars warm cream `#FFFDF9` with dark icons.
        - `main.gd` disables `OS.low_processor_usage_mode` on Android (avoiding Godot 4.3 Issue #58932 EGL/touch lockups after pulling down the notification shade while keeping desktop `low_processor_mode=true` for `60×` idle CPU savings), computes mobile `content_scale_factor` from stable hardware `screen_size`, sets `scroll_deadzone = 16` + `PanelContainer.MOUSE_FILTER_PASS` inside `ScrollContainer`s (Issues #65992/#95532), and recovers stuck touch/scroll drag states cleanly on Android `ACTION_CANCEL` and focus/pause/resume notifications.
  - **Mobile-First Redesign (`360–430dp` wide, `width < 560` / compact `< 880`):** Designed with bold typography (`15–22px` floor, `48–56px` touch targets) and progressive disclosure — **zero horizontal overflow and zero clipped text down to `360×740` and simulated `1080×2400 @ 2.89×`**:
    - Top HUD shows only **4 chunky controls** on `< 560dp` (`46px` Avatar · expanding `46px` `16px`-bold Instrument Switcher · `42px` Streak pill · `46px` Mute button; hiding both XP & Gems pills since Daily XP lives prominently on Learn & Progress). Bottom Nav Bar uses `64px` buttons (`24px` icons, `12–13px` bold labels).
    - `SongsHubScreen` & `PracticeHubScreen` use `48px`-tall `15–16px` bold 3-tab mobile pill bars (hiding 2P Duet tab on `< 560dp` with safe programmatic fallback).
    - **Finger-Playable 1-Octave Mobile Piano (`PianoWidget`):** When `1 < size.x < 480` and the range spans `> 14` semitones, switches automatically to a 1-octave finger-playable viewport (`~42dp`-wide white keys, `14–15px` bold labels, `◀ Oct | C4 – C5 | Oct ▶` switcher) that auto-centers around the active guide/target note!
    - **Bold Mobile Singing & Lessons:** `VocalPitchLaneWidget` (`215–220px` tall, `14–16px` bold labels, `12px` glowing Voice Dot, `5px` parabolic siren curve), `PitchMeterWidget.thin_mode` (`54px` tall, `15–16px` bold target pill & `IN TUNE / ▲ / ▼`), stacked mobile `LearnPathScreen` lesson cards with `50px` full-width `PLAY` buttons, single-column `54px` (`17px` bold) multiple-choice buttons, `56px` full-width primary CTAs (`START LESSON`, `SING KARAOKE`, `CONTINUE`), collapsed `⚙ Options ▾` Songbook drawer, `54px` (`18px` bold) Sight-Reading Sprint Note Pad, and live-searchable `SongPickerDialog`.
- **Progression & Onboarding Principles:**
  - Profiles track `daily_xp_goal` (`30 / 50 / 100 XP`), `daily_xp_by_date` (7-day calendar strip), per-instrument mastery & rank (`Starter → Explorer → Apprentice → Performer → Virtuoso → Maestro`), sequential lesson states (`completed / current / unlocked / locked`) with an optional `free_explore_mode` parent/teacher unlock toggle, and a skippable 2-step first-run `OnboardingOverlay`.
- **Anti-Clutter Rules:**
  - **No top-level song/scale/instrument button walls.** Song selection (`Global Songbook`, `Pop Songs`, `Duet Mode`) and World Cultural Scale selection live inside the full-screen modal `SongPickerDialog` (`scripts/widgets/song_picker_dialog.gd`).
  - **Compact Instrument Picker:** Instrument switching uses the Duolingo-flag-style compact top-bar popover (`main.gd` + `InstrumentIconWidget`), never a permanent row of 9 buttons on top-level tabs.
  - **Compact Secondary Controls:** Use warm parchment-styled `OptionButton` dropdowns (`UITheme.style_option_button`) and soft pill controls (`UITheme.style_soft_button`) rather than multi-row heavy-bordered chip walls.
  - **Single-Card Stages:** Keep Songbook and Pop Workshop inside a unified cream stage card rather than stacking disconnected floating boxes.

---

## 4. Core Architectural Invariants (DO NOT BREAK)

### A. 3-Tier Instrument Notation Policy (`MusicTheory.get_notation_mode`)
This rule is enforced across `SongbookScreen`, `PopStageScreen`, `DuetScreen`, `LessonSessionScreen`, and `PracticeStudioScreen`:
1. **Set-Pitch Instruments (`Piano`, `Guitar`, `Ukulele`, `Flute`, `Dizi`, `Trumpet`) → `NOTATION_STAFF_ONLY`:**
   - Display **normal sheet music notation** (Treble, Bass, or automatic Grand Staff with real noteheads, stems, flags, dots, ledger lines, accidentals, barlines).
   - **NEVER display a pitch bar or chunky `PitchMeterWidget`** for set-pitch instruments (even in Sight-Reading mode — keep mic listening active silently in the background).
2. **Variable String Instruments (`Violin`, `Cello`) → `NOTATION_STAFF_AND_THIN_PITCH`:**
   - Display **BOTH** normal sheet music notation (Treble for Violin, Bass for Cello) **AND** a sleek **thin pitch bar** (`PitchMeterWidget.set_thin_mode(true)`, `54px` tall single-row gauge with bold readable target note & cents feedback).
3. **Singing (`Voice`) ONLY → `NOTATION_PITCH_BAR_ONLY`:**
   - Display **ONLY the pitch bar / live voice pitch lane** (`SongPlayAlongWidget` vocal lane, `VocalPitchLaneWidget`, Karaoke lane, and/or `PitchMeterWidget`) — **NO sheet music staff**.
   - **MUST always show a live rising-and-falling voice pitch line (curve) AND glowing Voice Dot** tracking the singer's voice smoothly at 60fps (breaking cleanly across silence gaps, with a subtle horizontal voice-level guide line, directional `▲`/`▼` cues when off-pitch, and pixel-accurate alignment with target bars) across **all** singing modes (Songbook, Karaoke, Lessons, Daily Pitch, Sight-Reading Sprint, Practice Studio, Pop Band, and Duet Mode).
   - **MUST always clearly display the target note name & solfège** (e.g., `NOTE: G4 (Sol)`) and heard note somewhere prominent inside the pitch bar view.

### B. 3-Stage Reading Scaffolding (`cue_stage`) & Sight-Reading Mode (`hide_visual_cues`)
- **Graduated 3-Stage Scaffolding (`AppState.cue_stage`):** `0 = Guided` (rainbow note colors + note labels + instrument guides) → `1 = Bridge` (classic black-ink sheet music without color/letter crutches while keeping the instrument visible) → `2 = Sight-Read` (`hide_visual_cues = true`, hiding keyboards/fretboards/finger tapes so learners read straight from black-ink sheet music via microphone, USB/Bluetooth MIDI keyboard, or blind PC keyboard input).
- Staff-reading lessons set `"force_black_ink": true` so beginners read staff line/space positions rather than matching Boomwhacker colors, and `AppState` tracks per-note accuracy (`note_mastery`) to target weak notes in the Sight-Reading Sprint.
- **Authentic Vector Sheet Engraving (`StaffWidget`, `SongPlayAlongWidget`, `SheetPageWidget`):** Uses 100% procedural vector primitives (zero Unicode glyph tofu risk) for key signatures (`C/G/D/A/F/Bb/Eb` + relative minors), time signatures (`4/4`, `3/4`, `6/8`), sharps/flats/naturals (`MusicTheory.midi_to_staff_step_in_key`), quarter/half/whole/eighth rests, curved ties, beamed eighth-note groups, simultaneous two-hand Grand Staff notation (`lh_events` with `RH / LH / Both` focus), and printed-style multi-system **Page View** (`SheetPageWidget`) with measure numbers, A–B bar loops, and trouble-bar highlights.

### C. Offline-First Persistence & Zero Native Plugin Dependencies
- Local save paths:
  - `user://mulingo_save.json` — multi-profile progress, XP, gems, streaks, badges, settings (`AppState`).
  - `user://imported_songs.json` — songs scanned via built-in offline OMR (`SheetMusicScanner`).
  - `user://compositions/` — user-composed melodies (`CompositionEvaluator`).
  - `user://karaoke_songs/` — imported YouTube/LRC/VTT karaoke charts (`YouTubeImporter`).
- Optional **100% pure Firebase Google Sign-In ONLY** (`CloudSync` using Firebase Auth REST API `accounts:createAuthUri` → `accounts:signInWithIdp` — **zero email/password, zero anonymous auth, and zero Google Cloud Console OAuth client keys**, supporting both shared defaults and **per-platform Firebase setups** via `FIREBASE_<PLATFORM>_API_KEY` / `FIREBASE_<PLATFORM>_PROJECT_ID` / `FIREBASE_<PLATFORM>_APP_ID` / `FIREBASE_<PLATFORM>_AUTH_DOMAIN` or optional `.env.<platform>` files for `android`, `windows`, `linux`, `macos`, `web`) and any future Gemini API integrations (defaulting to supported `gemini-3.8-flash` with automatic deprecation upgrade from `1.x`/`2.0`/`2.5` model strings) read from gitignored `.env` (`make initenv` copies `.env.example` → `.env`, with legacy `secrets.json` fallback) via `LocalSecrets` (`scripts/core/local_secrets.gd`). Precedence: OS env vars → `user://.env.<platform>` → `user://.env` → `res://.env.<platform>` → `res://.env` (plus legacy `secrets.json`). Each `export_presets.cfg` target bundles `.env` plus only its own `.env.<platform>` (e.g., `.env.android`, `.env.windows`, `.env.linux`, `.env.macos`) and prints redacted per-platform status lines without ever logging or committing credentials. Never require C++ GDExtensions, Google Cloud Console OAuth clients, email/password auth, or mandatory online auth.
- Built-in Sheet Music Photo OMR (`SheetMusicScanner`), offline **MusicXML (`.musicxml` / `.mxl`) + Standard MIDI (`.mid`)** parser (`SheetFileImporter`), and **Offline Save Backup & Restore** (`ProfileScreen` 1-tap clipboard JSON export + conflict-free `CloudSync.merge_save_data` merge) are 100% pure GDScript with zero external network APIs. When `GEMINI_API_KEY` is configured in `.env`, `GeminiOmrClient` (`scripts/core/gemini_omr_client.gd`) unlocks an optional **`✨ AI Scan (Gemini)`** multimodal Sheet Photo OMR button right beside the offline scanner (defaulting to `gemini-3.8-flash`, downscaling uploads to `<= 1400px`, returning structured notes/rests/key/time/LH chords, and never logging keys).
- Native USB/Bluetooth MIDI keyboard input (`MidiInputEngine` autoload via Godot 4 `InputEventMIDI`) provides zero-latency polyphonic note/chord detection safely guarded for headless environments.

### D. Hybrid Multisampled OGG Audio, True Idle Sleep, Threaded YIN Pitch Engine & Acoustic Tone Coach
- **True `0`-Draw Idle Battery Optimization (`project.godot` + Widgets + Autoloads):** `application/run/low_processor_mode=true` (`low_processor_mode_sleep_usec=16666`, 60 Hz idle sleep) achieves **0 GPU frames drawn/sec at idle** (`529% → 8.8%` idle CPU under llvmpipe, a `60×` reduction!):
  - `MascotWidget` disables `_process` completely whenever idle/resting or hidden (`_needs_animation()` / `_sync_processing()`) and wakes smoothly only on taps, companion swaps, or active `"excited"`/`"singing"`/`"oops"` moods.
  - `PianoWidget`, `GuitarFretboardWidget`, `UkuleleFretboardWidget`, `BowedStringWidget`, and `VocalPitchLaneWidget` guard `_process` with `is_visible_in_tree()` and throttle static guide pulses to `12–15 fps` so hidden off-tab widgets never wake the renderer.
  - Both `AudioEngine` and `MicPitchEngine` disable `_process` completely whenever idle.
- **Portable Asset Diet (`478 KB` OGG Bank + Lossy WebP Mascots + Clean `.pck`):**
  - Ships **36 original MIT-licensed `64k` mono OGG Vorbis multisamples** (`477.6 KB` total across all 9 built-in instruments, deterministically generated via `tools/generate_instrument_samples.py`, indexed by `assets/audio/samples/manifest.json` which is explicitly bundled in all 4 `export_presets.cfg` targets) played through a native C++ 16-voice `AudioStreamPlayer` pool with nearest-root pitch shifting and smooth release fades. Percussion (`kick`, `snare`, `hihat`), `bass`, UI SFX, and any dynamically registered 10th custom `InstrumentModule` seamlessly fall back to `AudioStreamGenerator` + `InstrumentModule.sample_voice()`.
  - All 24 storybook companion sprites (`assets/mascot/*.png.import`) and `mulingo_icon.png.import` (256px cap) use high-quality Lossy WebP (`compress/mode=1`, `compress/lossy_quality=0.86`, shrinking `pip_idle.ctex` from `56 KB → 15 KB` with visually identical watercolor art), and `export_presets.cfg` excludes duplicate build-time launcher icons (`assets/icons/mulingo_icon.ico,assets/icons/android_*`) from the runtime `.pck`.
- **Early-Exit 2×-Decimated YIN + Background DSP Worker `Thread` (`YinDetector` + `MicPitchEngine`):**
  - `YinDetector.detect()` applies adaptive 2× box-filter decimation (`sr >= 32 kHz`, `n >= 1024`) + incremental Early-Exit CMND search + parabolic interpolation — cutting per-frame pure-GDScript pitch detection from `48.0 ms` down to **`2.99 ms` on Singing `E4` (`+0.11c` error)**, `1.23 ms` on Flute `A5`, `7.18 ms` on Voice `C3`, and `16.41 ms` on Cello `C2`.
  - `MicPitchEngine` offloads both `YinDetector.detect()` and `AcousticCoach.analyze_frame()` onto a **persistent background worker `Thread`** (started lazily in `start_listening()`, cleanly joined in `stop_listening()` and `_exit_tree()`), delivering **`0.00 ms` main UI thread DSP blocking**! Every mic exercise still preserves a quiet-room tap/key fallback (including `"Quiet Room: Simulate Glide"` for `mic_vocal_glide` Vocal Sirens).
- **Real-Time Acoustic Tone & Technique Coach (`AcousticCoach`):** Pure-GDScript time-domain + Goertzel harmonic extractor (`< 1 ms` per 2048-sample frame) running alongside YIN on the background worker thread inside `MicPitchEngine` (with its static Hann window pre-warmed on startup). Gives gentle, smoothed coaching hints based on how the student sounds (e.g., Violin/Cello bow pressure crunch or airy bow, Flute/Dizi overblowing octave cracks or breathiness, Trumpet high harmonic partials/blasting, Guitar/Ukulele fret buzz or squeezing sharp, Singing strain/breathiness/pitch wobble). Surfaced inside `PitchMeterWidget` (Singing + Violin/Cello thin bar) and via the calm parchment `ToneCoachPill` widget (never adds a pitch bar to set-pitch instruments).

### G. Flagship Singing Course & Vocal Coach Architecture (`VoiceModule` + `VocalCoachAnalyzer` + `Curriculum` + `VocalPitchLaneWidget`)
- **Dedicated 6-Unit Vocal-First Path (`Curriculum.get_units_for_instrument(INSTRUMENT_VOICE)`):** Removes instrument-specific clutter (Guitar Capo/Strumming, staff-only drills) and guides singers through: Unit 1 (*Breath, Sirens & Find Your Voice* → `twinkle` Karaoke milestone), Unit 2 (*Voice Spotlight: Solfège, Intervals & Mini Songs*), Unit 3 (*Vocal Agility, Scales & Harmony* → `ode_to_joy` Karaoke milestone), Unit 4 (*Pop Vocals, Hooks & Karaoke Phrasing* → `starlight_chorus` Karaoke milestone), Unit 5 (*Global Folk Vocals & World Scales*), and Unit 6 (*Extended Vocal Range & Chest-to-Head Register Bridges*).
- **Parabolic Vocal Siren Glide Mode (`VocalPitchLaneWidget.configure_glide(start, peak, end)`):** Renders a glowing parabolic arc with 3 pulsing milestone rings (`Start → Peak → Home`), traces live voice glide progress, emits `target_note_locked` / `all_targets_completed`, and powers `"mic_vocal_glide"` exercises in `LessonSessionScreen`, the `60s Siren Warm-Up` in `DailyPitchScreen`, and `Siren Glide Warm-Up` in `VoiceModule.build_studio_pane()`.
- **Real-Time Vocal Diagnostics, Tonal Anchor & Personal Key Auto-Transpose (`VocalCoachAnalyzer`):** Pure-GDScript vocal contour analyzer (`scripts/core/vocal_coach_analyzer.gd`) detects **onset scoop** (`>30c` flat entry rising in `0.25s`), **sustain pitch drift** (first-half vs. second-half hold drift), **leap overshoot**, and steadiness — displaying live lane badges (`STEADY ✓`, `SAGGING FLAT`, `BIT FLAT ▲`) and post-Karaoke **Vocal Stability & Breath Coaching** cards. Includes a 1-second home-key **Tonal Anchor (`Do–Mi–Sol–Do`)** cadence (`Key Anchor` in Daily Pitch, Karaoke & Voice Studio), 2-step **Personal Vocal Range Calibration** (`AppState.set_personal_vocal_range(lo, hi)`), and 1-tap **`Key: Auto`** Karaoke transposition (`compute_optimal_transpose()`) into the singer's exact comfortable range!
- **8 Built-In Karaoke Songs, Phrase Looper, 3-Step Vocal Warm-Up & Auto-Range Detector:** `MusicTheory.KARAOKE_SONGS` ships 8 full vocal charts (`twinkle`, `ode_to_joy`, `mary_lamb`, `happy_birthday`, `amazing_grace`, `happy_celebration`, `sakura_vocal`, `starlight_chorus`). `KaraokeScreen` auto-splits songs into 3–6 note musical phrases with a 1-tap **`Loop Phrase`** + `◀ ▶` stepper & silent 0.6s count-in; `DailyPitchScreen` includes a **3-Step Guided Vocal Warm-Up** (Siren Glide → 5-Note Solfège → Sol Resonance Hold, `+25 XP`) tuned to `AppState.get_personal_vocal_range()`; `LearnPathScreen` displays a 1-tap cycling Voice Range pill (`Soprano → Alto → Low`).

### H. Playable Multi-Touch Chords, Practice Input Modes, Spaced Repetition & Step-by-Step Song Chunking
- **3-Mode Practice Input Setup (`AppState.practice_input_mode`: `"touch" | "mic" | "midi"`):** Switchable in 1 tap on `LearnPathScreen` (`Mode: Touch ▾`) and in `ProfileScreen`:
  - **On-Screen Touch:** `PianoWidget` supports true **multi-touch (`InputEventScreenTouch`/`InputEventScreenDrag`)** per finger index (ignoring emulated device `-1`), **auto-frames wide chords** on `< 480dp` phones (`G4–B4–D5`, `A4–C5–E5`) so all triad notes appear simultaneously with zero octave flipping, renders standard **`1–5` piano finger numbers** (`set_finger_hints()`), and plays soft debounced harmony rolls as chords build. `LessonSessionScreen` shows a **Live Chord Slot Strip** (`[ C4 ✓ ] [ E4 ✓ ] [ G4 ? ]`) with **0.22s auto-advance on exact match**, Guitar/Ukulele **Anchor-Finger transition tips**, and **1-Tap Smart Chord Pads** (with validated chord-tone piano scoring!) in `PopStageScreen`.
  - **Real Instrument (Mic):** Unlocks **Mic Arpeggio Chord Check** across all 4 chord lesson types (and fixes Sight-Reading Mode!) — roll/arpeggiate chord notes sequentially (`low → high`) into `MicPitchEngine` to lock each chord slot cleanly (with self-listening guard during prompt playback). In `SongbookScreen`, automatically enables **Mic Stand Mode** (auto-starts mic + collapses redundant on-screen piano/fretboard with a 1-tap reveal toggle so Sheet Music gets extra vertical room).
  - **MIDI Keyboard:** Instant polyphonic chord grading & velocity-sensitive play-along via `MidiInputEngine`.
- **Per-Instrument Spaced Repetition (`AppState.skill_memory`) & Call-and-Response `"echo_play"`:** Every lesson answer (plus Sight-Reading Sprint & Karaoke) feeds SM-2-style decaying `skill_memory` (strictly isolated per instrument and merged conflict-free in `CloudSync` v2). `Curriculum` embeds dedicated **"Ear-to-Instrument Echo"** (`ear_echo_play`) lessons across all 9 instruments, `ExerciseGenerator.generate_smart_review_session()` builds 5-card **Smart Review** sessions (launched from Learn Path & Progress Hub), `LessonSummaryView` displays **"Skills Strengthened"** chips, and `BadgesScreen` surfaces a **"Memory Strength & Smart Review"** forecast dashboard.
- **Physical Swipe-to-Strum & Combined Pitch + Rhythm Timing Grading:**
  - `GuitarFretboardWidget` and `UkuleleFretboardWidget` support natural touch/mouse **Swipe-to-Strum** (`strummed("D" | "U")`), plucking each crossed string live while suppressing accidental fret toggles and wiring straight into `PopStageScreen` Island Strum grooves.
  - `SongbookScreen` (Tempo mode) grades every hit's beat offset (`ON BEAT!`, `EARLY`, `LATE` within `±0.18` beat, with live fading pill on `SongPlayAlongWidget` and post-song **Rhythm Precision** summary); `LessonSessionScreen` adds an optional **`Beat Guide`** metronome toggle inside `staff_play_phrase` and a 1-tap **`Key Anchor`** button inside Singing lessons.
- **Guided Step-by-Step Song Chunking (`SongbookScreen`), Composer-to-Songbook Bridge & Studio Practice Tools:**
  - `SongbookScreen` `Step-by-Step: ON` partitions any song into **2-bar chunks**, starts Chunk 1 in Wait Mode at `70%` speed, and auto-ramps `70% → 85% → 100%` before advancing once pass accuracy hits `≥ 85%`.
  - `MelodyComposerWidget` uses a warm parchment piano-roll with **Scale Guide** honey-gold in-key glow, **`Snap to Key`**, and **`Practice in Songbook →`** (`CompositionEvaluator.build_songbook_song()` saves auto-harmonized compositions directly into Songbook and opens them via `TheoryScreen.open_composed_song_requested`).
  - `PracticeStudioScreen` provides a built-in **Metronome (`40–208 BPM` + Tap Tempo)** and warm **Tonic Intonation Drone** (`AudioEngine.start_drone` / `stop_drone`, preserving `0`-voice idle sleep when off), and `LessonTeachCard` renders clickable note pills that audition each individual pitch & highlight the staff.

### E. Modular Instrument Plugin Architecture (`scripts/instruments/`)
- Every instrument is a self-contained subclass of `InstrumentModule` (`scripts/instruments/instrument_module.gd`) registered in `InstrumentRegistry` (`scripts/instruments/instrument_registry.gd`).
- Adding a brand-new instrument (e.g., Saxophone, Clarinet, Erhu, Banjo, Harp) takes **1 new file + 1 line in `InstrumentRegistry.BUILTIN_MODULE_PATHS`** (or dynamic `InstrumentRegistry.register_module(mod)` at runtime).
- Each module encapsulates: identity/metadata, 3-tier notation policy (`get_notation_mode`), default clef/ranges/capo/two-hand capabilities, miniature flag icon (`draw_icon`), procedural DSP synthesis (`init_voice` / `sample_voice`), real-time `AcousticCoach` technique rules (`evaluate_technique`), intonation tips (`get_intonation_tip`), Curriculum spotlight unit + lesson generators, dynamic badges, and polymorphic UI stage builders (`build_studio_pane`, `build_songbook_stage`, `build_pop_stage`, `build_duet_stage`) with clean universal fallbacks on `InstrumentModule`.
- **Modular Persistence, Strict Per-Instrument Isolation & Firebase Firestore v2 Schema (`SAVE_VERSION := 2`):** `AppState` stores dynamic per-instrument progress (`instrument_progress[instrument_id]` with `xp`, `sessions`, `last_played_date`, `completed_lessons`, per-instrument `note_mastery`, and arbitrary `custom_settings`) alongside backward-compatible v1 fields. **Progress is strictly isolated per instrument (NEVER shared across instruments):** `get_lesson_stars`, `is_lesson_completed`, `get_unit_progress`, `get_instrument_mastery`, `get_lesson_progression_state`, `get_next_recommended_lesson`, `get_note_accuracy`, `get_weak_notes`, and `get_mastered_note_count` all read exclusively from `instrument_progress[instrument_id]` (defaulting to the active instrument). `CloudSync` writes structured Firestore metadata (`schema_version: 2`, `registered_instruments`, `instrument_summaries`, and lossless `payload_json`) at `users/{uid}/mulingo/save_v1` and merges `instrument_progress` conflict-free across the union of all local and remote instrument IDs — preserving unknown/future instrument modules with zero data loss.

### F. Offline Record Melody → Auto-Transcribe Sheet Music (`MelodyTranscriber`)
- Pure-GDScript offline pitch-to-notation engine (`scripts/core/melody_transcriber.gd`) exposed as the 3rd tab (`Record Melody (Mic)`) of `SheetMusicImportDialog` and via the `● Record` button in `SongbookScreen`.
- Records live `MicPitchEngine` (YIN) frames or `MidiInputEngine` notes with optional metronome count-in and live rising/falling `VocalPitchLaneWidget` feedback, segments notes via pitch hysteresis + RMS re-articulation dips (detecting repeated same-pitch notes), quantizes rhythms & rests, auto-detects key signature, auto-harmonizes diatonic chords (enabling instant Two-Hand Bass-Clef piano accompaniment), previews on `SheetPageWidget`, and saves into `user://imported_songs.json` so learners immediately practice their recorded melody on any instrument.

---

## 5. Codebase Map

```text
mulingo/
├── LICENSE                               # MIT License (code & original artwork)
├── Makefile                              # Turnkey make initenv, make apk, make apk-release, make distribute, make win64, make linux, make test, make clean
├── .env.example                          # Single unified .env template (`make initenv` -> gitignored .env for Gemini & Firebase)
├── secrets.example.json                  # Legacy JSON secret template (optional fallback)
├── project.godot                         # 1280x800 landscape, GL Compatibility, low_processor_mode=true, 5 autoloads
├── default_bus_layout.tres               # Master + Record bus (AudioEffectCapture)
├── export_presets.cfg                    # Linux/X11, Windows, macOS, Android export configs (bundles .env.<platform> & audio samples manifest.json)
├── scenes/main.tscn                      # Root scene mounting scripts/screens/main.gd
├── assets/
│   ├── audio/samples/                    # 36 MIT-licensed studio 64k mono OGG Vorbis multisamples (478 KB) + manifest.json across all 9 instruments
│   ├── fonts/                            # Bundled OFL Quicksand & Lato fonts + LICENSES.txt
│   ├── icons/                            # Storybook Pip + Piano app icons (PNG, multi-size ICO, Android adaptive fg/bg; build-only icons excluded from .pck)
│   └── mascot/                           # 6 original Ghibli-inspired companions x 4 moods (Lossy WebP q=0.86 imports)
├── docs/
│   ├── FIREBASE_SETUP.md                 # Unified .env (Gemini AI Scan + Pure Firebase) + Modular Firestore v2 Schema guide
│   └── screenshots/                      # Up-to-date 1280x800, 412x915 & 360x740 UI screenshots linked in README.md
├── tools/
│   ├── build_apk.sh                      # One-command sideloadable Android APK & Win64/Linux builder (~/.cache/mulingo-toolchain)
│   ├── distribute_firebase.sh            # Build & upload Android APK to Firebase App Distribution (`make distribute`)
│   ├── generate_instrument_samples.py    # Deterministic MIT-licensed Python+NumPy+ffmpeg OGG multisample bank generator
│   ├── capture_screenshots.tscn          # Automated multi-device screenshot & layout audit scene
│   ├── capture_screenshots.gd            # Captures Tablet/Desktop/Mobile/360px PNGs + checks overflow/clipping
│   └── import_youtube_song.py            # Desktop CLI helper for YouTube -> Karaoke JSON
├── tests/
│   ├── test_runner.tscn                  # Headless test harness scene
│   └── run_tests.gd                      # 2,280+ assertion automated test suite (0 failures, 0 script errors)
└── scripts/
    ├── instruments/                      # Pluggable Instrument Modules (1 file per instrument + central registry!)
    │   ├── instrument_module.gd          # Base plugin contract (metadata, DSP, coaching, curriculum, badges, UI stages)
    │   ├── instrument_registry.gd        # Central registry (get_all_ids, get_module, register_module, timbre lookup)
    │   ├── piano_module.gd               # Piano module (hammer synth, 2-oct keys, chords, Two-Hand Grand Staff)
    │   ├── guitar_module.gd              # Guitar module (Karplus-Strong synth, 6-str fretboard, Capo, fret buzz coach)
    │   ├── ukulele_module.gd             # Ukulele module (Koa Karplus-Strong synth, 4-str fretboard, Capo, fret buzz coach)
    │   ├── violin_module.gd              # Violin module (bowed synth, Treble + 44px thin pitch, Suzuki tapes, bow coach)
    │   ├── cello_module.gd               # Cello module (deep bowed synth, Bass + 44px thin pitch, Suzuki tapes, bow coach)
    │   ├── flute_module.gd               # Concert Flute module (breath-chiff synth, silver keys, overblow coach)
    │   ├── dizi_module.gd                # Bamboo Dizi module (dimo membrane synth, 6-hole Jianpu, overblow coach)
    │   ├── trumpet_module.gd             # 3-Valve Trumpet module (brass bloom synth, piston valves, partial coach)
    │   └── voice_module.gd               # Singing module (vocal synth, pitch-bar-only rising/falling curve & dot)
    ├── autoload/
    │   ├── app_state.gd                  # SAVE_VERSION=2 multi-profile persistence, dynamic instrument_progress & badges
    │   ├── audio_engine.gd               # Polyphonic synth delegating instrument timbres to InstrumentRegistry + drums/bass
    │   ├── mic_pitch_engine.gd           # AudioEffectCapture mic reader + background DSP worker Thread (YIN + AcousticCoach) + idle sleep
    │   ├── midi_input_engine.gd          # Native USB/Bluetooth MIDI keyboard input (InputEventMIDI)
    │   └── cloud_sync.gd                 # Offline-first Google Sign-In + Modular Firebase Firestore v2 REST sync
    ├── core/
    │   ├── local_secrets.gd              # Single-file gitignored secrets.json + env var loader (Gemini + Firebase)
    │   ├── melody_transcriber.gd         # Offline mic/MIDI pitch-to-sheet-music transcriber (keys, rhythms, rests, chords)
    │   ├── music_theory.gd               # Notes, key signatures, flats/naturals, scales, chords & InstrumentRegistry facade
    │   ├── ui_theme.gd                   # Ghibli storybook palette & Control/OptionButton styling helpers
    │   ├── curriculum.gd                 # Literacy-first units (Staff & Rhythm in Units 3-4) + Song Milestones
    │   ├── exercise_generator.gd         # Teach-First cards, Play-From-Staff, Keys/Rests, Sprint & Daily Pitch
    │   ├── songbook_catalog.gd           # Global Songbook across 4 levels, cultures & imported sheets
    │   ├── sheet_music_scanner.gd        # Pure GDScript offline OMR photo scanner & user://imported_songs.json
    │   ├── gemini_omr_client.gd          # Optional Gemini Multimodal Sheet Photo OMR REST client (.env GEMINI_API_KEY)
    │   ├── sheet_file_importer.gd        # Pure GDScript offline MusicXML (.musicxml/.mxl) & MIDI (.mid) parser
    │   ├── pop_song_catalog.gd           # 5 multi-section Pop songs (Verse/Pre-Chorus/Chorus) & melodies
    │   ├── duet_catalog.gd               # 7 Duet pieces + Free Jam x Easy/Medium/Hard x all 9 instruments
    │   ├── composition_evaluator.gd      # Happy/Sad/Festive/Spooky melody evaluator & local song save
    │   ├── yin_detector.gd               # Early-Exit + adaptive 2x-decimated YIN pitch estimator (<3 ms Singing E4, <1c error)
    │   ├── vocal_coach_analyzer.gd       # Pure-GDScript vocal scoop/drift/overshoot diagnostics, tonal anchor & range transposer
    │   ├── acoustic_coach.gd             # Pure-GDScript DSP tone & technique coach (bow/breath/buzz/strain)
    │   └── youtube_importer.gd           # YouTube URL (yt-dlp/ffmpeg) & LRC/VTT/plain lyrics importer
    ├── widgets/
    │   ├── song_play_along_widget.gd     # Scrolling Sheet Music (with keys/rests/beams/two-hand) OR Vocal Pitch Bar
    │   ├── sheet_page_widget.gd          # Multi-system printed Page View sheet music (Two-Hand, A-B loop, trouble bars)
    │   ├── pop_band_stage_widget.gd      # Warm parchment 4-bar Pop Lead Sheet + 8-slot Groove Coach
    │   ├── staff_widget.gd               # Treble / Bass / Grand musical staff & rhythm symbol renderer
    │   ├── pitch_meter_widget.gd         # Full Singing pitch meter + 44px thin_mode + live acoustic tone tips
    │   ├── tone_coach_pill.gd            # Calm warm-parchment 1-line live acoustic technique hint pill
    │   ├── vocal_pitch_lane_widget.gd    # Real-time singing pitch ribbon & target lock bars
    │   ├── duet_timeline_widget.gd       # Synchronized 2-lane Duet timeline with HARMONY! indicator
    │   ├── piano_widget.gd               # Interactive 2-octave Piano (C2-C7 shiftable, PC key input)
    │   ├── guitar_fretboard_widget.gd    # 6-string Guitar fretboard (open & upper-neck frets 1-12)
    │   ├── ukulele_fretboard_widget.gd   # 4-string Hawaiian koa Ukulele fretboard
    │   ├── bowed_string_widget.gd        # Violin & Cello ebony fingerboard (1st-4th pos, Suzuki tapes)
    │   ├── wind_fingering_widget.gd      # Silver Concert Flute & 6-Hole Chinese Bamboo Dizi diagrams
    │   ├── trumpet_valve_widget.gd       # Interactive 3-Valve Bb Trumpet & lip-partial trainer
    │   ├── rhythm_pad_widget.gd          # Count-in & tap-the-beat drum pad
    │   ├── melody_composer_widget.gd     # 3-octave rainbow piano-roll + live staff composer
    │   ├── song_picker_dialog.gd         # Full-screen modal picker (Songbook, Pop, Duets, World Scales)
    │   ├── sheet_music_import_dialog.gd  # 3-tab importer: Photo OMR (+ optional Gemini AI Scan) + MusicXML/MIDI + Record Mic
    │   ├── lesson_teach_card.gd          # Extracted responsive Teach-First card (strict 3-tier Singing vocal journey)
    │   ├── lesson_summary_view.gd        # Extracted responsive post-lesson celebration & Next Lesson summary overlay
    │   ├── instrument_icon_widget.gd     # Miniature Duolingo-flag instrument icons
    │   ├── nav_icon_widget.gd            # Procedural antialiased vector icons (nav, HUD, badges)
    │   ├── avatar_badge_widget.gd        # Circular illustrated mascot portraits & storybook emblems
    │   ├── onboarding_overlay.gd         # Skippable 2-step first-run instrument/goal onboarding modal
    │   ├── mascot_widget.gd              # 6 animated storybook companions (Pip, Bramble, Sootie, Ember, Mochi, Koda)
    │   └── celebration_particles.gd      # Procedural confetti bursts
    └── screens/
        ├── main.gd                       # Responsive 5-tab shell, milestone routing & live MIDI HUD pill
        ├── learn_path_screen.gd          # Continue Hero, Daily Goal, Reading Mode pill, Milestones & guided path
        ├── songs_hub_screen.gd           # Unified 4-mode Songs Hub (Songbook, Pop Band, Karaoke, Duet)
        ├── practice_hub_screen.gd        # Unified 3-mode Practice Hub (Daily Pitch, Sight-Read Sprint, Free Studio)
        ├── sight_reading_sprint_screen.gd # 60s Sight-Reading Sprint & Weak-Notes Trainer (Note Pad, Interactive Instrument Underneath for all instruments, Mic, MIDI)
        ├── songbook_screen.gd            # 22+ Songbook: Scroll/Page View, Two-Hand Both/RH/LH, A-B Loop, Trouble Bars
        ├── pop_stage_screen.gd           # Pop Song Workshop, Syncopated Staff, Backing Band, Capo & Voice Pitch Lane
        ├── daily_pitch_screen.gd         # Daily Pitch Training hub & live rising/falling vocal mic tester
        ├── theory_screen.gd              # Create Hub: Melody Composer, World Cultural Scales & Theory Path
        ├── duet_screen.gd                # Standalone 2-player split-screen Duet Mode (incl. Voice Pitch Lane)
        ├── karaoke_screen.gd             # Singing Karaoke with glowing pitch line/dot, Trouble-Note Coach & YouTube import
        ├── practice_studio_screen.gd     # 9-instrument free-play & reference studio (compact dropdown)
        ├── lesson_session_screen.gd      # Teach-First cards, Play-From-Staff, Mistake Re-Queue & Next Lesson loop
        ├── badges_screen.gd              # Progress & Trophies Hub (7-day calendar, instrument mastery, badges)
        └── profile_screen.gd             # Profiles, Daily Goal, 6 Companions, 3-Stage Cues, Audio Mix, MIDI & Cloud Sync
```

---

## 6. Godot 4.3+ Coding Conventions & Known Gotchas

1. **Strict GDScript Type Inference on Untyped Arrays:**
   - Godot 4.3 errors if you use `:=` directly on an untyped `Array` element or multiply a `for x in [...]` variable without annotation. Always annotate explicitly: `var mv: int = int(m)`, `var ch: String = str(ev["chord"])`.
2. **`BoxContainer` vs `HBoxContainer.vertical`:**
   - In Godot 4.3, `HBoxContainer` cannot toggle `.vertical = true` dynamically — use `BoxContainer.new()` with `vertical = false` when switching between horizontal (tablet) and vertical (phone) split layouts (see `duet_screen.gd`).
3. **`CheckButton` / `OptionButton` Theme Overrides:**
   - Always style `OptionButton` via `UITheme.style_option_button(...)`.
   - For `CheckButton` on light cream cards, explicitly override `font_color`, `font_pressed_color`, `font_hover_color`, `font_hover_pressed_color`, and `font_focus_color` to `UITheme.TEXT_DARK` so checked labels never turn white-on-cream.
4. **System Font / Unicode Glyphs in Headless Linux:**
   - Avoid characters that may be missing from standard Linux fallback fonts (for example, Korean Hangul rendered as tofu boxes in headless captures, whereas Latin, Japanese Kana, and common Chinese Hanzi rendered cleanly). Always visually inspect rendered screenshots for missing glyph boxes!
5. **Zero Script/Runtime Errors:**
   - Every change must boot cleanly via `--headless --import --quit` and pass `res://tests/test_runner.tscn` with **0 failed assertions** and **0 script errors**.

---

## 7. Testing, Visual QA & Release Workflow

### 1. Run the Automated Headless Test Suite
```bash
make test
# or directly:
godot --headless --path . res://tests/test_runner.tscn
```
*(In sandboxed Linux environments where `HOME` is read-only, prefix with `HOME=/tmp/godot_home XDG_DATA_HOME=/tmp/godot_home/.local/share XDG_CONFIG_HOME=/tmp/godot_home/.config`.)*

### 2. One-Command Sideloadable Android APK (`make apk`)
```bash
make apk            # Auto-bootstraps Godot 4.3, export templates, Android build-tools & debug keystore -> builds/android/Mulingo.apk
adb install -r builds/android/Mulingo.apk
make apk-release    # Release APK (uses KEYSTORE / KEYSTORE_USER / KEYSTORE_PASS env vars when provided)
make linux          # Native Linux x86_64 binary -> builds/linux/Mulingo.x86_64
```
- The build toolchain caches cleanly outside the repo at `~/.cache/mulingo-toolchain`; `builds/` is gitignored.
- If a gitignored `secrets.json` exists in the repo root, `make apk` and `make linux` automatically bundle it into `res://secrets.json` (never logging values).
- **Native Android Google Sign-In (`android/mulingo_auth/`):** On Android, `make apk` uses Godot 4.3 Gradle Build (`gradle_build/use_gradle_build=true`, with `android/build/` auto-unpacked and gitignored) to bundle the pure-Java `MulingoAndroidAuth` Godot v2 plugin (`androidx.credentials` + `googleid`). It launches Android's native Google Account bottom-sheet directly over Mulingo (zero browser redirect / zero `localhost` callback) and hands the Google ID token to `CloudSync.sign_in_with_google_id_token()` for Firebase Auth REST exchange (`accounts:signInWithIdp`). Web Client ID is auto-extracted from gitignored `google-services.json` (or `FIREBASE_GOOGLE_WEB_CLIENT_ID` in `.env`).

### 3. Capture & Visually Inspect Multi-Device Screenshots (Linux Software GL)
When making UI changes, run the automated screenshot & layout audit scene (`tools/capture_screenshots.tscn`) under `xvfb-run` + Mesa software rendering across **Tablet (`1280×800`)**, **Desktop (`1440×900`)**, and **Mobile (`412×915`)**, then **open and visually inspect rendered PNGs** for overlapping text, clipped widgets, horizontal overflow, missing font glyphs, or theme mismatches:
```bash
LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1600x1000x24" \
  godot --rendering-driver opengl3 --path . --resolution 1280x800 \
  res://tools/capture_screenshots.tscn -- --out=/tmp/mulingo_tablet --profile=tablet
```
*(Note: Omit `--audio-driver Dummy` in Godot 4.3 Linux Xvfb captures because `MidiInputEngine` invokes `OS.open_midi_inputs()`; `capture_screenshots.gd` mutes audio cleanly via `AudioEngine.set_muted(true)`.)*
- **Clean up before committing:** Always delete temporary capture artifacts AND any auto-generated `docs/screenshots/*.import` files before `git add`.
- **Keep `README.md` & `AGENTS.md` current:** Whenever you add features, change UI layouts, or grow the test suite, refresh affected screenshots in `docs/screenshots/` and update `AGENTS.md` and `README.md` (feature list, file tree, and test assertion count).

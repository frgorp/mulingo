import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/fingering_guide.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../instruments/instrument_registry.dart';
import '../screens/screen_helpers.dart';
import '../services/audio_engine.dart';
import '../state/app_state.dart';
import 'fingering_guide_strip.dart';
import 'mascot_widget.dart';
import 'nav_icon_widget.dart';
import 'staff_widget.dart';

/// Warm storybook Teach-First micro-card.
///
/// Introduces a concept visually (mini [StaffWidget] — or, for Singing, a rose
/// vocal note-journey strip with NO staff) and aurally (`Hear Example` + tactile
/// clickable note pills) before the learner performs the exercise.
///
/// Every note pill is a button: tapping it sounds that exact pitch in the
/// lesson's timbre via [AudioEngine.playNote] and glows warmly for
/// [noteFlashDuration] (the matching staff notehead highlights too).
///
/// Recognised `teachCard` keys: `title`, `body`, `concept` / `badge`,
/// `bullets` / `takeaways`, `midis` / `demo_notes`, `clef`, `key_signature`,
/// `time_signature`, `rhythm_symbol`, `timbre`.
class LessonTeachCard extends StatefulWidget {
  const LessonTeachCard({
    super.key,
    required this.teachCard,
    this.exercise = const <String, dynamic>{},
    this.instrumentId,
    this.colorStaff = true,
    this.showMascot = true,
    this.wrapInCard = true,
    this.initialShowFingering = true,
    this.showFingeringToggle = false,
    this.onContinue,
  });

  final Map<String, dynamic> teachCard;
  final Map<String, dynamic> exercise;

  /// Instrument used for the 3-tier notation policy (defaults to the active one).
  final String? instrumentId;
  final bool colorStaff;
  final bool showMascot;
  final bool wrapInCard;

  /// Whether per-note fingering / key-position cues start visible (Units 1–2
  /// pass `true`; Units 3+ pass `false` with [showFingeringToggle] enabled).
  final bool initialShowFingering;

  /// When true on non-Voice pitched cards, shows a header toggle pill
  /// (`Key('teach_fingering_toggle_btn')`) to show/hide fingering cues.
  final bool showFingeringToggle;
  final VoidCallback? onContinue;

  static const Duration noteFlashDuration = Duration(milliseconds: 380);
  static const String continueLabel = "GOT IT — LET'S PLAY →";

  /// Flat spelling (`Db4`, `Bb3`...) for black keys when the key prefers flats.
  static String flatSpelling(int midi, String fallback) {
    const flatNames = {1: 'Db', 3: 'Eb', 6: 'Gb', 8: 'Ab', 10: 'Bb'};
    final pc = ((midi % 12) + 12) % 12;
    final name = flatNames[pc];
    if (name == null) return fallback;
    return '$name${(midi / 12).floor() - 1}';
  }

  /// Dual enharmonic pill label (`C#/Db`, `Eb/D#`, `F#/Gb`, `G#/Ab`, `Bb/A#`)
  /// for black keys, or standard full note name for white keys.
  static String enharmonicPillLabel(int midi, {bool preferFlats = false, bool includeOctave = false}) {
    final pc = MusicTheory.posMod(midi, 12);
    final oct = (midi / 12.0).floor() - 1;
    final String? pair = switch (pc) {
      1 => preferFlats ? 'Db/C#' : 'C#/Db',
      3 => 'Eb/D#',
      6 => preferFlats ? 'Gb/F#' : 'F#/Gb',
      8 => preferFlats ? 'Ab/G#' : 'G#/Ab',
      10 => 'Bb/A#',
      _ => null,
    };
    if (pair == null) return MusicTheory.midiToFullName(midi);
    return includeOctave ? '$pair$oct' : pair;
  }

  /// True when the card must render the vocal pitch strip instead of a staff.
  static bool isVoiceOnlyCard(
    Map<String, dynamic> tc,
    Map<String, dynamic> ex,
    String instrumentId,
  ) {
    final rhythm = '${tc['rhythm_symbol'] ?? ''}';
    if (rhythm.isNotEmpty) return false;
    final timbre = '${tc['timbre'] ?? ex['timbre'] ?? ''}';
    return instrumentId == MusicTheory.instrumentVoice ||
        timbre == 'voice' ||
        '${ex['type'] ?? ''}'.startsWith('mic_') ||
        MusicTheory.getNotationMode(instrumentId) ==
            MusicTheory.notationPitchBarOnly;
  }

  @override
  State<LessonTeachCard> createState() => LessonTeachCardState();
}

class _NotePillData {
  _NotePillData(this.midi, this.label, this.staffIndex);
  final int midi;
  final String label;
  final int staffIndex;
  NoteFingeringSpec? spec;
  bool lit = false;
  int serial = 0;
}

class LessonTeachCardState extends State<LessonTeachCard> {
  final List<_NotePillData> _pills = [];
  final List<Timer> _timers = [];
  int _staffHighlight = -1;
  int _selectedPillIndex = -1;
  late bool _showFingering;
  bool _isPreparingAudio = false;
  int _audioPrepToken = 0;
  double? _audioLoadProgress;
  String _audioLoadDetail = '';

  late String _instrumentId;
  late String _timbre;
  late List<int> _midis;
  late bool _voiceOnly;
  late bool _preferFlats;
  Color _accent = UITheme.blue;
  Color _accentShadow = UITheme.blueShadow;

  /// Note pill MIDIs in display order (tests / screens).
  List<int> get notePillMidis => [for (final p in _pills) p.midi];
  bool get isVoiceOnly => _voiceOnly;
  bool get showFingering => _showFingering;
  bool get isPreparingAudio => _isPreparingAudio;
  int get staffHighlightIndex => _staffHighlight;
  bool isNotePillLit(int index) =>
      index >= 0 && index < _pills.length && _pills[index].lit;

  @override
  void initState() {
    super.initState();
    _showFingering = widget.initialShowFingering;
    _configure();
  }

  @override
  void didUpdateWidget(covariant LessonTeachCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.teachCard != widget.teachCard ||
        oldWidget.exercise != widget.exercise ||
        oldWidget.instrumentId != widget.instrumentId ||
        oldWidget.initialShowFingering != widget.initialShowFingering) {
      _cancelTimers();
      _cancelAudioPrep(notify: false);
      AudioEngine.instance.stopTrack();
      _showFingering = widget.initialShowFingering;
      _configure();
    }
  }

  @override
  void dispose() {
    _audioPrepToken++;
    _cancelTimers();
    AudioEngine.instance.stopTrack();
    super.dispose();
  }

  void _cancelAudioPrep({bool notify = true}) {
    _audioPrepToken++;
    final wasPreparing = _isPreparingAudio;
    _isPreparingAudio = false;
    _audioLoadProgress = null;
    _audioLoadDetail = '';
    if (wasPreparing) AudioEngine.instance.stopTrack();
    if (notify && wasPreparing && mounted) {
      setState(() {});
    }
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _configure() {
    final tc = widget.teachCard;
    final ex = widget.exercise;
    _instrumentId = widget.instrumentId ?? AppState.instance.activeInstrument;
    final instTimbre =
        '${MusicTheory.instruments[_instrumentId]?['timbre'] ?? 'piano'}';
    _timbre = '${tc['timbre'] ?? ex['timbre'] ?? instTimbre}';
    final rawMidis = tc['midis'] ?? tc['demo_notes'] ?? const [];
    _midis = [
      if (rawMidis is List)
        for (final m in rawMidis)
          if (m is num) m.toInt(),
    ];
    final keySig = '${tc['key_signature'] ?? 'C'}';
    _preferFlats =
        MusicTheory.keySignatures[keySig]?['prefer_flats'] == true;
    _voiceOnly = LessonTeachCard.isVoiceOnlyCard(tc, ex, _instrumentId);
    if (_voiceOnly && _timbre != 'voice' && _instrumentId == MusicTheory.instrumentVoice) {
      _timbre = 'voice';
    }
    if (AudioEngine.instance.isAvailable && _timbre.isNotEmpty) {
      unawaited(AudioEngine.instance.preparePlayback(timbres: [_timbre]));
    }
    final rhythm = '${tc['rhythm_symbol'] ?? ''}';
    final rawTonic = ex['tonic_midi'] ?? tc['tonic_midi'];
    final int? tonicMidi = rawTonic is num ? rawTonic.toInt() : null;

    _pills.clear();
    _staffHighlight = -1;
    _selectedPillIndex = -1;
    if (_voiceOnly) {
      _accent = UITheme.rose;
      _accentShadow = UITheme.roseShadow;
      for (int i = 0; i < _midis.length; i++) {
        final m = _midis[i];
        if (m <= 0) continue;
        final solf = tonicMidi != null
            ? MusicTheory.midiToMovableSolfege(m, tonicMidi)
            : MusicTheory.midiToSolfege(m);
        final noteLbl = _preferFlats
            ? LessonTeachCard.flatSpelling(m, MusicTheory.midiToFullName(m))
            : MusicTheory.midiToFullName(m);
        _pills.add(_NotePillData(
          m,
          '$solf · $noteLbl',
          -1,
        ));
      }
    } else {
      final mod = InstrumentRegistry.getModuleByTimbre(_timbre) ??
          InstrumentRegistry.getModuleOrNull(_instrumentId);
      _accent = mod?.color ?? UITheme.blue;
      _accentShadow = mod != null ? UITheme.darken(mod.color, 0.25) : UITheme.blueShadow;
      if (rhythm.isEmpty) {
        final seen = <int>{};
        final blackPcCounts = <int, int>{};
        for (final m in _midis) {
          if (m > 0 && MusicTheory.isBlackKey(m) && !seen.contains(m)) {
            final pc = MusicTheory.posMod(m, 12);
            blackPcCounts[pc] = (blackPcCounts[pc] ?? 0) + 1;
            seen.add(m);
          }
        }
        seen.clear();
        for (int i = 0; i < _midis.length; i++) {
          final m = _midis[i];
          if (m <= 0 || seen.contains(m)) continue;
          seen.add(m);
          final String label;
          if (MusicTheory.isBlackKey(m)) {
            final multiOct = (blackPcCounts[MusicTheory.posMod(m, 12)] ?? 0) > 1;
            label = LessonTeachCard.enharmonicPillLabel(
              m,
              preferFlats: _preferFlats,
              includeOctave: multiOct,
            );
          } else {
            label = MusicTheory.midiToFullName(m);
          }
          _pills.add(_NotePillData(m, label, i));
        }
        if (_pills.isNotEmpty) {
          final specs = FingeringGuide.resolveSequence(
            [for (final p in _pills) p.midi],
            _instrumentId,
            preferFlats: _preferFlats,
          );
          for (var i = 0; i < _pills.length && i < specs.length; i++) {
            _pills[i].spec = specs[i];
          }
        }
      }
    }
  }

  AudioTrackSpec _buildExampleTrackSpec() {
    const stepSec = 0.46;
    const noteDuration = 0.42;
    final events = <AudioTrackEvent>[];
    var endSec = 0.95;
    if (_midis.isNotEmpty) {
      endSec = 0.5;
      for (var i = 0; i < _midis.length; i++) {
        final m = _midis[i];
        if (m >= 21 && m <= 108) {
          final start = i * stepSec;
          events.add(AudioTrackEvent(
            startSec: start,
            durationSec: noteDuration,
            midi: m,
            timbre: _timbre,
            volume: 0.85,
          ));
          endSec = math.max(endSec, start + noteDuration + 0.15);
        }
      }
    }
    if (events.isEmpty) {
      events.add(AudioTrackEvent(
        startSec: 0.0,
        durationSec: 0.8,
        midi: 60,
        timbre: _timbre,
        volume: 0.85,
      ));
      endSec = 0.95;
    }
    return AudioTrackSpec(
      events: events,
      durationSec: endSec,
      mixVolumes: AudioEngine.instance.mixLevels,
    );
  }

  /// Plays the whole demo phrase (or a C4 reference when no notes are given),
  /// pre-rendering and caching the full example track first if needed.
  void playExample() {
    final engine = AudioEngine.instance;
    final spec = _buildExampleTrackSpec();
    if (engine.isTrackPrepared(spec)) {
      _cancelAudioPrep(notify: false);
      engine.stopAll(notify: false);
      unawaited(engine.playPreparedTrack(spec));
      return;
    }
    final token = ++_audioPrepToken;
    engine.stopTrack();
    setState(() {
      _isPreparingAudio = true;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
    });
    unawaited(_prepareAndPlayExample(spec, token));
  }

  Future<void> _prepareAndPlayExample(AudioTrackSpec spec, int token) async {
    final engine = AudioEngine.instance;
    final ok = await engine.prepareTrack(
      spec,
      interactiveTimbres: [_timbre],
      onProgress: (p, stage) {
        if (!mounted || token != _audioPrepToken) return;
        safeSetState(this, () {
          _audioLoadProgress = p;
          _audioLoadDetail = stage;
        });
      },
      isCancelled: () => !mounted || token != _audioPrepToken,
    );
    if (!mounted || token != _audioPrepToken) return;
    setState(() {
      _isPreparingAudio = false;
      _audioLoadProgress = null;
      _audioLoadDetail = '';
    });
    if (!ok) return;
    engine.stopAll(notify: false);
    unawaited(engine.playPreparedTrack(spec));
  }

  /// Sounds the tapped note pill with a brief warm highlight. Returns the MIDI
  /// note played (or -1 for an invalid index).
  int pressNotePill(int index) {
    if (index < 0 || index >= _pills.length) return -1;
    final pill = _pills[index];
    AudioEngine.instance
        .playNote(pill.midi, duration: 0.9, timbre: _timbre, volume: 0.88);
    pill.serial++;
    final serial = pill.serial;
    setState(() {
      pill.lit = true;
      _selectedPillIndex = index;
      if (pill.staffIndex >= 0) _staffHighlight = pill.staffIndex;
    });
    _timers.add(Timer(LessonTeachCard.noteFlashDuration, () {
      if (!mounted || pill.serial != serial) return;
      setState(() {
        pill.lit = false;
        if (_staffHighlight == pill.staffIndex) _staffHighlight = -1;
      });
    }));
    return pill.midi;
  }

  void _onStaffNoteTapped(int index, int midi) {
    final pIdx = _pills.indexWhere((p) => p.midi == midi);
    if (pIdx >= 0) {
      pressNotePill(pIdx);
    } else {
      AudioEngine.instance
          .playNote(midi, duration: 0.9, timbre: _timbre, volume: 0.88);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth.isFinite
          ? constraints.maxWidth
          : MediaQuery.sizeOf(context).width;
      final smallMob = w < UITheme.breakpointSmallPhone;
      final isMob = w < UITheme.breakpointMobile;
      final content = _buildContent(smallMob, isMob);
      if (!widget.wrapInCard) return content;
      return StorybookCard(
        radius: smallMob ? 18 : 22,
        padding: EdgeInsets.symmetric(
          horizontal: smallMob ? 12 : 22,
          vertical: smallMob ? 10 : 18,
        ),
        child: content,
      );
    });
  }

  Widget _buildContent(bool smallMob, bool isMob) {
    final tc = widget.teachCard;
    final title = '${tc['title'] ?? 'Quick Lesson'}';
    final body = '${tc['body'] ?? ''}';
    final keySig = '${tc['key_signature'] ?? 'C'}';
    final timeSig = '${tc['time_signature'] ?? ''}';
    final concept = '${tc['concept'] ?? tc['badge'] ?? ''}'.trim();
    final rawBullets = tc['bullets'] ?? tc['takeaways'] ?? const [];
    final bullets = [
      if (rawBullets is List)
        for (final b in rawBullets)
          if ('$b'.trim().isNotEmpty) '$b'.trim(),
    ];
    final gap = smallMob ? 6.0 : 12.0;
    final canShowFingering = !_voiceOnly && _pills.isNotEmpty;
    final showGuidesNow = _showFingering && canShowFingering;

    final pills = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const StorybookPill(
          text: 'LEARN FIRST',
          backgroundColor: UITheme.skyTint,
          textColor: UITheme.blueShadow,
        ),
        if (concept.isNotEmpty)
          StorybookPill(
            text: concept.toUpperCase(),
            backgroundColor: UITheme.tintSurface(_accent, 0.84),
            textColor: _accentShadow,
          ),
        if (keySig != 'C' && MusicTheory.keySignatures.containsKey(keySig))
          StorybookPill(
            text: 'Key: ${MusicTheory.keySignatures[keySig]!['label']}',
            backgroundColor: UITheme.goldTint,
            textColor: UITheme.orangeShadow,
          ),
        if (timeSig.isNotEmpty)
          StorybookPill(
            text: '$timeSig Time',
            backgroundColor: UITheme.bgSubtle,
            textColor: UITheme.textMuted,
          ),
        if (widget.showFingeringToggle && canShowFingering)
          _buildFingeringTogglePill(smallMob),
      ],
    );

    final heading = Text(
      title,
      style: UITheme.displayStyle(size: smallMob ? 19 : (isMob ? 21 : 23)),
    );

    final children = <Widget>[];
    if (widget.showMascot) {
      children.add(Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          MascotWidget(
            mood: 'idle',
            size: smallMob ? 56 : 66,
            tappable: false,
          ),
          SizedBox(width: smallMob ? 10 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [pills, const SizedBox(height: 8), heading],
            ),
          ),
        ],
      ));
    } else {
      children
        ..add(pills)
        ..add(SizedBox(height: gap))
        ..add(heading);
    }

    if (body.isNotEmpty) {
      children
        ..add(SizedBox(height: gap))
        ..add(Text(
          body,
          style: UITheme.bodyStyle(
            size: smallMob ? 14.5 : 16,
            color: UITheme.textMuted,
            height: smallMob ? 1.28 : 1.35,
          ),
        ));
    }

    if (bullets.isNotEmpty) {
      children.add(SizedBox(height: gap));
      for (final b in bullets) {
        children.add(Padding(
          padding: EdgeInsets.only(bottom: smallMob ? 3 : 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 6, right: 9),
                decoration: BoxDecoration(color: _accent, shape: BoxShape.circle),
              ),
              Expanded(
                child: Text(b, style: UITheme.bodyStyle(size: smallMob ? 14 : 15, height: 1.3)),
              ),
            ],
          ),
        ));
      }
    }

    children.add(SizedBox(height: gap));
    if (_voiceOnly) {
      children.add(_buildVocalStrip(smallMob));
    } else {
      children.add(_buildStaff(smallMob, isMob, showGuidesNow: showGuidesNow));
      if (_pills.isNotEmpty) {
        children
          ..add(SizedBox(height: smallMob ? 6 : 10))
          ..add(_buildInstrumentPills(smallMob, showGuidesNow: showGuidesNow));
        if (showGuidesNow) {
          children
            ..add(SizedBox(height: smallMob ? 6 : 8))
            ..add(FingeringGuideStrip(
              midis: notePillMidis,
              activeIndex: _selectedPillIndex,
              instrumentId: _instrumentId,
              preferFlats: _preferFlats,
              compact: true,
              showNoteNames: false,
              accentColor: _accent,
            ));
        }
      }
    }

    if (_isPreparingAudio) {
      children
        ..add(SizedBox(height: smallMob ? 6 : 8))
        ..add(Center(
          child: audioLoadingBanner(
            label: 'Caching example…',
            progress: _audioLoadProgress,
            detail: _audioLoadDetail,
            onCancel: _cancelAudioPrep,
            compact: true,
          ),
        ));
    }

    children
      ..add(SizedBox(height: smallMob ? 8 : gap + 2))
      ..add(_buildActions(smallMob));

    return Column(
      key: const Key('teach_card_root'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  Widget _buildVocalStrip(bool smallMob) {
    final pillWidgets = <Widget>[];
    for (int i = 0; i < _pills.length; i++) {
      pillWidgets.add(_notePill(i, smallMob: smallMob));
      if (i < _pills.length - 1) {
        pillWidgets.add(SizedBox(
          height: smallMob ? 38 : 44,
          child: Center(
            widthFactor: 1,
            child: Text('→',
                style: UITheme.bodyBoldStyle(size: 15, color: UITheme.roseShadow)),
          ),
        ));
      }
    }
    return Container(
      key: const Key('teach_vocal_strip'),
      padding: EdgeInsets.symmetric(horizontal: smallMob ? 8 : 12, vertical: smallMob ? 7 : 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF9EEF2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Color.lerp(UITheme.rose, UITheme.borderHairline, 0.45)!,
          width: 1.2,
        ),
      ),
      child: pillWidgets.isEmpty
          ? Text(
              'Relax your shoulders, take a low gentle belly breath, and let your voice glide smoothly!',
              textAlign: TextAlign.center,
              style: UITheme.bodyStyle(size: smallMob ? 14 : 15, color: UITheme.roseShadow),
            )
          : Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: pillWidgets,
            ),
    );
  }

  Widget _buildFingeringTogglePill(bool smallMob) {
    final active = _showFingering;
    final label = FingeringGuide.toggleLabelFor(
      _instrumentId,
      showing: active,
      compact: smallMob,
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('teach_fingering_toggle_btn'),
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _showFingering = !_showFingering),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: smallMob ? 9 : 11,
            vertical: smallMob ? 4 : 5,
          ),
          decoration: BoxDecoration(
            color: active ? UITheme.tintSurface(_accent, 0.82) : UITheme.bgCard,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? _accent : UITheme.borderSoft,
              width: active ? 1.4 : 1.1,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: UITheme.displayStyle(
              size: smallMob ? 11.5 : 12.5,
              color: active ? _accentShadow : UITheme.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStaff(bool smallMob, bool isMob, {bool showGuidesNow = false}) {
    final tc = widget.teachCard;
    final clef = '${tc['clef'] ?? 'treble'}';
    final rhythm = '${tc['rhythm_symbol'] ?? ''}';
    final h = clef == 'grand'
        ? (smallMob ? (showGuidesNow ? 148.0 : 158.0) : 178.0)
        : (smallMob ? (showGuidesNow ? 104.0 : 120.0) : (isMob ? 146.0 : 166.0));
    final staffOffset = InstrumentRegistry.getModuleOrNull(_instrumentId)?.writtenStaffMidiOffset ??
        (_instrumentId == MusicTheory.instrumentGuitar ? 12 : 0);
    return Container(
      key: const Key('teach_staff'),
      decoration: BoxDecoration(
        color: StaffEngraving.paper,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: UITheme.borderSoft, width: 1.5),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: StaffWidget(
        midis: _midis,
        clef: clef,
        keySignature: '${tc['key_signature'] ?? 'C'}',
        timeSignature: '${tc['time_signature'] ?? ''}',
        preferFlats: _preferFlats,
        colorNotes: widget.colorStaff,
        showNoteNames: showGuidesNow && rhythm.isEmpty,
        rhythmSymbol: rhythm,
        highlightIndex: _staffHighlight,
        displayOctaveShift: staffOffset,
        tappable: _pills.isNotEmpty,
        onNoteTapped: _onStaffNoteTapped,
        height: h,
      ),
    );
  }

  Widget _buildInstrumentPills(bool smallMob, {bool showGuidesNow = false}) {
    return Wrap(
      key: const Key('teach_note_pills'),
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: smallMob ? 5 : 8,
      runSpacing: 6,
      children: [
        if (smallMob)
          Tooltip(
            message: 'Tap a note to hear it',
            child: SizedBox(
              width: 20,
              height: 38,
              child: Center(
                widthFactor: 1,
                child: NavIconWidget('sound_on', size: 17, color: _accentShadow),
              ),
            ),
          )
        else
          SizedBox(
            height: 44,
            child: Center(
              widthFactor: 1,
              child: Text('Tap to hear:',
                  style: UITheme.bodyStyle(size: 14, color: UITheme.textMuted)),
            ),
          ),
        for (int i = 0; i < _pills.length; i++)
          _notePill(i, smallMob: smallMob, showFingeringBadge: showGuidesNow),
      ],
    );
  }

  Widget _notePill(int i, {bool smallMob = false, bool showFingeringBadge = false}) {
    final p = _pills[i];
    final lit = p.lit;
    final spec = showFingeringBadge ? p.spec : null;
    final hasSub = spec != null && !_voiceOnly;
    final radius = hasSub ? 14.0 : 999.0;

    Widget? subBadge;
    if (spec != null && !_voiceOnly) {
      if (spec.diziHoles != null) {
        subBadge = DiziHolesMiniWidget(
          holes: spec.diziHoles!,
          overblow: spec.diziOverblow,
          height: smallMob ? 11.0 : 12.5,
          inkColor: lit ? Colors.white : UITheme.textDark,
          paperColor: lit ? _accent : UITheme.bgCard,
          overblowColor: lit ? UITheme.yellow : UITheme.red,
        );
      } else if (spec.trumpetValves != null) {
        subBadge = TrumpetValvesMiniWidget(
          pressedValves: spec.trumpetValves!,
          height: smallMob ? 13.0 : 14.5,
          inverted: lit,
        );
      } else if (spec.shortBadge.isNotEmpty) {
        subBadge = Text(
          spec.shortBadge,
          maxLines: 1,
          style: UITheme.bodyBoldStyle(
            size: smallMob ? 9.5 : 10.5,
            color: lit ? Colors.white.withValues(alpha: 0.92) : UITheme.textMuted,
          ),
        );
      }
    }

    return Tooltip(
      message: spec != null
          ? 'Tap to hear ${MusicTheory.midiToFullName(p.midi)} — ${spec.detail}'
          : 'Tap to hear ${MusicTheory.midiToFullName(p.midi)}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('teach_note_pill_$i'),
          borderRadius: BorderRadius.circular(radius),
          onTap: () => pressNotePill(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            constraints: BoxConstraints(
              minWidth: smallMob ? 44 : 48,
              minHeight: smallMob ? 38 : 44,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: smallMob ? (hasSub ? 7 : 10) : 12,
              vertical: smallMob ? (hasSub ? 4 : 6) : (hasSub ? 5 : 8),
            ),
            decoration: BoxDecoration(
              color: lit ? _accent : UITheme.bgSurface,
              borderRadius: BorderRadius.circular(radius),
              border: Border(
                top: BorderSide(color: lit ? _accentShadow : _accentShadow.withValues(alpha: 0.28), width: 1.1),
                left: BorderSide(color: lit ? _accentShadow : _accentShadow.withValues(alpha: 0.28), width: 1.1),
                right: BorderSide(color: lit ? _accentShadow : _accentShadow.withValues(alpha: 0.28), width: 1.1),
                bottom: BorderSide(
                    color: lit ? _accentShadow : _accentShadow.withValues(alpha: 0.28),
                    width: lit ? 3 : 1.1),
              ),
              boxShadow: lit
                  ? [BoxShadow(color: _accent.withValues(alpha: 0.35), blurRadius: 10)]
                  : null,
            ),
            child: Center(
              widthFactor: 1,
              child: subBadge == null
                  ? Text(
                      p.label,
                      maxLines: 1,
                      style: UITheme.displayStyle(
                        size: smallMob ? 14 : 15,
                        color: lit ? Colors.white : _accentShadow,
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          p.label,
                          maxLines: 1,
                          style: UITheme.displayStyle(
                            size: smallMob ? 13 : 14.5,
                            color: lit ? Colors.white : _accentShadow,
                          ),
                        ),
                        const SizedBox(height: 1.5),
                        subBadge,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActions(bool smallMob) {
    final hear = StorybookSoftButton(
      key: const Key('teach_hear_btn'),
      label: _isPreparingAudio ? 'Loading…' : 'Hear Example',
      onPressed: _isPreparingAudio ? null : playExample,
      tintBg: _isPreparingAudio ? UITheme.goldTint : UITheme.skyTint,
      textColor: _isPreparingAudio ? UITheme.orangeShadow : UITheme.blueShadow,
      fontSize: smallMob ? 15 : 16,
      height: smallMob ? 44 : 50,
      expand: smallMob,
      leading: NavIconWidget(
        'sound_on',
        size: 18,
        color: _isPreparingAudio ? UITheme.orangeShadow : UITheme.blueShadow,
      ),
    );
    final go = StorybookButton(
      key: const Key('teach_continue_btn'),
      label: LessonTeachCard.continueLabel,
      onPressed: widget.onContinue == null
          ? null
          : () {
              _cancelAudioPrep(notify: false);
              AudioEngine.instance.stopTrack();
              widget.onContinue!.call();
            },
      fillColor: UITheme.green,
      shadowColor: UITheme.greenShadow,
      fontSize: smallMob ? 16 : 17,
      height: smallMob ? 50 : 54,
      expand: smallMob,
    );
    if (smallMob) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [hear, const SizedBox(height: 8), go],
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 176), child: hear),
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 264), child: go),
      ],
    );
  }
}

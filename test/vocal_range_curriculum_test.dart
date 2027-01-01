import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mulingo/core/bootstrap.dart';
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/core/ui_theme.dart';
import 'package:mulingo/data/curriculum.dart';
import 'package:mulingo/data/exercise_generator.dart';
import 'package:mulingo/dsp/vocal_coach_analyzer.dart';
import 'package:mulingo/instruments/instrument_module.dart';
import 'package:mulingo/instruments/instrument_registry.dart';
import 'package:mulingo/screens/duet_screen.dart';
import 'package:mulingo/screens/karaoke_screen.dart';
import 'package:mulingo/screens/pop_stage_screen.dart';
import 'package:mulingo/screens/sight_reading_sprint_screen.dart';
import 'package:mulingo/screens/songbook_screen.dart';
import 'package:mulingo/services/cloud_sync.dart';
import 'package:mulingo/state/app_state.dart';
import 'package:mulingo/widgets/piano_widget.dart';
import 'package:mulingo/widgets/pitch_meter_widget.dart';
import 'package:mulingo/widgets/vocal_pitch_lane_widget.dart';

const Size kTablet = Size(1280, 800);

Future<void> _pumpScreen(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = kTablet;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: UITheme.buildThemeData(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: UITheme.bgMain,
        body: Padding(padding: const EdgeInsets.all(8), child: child),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
}

/// Extracts all sung / voice-range MIDI notes from an exercise map.
/// Excludes cultural-instrument listening sample melodies (non-voice timbre).
List<int> _extractVocalExerciseMidis(Map<String, dynamic> ex) {
  final out = <int>[];
  final type = '${ex['type'] ?? ''}';
  final timbre = '${ex['timbre'] ?? ''}';

  void addInt(dynamic v) {
    if (v is num && v.toInt() > 0) out.add(v.toInt());
  }

  void addList(dynamic raw) {
    if (raw is List) {
      for (final item in raw) {
        addInt(item);
      }
    }
  }

  addInt(ex['target_midi']);
  addList(ex['target_midis']);
  addInt(ex['start_midi']);
  addInt(ex['peak_midi']);
  addInt(ex['end_midi']);

  // Vocal ear drills / echo play / voice-timbre audio melodies must stay in-range.
  if (type == 'echo_play' || timbre == 'voice') {
    addList(ex['audio_melody']);
    addInt(ex['audio_note']);
  }

  // Teach card preview melodies for voice lessons should stay comfortable too.
  final tc = ex['teach_card'];
  if (tc is Map && '${tc['timbre'] ?? ''}' == 'voice') {
    addList(tc['midis']);
  }
  return out;
}

void main() {
  setUpAll(() async {
    await MulingoBootstrap.initialize(testMode: true);
  });

  setUp(() {
    final app = AppState.instance;
    app.data = {
      'version': AppState.saveVersion,
      'active_profile_id': '',
      'profiles': <Map<String, dynamic>>[],
    };
    app.loadStateSync();
    app.setActiveInstrument(MusicTheory.instrumentVoice);
  });

  group('MusicTheory.classifyVocalRange & vocal helpers', () {
    test('classifies all 6 voice types plus narrow beginner accurately', () {
      final cases = <({String name, int lo, int hi, String expectedType})>[
        (name: 'Bass', lo: 40, hi: 64, expectedType: 'bass'),
        (name: 'Baritone', lo: 43, hi: 64, expectedType: 'baritone'),
        (name: 'Tenor', lo: 48, hi: 69, expectedType: 'tenor'),
        (name: 'Alto', lo: 53, hi: 77, expectedType: 'alto'),
        (name: 'Mezzo', lo: 57, hi: 81, expectedType: 'mezzo'),
        (name: 'Soprano', lo: 60, hi: 84, expectedType: 'soprano'),
      ];

      for (final c in cases) {
        final info = MusicTheory.classifyVocalRange(c.lo, c.hi);
        expect(info['voice_type'], c.expectedType, reason: '${c.name} (${c.lo}..${c.hi})');
        expect(info['low'], c.lo);
        expect(info['high'], c.hi);
        expect(info['semitone_span'], c.hi - c.lo);
        expect(info['octave_span'], closeTo((c.hi - c.lo) / 12.0, 0.001));
        final home = info['comfortable_home'] as int;
        expect(home, inInclusiveRange(c.lo, c.hi));
        expect(MusicTheory.isBlackKey(home), isFalse, reason: '${c.name} home $home should snap to white key');
        final bLo = info['bridge_low'] as int;
        final bHi = info['bridge_high'] as int;
        expect(bLo, inInclusiveRange(c.lo, c.hi));
        expect(bHi, inInclusiveRange(bLo, c.hi));
        expect(MusicTheory.formatVocalRangeSummary(info, compact: true),
            contains('${info['voice_type_label']} · ${MusicTheory.midiToFullName(c.lo)}–${MusicTheory.midiToFullName(c.hi)}'));
      }

      // Narrow 8-semitone beginner (C4..G#4 = 60..68)
      final narrow = MusicTheory.classifyVocalRange(60, 68);
      expect(narrow['low'], 60);
      expect(narrow['high'], 68);
      expect(narrow['semitone_span'], 8);
      expect(narrow['comfortable_home'] as int, inInclusiveRange(60, 68));
      expect(narrow['bridge_low'] as int, inInclusiveRange(60, 68));
      expect(narrow['bridge_high'] as int, inInclusiveRange(narrow['bridge_low'] as int, 68));
      expect(MusicTheory.vocalVoiceTypes.containsKey(narrow['voice_type']), isTrue);

      // resolveVocalExerciseRoot respects upward span & snaps to white key
      final rootBaritone = MusicTheory.resolveVocalExerciseRoot(43, 64, comfortableHome: 50, requiredUpwardSpan: 12);
      expect(rootBaritone, inInclusiveRange(43, 52));
      expect(MusicTheory.isBlackKey(rootBaritone), isFalse);
      final rootNarrow = MusicTheory.resolveVocalExerciseRoot(60, 68, comfortableHome: 64, requiredUpwardSpan: 12);
      expect(rootNarrow, 60);
    });
  });

  group('AppState vocal range persistence & CloudSync conflict resolution', () {
    test('persists, reloads, clears vocal range and adapts voice weak-notes profile', () {
      final app = AppState.instance;
      expect(app.getPersonalVocalRange()['calibrated'], isFalse);

      app.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone', updatedAt: 1700000100);
      final pr = app.getPersonalVocalRange();
      expect(pr['calibrated'], isTrue);
      expect(pr['low'], 43);
      expect(pr['high'], 64);
      expect(pr['comfortable_home'], 50);
      expect(pr['voice_type'], 'baritone');
      expect(pr['voice_type_label'], 'Baritone');
      expect(pr['updated_at'], 1700000100);

      // Re-run profile migration to verify JSON field persistence.
      app.migrateProfiles();
      final afterMigrate = app.getPersonalVocalRange();
      expect(afterMigrate['low'], 43);
      expect(afterMigrate['high'], 64);
      expect(afterMigrate['comfortable_home'], 50);
      expect(afterMigrate['voice_type'], 'baritone');

      // Bass/Baritone notes below G3 (55) must be tracked in getWeakNotes('voice')!
      app.setPersonalVocalRange(40, 64, comfortableHome: 48, voiceType: 'bass');
      app.recordNoteAttempt(43, false, instrumentId: MusicTheory.instrumentVoice);
      app.recordNoteAttempt(45, false, instrumentId: MusicTheory.instrumentVoice);
      final weak = app.getWeakNotes(MusicTheory.instrumentVoice, limit: 6);
      expect(weak, contains(43));
      expect(weak, contains(45));

      app.clearPersonalVocalRange();
      expect(app.getPersonalVocalRange()['calibrated'], isFalse);
    });

    test('CloudSync.mergeSaveData resolves vocal range conflicts by updated_at timestamp', () {
      final baseProfile = <String, dynamic>{
        'id': 'p1',
        'name': 'Alex',
        'avatar': 'pip',
        'instrument': 'voice',
        'xp': 100,
        'gems': 50,
        'vocal_range': 'low',
        'vocal_range_low_midi': 43,
        'vocal_range_high_midi': 64,
        'vocal_range_home_midi': 50,
        'vocal_range_voice_type': 'baritone',
        'vocal_range_updated_at': 1000,
      };
      final newerRemoteProfile = <String, dynamic>{
        ...baseProfile,
        'vocal_range': 'soprano',
        'vocal_range_low_midi': 60,
        'vocal_range_high_midi': 84,
        'vocal_range_home_midi': 69,
        'vocal_range_voice_type': 'soprano',
        'vocal_range_updated_at': 2000,
      };
      final olderUncalibratedProfile = <String, dynamic>{
        ...baseProfile,
        'vocal_range': 'soprano',
        'vocal_range_low_midi': -1,
        'vocal_range_high_midi': -1,
        'vocal_range_home_midi': -1,
        'vocal_range_voice_type': '',
        'vocal_range_updated_at': 500,
      };

      // Newer remote wins across all 6 vocal range fields together.
      final mergedNewer = CloudSync.mergeSaveData(
        {'version': 2, 'active_profile_id': 'p1', 'profiles': [baseProfile]},
        {'version': 2, 'active_profile_id': 'p1', 'profiles': [newerRemoteProfile]},
      );
      final pNew = (mergedNewer['profiles'] as List).first as Map;
      expect(pNew['vocal_range_low_midi'], 60);
      expect(pNew['vocal_range_high_midi'], 84);
      expect(pNew['vocal_range_home_midi'], 69);
      expect(pNew['vocal_range_voice_type'], 'soprano');
      expect(pNew['vocal_range_updated_at'], 2000);

      // Older uncalibrated remote does NOT clobber newer local calibration.
      final mergedKeepLocal = CloudSync.mergeSaveData(
        {'version': 2, 'active_profile_id': 'p1', 'profiles': [baseProfile]},
        {'version': 2, 'active_profile_id': 'p1', 'profiles': [olderUncalibratedProfile]},
      );
      final pKeep = (mergedKeepLocal['profiles'] as List).first as Map;
      expect(pKeep['vocal_range_low_midi'], 43);
      expect(pKeep['vocal_range_high_midi'], 64);
      expect(pKeep['vocal_range_home_midi'], 50);
      expect(pKeep['vocal_range_voice_type'], 'baritone');
      expect(pKeep['vocal_range_updated_at'], 1000);

      // When both timestamps are 0, calibrated side wins over uncalibrated.
      final zeroLocal = <String, dynamic>{
        ...olderUncalibratedProfile,
        'vocal_range_updated_at': 0,
      };
      final zeroRemoteCal = <String, dynamic>{
        ...baseProfile,
        'vocal_range_updated_at': 0,
      };
      final mergedTie = CloudSync.mergeSaveData(
        {'version': 2, 'active_profile_id': 'p1', 'profiles': [zeroLocal]},
        {'version': 2, 'active_profile_id': 'p1', 'profiles': [zeroRemoteCal]},
      );
      final pTie = (mergedTie['profiles'] as List).first as Map;
      expect(pTie['vocal_range_low_midi'], 43);
      expect(pTie['vocal_range_high_midi'], 64);
      expect(pTie['vocal_range_voice_type'], 'baritone');
    });
  });

  group('Full 6-unit Singing curriculum + Daily Pitch + Smart Review adaptation', () {
    final testProfiles = <({String label, int lo, int hi})>[
      (label: 'Bass (40..64)', lo: 40, hi: 64),
      (label: 'Baritone (43..64)', lo: 43, hi: 64),
      (label: 'Narrow Beginner (60..68)', lo: 60, hi: 68),
      (label: 'Soprano (60..84)', lo: 60, hi: 84),
    ];

    for (final profile in testProfiles) {
      test('EVERY Singing lesson + Daily Pitch + Smart Review fits strictly inside ${profile.label}', () {
        AppState.instance.setPersonalVocalRange(profile.lo, profile.hi);
        final pr = AppState.instance.getPersonalVocalRange();
        final lo = pr['low'] as int;
        final hi = pr['high'] as int;
        expect(lo, profile.lo);
        expect(hi, profile.hi);

        final units = Curriculum.getUnitsForInstrument(MusicTheory.instrumentVoice);
        expect(units.length, 6);

        // Unit 1, Unit 2, Unit 6 subtitles surface exact Voice Type & range dynamically.
        final expectedTag = MusicTheory.formatVocalRangeSummary(pr, compact: true);
        expect('${units[0]['subtitle']}', contains(expectedTag));
        expect('${units[1]['subtitle']}', contains(expectedTag));
        expect('${units[5]['subtitle']}', contains(expectedTag));

        for (final unit in units) {
          final lessons = (unit['lessons'] as List).cast<Map<String, dynamic>>();
          for (final lesson in lessons) {
            final lid = '${lesson['id']}';
            final exs = ExerciseGenerator.generateLesson(
              lid,
              instrumentId: MusicTheory.instrumentVoice,
            );
            expect(exs, isNotEmpty, reason: '${profile.label} $lid');
            for (var i = 0; i < exs.length; i++) {
              final ex = exs[i];
              // Strict 3-Tier Policy: zero staff_clef on Voice!
              expect(ex.containsKey('staff_clef'), isFalse,
                  reason: '${profile.label} $lid[$i] leaked staff_clef');
              final midis = _extractVocalExerciseMidis(ex);
              for (final m in midis) {
                expect(
                  m,
                  inInclusiveRange(lo, hi),
                  reason: '${profile.label} $lid[$i] (${ex['type']}) generated out-of-range MIDI $m ($midis)',
                );
              }
            }
          }
        }

        // Daily Pitch across all 3 modes ('mixed', 'ear', 'mic')
        for (final mode in const ['mixed', 'ear', 'mic']) {
          final daily = ExerciseGenerator.generateDailyPitch(
            mode: mode,
            instrumentId: MusicTheory.instrumentVoice,
          );
          expect(daily, isNotEmpty, reason: '${profile.label} daily/$mode');
          for (var i = 0; i < daily.length; i++) {
            final midis = _extractVocalExerciseMidis(daily[i]);
            for (final m in midis) {
              expect(
                m,
                inInclusiveRange(lo, hi),
                reason: '${profile.label} daily/$mode[$i] generated out-of-range MIDI $m',
              );
            }
          }
        }

        // Smart Review with due skills (including an octave interval_12 and out-of-range note)
        final due = <Map<String, dynamic>>[
          {
            'concept_id': 'note_76',
            'kind': 'note',
            'label': 'E5',
            'meta': {'midi': 76},
          },
          {
            'concept_id': 'interval_12',
            'kind': 'interval',
            'label': 'Octave',
            'meta': {'semitones': 12, 'root': 60},
          },
          {
            'concept_id': 'vocal_74',
            'kind': 'vocal',
            'label': 'D5 Siren',
            'meta': {'start_midi': 60, 'peak_midi': 74, 'end_midi': 60},
          },
        ];
        final review = ExerciseGenerator.generateSmartReview(
          dueSkills: due,
          instrumentId: MusicTheory.instrumentVoice,
          count: 8,
          weakNotes: [72, 74],
        );
        expect(review.length, 8);
        for (var i = 0; i < review.length; i++) {
          final midis = _extractVocalExerciseMidis(review[i]);
          for (final m in midis) {
            expect(
              m,
              inInclusiveRange(lo, hi),
              reason: '${profile.label} smart_review[$i] generated out-of-range MIDI $m',
            );
          }
        }
      });
    }

    test('narrow 8-semitone range (60..68) never mislabels clamped leaps as Octave or High Do', () {
      AppState.instance.setPersonalVocalRange(60, 68);
      for (final lid in const [
        'sing_sirens',
        'sing_intervals',
        'sing_agility_runs',
        'sing_pop_hooks',
        'sing_register_bridge',
        'basics_first_octave',
        'scales_major_play',
        'scales_chord_boss',
      ]) {
        final exs = ExerciseGenerator.generateLesson(lid, instrumentId: MusicTheory.instrumentVoice);
        for (final ex in exs) {
          final text = '${ex['prompt'] ?? ''} ${ex['hint'] ?? ''}'.toLowerCase();
          expect(text, isNot(contains('octave')), reason: '$lid on 60..68 should not say Octave');
          expect(text, isNot(contains('high do')), reason: '$lid on 60..68 should not say High Do');
        }
      }
    });

    test('VoiceModule ranges adapt when calibrated and keep exact defaults when uncalibrated', () {
      final voice = InstrumentRegistry.getModule(MusicTheory.instrumentVoice);
      // Uncalibrated defaults
      expect(voice.duetRange, const MidiRange(60, 72));
      expect(voice.sprintRange, const MidiRange(60, 74));
      expect(voice.studioDemoNotes, const [60, 62, 64, 65, 67, 69, 71, 72]);

      // Calibrated Baritone (43..64)
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      expect(voice.duetRange, const MidiRange(43, 64));
      expect(voice.sprintRange, const MidiRange(43, 64));
      final demo = voice.studioDemoNotes;
      expect(demo, isNotEmpty);
      for (final m in demo) {
        expect(m, inInclusiveRange(43, 64));
      }

      // Clearing returns defaults
      AppState.instance.clearPersonalVocalRange();
      expect(voice.duetRange, const MidiRange(60, 72));
      expect(voice.sprintRange, const MidiRange(60, 74));
      expect(voice.studioDemoNotes, const [60, 62, 64, 65, 67, 69, 71, 72]);
    });

    test('getComfortRange respects exact calibrated narrow span without inflating to +7', () {
      AppState.instance.setPersonalVocalRange(60, 65);
      final cr = ExerciseGenerator.getComfortRange(MusicTheory.instrumentVoice);
      expect(cr, const MidiRange(60, 65));
    });
  });

  group('Play-along screens & Theory hooks integration', () {
    test('VocalCoachAnalyzer.computeOptimalTranspose with maxShift: 24 fits C4–C5 inside Bass', () {
      final c4ToC5 = [60, 62, 64, 65, 67, 69, 71, 72];
      final shift = VocalCoachAnalyzer.computeOptimalTranspose(c4ToC5, 40, 64, maxShift: 24);
      for (final m in c4ToC5) {
        expect(m + shift, inInclusiveRange(40, 64));
      }
      // Default maxShift stays 7 for backwards compatibility.
      expect(VocalCoachAnalyzer.computeOptimalTranspose([76, 77, 79], 60, 72), -7);
    });

    testWidgets('Songbook adapts C4–C5 song to Bass (40..64) and shows Keys label for Theory',
        (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      AppState.instance.setPersonalVocalRange(40, 64, comfortableHome: 48, voiceType: 'bass');
      final key = GlobalKey<SongbookScreenState>();
      await _pumpScreen(tester, SongbookScreen(key: key));
      final st = key.currentState!;
      st.selectSong('twinkle_starlight');
      await tester.pump();
      expect(st.events, isNotEmpty);
      for (final ev in st.events) {
        if (ev['is_rest'] == true) continue;
        final m = (ev['midi'] as num).toInt();
        expect(m, inInclusiveRange(40, 64), reason: 'Songbook Bass note $m out of 40..64');
      }

      // Music Theory Mic Stand toggle uses 'Keys' noun.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentTheory);
      st.setMicStandMode(true);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('songbook_inst_toggle')), findsOneWidget);
      expect(find.textContaining('Keys'), findsWidgets);
      await _unmount(tester);
    });

    testWidgets('Karaoke uses calibrated comfortable_home & maxShift: 24 for Bass', (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      AppState.instance.setPersonalVocalRange(40, 64, comfortableHome: 48, voiceType: 'bass');
      final key = GlobalKey<KaraokeScreenState>();
      await _pumpScreen(tester, KaraokeScreen(key: key));
      final st = key.currentState!;
      expect(st.events, isNotEmpty);
      for (final ev in st.events) {
        final m = (ev['midi'] as num).toInt();
        expect(m, inInclusiveRange(40, 64), reason: 'Karaoke Bass note $m out of 40..64');
      }
      await _unmount(tester);
    });

    testWidgets('Pop Stage folds Voice melody into calibrated range & renders Piano + Pads for Theory',
        (tester) async {
      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      AppState.instance.setPersonalVocalRange(40, 64, comfortableHome: 48, voiceType: 'bass');
      final key = GlobalKey<PopStageScreenState>();
      await _pumpScreen(tester, PopStageScreen(key: key));
      final meter = tester.widget<PitchMeterWidget>(find.byKey(const Key('pop_thin_meter')));
      expect(meter.controller.targetMidi, inInclusiveRange(40, 64));
      expect(meter.controller.tonicMidi, 48);

      // Narrow beginner range (60..68)
      AppState.instance.setPersonalVocalRange(60, 68, comfortableHome: 60);
      await tester.pump(const Duration(milliseconds: 50));
      final narrowMeter = tester.widget<PitchMeterWidget>(find.byKey(const Key('pop_thin_meter')));
      expect(narrowMeter.controller.targetMidi, inInclusiveRange(60, 68));

      // Music Theory renders PianoWidget + LH/RH comp buttons + Smart Chord Pads.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentTheory);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(PianoWidget), findsOneWidget);
      expect(find.byKey(const Key('pop_strum_down')), findsOneWidget);
      expect(find.byKey(const Key('pop_strum_up')), findsOneWidget);
      expect(find.byKey(const Key('pop_chord_pads')), findsOneWidget);
      await _unmount(tester);
    });

    testWidgets('Sight-Reading Sprint sets Voice tonicMidi to calibrated comfortable_home & labels Theory',
        (tester) async {
      expect(SightReadingSprintScreen.instrumentToggleLabel(MusicTheory.instrumentTheory), 'Piano Keys');

      AppState.instance.setActiveInstrument(MusicTheory.instrumentVoice);
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      final key = GlobalKey<SightReadingSprintScreenState>();
      await _pumpScreen(tester, SightReadingSprintScreen(key: key));
      final st = key.currentState!;
      expect(st.currentTargetMidi, inInclusiveRange(43, 64));
      final lane = tester.widget<VocalPitchLaneWidget>(find.byType(VocalPitchLaneWidget));
      final meter = tester.widget<PitchMeterWidget>(find.byType(PitchMeterWidget));
      expect(lane.controller.tonicMidi, 50);
      expect(meter.controller.tonicMidi, 50);

      // Voice target banner uses Movable-Do relative to calibrated home (50 = D3 = Do),
      // matching VocalPitchLaneWidget & PitchMeterWidget instead of Fixed-Do.
      final targetBefore = st.currentTargetMidi;
      final expectedBannerSolf = MusicTheory.midiToMovableSolfege(targetBefore, 50);
      final fixedBannerSolf = MusicTheory.midiToSolfege(targetBefore);
      expect(expectedBannerSolf, isNot(fixedBannerSolf));
      final targetText = tester.widget<Text>(find.byKey(const Key('sprint_voice_target'))).data;
      expect(
        targetText,
        'NOTE: ${MusicTheory.midiToFullName(targetBefore)} ($expectedBannerSolf)',
      );

      // Grading feedback (both hit and miss) also uses Movable-Do for Voice.
      st.startSprint();
      await tester.pump();
      final hitTarget = st.currentTargetMidi;
      final hitSolf = MusicTheory.midiToMovableSolfege(hitTarget, 50);
      st.submitMidiAnswer(hitTarget);
      await tester.pump();
      expect(st.feedbackText, contains('${MusicTheory.midiToFullName(hitTarget)} ($hitSolf)'));
      expect(
        st.feedbackText,
        isNot(contains('${MusicTheory.midiToFullName(hitTarget)} (${MusicTheory.midiToSolfege(hitTarget)})')),
      );

      final missTarget = st.currentTargetMidi;
      final missSolf = MusicTheory.midiToMovableSolfege(missTarget, 50);
      st.submitMidiAnswer(missTarget + 1);
      await tester.pump();
      expect(st.feedbackText, contains('${MusicTheory.midiToFullName(missTarget)} ($missSolf)'));
      expect(
        st.feedbackText,
        isNot(contains('${MusicTheory.midiToFullName(missTarget)} (${MusicTheory.midiToSolfege(missTarget)})')),
      );

      st.stopSprint();
      await tester.pump();

      // Non-voice instrument (Piano) retains Fixed-Do solfege in grading feedback.
      AppState.instance.setActiveInstrument(MusicTheory.instrumentPiano);
      await tester.pump();
      st.startSprint();
      await tester.pump();
      final pianoTarget = st.currentTargetMidi;
      st.submitMidiAnswer(pianoTarget);
      await tester.pump();
      expect(
        st.feedbackText,
        contains('${MusicTheory.midiToFullName(pianoTarget)} (${MusicTheory.midiToSolfege(pianoTarget)})'),
      );
      st.stopSprint();
      await _unmount(tester);
    });

    testWidgets('Duet adapts Voice buttons & melody to Baritone/Bass and supports Theory Piano stage',
        (tester) async {
      AppState.instance.setPersonalVocalRange(43, 64, comfortableHome: 50, voiceType: 'baritone');
      final key = GlobalKey<DuetScreenState>();
      await _pumpScreen(tester, DuetScreen(key: key));
      final st = key.currentState!;
      st.setPlayerInstrument(2, MusicTheory.instrumentVoice);
      await tester.pump(const Duration(milliseconds: 50));

      // All P2 Voice events must sit inside Baritone 43..64!
      final p2Events = st.playerEvents(2);
      expect(p2Events, isNotEmpty);
      for (final ev in p2Events) {
        final m = (ev['midi'] as num).toInt();
        expect(m, inInclusiveRange(43, 64), reason: 'Duet Baritone event $m out of 43..64');
      }

      // Voice note buttons adapt into Baritone's range (C3..C4 = 48..60 instead of hardcoded 60..72)!
      expect(find.byKey(const Key('duet_p2_voice_48')), findsOneWidget);
      expect(find.byKey(const Key('duet_p2_voice_55')), findsOneWidget);
      expect(find.byKey(const Key('duet_p2_voice_72')), findsNothing);

      // Switch to deep Bass (40..55): all events & buttons stay strictly inside 40..55!
      AppState.instance.setPersonalVocalRange(40, 55, comfortableHome: 45, voiceType: 'bass');
      await tester.pump(const Duration(milliseconds: 50));
      for (final ev in st.playerEvents(2)) {
        final m = (ev['midi'] as num).toInt();
        expect(m, inInclusiveRange(40, 55), reason: 'Duet Bass event $m out of 40..55');
      }
      expect(find.byKey(const Key('duet_p2_voice_60')), findsNothing);

      // P1 set to MusicTheory.instrumentTheory renders PianoWidget cleanly.
      st.setPlayerInstrument(1, MusicTheory.instrumentTheory);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(PianoWidget), findsOneWidget);
      await _unmount(tester);
    });
  });
}

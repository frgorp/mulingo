import 'dart:io';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:mulingo/core/music_theory.dart';
import 'package:mulingo/data/composition_evaluator.dart';
import 'package:mulingo/data/curriculum.dart';
import 'package:mulingo/data/duet_catalog.dart';
import 'package:mulingo/data/exercise_generator.dart';
import 'package:mulingo/data/pop_song_catalog.dart';
import 'package:mulingo/data/songbook_catalog.dart';
import 'package:mulingo/instruments/instrument_module.dart';
import 'package:mulingo/instruments/instrument_registry.dart';
import 'package:mulingo/services/gemini_omr_client.dart';
import 'package:mulingo/services/sheet_file_importer.dart';
import 'package:mulingo/services/sheet_music_scanner.dart';
import 'package:mulingo/services/youtube_importer.dart';
import 'package:mulingo/state/app_state.dart';

const List<String> kAllInstruments = [
  'piano',
  'guitar',
  'ukulele',
  'violin',
  'cello',
  'flute',
  'dizi',
  'trumpet',
  'voice',
  'otamatone',
  'theory',
];

class _SaxModule extends InstrumentModule {
  const _SaxModule();
  @override
  String get id => 'sax';
  @override
  String get displayName => 'Saxophone';
  @override
  Color get color => const Color(0xFFD4952A);
}

void main() {
  setUpAll(() {
    InstrumentRegistry.initialize();
  });

  group('InstrumentRegistry', () {
    test('registers all 11 built-in modules in canonical order', () {
      InstrumentRegistry.resetDefaults();
      expect(InstrumentRegistry.getAllIds(), kAllInstruments);
      expect(InstrumentRegistry.getAllModules().length, 11);
      for (final id in kAllInstruments) {
        expect(InstrumentRegistry.hasModule(id), isTrue, reason: id);
        expect(InstrumentRegistry.getModule(id).id, id);
      }
      expect(InstrumentRegistry.getModule('does_not_exist').id, 'piano');
    });

    test('register / unregister / reset custom module', () {
      InstrumentRegistry.registerModule(const _SaxModule(), insertIndex: 1);
      expect(InstrumentRegistry.getAllIds()[1], 'sax');
      expect(InstrumentRegistry.getModuleByTimbre('sax')?.id, 'sax');
      expect(
          InstrumentRegistry.getAllBadgeDefinitions()
              .containsKey('sax_explorer'),
          isTrue);
      expect(MusicTheory.getInstrumentOrder(), contains('sax'));
      expect(MusicTheory.getNotationMode('sax'), MusicTheory.notationStaffOnly);
      // Default contract generates a full curriculum for brand-new modules.
      final units = Curriculum.getUnitsForInstrument('sax');
      expect(units.length, 6);
      expect(units[1]['id'], 'unit_sax');
      expect(InstrumentRegistry.unregisterModule('sax'), isTrue);
      expect(InstrumentRegistry.unregisterModule('sax'), isFalse);
      expect(InstrumentRegistry.hasModule('sax'), isFalse);
      InstrumentRegistry.resetDefaults();
      expect(InstrumentRegistry.getAllIds(), kAllInstruments);
    });

    test('initialize wires MusicTheory and AppState hooks', () {
      InstrumentRegistry.initialize();
      expect(InstrumentRegistry.hooksAttached, isTrue);
      expect(AppState.unitsForInstrumentProvider, isNotNull);
      expect(AppState.theoryUnitsProvider, isNotNull);
      expect(AppState.moduleBadgeDefsProvider, isNotNull);
      expect(AppState.moduleUnlockedBadgesProvider, isNotNull);
      expect(AppState.unitsForInstrumentProvider!('voice').length, 6);
      expect(AppState.theoryUnitsProvider!().length, 5);
      final defs = AppState.moduleBadgeDefsProvider!();
      expect(defs, isNotEmpty);
      expect(MusicTheory.getInstrumentOrder(), kAllInstruments);
      expect(MusicTheory.getInstrumentInfo('cello')['name'],
          InstrumentRegistry.getModule('cello').displayName);
      final tip = MusicTheory.getIntonationTip('violin', 5.0);
      expect(tip['status'], 'in_tune');
    });

    test('every module owns badges and unlocks them on its sessions', () {
      for (final mod in InstrumentRegistry.getAllModules()) {
        final defs = mod.getBadgeDefinitions();
        expect(defs, isNotEmpty, reason: mod.id);
        for (final e in defs.entries) {
          expect(e.value['title'], isA<String>(), reason: e.key);
          expect(e.value['desc'], isA<String>(), reason: e.key);
          expect(e.value['color'], isA<Color>(), reason: e.key);
        }
      }
      final all = AppState.moduleUnlockedBadgesProvider!('piano_keys', 'piano');
      expect(all, contains('piano_pro'));
      expect(AppState.moduleUnlockedBadgesProvider!('basics_notes', 'piano'), contains('piano_pro'));
      expect(AppState.moduleUnlockedBadgesProvider!('x', 'unknown_inst'), isEmpty);
    });

    test('generator lookup resolves module-owned generators', () {
      for (final mod in InstrumentRegistry.getAllModules()) {
        for (final g in mod.getSupportedGenerators()) {
          expect(InstrumentRegistry.findModuleForGenerator(g), isNotNull,
              reason: g);
          final ex = mod.generateLessonExercises(g, 60);
          expect(ex, isNotEmpty, reason: '${mod.id}:$g');
          for (final e in ex) {
            expect(e['type'], isA<String>(), reason: '${mod.id}:$g');
          }
        }
      }
      expect(InstrumentRegistry.findModuleForGenerator('nope_nope'), isNull);
    });
  });

  group('3-Tier Notation Policy', () {
    test('set-pitch instruments are staff-only', () {
      for (final id in [
        'piano',
        'guitar',
        'ukulele',
        'flute',
        'dizi',
        'trumpet'
      ]) {
        expect(InstrumentRegistry.getModule(id).notationMode,
            MusicTheory.notationStaffOnly,
            reason: id);
        expect(MusicTheory.getNotationMode(id), MusicTheory.notationStaffOnly);
        expect(MusicTheory.usesPitchBar(id), isFalse, reason: id);
      }
    });
    test('violin & cello are staff + thin pitch', () {
      for (final id in ['violin', 'cello']) {
        expect(InstrumentRegistry.getModule(id).notationMode,
            MusicTheory.notationStaffAndThinPitch,
            reason: id);
        expect(MusicTheory.usesThinPitchBar(id), isTrue);
      }
      expect(InstrumentRegistry.getModule('violin').defaultClef, 'treble');
      expect(InstrumentRegistry.getModule('cello').defaultClef, 'bass');
    });
    test('voice is pitch-bar only', () {
      final v = InstrumentRegistry.getModule('voice');
      expect(v.notationMode, MusicTheory.notationPitchBarOnly);
      expect(MusicTheory.usesStaffNotation('voice'), isFalse);
      expect(v.usesMicByDefault, isTrue);
    });
  });

  group('Instrument module contracts', () {
    for (final id in kAllInstruments) {
      test('$id metadata, ranges & coaching', () {
        final m = InstrumentRegistry.getModule(id);
        expect(m.id, id);
        expect(m.displayName, isNotEmpty);
        expect(m.tagline, isNotEmpty);
        expect(m.timbre, isNotEmpty);
        expect(m.metadata['notation_mode'], m.notationMode);
        expect(m.duetRange.min, lessThan(m.duetRange.max));
        expect(m.sprintRange.min, lessThan(m.sprintRange.max));
        expect(m.studioDemoNotes, isNotEmpty);
        expect(['treble', 'bass', 'grand'], contains(m.defaultClef));
        expect(['treble', 'bass', 'grand'], contains(m.sprintClef));
        for (final midi in [20, 48, 60, 72, 100]) {
          final a = m.adaptDuetMidi(midi);
          expect(
              a, inInclusiveRange(m.duetRange.min - 12, m.duetRange.max + 12));
        }
        expect(m.songbookShift([60, 62, 64, 65, 67]) % 12, 0);
        expect(m.getIntonationTip(0.0)['status'], 'in_tune');
        expect(m.getIntonationTip(60.0)['status'], isNot('in_tune'));
        expect(m.getIntonationTip(-60.0)['status'], isNot('in_tune'));
        expect(m.getBasicsLessonTitle(), isNotEmpty);
        expect(m.getBasicsNotesPool(60), isNotEmpty);
        expect(m.getScaleRootMidi('major'), inInclusiveRange(24, 96));
        expect(m.getScaleRootMidi('minor', twoOctave: true),
            inInclusiveRange(24, 96));
        final spot = m.getSpotlightUnit();
        expect(spot['id'], isA<String>());
        expect((spot['lessons'] as List), isNotEmpty);
        expect(m.evaluateTechnique(60, {'clip_ratio': 0.5}), isA<Map>());
        expect(m.evaluateTechnique(60, {}), isA<Map>());
      });
    }
    test('chord instruments & capo', () {
      expect(InstrumentRegistry.getModule('guitar').isChordInstrument, isTrue);
      expect(InstrumentRegistry.getModule('ukulele').isChordInstrument, isTrue);
      expect(InstrumentRegistry.getModule('piano').supportsTwoHand, isTrue);
      expect(InstrumentRegistry.getModule('piano').supportsGrandStaff, isTrue);
      expect(InstrumentRegistry.getModule('cello').popMelodyShift, -12);
    });
  });

  group('Curriculum', () {
    test('every instrument has valid units and lessons (6 standard, 5 Theory, 1 Otamatone)', () {
      for (final id in kAllInstruments) {
        final units = Curriculum.getUnitsForInstrument(id);
        final isOta = id == MusicTheory.instrumentOtamatone;
        final isTheory = id == MusicTheory.instrumentTheory;
        expect(units.length, isTheory ? 5 : (isOta ? 1 : 6), reason: id);
        final seen = <String>{};
        for (final u in units) {
          expect(u['id'], isA<String>());
          expect(u['title'], isA<String>());
          expect(u['color'], isA<Color>());
          final lessons = u['lessons'] as List;
          expect(lessons, isNotEmpty, reason: '$id:${u['id']}');
          for (final l in lessons) {
            final lm = l as Map<String, dynamic>;
            for (final k in ['id', 'title', 'subtitle', 'icon', 'generator']) {
              expect(lm[k], isA<String>(), reason: '$id:${lm['id']}:$k');
            }
            expect(lm['xp'], greaterThan(0));
            expect(lm['gems'], greaterThan(0));
            seen.add(lm['id'] as String);
          }
        }
        if (isOta) {
          expect(seen, containsAll(['otamatone_wah_basics', 'otamatone_glissando', 'otamatone_ode_to_wah']));
          expect(units.first['id'], 'unit_otamatone');
        } else if (isTheory) {
          expect(units.first['id'], 'unit_theory_ear_intervals');
          expect(seen, containsAll(['basics_high_low', 'compose_happy_sad']));
        } else {
          expect(seen, contains('ear_echo_play'), reason: id);
          expect(seen, contains('basics_notes'), reason: id);
          expect(units.first['id'], 'unit_basics');
        }
      }
    });

    test('Flagship Singing Course has all 6 vocal units', () {
      final units = Curriculum.getUnitsForInstrument('voice');
      final ids = <String>[
        for (final u in units)
          for (final l in u['lessons'] as List) (l as Map)['id'] as String,
      ];
      for (final g in [
        'sing_sirens',
        'sing_agility_runs',
        'sing_pop_hooks',
        'sing_rhythm_phrasing',
        'sing_register_bridge',
        'ear_echo_play',
      ]) {
        expect(ids, contains(g));
      }
      // sing_sirens must not be duplicated in Unit 2.
      expect(ids.where((e) => e == 'sing_sirens').length, 1);
      expect(units[0]['song_milestone']['mode'], 'karaoke');
      expect(units[3]['song_milestone']['song_id'], 'starlight_chorus');
    });

    test('Theory path has 5 labs and findLesson resolves', () {
      final t = Curriculum.getTheoryAndCompositionUnits();
      expect(t.length, 5);
      expect(t.map((u) => u['id']).toList(), [
        'unit_theory_ear_intervals',
        'unit_staff',
        'unit_rhythm',
        'unit_theory_core',
        'unit_theory_compose',
      ]);
      expect(Curriculum.findLesson('compose_happy_sad', 'piano')['xp'], 55);
      expect(Curriculum.findLesson('sing_register_bridge', 'piano')['id'],
          'sing_register_bridge');
      expect(Curriculum.findLesson('nope', 'piano'), isEmpty);
    });
  });

  group('Global Songbook', () {
    late Directory tmp;
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('mulingo_songbook_');
      SheetMusicScanner.storageDirOverride = tmp.path;
    });
    tearDown(() {
      SheetMusicScanner.storageDirOverride = null;
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });

    test('22+ built-in songs across 4 levels and 8+ cultures', () {
      final songs = SongbookCatalog.songs;
      expect(songs.length, greaterThanOrEqualTo(22));
      final ids = songs.map((s) => s['id']).toSet();
      expect(ids.length, songs.length, reason: 'unique ids');
      expect(songs.map((s) => s['level']).toSet(), {1, 2, 3, 4});
      expect(songs.map((s) => s['culture']).toSet().length,
          greaterThanOrEqualTo(8));
      expect(SongbookCatalog.levelNames.length, 4);
      expect(SongbookCatalog.getSong('nope')['id'], 'hot_cross_groove');
      expect(
          SongbookCatalog.filterSongs(1).every((s) => s['level'] == 1), isTrue);
    });

    test('every song builds playable events + LH bass on all 9 instruments',
        () {
      for (final song in SongbookCatalog.songs) {
        final sid = song['id'] as String;
        expect((song['notes'] as List), isNotEmpty, reason: sid);
        for (final inst in kAllInstruments) {
          final ev = SongbookCatalog.buildPlayableEvents(sid, inst);
          expect(ev, isNotEmpty, reason: '$sid/$inst');
          var lastBeat = -1.0;
          for (final e in ev) {
            expect(e['beat'], isA<double>());
            expect((e['beat'] as double) >= lastBeat, isTrue,
                reason: '$sid/$inst monotonic');
            lastBeat = e['beat'] as double;
            expect(e['midi'], isA<int>());
          }
        }
        final lh = SongbookCatalog.buildLhEvents(sid);
        expect(lh, isNotEmpty, reason: '$sid LH');
        for (final e in lh) {
          expect(e['beat'], isA<num>());
        }
        final withLh =
            SongbookCatalog.ensureLeftHandEvents(SongbookCatalog.getSong(sid));
        expect((withLh['lh_events'] as List), isNotEmpty, reason: sid);
      }
    });

    test('instrument octave adaptation (Cello -12, Dizi +12 for low songs)',
        () {
      final raw =
          SongbookCatalog.buildPlayableEvents('hot_cross_groove', 'piano');
      final cello =
          SongbookCatalog.buildPlayableEvents('hot_cross_groove', 'cello');
      final firstP = raw.firstWhere((e) => (e['midi'] as int) >= 0)['midi'];
      final firstC = cello.firstWhere((e) => (e['midi'] as int) >= 0)['midi'];
      expect(firstP - firstC, 12);
      expect(
          InstrumentRegistry.getModule('dizi').songbookShift(
              SongbookCatalog.getSong('hot_cross_groove')['notes'] as List),
          12);
    });

    test('user-imported songs persist, merge and delete', () {
      expect(SongbookCatalog.loadUserSongs(), isEmpty);
      final saved = SongbookCatalog.saveUserSong('My Scan', <dynamic>[
        {'midi': 60, 'beats': 1.0},
        {'midi': 64, 'beats': 1.0},
        {'midi': 67, 'beats': 2.0},
      ]);
      final sid = saved['id'] as String;
      expect(sid, isNotEmpty);
      expect(SongbookCatalog.loadUserSongs().length, 1);
      expect(SongbookCatalog.getAllSongs().length,
          SongbookCatalog.songs.length + 1);
      expect(SongbookCatalog.getSong(sid)['title'], 'My Scan');
      expect(SongbookCatalog.buildPlayableEvents(sid, 'violin'), isNotEmpty);
      expect(SongbookCatalog.deleteUserSong(sid), isTrue);
      expect(SongbookCatalog.loadUserSongs(), isEmpty);
    });
  });

  group('Pop Song Workshop', () {
    test('all 5 multi-section pop songs build charts & melodies', () {
      expect(PopSongCatalog.songs.length, 5);
      for (final song in PopSongCatalog.songs) {
        final sid = song['id'] as String;
        final secs = song['sections'] as List;
        expect(secs, isNotEmpty, reason: sid);
        for (final transpose in [0, 2, -3]) {
          final chart = PopSongCatalog.buildChart(sid, transpose);
          expect(chart, isNotEmpty, reason: sid);
          for (final bar in chart) {
            expect(bar['chord'], isA<String>());
            expect(bar['melody'], isA<List>());
          }
          expect(PopSongCatalog.buildMelodyEvents(sid, transpose), isNotEmpty);
        }
        final firstSec = (secs.first as Map)['id'] as String;
        expect(PopSongCatalog.buildChart(sid, 0, firstSec), isNotEmpty);
      }
      expect(PopSongCatalog.getTransposedKeySignature('C', 2), 'D');
      expect(PopSongCatalog.getTransposedKeySignature('Am', 3), 'Cm');
    });
  });

  group('Duet Mode', () {
    test('7 duets (incl. Free Jam) x 9 instruments x 3 difficulties', () {
      expect(DuetCatalog.songs.length, 7);
      expect(DuetCatalog.songs.map((s) => s['id']), contains('free_jam'));
      expect(DuetCatalog.difficultyOrder, ['easy', 'medium', 'hard']);
      for (final song in DuetCatalog.songs) {
        final sid = song['id'] as String;
        if (sid == 'free_jam') continue;
        for (final inst in kAllInstruments) {
          for (final diff in DuetCatalog.difficultyOrder) {
            for (final p in [1, 2]) {
              final ev = DuetCatalog.buildPartEvents(sid, p, diff, inst);
              expect(ev, isNotEmpty, reason: '$sid/$inst/$diff/P$p');
            }
          }
        }
      }
      expect(DuetCatalog.adaptMidiForInstrument(84, 'cello'),
          inInclusiveRange(36, 59));
      expect(DuetCatalog.isChordInstrument('guitar'), isTrue);
      expect(DuetCatalog.isChordInstrument('flute'), isFalse);
      expect(DuetCatalog.getDifficultyInfo('bogus')['id'], 'medium');
    });
  });

  group('CompositionEvaluator', () {
    late Directory tmp;
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('mulingo_comp_');
      CompositionEvaluator.storageDirOverride = tmp.path;
    });
    tearDown(() {
      CompositionEvaluator.storageDirOverride = null;
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });

    test('rule-based evaluation per mood', () {
      for (final id in CompositionEvaluator.challengeOrder) {
        expect(
            CompositionEvaluator.challenges[id]?['theory_tip'], isA<String>(),
            reason: id);
      }
      final tooShort = CompositionEvaluator.evaluate([60, 62], 'happy');
      expect(tooShort['passed'], isFalse);
      final happy = CompositionEvaluator.evaluate(
          [60, 64, 67, 72, 67, 64, 62, 60], 'happy');
      expect(happy['score'], isA<int>());
      expect(happy['headline'], isA<String>());
      expect(
          CompositionEvaluator.harmonizeSteps(
              [60, 64, 67, 71, 69, 72, 67, 60], 'happy'),
          ['C', 'G', 'F', 'C']);
      expect(
          CompositionEvaluator.detectKeySignature([67, 71, 74, 66, 67], 'free'),
          'G');
      final song = CompositionEvaluator.buildSongbookSong(
          '', [60, -1, -1, -1, -1, -1, 67, 60], 'sad');
      expect(song['title'], 'My Sad Song');
      expect((song['notes'] as List), isNotEmpty);
    });

    test('compositions persist locally', () {
      expect(CompositionEvaluator.loadCompositions(), isEmpty);
      final saved = CompositionEvaluator.saveComposition(
          '', 'spooky', [60, 61, 63, 66], 'piano', 90.0);
      expect(saved['title'], 'Spooky Melody');
      final list = CompositionEvaluator.loadCompositions();
      expect(list.length, 1);
      expect(list.first['mood'], 'spooky');
      expect(list.first['steps'], [60, 61, 63, 66]);
    });
  });

  group('ExerciseGenerator', () {
    void expectValidExercises(List<Map<String, dynamic>> ex, String reason) {
      expect(ex, isNotEmpty, reason: reason);
      for (final e in ex) {
        expect(e['type'], isA<String>(), reason: reason);
        expect((e['type'] as String).isNotEmpty, isTrue, reason: reason);
        if (e['type'] == 'multiple_choice') {
          final choices = e['choices'] as List;
          expect(choices, isNotEmpty, reason: reason);
          expect(e['correct_index'], inInclusiveRange(0, choices.length - 1),
              reason: reason);
        }
      }
    }

    test('every curriculum lesson on all 9 instruments generates exercises',
        () {
      var lessons = 0;
      for (final inst in kAllInstruments) {
        for (final unit in Curriculum.getUnitsForInstrument(inst)) {
          for (final l in unit['lessons'] as List) {
            final lm = l as Map<String, dynamic>;
            final ex = ExerciseGenerator.generateForLesson(lm, inst);
            expectValidExercises(ex, '$inst:${lm['id']}');
            lessons++;
          }
        }
      }
      expect(lessons, greaterThan(150));
    });

    test('every Theory & Compose lab lesson generates exercises', () {
      for (final unit in Curriculum.getTheoryAndCompositionUnits()) {
        for (final l in unit['lessons'] as List) {
          final lm = l as Map<String, dynamic>;
          for (final inst in ['piano', 'cello', 'voice']) {
            expectValidExercises(
                ExerciseGenerator.generateLesson(lm['id'] as String,
                    instrumentId: inst),
                '$inst:${lm['id']}');
          }
        }
      }
    });

    test('Teach-First cards, Play-From-Staff & echo schema', () {
      final staff = ExerciseGenerator.generateLesson('staff_play_first_notes',
          instrumentId: 'piano');
      expect(staff.any((e) => e['force_black_ink'] == true), isTrue);
      expect(staff.any((e) => e['teach_card'] is Map), isTrue);
      final echo = ExerciseGenerator.generateLesson('ear_echo_play',
          instrumentId: 'flute');
      expect(echo.every((e) => e['type'] == 'echo_play'), isTrue);
      final single =
          ExerciseGenerator.generateEchoPlayExercise('guitar', [52, 55, 59]);
      expect(single['type'], 'echo_play');
    });

    test('Flagship Singing generators stay pitch-bar only', () {
      for (final g in [
        'sing_sirens',
        'sing_agility_runs',
        'sing_pop_hooks',
        'sing_rhythm_phrasing',
        'sing_register_bridge',
      ]) {
        for (final vr in ['soprano', 'alto', 'tenor', 'bass']) {
          final ex = ExerciseGenerator.generateLesson(g,
              instrumentId: 'voice', vocalRangeId: vr);
          expectValidExercises(ex, '$g/$vr');
        }
      }
      final sirens = ExerciseGenerator.generateLesson('sing_sirens',
          instrumentId: 'voice');
      expect(sirens.any((e) => e['type'] == 'mic_vocal_glide'), isTrue);
      expect(sirens.any((e) => e['teach_card'] is Map), isTrue);
    });

    test('Daily Pitch, Sight-Reading Sprint & comfort range', () {
      for (final inst in kAllInstruments) {
        for (final mode in ['mixed', 'sing', 'ear']) {
          expectValidExercises(
              ExerciseGenerator.generateDailyPitch(
                  mode: mode, instrumentId: inst),
              'daily $inst/$mode');
        }
        final sprint = ExerciseGenerator.generateSightReadingSprint(inst,
            weakMidis: [62, 65], count: 10, rng: math.Random(7));
        expect(sprint.length, 10, reason: 'sprint $inst');
        final cr =
            ExerciseGenerator.getComfortRange(inst, vocalRangeId: 'soprano');
        expect(cr.min, lessThan(cr.max), reason: inst);
      }
    });

    test('Smart Review: due skills, weak notes & Day-1 fallback', () {
      final due = <Map<String, dynamic>>[
        {
          'concept_id': 'note_64',
          'kind': 'note',
          'label': 'E4',
          'meta': {'midi': 64},
        },
        {
          'concept_id': 'interval_4',
          'kind': 'interval',
          'label': 'Major 3rd',
          'meta': {'semitones': 4, 'root': 60},
        },
        {
          'concept_id': 'rhythm_steady_quarters',
          'kind': 'rhythm',
          'label': 'Steady Quarter Beats',
          'meta': {'pattern_id': 'steady_quarters'},
        },
      ];
      for (final inst in kAllInstruments) {
        final r = ExerciseGenerator.generateSmartReview(
            dueSkills: due, instrumentId: inst, count: 6, weakNotes: [67]);
        expect(r.length, 6, reason: inst);
        expectValidExercises(r, 'review $inst');
        expect(r.any((e) => e['type'] == 'echo_play'), isTrue, reason: inst);
        for (final e in r) {
          expect(e['skill_concept'], isA<Map>(), reason: inst);
        }
        final day1 = ExerciseGenerator.generateSmartReview(
            dueSkills: const [], instrumentId: inst);
        expect(day1.length, 5, reason: 'day1 $inst');
      }
    });

    test('9-instrument curriculum audit invariants hold across every unit and lesson', () {
      const floorByInst = <String, int>{
        MusicTheory.instrumentGuitar: 40,
        MusicTheory.instrumentUkulele: 60,
        MusicTheory.instrumentViolin: 55,
        MusicTheory.instrumentCello: 36,
        MusicTheory.instrumentFlute: 60,
        MusicTheory.instrumentDizi: 69,
        MusicTheory.instrumentTrumpet: 52,
      };
      for (final inst in kAllInstruments) {
        final mod = InstrumentRegistry.getModule(inst);
        final floor = floorByInst[inst];
        for (final unit in Curriculum.getUnitsForInstrument(inst)) {
          for (final rawL in (unit['lessons'] as List)) {
            final lesson = Map<String, dynamic>.from(rawL as Map);
            final exs = ExerciseGenerator.generateForLesson(lesson, inst, 'alto');
            for (final ex in exs) {
              final type = '${ex['type']}';
              final prompt = '${ex['prompt'] ?? ''}';
              final loc = '$inst/${lesson['id']}/$type';

              // 1. No duplicate MCQ choice buttons.
              if (ex['choices'] is List) {
                final cs = [for (final c in ex['choices'] as List) '$c'];
                expect(cs.toSet().length, cs.length, reason: 'duplicate choices in $loc: $cs');
              }

              // 2. Non-capo instruments never get Guitar Capo questions.
              if (!mod.supportsCapo) {
                expect(prompt.toLowerCase().contains('capo'), isFalse, reason: 'capo leaked into $loc');
              }

              // 3. Monophonic winds/brass never leak onto Piano scale_play.
              if (inst == MusicTheory.instrumentFlute ||
                  inst == MusicTheory.instrumentDizi ||
                  inst == MusicTheory.instrumentTrumpet) {
                expect(type, isNot('scale_play'), reason: 'scale_play leaked into $loc');
              }

              // 4. Non-grand-staff instruments never get Grand Staff.
              if (!mod.supportsGrandStaff) {
                expect(ex['staff_clef'], isNot('grand'), reason: 'grand staff leaked into $loc');
              }

              // 5. Voice strictly omits staff notation fields.
              if (inst == MusicTheory.instrumentVoice) {
                expect(ex.containsKey('staff_clef'), isFalse, reason: 'staff_clef leaked into $loc');
                expect(ex.containsKey('staff_midis'), isFalse, reason: 'staff_midis leaked into $loc');
              }

              // 6. Playable target MIDI floor check for instrument-played exercises.
              if (floor != null &&
                  const {'scale_play', 'bowed_play_along', 'wind_brass_play', 'mic_pitch_match', 'mic_melody_sing'}
                      .contains(type)) {
                if (ex['target_midi'] is num) {
                  expect((ex['target_midi'] as num).toInt(), greaterThanOrEqualTo(floor),
                      reason: 'target_midi below $floor in $loc');
                }
                if (ex['target_midis'] is List) {
                  for (final m in ex['target_midis'] as List) {
                    if (m is num && m.toInt() >= 0) {
                      expect(m.toInt(), greaterThanOrEqualTo(floor),
                          reason: 'target_midis note $m below $floor in $loc');
                    }
                  }
                }
              }
            }
          }
        }
      }
    });
  });

  group('SheetFileImporter', () {
    test('parses the bundled sample MusicXML (key, time, ties, rests, LH)', () {
      final res = SheetFileImporter.importBytes(
          Uint8List.fromList(
              utf8.encode(SheetFileImporter.buildSampleMusicxml())),
          'koriko.musicxml');
      expect(res['ok'], isTrue, reason: '${res['error']}');
      final song = res['song'] as Map<String, dynamic>;
      expect(song['key_signature'], 'G');
      expect(song['time_signature'], '3/4');
      expect(song['beats_per_bar'], 3);
      final notes = song['notes'] as List;
      expect(notes, isNotEmpty);
      expect((notes.first as Map)['midi'], 67);
      expect(notes.any((n) => (n as Map)['midi'] == -1 || n['is_rest'] == true),
          isTrue);
      expect((song['lh_notes'] as List), isNotEmpty);
    });

    test('parses a minimal hand-written MusicXML string', () {
      const xml = '<?xml version="1.0"?>\n'
          '<score-partwise version="3.1"><work><work-title>Tiny</work-title></work>\n'
          '<part-list><score-part id="P1"><part-name>Piano</part-name></score-part></part-list>\n'
          '<part id="P1"><measure number="1">\n'
          '<attributes><divisions>1</divisions><key><fifths>0</fifths></key>\n'
          '<time><beats>4</beats><beat-type>4</beat-type></time></attributes>\n'
          '<note><pitch><step>C</step><octave>4</octave></pitch><duration>1</duration></note>\n'
          '<note><pitch><step>E</step><octave>4</octave></pitch><duration>1</duration></note>\n'
          '<note><pitch><step>G</step><octave>4</octave></pitch><duration>2</duration></note>\n'
          '</measure></part></score-partwise>';
      final res = SheetFileImporter.parseMusicxmlString(xml, 'Fallback');
      expect(res['ok'], isTrue, reason: '${res['error']}');
      final notes = (res['song'] as Map)['notes'] as List;
      expect(notes.map((n) => (n as Map)['midi']).toList(), [60, 64, 67]);
      expect(((notes.last as Map)['beats'] as num).toDouble(), 2.0);
    });

    test('parses Standard MIDI bytes (sample + tiny hand-built SMF)', () {
      final sample = SheetFileImporter.parseMidiBytes(
          SheetFileImporter.buildSampleMidiBytes(), 'Sample');
      expect(sample['ok'], isTrue, reason: '${sample['error']}');
      expect((sample['song'] as Map)['key_signature'], 'F');

      // Format 0, 480 tpq, tempo 500000 (120 BPM), 3/4: C4 1 beat, E4 1 beat
      // (running status, vel 0 off), 1 beat rest, G4 2 beats.
      final track = <int>[
        0x00, 0xFF, 0x51, 0x03, 0x07, 0xA1, 0x20, //
        0x00, 0xFF, 0x58, 0x04, 0x03, 0x02, 0x18, 0x08,
        0x00, 0x90, 60, 100, 0x83, 0x60, 0x80, 60, 0,
        0x00, 0x90, 64, 100, 0x83, 0x60, 64, 0,
        0x83, 0x60, 0x90, 67, 100, 0x87, 0x40, 0x80, 67, 0,
        0x00, 0xFF, 0x2F, 0x00,
      ];
      final bytes = <int>[
        0x4D, 0x54, 0x68, 0x64, 0, 0, 0, 6, 0, 0, 0, 1, 0x01, 0xE0, //
        0x4D, 0x54, 0x72, 0x6B, 0, 0, 0, track.length, ...track,
      ];
      final res = SheetFileImporter.importBytes(
          Uint8List.fromList(bytes), 'tiny-tune.mid');
      expect(res['ok'], isTrue, reason: '${res['error']}');
      final song = res['song'] as Map;
      expect((song['bpm'] as num).round(), 120);
      final notes = song['notes'] as List;
      expect(notes.map((n) => (n as Map)['midi']).toList(), [60, 64, -1, 67]);
      expect(notes.map((n) => ((n as Map)['beats'] as num).toDouble()).toList(),
          [1.0, 1.0, 1.0, 2.0]);
    });

    test('rejects garbage', () {
      expect(SheetFileImporter.parseMidiBytes([1, 2, 3])['ok'], isFalse);
      expect(
          SheetFileImporter.importBytes(
              Uint8List.fromList([1, 2, 3]), 'x.txt')['ok'],
          isFalse);
    });
  });

  group('YouTubeImporter (karaoke charts)', () {
    late Directory tmp;
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('mulingo_karaoke_');
      YouTubeImporter.storageDirOverride = tmp.path;
    });
    tearDown(() {
      YouTubeImporter.storageDirOverride = null;
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });

    test('LRC parsing', () {
      final lrc = YouTubeImporter.parseLrcLyrics(
          '[ti:Test]\n[00:01.50]Hello\n[00:03.00]Starlight\n[00:10.20]Bye\n');
      expect(lrc.map((l) => l['start']).toList(), [1.5, 3.0, 10.2]);
      expect(lrc.first['lyric'], 'Hello');
      expect(lrc[0]['duration'], closeTo(1.5, 1e-9));
    });

    test('WebVTT parsing strips tags & entities', () {
      final vtt = YouTubeImporter.parseVttLyrics('WEBVTT\n\n'
          '00:00:01.000 --> 00:00:03.000\n<c>Hello</c> world\n\n'
          '00:00:03.500 --> 00:00:05.000\nSecond &amp; line\n');
      expect(vtt.length, 2);
      expect(vtt.first['lyric'], 'Hello world');
      expect(vtt.first['start'], closeTo(1.0, 1e-9));
      expect(vtt.last['lyric'], 'Second & line');
    });

    test('pasted lyrics -> chart -> saved', () {
      expect(
          YouTubeImporter.extractVideoId(
              'https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
          'dQw4w9WgXcQ');
      final res = YouTubeImporter.createChartFromPastedText(
          'My Song', 'Line one\nLine two\nLine three');
      expect(res['ok'], isTrue);
      final chart = res['chart'] as Map<String, dynamic>;
      expect((chart['events'] as List).length, 3);
      expect(YouTubeImporter.saveCustomSong(chart), isTrue);
      expect(YouTubeImporter.listSavedSongs().length, 1);
      expect(
          YouTubeImporter.createChartFromPastedText('x', '   ')['ok'], isFalse);
    });
  });

  group('SheetMusicScanner (offline OMR)', () {
    test('detects noteheads on a synthetic staff PNG', () {
      final image = img.Image(width: 800, height: 240);
      img.fill(image, color: img.ColorRgb8(255, 255, 255));
      final black = img.ColorRgb8(0, 0, 0);
      for (var line = 0; line < 5; line++) {
        final y = 80 + line * 20;
        img.fillRect(image, x1: 40, y1: y, x2: 760, y2: y + 1, color: black);
      }
      const steps = [0, 2, 4, 5, 7, 8, 6, 3, 1];
      for (var i = 0; i < steps.length; i++) {
        img.fillCircle(image,
            x: 160 + i * 70, y: 160 - steps[i] * 10, radius: 8, color: black);
      }
      final png = Uint8List.fromList(img.encodePng(image));
      final res = SheetMusicScanner.scanImageBytes(png);
      expect(res['ok'], isTrue, reason: '${res['error']}');
      final midis =
          (res['notes'] as List).map((n) => (n as Map)['midi']).toList();
      expect(midis, [64, 67, 71, 72, 76, 77, 74, 69, 65]);
      expect(res['staves_found'], greaterThanOrEqualTo(1));
    });

    test('round-trips the generated sample sheet image', () {
      const melody = [64, 64, 65, 67, 67, 65, 64, 62, 60, 60, 62, 64];
      final sheet = SheetMusicScanner.generateSampleSheetImage(melody);
      final res = SheetMusicScanner.scanImage(sheet);
      expect(res['ok'], isTrue);
      expect((res['notes'] as List).map((n) => (n as Map)['midi']).toList(),
          melody);
      expect(SheetMusicScanner.staffStepToMidi(0), 64);
      expect(
          SheetMusicScanner.staffStepToMidi(3, clef: 'bass', keySig: 'G'), 48);
    });

    test('blank image fails gracefully', () {
      final blank = img.Image(width: 300, height: 120);
      img.fill(blank, color: img.ColorRgb8(255, 255, 255));
      expect(SheetMusicScanner.scanImage(blank)['ok'], isFalse);
    });
  });

  group('GeminiOmrClient (optional AI Scan)', () {
    test('parses a Gemini candidates envelope into a score', () {
      final inner = jsonEncode({
        'title': 'Scanned',
        'key_signature': 'G major',
        'time_signature': '3 / 4',
        'bpm': '100',
        'notes': [
          {'midi': 67, 'beats': 1},
          {'midi': 71, 'beats': 1},
          {'midi': 74, 'beats': 1},
        ],
      });
      final body = jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': '```json\n$inner\n```'},
              ],
            },
          },
        ],
      });
      final res = GeminiOmrClient.parseGeminiResponse(body);
      expect(res['ok'], isTrue, reason: '${res['message']}');
      expect(res['key_signature'], 'G');
      expect(res['time_signature'], '3/4');
      expect(res['bpm'], 100);
      expect((res['notes'] as List).map((n) => (n as Map)['midi']).toList(),
          [67, 71, 74]);
    });

    test('downscales to <= 1400px and never leaks the API key', () async {
      final big = img.Image(width: 3000, height: 1000);
      final small = GeminiOmrClient.downscaleForUpload(big)!;
      expect(math.max(small.width, small.height), lessThanOrEqualTo(1400));

      const key = 'AIzaTEST/key+123';
      var sawUpload = false;
      final client = MockClient((http.Request req) async {
        sawUpload = true;
        expect(req.url.toString(), contains(':generateContent'));
        return http.Response('{"error":{"message":"boom $key"}}', 500);
      });
      final res = await GeminiOmrClient.scanImageAsync(big,
          client: client, apiKeyOverride: key);
      expect(sawUpload, isTrue);
      expect(res['ok'], isFalse);
      expect('${res['message']}', isNot(contains(key)));
      expect(GeminiOmrClient.parseGeminiResponse('')['ok'], isFalse);
    });
  });

  group('Cross-device audit regressions (MusicTheory, Songbook & Modules)', () {
    test('Ukulele Pop chords (Cmaj7, Gadd9, D7, Bm7) have exact pitch classes & zero mid-song Capo jumps', () {
      final expectedPcs = <String, Set<int>>{
        'Cmaj7': {0, 4, 7, 11}, // C, E, G, B
        'Gadd9': {7, 11, 2, 9}, // G, B, D, A
        'D7': {2, 6, 9, 0}, // D, F#, A, C
        'Bm7': {11, 2, 6, 9}, // B, D, F#, A
      };
      for (final entry in expectedPcs.entries) {
        final sym = entry.key;
        final chord = MusicTheory.ukuleleChords[sym];
        expect(chord, isNotNull, reason: 'missing ukulele chord $sym');
        final frets = (chord!['frets'] as List).cast<int>();
        final fingers = (chord['fingers'] as List).cast<int>();
        expect(frets.length, 4, reason: sym);
        expect(fingers.length, 4, reason: sym);
        for (var i = 0; i < 4; i++) {
          expect(frets[i], inInclusiveRange(0, 4), reason: '$sym fret[$i]');
          if (frets[i] == 0) {
            expect(fingers[i], 0, reason: '$sym open string finger');
          } else {
            expect(fingers[i], inInclusiveRange(1, 4), reason: '$sym finger[$i]');
          }
        }
        final midis = MusicTheory.ukuleleChordMidis(sym);
        final pcs = midis.map((m) => MusicTheory.posMod(m, 12)).toSet();
        expect(pcs, entry.value, reason: '$sym pitch classes ($midis)');
      }

      // Zero mid-song Capo jumps across all 5 Pop songs x 12 keys on Ukulele & Guitar!
      for (final inst in [MusicTheory.instrumentUkulele, MusicTheory.instrumentGuitar]) {
        final table = inst == MusicTheory.instrumentGuitar
            ? MusicTheory.guitarChords
            : MusicTheory.ukuleleChords;
        for (final song in PopSongCatalog.songs) {
          final sid = '${song['id']}';
          for (var semis = 0; semis < 12; semis++) {
            final cap = MusicTheory.capoSuggestion(semis, inst);
            final expectedShift = (cap['shape_offset'] as num).toInt();
            final expectedCapo = MusicTheory.posMod(semis - expectedShift, 12);
            final bars = PopSongCatalog.buildChart(sid, semis);
            for (final bar in bars) {
              final baseChord = '${bar['base_chord']}';
              final shape = MusicTheory.transposeChordSymbol(baseChord, expectedShift);
              expect(table.containsKey(shape), isTrue,
                  reason: '$inst $sid key+$semis base=$baseChord -> missing shape $shape (would cause capo jump!)');
              final actualShift = table.containsKey(shape) ? expectedShift : 0;
              final actualCapo = MusicTheory.posMod(semis - actualShift, 12);
              expect(actualCapo, expectedCapo, reason: '$inst $sid key+$semis bar=$baseChord');
            }
          }
        }
      }
    });

    test('Concert Flute fingerings distinguish C4/C#4/D4, G/G#, and accurate 3rd octave (C6–C7)', () {
      final c4 = MusicTheory.fluteFingering(60);
      final cs4 = MusicTheory.fluteFingering(61);
      final d4 = MusicTheory.fluteFingering(62);
      expect(c4['foot_c'], isTrue);
      expect(c4['foot_cs'], isFalse);
      expect(cs4['foot_c'], isFalse);
      expect(cs4['foot_cs'], isTrue);
      expect(d4['foot_c'], isFalse);
      expect(d4['foot_cs'], isFalse);
      expect(c4, isNot(equals(d4)));

      final g4 = MusicTheory.fluteFingering(67);
      final gs4 = MusicTheory.fluteFingering(68);
      final g5 = MusicTheory.fluteFingering(79);
      final gs5 = MusicTheory.fluteFingering(80);
      expect(g4['left_pinky_gs'], isFalse);
      expect(gs4['left_pinky_gs'], isTrue);
      expect(g5['left_pinky_gs'], isFalse);
      expect(gs5['left_pinky_gs'], isTrue);
      expect(g4, isNot(equals(gs4)));
      expect(g5, isNot(equals(gs5)));

      // 3rd-octave lookup table (>= 84): C6..E6 & distinct from 2nd octave.
      final c5 = MusicTheory.fluteFingering(72);
      final c6 = MusicTheory.fluteFingering(84);
      final d5 = MusicTheory.fluteFingering(74);
      final d6 = MusicTheory.fluteFingering(86);
      final eb6 = MusicTheory.fluteFingering(87);
      final e5 = MusicTheory.fluteFingering(76);
      final e6 = MusicTheory.fluteFingering(88);

      expect(c6['thumb'], isFalse);
      expect(c6['left'], [true, true, true]);
      expect(c6['right'], [true, false, false]);
      expect(c6['pinky'], isTrue);
      expect(c6['left'], isNot(equals(c5['left'])));

      expect(d6['thumb'], isTrue);
      expect(d6['left'], [false, true, true]);
      expect(d6['right'], [false, false, false]);
      expect(d6['pinky'], isFalse);
      expect(d6['right'], isNot(equals(d5['right'])));

      expect(eb6['left_pinky_gs'], isTrue);
      expect(eb6['pinky'], isTrue);

      expect(e6['thumb'], isTrue);
      expect(e6['left'], [true, true, false]);
      expect(e6['right'], [true, true, false]);
      expect(e6['pinky'], isTrue);
      expect(e6['left'], isNot(equals(e5['left'])));
    });

    test('World Scales quiz hints are non-spoilery', () {
      const forbiddenByScale = <String, List<String>>{
        'chinese_gong': ['chinese', 'china', 'dizi', 'jasmine'],
        'japanese_hirajoshi': ['japanese', 'japan', 'koto', 'shakuhachi', 'hirajoshi'],
        'japanese_yo': ['japanese', 'japan'],
        'indian_bhairav': ['hindustani', 'indian', 'india', 'raga', 'bhairav'],
        'indian_yaman': ['indian', 'india', 'raga', 'yaman'],
        'arabic_hijaz': ['arabic', 'middle east', 'turkish', 'maqam', 'hijaz'],
        'spanish_flamenco': ['spanish', 'spain', 'andalusian', 'flamenco'],
        'blues_scale': ['african-american', 'blues', 'jazz', 'blue note'],
        'celtic_dorian': ['irish', 'celtic', 'ireland', 'scotland', 'dorian'],
      };
      for (final entry in forbiddenByScale.entries) {
        final story = '${MusicTheory.worldScales[entry.key]!['story']}'.toLowerCase();
        expect(story, isNotEmpty, reason: entry.key);
        for (final word in entry.value) {
          expect(story.contains(word), isFalse,
              reason: '${entry.key} story spoiled "$word": $story');
        }
      }
    });

    test('Cello Songbook has Bach Cello Prelude, comfortable Minuet in G, and fixed duetRange(36, 59)', () {
      final bach = SongbookCatalog.getSong('bach_cello_prelude');
      expect(bach['id'], 'bach_cello_prelude');
      expect(bach['level'], 2);
      expect(bach['key_signature'], 'G');
      expect(bach['recommended_inst'], MusicTheory.instrumentCello);

      final bachCelloEvs = SongbookCatalog.buildPlayableEvents('bach_cello_prelude', 'cello');
      final bachMidis = [
        for (final e in bachCelloEvs)
          if (e['is_rest'] != true && (e['midi'] as int) >= 0) e['midi'] as int,
      ];
      expect(bachMidis.reduce(math.min), greaterThanOrEqualTo(43)); // G2
      expect(bachMidis.reduce(math.max), lessThanOrEqualTo(62)); // D4

      // Minuet in G on Cello drops cleanly into Bass clef (no 3-ledger-line G4=67!).
      final minuetCelloEvs = SongbookCatalog.buildPlayableEvents('minuet_in_g', 'cello');
      final minuetMidis = [
        for (final e in minuetCelloEvs)
          if (e['is_rest'] != true && (e['midi'] as int) >= 0) e['midi'] as int,
      ];
      expect(minuetMidis.reduce(math.min), greaterThanOrEqualTo(36)); // >= C2
      expect(minuetMidis.reduce(math.max), lessThanOrEqualTo(59)); // <= B3 (never G4=67!)

      // Cello duetRange(36, 59): C4(60) drops to C3(48) alongside D4(62)->D3(50).
      final celloMod = InstrumentRegistry.getModule(MusicTheory.instrumentCello);
      expect(celloMod.duetRange, const MidiRange(36, 59));
      expect(celloMod.adaptDuetMidi(60), 48);
      expect(celloMod.adaptDuetMidi(62), 50);
      expect(celloMod.adaptDuetMidi(71), 59);
    });

    test('Violin/Cello key_signature, distinct Unit 2 milestones, Teach Cards & Voice fixes', () {
      // Violin & Cello bowed exercises carry authentic key_signature.
      final vMod = InstrumentRegistry.getModule(MusicTheory.instrumentViolin);
      final vFirstPos = vMod.generateLessonExercises('violin_first_pos', 62);
      expect(vFirstPos, isNotEmpty);
      for (final ex in vFirstPos) {
        expect(ex['key_signature'], 'D');
      }
      final cMod = InstrumentRegistry.getModule(MusicTheory.instrumentCello);
      final cFirstPos = cMod.generateLessonExercises('cello_first_pos', 48);
      expect(cFirstPos, isNotEmpty);
      for (final ex in cFirstPos) {
        expect(ex['key_signature'], 'G');
      }
      // Backward-compatible default keySignature = 'C' on makeBowedExercise.
      final defaultBowed = vMod.makeBowedExercise([62, 64], 'Test', false, 72);
      expect(defaultBowed['key_signature'], 'C');

      // Every non-Voice instrument Unit 2 spotlight has a distinct milestone (not hot_cross_groove).
      final catalogIds = SongbookCatalog.songs.map((s) => '${s['id']}').toSet();
      for (final inst in kAllInstruments) {
        if (inst == MusicTheory.instrumentVoice) continue;
        final spot = InstrumentRegistry.getModule(inst).getSpotlightUnit();
        final ms = spot['song_milestone'] as Map<String, dynamic>?;
        expect(ms, isNotNull, reason: '$inst missing Unit 2 song_milestone');
        final sid = '${ms!['song_id']}';
        expect(catalogIds, contains(sid), reason: '$inst invalid song_id $sid');
        expect(sid, isNot('hot_cross_groove'), reason: '$inst duplicates Unit 1 milestone');
        expect(sid, isNot('ode_to_joy_song'), reason: '$inst duplicates Unit 3 milestone');
      }
      expect(
        (InstrumentRegistry.getModule('piano').getSpotlightUnit()['song_milestone'] as Map)['song_id'],
        'minuet_in_g',
      );
      expect(
        (InstrumentRegistry.getModule('cello').getSpotlightUnit()['song_milestone'] as Map)['song_id'],
        'bach_cello_prelude',
      );

      // Piano Teach Card on piano_chords_major + genuine Bass-clef staff_play_phrase in spotlight.
      final pMod = InstrumentRegistry.getModule('piano');
      final pChords = pMod.generateLessonExercises('piano_chords_major', 60);
      expect(pChords.first['teach_card'], isA<Map>());
      final pBass = pMod.generateLessonExercises('piano_left_hand_bass', 60);
      expect(pBass, isNotEmpty);
      expect(
        pBass.any((e) => e['type'] == 'staff_play_phrase' && e['clef'] == 'bass' && e['force_black_ink'] == true),
        isTrue,
      );

      // Guitar & Ukulele Chord-Diagram Teach Cards explain O/X/fingers 1-4.
      for (final pair in [
        ('guitar', 'guitar_chords_1'),
        ('ukulele', 'ukulele_chords_1'),
      ]) {
        final exs = InstrumentRegistry.getModule(pair.$1).generateLessonExercises(pair.$2, 60);
        final tc = exs.first['teach_card'] as Map<String, dynamic>?;
        expect(tc, isNotNull, reason: '${pair.$2} missing Teach Card');
        final body = '${tc!['body']}';
        expect(body, contains('O'));
        expect(body, contains('X'));
        expect(body, contains('1'));
        expect(body, contains('4'));
      }

      // Voice: no "star ring" in sing_warmup, uses "green pitch bar", and sing_agility_runs #3 != scales_major_play #1.
      final voiceMod = InstrumentRegistry.getModule('voice');
      final warmup = voiceMod.generateLessonExercises('sing_warmup', 60);
      for (final ex in warmup) {
        expect('${ex['prompt']}'.toLowerCase(), isNot(contains('star ring')));
      }
      expect(warmup.any((ex) => '${ex['prompt']}'.toLowerCase().contains('green pitch bar')), isTrue);

      final agility = voiceMod.generateLessonExercises('sing_agility_runs', 60);
      final majorScaleVoice = ExerciseGenerator.generateLesson('scales_major_play', instrumentId: 'voice');
      expect(agility[3]['target_midis'], isNot(equals(majorScaleVoice[1]['target_midis'])));
    });
  });
}

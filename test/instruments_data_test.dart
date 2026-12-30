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
    test('registers all 9 built-in modules in canonical order', () {
      InstrumentRegistry.resetDefaults();
      expect(InstrumentRegistry.getAllIds(), kAllInstruments);
      expect(InstrumentRegistry.getAllModules().length, 9);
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
    test('every instrument has 6 units with valid lessons', () {
      for (final id in kAllInstruments) {
        final units = Curriculum.getUnitsForInstrument(id);
        expect(units.length, 6, reason: id);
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
        expect(seen, contains('ear_echo_play'), reason: id);
        expect(seen, contains('basics_notes'), reason: id);
        expect(units.first['id'], 'unit_basics');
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
          inInclusiveRange(38, 60));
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
}

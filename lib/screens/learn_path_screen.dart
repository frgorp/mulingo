// Progression-first Koriko storybook Learn Path home screen.
//
// - Calm "Up Next" Continue Hero Card: companion mascot, `<Instrument> · <Rank> · <N>%`
//   pill, Daily XP Goal bar, 7-day practice dots, START/CONTINUE LESSON CTA,
//   Daily Pitch CTA and Smart Review CTA (with SRS due-count badge).
// - Guided Path header strip: earned stars pill + Voice Range (Singing only),
//   Reading Cues, Practice Mode and Free Explore pills.
// - Unit progress cards + winding sequential lesson cards
//   (current / completed / unlocked / locked) + embedded real-song milestones.
// - Responsive tablet/desktop winding path that collapses to 0-overflow mobile cards.

import 'package:flutter/material.dart';

import '../core/map_utils.dart';
import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/curriculum.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../state/app_state.dart';
import '../widgets/mascot_widget.dart';
import '../widgets/nav_icon_widget.dart';
import '../widgets/vocal_range_finder_dialog.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

class LearnPathScreen extends StatelessWidget {
  const LearnPathScreen({super.key, this.router = const MulingoRouter()});

  final MulingoRouter router;

  static const List<String> practiceModeOrder = ['touch', 'mic', 'midi'];
  static const List<String> vocalRangeOrder = ['soprano', 'alto', 'low'];
  static const double narrowBreakpoint = 680.0;
  static const double smallMobileBreakpoint = 560.0;
  static const List<int> _offsetPattern = [0, 1, 2, 1];

  // ---------------------------------------------------------------------------
  // Actions (public so the shell / tests can reuse the exact cycling logic)
  // ---------------------------------------------------------------------------

  static void cyclePracticeMode() {
    final app = AppState.instance;
    final idx = practiceModeOrder.indexOf(app.practiceInputMode);
    app.setPracticeInputMode(practiceModeOrder[(idx + 1) % practiceModeOrder.length]);
    AudioEngine.instance.playSfx('tap');
  }

  static void cycleVocalRange() {
    final app = AppState.instance;
    final idx = vocalRangeOrder.indexOf(app.vocalRangeId);
    final next = vocalRangeOrder[(idx + 1) % vocalRangeOrder.length];
    if (app.getPersonalVocalRange()['calibrated'] == true) {
      app.clearPersonalVocalRange();
    }
    app.setVocalRangeId(next);
    final vr = MusicTheory.getVocalRange(next);
    AudioEngine.instance
        .playNote((vr['home_midi'] as num?)?.toInt() ?? 60, duration: 0.45, timbre: 'voice', volume: 0.72);
  }

  static void cycleReadingCues() {
    final app = AppState.instance;
    app.setCueStage((app.cueStage + 1) % 3);
  }

  static void toggleFreeExplore() {
    final app = AppState.instance;
    app.setFreeExploreMode(!app.freeExploreMode);
  }

  static bool isKaraokeMilestoneLesson(Map<String, dynamic> lesson) =>
      lesson['type'] == 'karaoke_milestone' || lesson['generator'] == 'karaoke_milestone';

  void _startLesson(Map<String, dynamic> lesson, String instrumentId) {
    if (isKaraokeMilestoneLesson(lesson) && lesson['karaoke_song_id'] != null) {
      router.openKaraokeSong(lesson['karaoke_song_id'].toString());
      return;
    }
    final copy = deepCopyMap(lesson);
    if (copy['unit_idx'] is! num) {
      final uIdx = Curriculum.findLessonUnitIndex(
          (copy['id'] ?? '').toString(), instrumentId);
      if (uIdx >= 0) copy['unit_idx'] = uIdx;
    }
    router.startLesson(copy, instrumentId: instrumentId);
  }

  void _openMilestone(String mode, String songId) {
    AudioEngine.instance.playSfx('tap');
    switch (mode) {
      case 'karaoke':
        router.openKaraokeSong(songId);
      case 'pop':
        router.openSongsSubtab(MulingoRouter.songsSubPop);
      default:
        router.openSongbookSong(songId);
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final mqW = MediaQuery.sizeOf(context).width;
          final w = constraints.maxWidth.isFinite ? constraints.maxWidth : mqW;
          final smallMob = w < smallMobileBreakpoint;
          return SingleChildScrollView(
            key: const Key('learn_path_scroll'),
            padding: EdgeInsets.fromLTRB(smallMob ? 8 : 16, smallMob ? 8 : 14, smallMob ? 8 : 16, 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: UITheme.maxContentWidth),
                child: LayoutBuilder(
                  builder: (context, inner) => _buildContent(context, inner.maxWidth),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, double w) {
    final app = AppState.instance;
    final inst = app.activeInstrument;
    final mod = InstrumentRegistry.getModule(inst);
    final meta = mod.metadata;
    final instName = (meta['name'] ?? 'Piano').toString();
    final instCol = meta['color'] is Color ? meta['color'] as Color : UITheme.blue;
    final mastery = app.getInstrumentMastery(inst);
    final next = app.getNextRecommendedLesson(inst);
    final smallMob = w < smallMobileBreakpoint;
    final gap = smallMob ? 8.0 : 16.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeroCard(
          width: w,
          instrumentId: inst,
          instrumentName: instName,
          instrumentColor: instCol,
          tagline: (meta['tagline'] ?? '').toString(),
          mastery: mastery,
          nextLesson: next,
          onStart: () {
            if (next.isNotEmpty) {
              final copy = deepCopyMap(next);
              if (copy['unit_idx'] is! num && mastery['next_unit_index'] is num) {
                copy['unit_idx'] = (mastery['next_unit_index'] as num).toInt();
              }
              _startLesson(copy, inst);
            }
          },
          onDailyPitch: router.startDailyPitch,
          onSmartReview: () {
            AudioEngine.instance.playSfx('tap');
            router.startSmartReview();
          },
        ),
        SizedBox(height: gap),
        _buildPathHeader(context, w, inst, mastery),
        SizedBox(height: gap),
        ..._buildUnits(w, inst),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Guided Path header strip
  // ---------------------------------------------------------------------------

  Widget _buildPathHeader(BuildContext context, double w, String inst, Map<String, dynamic> mastery) {
    final app = AppState.instance;
    final smallMob = w < smallMobileBreakpoint;
    final isVoice = inst == MusicTheory.instrumentVoice;
    final isTheory = inst == MusicTheory.instrumentTheory;
    final pillH = smallMob ? 40.0 : 38.0;
    final fs = smallMob ? 13.5 : 13.0;
    final pillPad = smallMob
        ? const EdgeInsets.symmetric(horizontal: 11, vertical: 6)
        : const EdgeInsets.symmetric(horizontal: 14, vertical: 8);

    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Guided Path', key: const Key('guided_path_title'), style: UITheme.displayStyle(size: smallMob ? 19 : 20)),
        const SizedBox(width: 8),
        StorybookPill(
          key: const Key('path_stars_pill'),
          text: '★ ${mastery['stars'] ?? 0} / ${mastery['max_stars'] ?? 0}',
          backgroundColor: UITheme.goldTint,
          textColor: UITheme.yellowShadow,
          fontSize: smallMob ? 13 : 14,
          padding: smallMob
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 5)
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        ),
      ],
    );

    final actions = <Widget>[];
    if (isVoice) {
      final pr = app.getPersonalVocalRange();
      final calibrated = pr['calibrated'] == true;
      final rangeSummary = MusicTheory.formatVocalRangeSummary(pr, compact: true);
      final testLabel = calibrated
          ? (smallMob ? '$rangeSummary · Retest' : 'My Range: $rangeSummary · Retest')
          : 'Test My Range';
      actions.add(
        calibrated
            ? StorybookSoftButton(
                key: const Key('test_vocal_range_btn'),
                label: testLabel,
                onPressed: () {
                  AudioEngine.instance.playSfx('tap');
                  VocalRangeFinderDialog.show(context);
                },
                tintBg: UITheme.sageTint,
                textColor: UITheme.greenShadow,
                fontSize: smallMob ? 13 : 13.5,
                radius: 999,
                height: pillH,
                padding: pillPad,
                leading: const NavIconWidget('mic', size: 15, color: UITheme.greenShadow),
              )
            : StorybookButton(
                key: const Key('test_vocal_range_btn'),
                label: testLabel,
                onPressed: () {
                  AudioEngine.instance.playSfx('tap');
                  VocalRangeFinderDialog.show(context);
                },
                fillColor: UITheme.rose,
                shadowColor: UITheme.roseShadow,
                fontSize: smallMob ? 13.5 : 13.5,
                radius: 999,
                height: pillH,
                padding: pillPad,
                leading: const NavIconWidget('mic', size: 15, color: Colors.white),
              ),
      );

      final rid = app.vocalRangeId;
      final vr = MusicTheory.getVocalRange(rid);
      final shortName = rid == 'soprano' ? 'Soprano' : (rid == 'alto' ? 'Alto' : 'Low');
      final label = smallMob
          ? 'Voice Range: $shortName ▾'
          : 'Voice Range: ${vr['name']} (${vr['label'].toString().replaceAll(' – ', '–')}) ▾';
      actions.add(StorybookSoftButton(
        key: const Key('voice_range_btn'),
        label: label,
        onPressed: cycleVocalRange,
        tintBg: UITheme.roseTint,
        textColor: UITheme.roseShadow,
        fontSize: smallMob ? 13.5 : 14,
        radius: 999,
        height: pillH,
        padding: pillPad,
      ));
    }

    if (isTheory) {
      actions.add(StorybookSoftButton(
        key: const Key('theory_open_composer_btn'),
        label: 'Melody Composer',
        onPressed: () {
          AudioEngine.instance.playSfx('tap');
          router.openPracticeSubtab(MulingoRouter.practiceSubCompose);
        },
        tintBg: UITheme.purpleTint,
        textColor: UITheme.purpleShadow,
        fontSize: fs,
        radius: 999,
        height: pillH,
        padding: pillPad,
        leading: const NavIconWidget('create', size: 15, color: UITheme.purpleShadow),
      ));
      actions.add(StorybookSoftButton(
        key: const Key('theory_open_world_btn'),
        label: 'World Scales',
        onPressed: () {
          AudioEngine.instance.playSfx('tap');
          router.openWorldScales();
        },
        tintBg: UITheme.tintSurface(UITheme.teal),
        textColor: UITheme.tealShadow,
        fontSize: fs,
        radius: 999,
        height: pillH,
        padding: pillPad,
        leading: const NavIconWidget('music', size: 15, color: UITheme.tealShadow),
      ));
    }

    if (!isVoice) {
      final stage = app.cueStage;
      final (Color rTint, Color rFg) = switch (stage) {
        AppState.cueStageSightRead => (UITheme.tintSurface(UITheme.purple, 0.84), UITheme.purpleShadow),
        AppState.cueStageBridge => (UITheme.goldTint, UITheme.orangeShadow),
        _ => (UITheme.skyTint, UITheme.blueShadow),
      };
      actions.add(StorybookSoftButton(
        key: const Key('reading_mode_btn'),
        label: 'Reading: ${app.getCueStageLabel(stage)}',
        onPressed: cycleReadingCues,
        tintBg: rTint,
        textColor: rFg,
        fontSize: fs,
        radius: 999,
        height: pillH,
        padding: pillPad,
      ));

      final mode = app.practiceInputMode;
      final (String mLabel, Color mTint, Color mFg) = switch (mode) {
        AppState.practiceModeMic => ('Mode: Mic ▾', UITheme.roseTint, UITheme.roseShadow),
        AppState.practiceModeMidi => ('Mode: MIDI ▾', UITheme.sageTint, UITheme.greenShadow),
        _ => ('Mode: Touch ▾', UITheme.tintSurface(UITheme.teal), UITheme.tealShadow),
      };
      actions.add(Tooltip(
        message: 'Practice Setup: ${app.getPracticeInputModeLabel(mode)} '
            '(tap to cycle On-Screen Touch → Real Instrument Mic → MIDI Keyboard)',
        child: StorybookSoftButton(
          key: const Key('practice_mode_btn'),
          label: mLabel,
          onPressed: cyclePracticeMode,
          tintBg: mTint,
          textColor: mFg,
          fontSize: fs,
          radius: 999,
          height: pillH,
          padding: pillPad,
        ),
      ));
    }

    final fe = app.freeExploreMode;
    actions.add(StorybookSoftButton(
      key: const Key('free_explore_btn'),
      label: fe ? 'Free Explore: ON' : 'Free Explore: OFF',
      onPressed: toggleFreeExplore,
      tintBg: fe ? UITheme.sageTint : UITheme.bgSubtle,
      textColor: fe ? UITheme.greenShadow : UITheme.textMuted,
      fontSize: fs,
      radius: 999,
      height: pillH,
      padding: pillPad,
    ));

    final stack = isVoice ? w < 840 : w < 720;
    final wrap = Wrap(
      key: const Key('path_actions_wrap'),
      spacing: 8,
      runSpacing: 8,
      alignment: stack ? WrapAlignment.start : WrapAlignment.end,
      children: actions,
    );
    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: title),
          SizedBox(height: smallMob ? 8 : 10),
          wrap,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        title,
        const SizedBox(width: 10),
        Expanded(child: wrap),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Units + winding lesson cards
  // ---------------------------------------------------------------------------

  List<Widget> _buildUnits(double w, String inst) {
    final app = AppState.instance;
    final narrow = w < narrowBreakpoint;
    final smallMob = w < smallMobileBreakpoint;
    final gap = smallMob ? 10.0 : 14.0;
    final out = <Widget>[];
    final units = Curriculum.getUnitsForInstrument(inst);

    for (var uIdx = 0; uIdx < units.length; uIdx++) {
      final unit = units[uIdx];
      final ucol = unit['color'] is Color ? unit['color'] as Color : UITheme.green;
      final uprog = app.getUnitProgress(unit, instrumentId: inst);
      final mastered = uprog['mastered'] == true;
      if (out.isNotEmpty) out.add(SizedBox(height: gap));
      out.add(_buildUnitHeader(unit, uIdx, ucol, uprog, mastered, narrow, smallMob));

      final lessons = (unit['lessons'] as List? ?? const []);
      for (var lIdx = 0; lIdx < lessons.length; lIdx++) {
        final lesson = Map<String, dynamic>.from(lessons[lIdx] as Map);
        lesson['unit_idx'] ??= uIdx;
        final lid = (lesson['id'] ?? '').toString();
        final stars = app.getLessonStars(lid, instrumentId: inst);
        final pstate = app.getLessonProgressionState(lid, inst);
        final lane = _offsetPattern[(uIdx + lIdx) % _offsetPattern.length];
        final card = _LessonCard(
          key: Key('lesson_card_$lid'),
          lesson: lesson,
          index: lIdx + 1,
          state: pstate,
          stars: stars,
          unitColor: ucol,
          smallMob: smallMob,
          onPlay: pstate == 'locked' ? null : () => _startLesson(lesson, inst),
        );
        out.add(SizedBox(height: gap));
        out.add(narrow ? card : _winding(card, lane));
      }

      final ms = unit['song_milestone'];
      if (ms is Map) {
        final songId = (ms['song_id'] ?? '').toString();
        if (songId.isNotEmpty) {
          final mode = (ms['mode'] ?? 'songbook').toString();
          out.add(SizedBox(height: gap));
          final mcard = _MilestoneCard(
            key: Key('milestone_card_${uIdx}_$songId'),
            mode: mode,
            title: (ms['title'] ?? 'Milestone Song').toString(),
            stacked: w < 580,
            smallMob: smallMob,
            onPlay: () => _openMilestone(mode, songId),
          );
          out.add(narrow
              ? mcard
              : Row(children: [
                  const Spacer(flex: 14),
                  Expanded(flex: 260, child: mcard),
                  const Spacer(flex: 14),
                ]));
        }
      }
    }
    return out;
  }

  Widget _winding(Widget card, int lane) {
    final left = lane == 0 ? 6 : (lane == 1 ? 20 : 34);
    final right = lane == 0 ? 34 : (lane == 1 ? 20 : 6);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Spacer(flex: left),
        Expanded(flex: 260, child: card),
        Spacer(flex: right),
      ],
    );
  }

  Widget _buildUnitHeader(Map<String, dynamic> unit, int uIdx, Color ucol, Map<String, dynamic> uprog, bool mastered,
      bool narrow, bool smallMob) {
    final Widget pill = mastered
        ? fitPill(const StorybookPill(
            text: 'UNIT MASTERED ★',
            backgroundColor: UITheme.goldTint,
            textColor: UITheme.yellowShadow,
          ))
        : fitPill(StorybookPill(
            text: '${uprog['completed']} / ${uprog['total']} lessons · '
                '${uprog['stars']} / ${uprog['max_stars']} ★',
            backgroundColor: UITheme.bgSurface,
            textColor: UITheme.darken(ucol, 0.22),
          ));
    final titleCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text((unit['title'] ?? '').toString(), style: UITheme.displayStyle(size: smallMob ? 20 : 19)),
        const SizedBox(height: 3),
        Text((unit['subtitle'] ?? '').toString(),
            style: UITheme.bodyStyle(size: smallMob ? 15 : 14, color: UITheme.textMuted)),
      ],
    );
    return StorybookCard(
      key: Key('unit_card_$uIdx'),
      color: UITheme.tintSurface(ucol, 0.90),
      borderColor: Color.lerp(ucol, UITheme.borderHairline, 0.45)!,
      radius: 18,
      elevated: false,
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      // Crisp left color accent bar (Stack + Positioned avoids intrinsic layout
      // passes, which LayoutBuilder-based progress bars do not support).
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 5,
            child: DecoratedBox(
              decoration: BoxDecoration(color: ucol, borderRadius: BorderRadius.circular(4)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (narrow) ...[
                  titleCol,
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerLeft, child: pill),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: titleCol),
                      const SizedBox(width: 10),
                      pill,
                    ],
                  ),
                const SizedBox(height: 8),
                StorybookProgressBar(
                  value: ((uprog['percent'] as num?)?.toDouble() ?? 0.0) / 100.0,
                  fillColor: mastered ? UITheme.yellow : ucol,
                  trackColor: const Color(0xFFE7DEC8),
                  height: 10,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Hero "Up Next" card
// =============================================================================

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.width,
    required this.instrumentId,
    required this.instrumentName,
    required this.instrumentColor,
    required this.tagline,
    required this.mastery,
    required this.nextLesson,
    required this.onStart,
    required this.onDailyPitch,
    required this.onSmartReview,
  });

  final double width;
  final String instrumentId;
  final String instrumentName;
  final Color instrumentColor;
  final String tagline;
  final Map<String, dynamic> mastery;
  final Map<String, dynamic> nextLesson;
  final VoidCallback onStart;
  final VoidCallback onDailyPitch;
  final VoidCallback onSmartReview;

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final w = width;
    final narrow = w < LearnPathScreen.narrowBreakpoint;
    final smallMob = w < LearnPathScreen.smallMobileBreakpoint;
    final hideDayLetters = w < 400;
    final todayXp = app.todayXp;
    final goal = app.dailyXpGoal;
    final goalDone = app.isDailyGoalComplete;
    final pitchDone = app.isDailyPitchDoneToday;
    final dueCount = app.getDueReviewCount(instrumentId: instrumentId);
    final completed = (mastery['completed'] as num?)?.toInt() ?? 0;
    final total = (mastery['total'] as num?)?.toInt() ?? 0;
    final rankPct = ((mastery['percent'] as num?)?.toDouble() ?? 0.0).round();

    String title;
    String unitLine;
    if (nextLesson.isNotEmpty) {
      final allDone = total > 0 && completed >= total;
      final lt = (nextLesson['title'] ?? 'Start Learning').toString();
      title = allDone ? 'Practice Again: $lt' : 'Up Next: $lt';
      unitLine = (nextLesson['unit_title'] ?? '').toString();
    } else {
      title = 'Ready to Play!';
      unitLine = tagline;
    }

    final mascotSize = smallMob ? 50.0 : (narrow ? 60.0 : 76.0);
    final idRow = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        MascotWidget(
          key: const Key('hero_mascot'),
          mood: goalDone ? 'happy' : 'idle',
          size: mascotSize,
        ),
        SizedBox(width: smallMob ? 10 : 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  fitPill(StorybookPill(
                    key: const Key('hero_rank_pill'),
                    text: '$instrumentName · ${mastery['rank_title'] ?? 'Starter'} · $rankPct%',
                    backgroundColor: UITheme.tintSurface(instrumentColor, 0.85),
                    textColor: UITheme.darken(instrumentColor, 0.24),
                    fontSize: smallMob ? 12 : 13,
                    padding: smallMob
                        ? const EdgeInsets.symmetric(horizontal: 9, vertical: 4)
                        : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  )),
                  if (goalDone)
                    fitPill(const StorybookPill(
                      key: Key('hero_goal_badge'),
                      text: 'Daily Goal Met',
                      backgroundColor: UITheme.sageTint,
                      textColor: UITheme.greenShadow,
                    )),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                title,
                key: const Key('hero_title'),
                maxLines: smallMob ? 2 : null,
                overflow: smallMob ? TextOverflow.ellipsis : TextOverflow.visible,
                style: UITheme.displayStyle(size: smallMob ? 19 : 22, height: 1.2),
              ),
              const SizedBox(height: 2),
              Text(
                unitLine,
                key: const Key('hero_unit'),
                maxLines: smallMob ? 1 : null,
                overflow: smallMob ? TextOverflow.ellipsis : TextOverflow.visible,
                style: UITheme.bodyStyle(size: smallMob ? 13.5 : 14, color: UITheme.textMuted),
              ),
            ],
          ),
        ),
      ],
    );

    final goalLabel = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NavIconWidget(goalDone ? 'check' : 'star',
            size: 16, color: goalDone ? UITheme.green : UITheme.yellowShadow, filled: true),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            goalDone
                ? (smallMob ? '$todayXp / $goal XP · Met!' : 'Today: $todayXp / $goal XP · Goal Met!')
                : 'Today: $todayXp / $goal XP',
            key: const Key('hero_goal_label'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: UITheme.bodyBoldStyle(
                size: smallMob ? 13.5 : 14, color: goalDone ? UITheme.greenShadow : UITheme.textDark),
          ),
        ),
      ],
    );
    final dots = _SevenDayDots(hideLetters: hideDayLetters);
    final goalBox = Row(
      children: [
        Expanded(child: goalLabel),
        const SizedBox(width: 8),
        dots,
      ],
    );

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        idRow,
        SizedBox(height: smallMob ? 8 : 12),
        goalBox,
        const SizedBox(height: 5),
        StorybookProgressBar(
          key: const Key('hero_goal_bar'),
          value: goal <= 0 ? 0 : (todayXp / goal).clamp(0.0, 1.0),
          fillColor: goalDone ? UITheme.green : UITheme.yellow,
          height: smallMob ? 11 : 14,
        ),
      ],
    );

    final startBtn = StorybookButton(
      key: const Key('hero_start_btn'),
      label: completed == 0 ? 'START LESSON →' : 'CONTINUE LESSON →',
      onPressed: onStart,
      fillColor: UITheme.green,
      shadowColor: UITheme.greenShadow,
      fontSize: smallMob ? 16 : 17,
      height: smallMob ? 48 : 52,
      expand: true,
    );
    final secondaryPad = smallMob
        ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6)
        : const EdgeInsets.symmetric(horizontal: 14, vertical: 8);
    final dailyBtn = StorybookSoftButton(
      key: const Key('hero_daily_pitch_btn'),
      label: smallMob
          ? (pitchDone ? 'Daily Pitch ✓' : 'Daily Pitch')
          : (pitchDone ? 'Daily Pitch · Done' : 'Daily Pitch · 2m'),
      onPressed: onDailyPitch,
      tintBg: pitchDone ? UITheme.sageTint : UITheme.skyTint,
      textColor: pitchDone ? UITheme.greenShadow : UITheme.blueShadow,
      fontSize: smallMob ? 13.5 : 15,
      height: smallMob ? 44 : 46,
      padding: secondaryPad,
      leading: NavIconWidget(pitchDone ? 'check' : 'practice',
          size: smallMob ? 16 : 18, color: pitchDone ? UITheme.green : UITheme.blueShadow),
      expand: true,
    );
    final reviewBtn = Tooltip(
      message: 'Spaced-repetition review of your rusty notes, chords, intervals & rhythms',
      child: StorybookSoftButton(
        key: const Key('hero_smart_review_btn'),
        label: smallMob
            ? (dueCount > 0 ? 'Review · $dueCount due' : 'Smart Review')
            : (dueCount > 0 ? 'Smart Review · $dueCount due' : 'Smart Review · 2m'),
        onPressed: onSmartReview,
        tintBg: dueCount > 0 ? UITheme.goldTint : UITheme.tintSurface(UITheme.purple),
        textColor: dueCount > 0 ? UITheme.darken(UITheme.yellowShadow, 0.12) : UITheme.purpleShadow,
        fontSize: smallMob ? 13.5 : 15,
        height: smallMob ? 44 : 46,
        padding: secondaryPad,
        expand: true,
      ),
    );

    Widget actions;
    if (!narrow) {
      actions = SizedBox(
        width: 246,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [startBtn, const SizedBox(height: 10), dailyBtn, const SizedBox(height: 10), reviewBtn],
        ),
      );
    } else {
      actions = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          startBtn,
          SizedBox(height: smallMob ? 8 : 10),
          Row(children: [
            Expanded(child: dailyBtn),
            SizedBox(width: smallMob ? 8 : 10),
            Expanded(child: reviewBtn),
          ]),
        ],
      );
    }

    return StorybookCard(
      key: const Key('hero_card'),
      radius: smallMob ? 18 : 22,
      padding: smallMob ? const EdgeInsets.all(12) : const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [left, SizedBox(height: smallMob ? 10 : 18), actions],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [Expanded(child: left), const SizedBox(width: 18), actions],
            ),
    );
  }
}

class _SevenDayDots extends StatelessWidget {
  const _SevenDayDots({required this.hideLetters});

  final bool hideLetters;

  @override
  Widget build(BuildContext context) {
    final days = AppState.instance.getRecent7Days();
    return Row(
      key: const Key('seven_day_dots'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < days.length; i++) ...[
          if (i > 0) SizedBox(width: hideLetters ? 5 : 6),
          _dayCol(days[i]),
        ],
      ],
    );
  }

  Widget _dayCol(Map<String, dynamic> d) {
    final met = d['met_goal'] == true;
    final practiced = d['practiced'] == true;
    final isToday = d['is_today'] == true;
    final Color fill =
        met ? UITheme.green : (practiced ? UITheme.yellow : (isToday ? UITheme.bgSurface : const Color(0xFFE5DAC7)));
    final Color? ring = isToday ? (met ? UITheme.greenShadow : (practiced ? UITheme.orange : UITheme.blue)) : null;
    final letter = (d['day_short'] ?? 'M').toString().substring(0, 1);
    return SizedBox(
      width: hideLetters ? 14 : 18,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: fill,
              shape: BoxShape.circle,
              border: ring != null ? Border.all(color: ring, width: 2) : null,
            ),
          ),
          if (!hideLetters) ...[
            const SizedBox(height: 3),
            Text(letter,
                style: isToday
                    ? UITheme.bodyBoldStyle(size: 10, color: UITheme.textDark)
                    : UITheme.bodyStyle(size: 10, color: UITheme.textMuted)),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Lesson card
// =============================================================================

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    super.key,
    required this.lesson,
    required this.index,
    required this.state,
    required this.stars,
    required this.unitColor,
    required this.smallMob,
    required this.onPlay,
  });

  final Map<String, dynamic> lesson;
  final int index;
  final String state;
  final int stars;
  final Color unitColor;
  final bool smallMob;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final ucol = unitColor;
    final lid = (lesson['id'] ?? '').toString();
    final locked = state == 'locked';

    final (Color bg, Color border, double bw, bool elevated) = switch (state) {
      'current' => (UITheme.bgSurface, ucol, 2.0, true),
      'completed' => (UITheme.goldTint, Color.lerp(UITheme.yellow, UITheme.borderHairline, 0.45)!, 1.2, true),
      'unlocked' => (UITheme.bgSurface, UITheme.borderHairline, 1.2, true),
      _ => (UITheme.bgSubtle, UITheme.borderHairline, 1.2, false),
    };

    Widget? meta;
    if (state == 'current') {
      meta = fitPill(StorybookPill(text: 'UP NEXT', backgroundColor: ucol, fontSize: 12));
    } else if (state == 'completed') {
      meta = Text(
        formatStars(stars),
        key: Key('lesson_stars_$lid'),
        style: UITheme.bodyStyle(size: 15, color: UITheme.yellowShadow),
      );
    } else if (locked) {
      meta = Text('Coming up', style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted));
    }

    final topRow = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _StepBadge(state: state, step: index, color: ucol, size: smallMob ? 48 : 44),
        SizedBox(width: smallMob ? 10 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (lesson['title'] ?? '').toString(),
                style: UITheme.displayStyle(
                  size: smallMob ? 18 : 17,
                  color: locked ? UITheme.darken(UITheme.textMuted, 0.15) : UITheme.textDark,
                ),
              ),
              if (meta != null) ...[const SizedBox(height: 4), meta],
            ],
          ),
        ),
        const SizedBox(width: 8),
        StorybookPill(
          text: '+${(lesson['xp'] as num?)?.toInt() ?? 35} XP',
          backgroundColor: UITheme.goldTint,
          textColor: UITheme.orangeShadow,
        ),
      ],
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        topRow,
        const SizedBox(height: 8),
        Text((lesson['subtitle'] ?? '').toString(),
            style: UITheme.bodyStyle(size: smallMob ? 15 : 13, color: UITheme.textMuted)),
      ],
    );

    final ctaH = smallMob ? 50.0 : 46.0;
    final ctaFs = smallMob ? 16.0 : 15.0;
    final darker = UITheme.darken(ucol, 0.20);
    final Widget cta = switch (state) {
      'current' => StorybookButton(
          key: Key('lesson_cta_$lid'),
          label: 'PLAY',
          onPressed: onPlay,
          fillColor: ucol,
          shadowColor: UITheme.darken(ucol, 0.22),
          fontSize: ctaFs,
          radius: 14,
          height: ctaH,
          expand: smallMob,
        ),
      'completed' => StorybookSoftButton(
          key: Key('lesson_cta_$lid'),
          label: 'Replay',
          onPressed: onPlay,
          tintBg: UITheme.bgSurface,
          textColor: darker,
          fontSize: ctaFs,
          height: ctaH,
          expand: smallMob,
        ),
      'unlocked' => StorybookOutlineButton(
          key: Key('lesson_cta_$lid'),
          label: 'Start',
          onPressed: onPlay,
          borderColor: Color.lerp(ucol, UITheme.borderSoft, 0.35)!,
          textColor: darker,
          fontSize: ctaFs,
          height: ctaH,
          expand: smallMob,
        ),
      _ => StorybookSoftButton(
          key: Key('lesson_cta_$lid'),
          label: 'Locked',
          onPressed: null,
          tintBg: UITheme.bgSurface,
          textColor: UITheme.textMuted,
          fontSize: ctaFs,
          height: ctaH,
          leading: const NavIconWidget('lock', size: 16, color: UITheme.textMuted),
          expand: smallMob,
        ),
    };

    return StorybookCard(
      color: bg,
      borderColor: border,
      borderWidth: bw,
      radius: 18,
      elevated: elevated,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: smallMob
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [content, const SizedBox(height: 10), cta],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: content),
                const SizedBox(width: 14),
                ConstrainedBox(constraints: const BoxConstraints(minWidth: 108), child: cta),
              ],
            ),
    );
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({required this.state, required this.step, required this.color, required this.size});

  final String state;
  final int step;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color? border, Widget child) = switch (state) {
      'completed' => (
          UITheme.sageTint,
          Color.lerp(UITheme.green, UITheme.borderHairline, 0.4),
          const NavIconWidget('check', size: 24, color: UITheme.green),
        ),
      'current' => (color, null, const NavIconWidget('play', size: 21, color: Colors.white, filled: true)),
      'unlocked' => (
          UITheme.tintSurface(color, 0.84),
          Color.lerp(color, UITheme.borderHairline, 0.45),
          Text('$step', style: UITheme.displayStyle(size: 18, color: UITheme.darken(color, 0.22))),
        ),
      _ => (UITheme.bgSurface, UITheme.borderHairline, const NavIconWidget('lock', size: 20, color: UITheme.textMuted)),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: border != null ? Border.all(color: border) : null,
      ),
      child: child,
    );
  }
}

// =============================================================================
// Real-song milestone card
// =============================================================================

class _MilestoneCard extends StatelessWidget {
  const _MilestoneCard({
    super.key,
    required this.mode,
    required this.title,
    required this.stacked,
    required this.smallMob,
    required this.onPlay,
  });

  final String mode;
  final String title;
  final bool stacked;
  final bool smallMob;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final karaoke = mode == 'karaoke';
    final pop = mode == 'pop';
    final badgeCol = karaoke ? UITheme.rose : (pop ? UITheme.red : UITheme.orange);
    final accent = karaoke ? UITheme.rose : UITheme.red;
    final accentShadow = karaoke ? UITheme.roseShadow : UITheme.redShadow;
    final modeTxt = karaoke ? 'Singing Karaoke' : (pop ? 'Pop Band Stage' : 'Global Songbook');
    final sub = karaoke
        ? 'Sing along with live pitch contour, lyrics & trouble-note coaching!'
        : (pop
            ? 'Jam with live backing drums, chords & key transposer!'
            : 'Put your skills to work playing a real song from the sheet!');

    final info = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: smallMob ? 48 : 44,
          height: smallMob ? 48 : 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: badgeCol, shape: BoxShape.circle),
          child: const NavIconWidget('songs', size: 23, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(spacing: 6, runSpacing: 4, children: [
                fitPill(StorybookPill(
                  text: karaoke ? 'KARAOKE MILESTONE' : 'REAL SONG MILESTONE',
                  backgroundColor: UITheme.tintSurface(accent, 0.85),
                  textColor: accentShadow,
                  fontSize: 12,
                )),
                fitPill(StorybookPill(
                  text: modeTxt,
                  backgroundColor: UITheme.bgSurface,
                  textColor: UITheme.textMuted,
                  fontSize: 12,
                )),
              ]),
              const SizedBox(height: 5),
              Text(title, style: UITheme.displayStyle(size: smallMob ? 18 : 17)),
              const SizedBox(height: 5),
              Text(sub, style: UITheme.bodyStyle(size: smallMob ? 15 : 13, color: UITheme.textMuted)),
            ],
          ),
        ),
      ],
    );
    final btn = StorybookButton(
      key: const Key('milestone_cta'),
      label: karaoke ? 'SING NOW →' : 'PLAY SONG →',
      onPressed: onPlay,
      fillColor: accent,
      shadowColor: accentShadow,
      fontSize: stacked ? 16 : 15,
      radius: 14,
      height: stacked ? 50 : 46,
      expand: stacked,
    );
    return StorybookCard(
      color: UITheme.goldTint,
      borderColor: Color.lerp(UITheme.yellow, UITheme.borderSoft, 0.35)!,
      borderWidth: 2,
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: stacked
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [info, const SizedBox(height: 12), btn])
          : Row(children: [
              Expanded(child: info),
              const SizedBox(width: 12),
              ConstrainedBox(constraints: const BoxConstraints(minWidth: 152), child: btn),
            ]),
    );
  }
}

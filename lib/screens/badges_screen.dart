import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/ui_theme.dart';
import '../instruments/instrument_registry.dart';
import '../state/app_state.dart';
import '../widgets/avatar_badge_widget.dart';
import '../widgets/instrument_catalog_dialog.dart';
import '../widgets/instrument_icon_widget.dart';
import '../widgets/nav_icon_widget.dart';
import 'navigation_callbacks.dart';
import 'screen_helpers.dart';

/// "Progress & Trophies" hub:
///
///  - Card 1: Musician Overview (AvatarBadgeWidget, Level XP bar, Daily Goal
///    bar, Profiles & Settings CTA)
///  - Card 2: 7-Day Practice Rhythm strip + crisp vector stat tiles
///  - Card 2b: Memory Strength & Smart Review (SRS decayed strengths,
///    Strong/Fading/Due pills, review CTA)
///  - Card 3: Instrument Mastery breakdown (responsive 3/2/1-col grid with rank
///    pills & Continue buttons)
///  - Card 4: Responsive Trophy Shelf grid (unlocked cards first on warm cream,
///    calm borderless locked cards)
class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key, this.router = const MulingoRouter()});

  final MulingoRouter router;

  static const int memoryMaxRows = 6;
  static const double memoryStrongMin = 0.75;
  static const double memoryFadingMin = 0.45;
  static const Color memoryRoseTint = Color(0xFFF9EEF2);

  static Color memoryTierColor(double strength) {
    if (strength >= memoryStrongMin) return UITheme.green;
    if (strength >= memoryFadingMin) return UITheme.yellow;
    return UITheme.rose;
  }

  /// Computes the memory-strength rows + summary for [instrumentId]
  /// (weakest skills first).
  static Map<String, dynamic> computeMemorySummary(String instrumentId,
      {int? nowUnix}) {
    final app = AppState.instance;
    final raw = app.getInstrumentProgress(instrumentId)['skill_memory'];
    final sm = raw is Map ? raw : const {};
    final ts = nowUnix ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final rows = <Map<String, dynamic>>[];
    int strong = 0;
    int fading = 0;
    for (final e in sm.entries) {
      if (e.value is! Map) continue;
      final entry = Map<String, dynamic>.from(e.value as Map);
      final decayed = AppState.computeDecayedStrength(entry, ts);
      if (decayed >= memoryStrongMin) {
        strong++;
      } else if (decayed >= memoryFadingMin) {
        fading++;
      }
      final cid = e.key.toString();
      rows.add({
        'concept_id': cid,
        'label': (entry['label'] ?? cid).toString(),
        'strength': decayed,
      });
    }
    rows.sort((a, b) {
      final sa = a['strength'] as double;
      final sb = b['strength'] as double;
      if ((sa - sb).abs() > 0.0001) return sa.compareTo(sb);
      return (a['concept_id'] as String).compareTo(b['concept_id'] as String);
    });
    final due = app.getDueReviewCount(instrumentId: instrumentId, nowUnix: ts);
    return {
      'total': rows.length,
      'strong': strong,
      'fading': fading,
      'due': due,
      'rows': rows,
    };
  }

  static String badgeIconId(String bid) {
    switch (bid) {
      case 'first_lesson':
        return 'play';
      case 'daily_pitch_hero':
        return 'practice';
      case 'streak_3':
      case 'streak_7':
        return 'streak';
      case 'pitch_perfect':
      case 'xp_300':
        return 'xp';
      case 'young_composer':
        return 'create';
      case 'songbook_star':
      case 'pop_star':
      case 'karaoke_star':
      case 'duet_partner':
      case 'songbird':
        return 'songs';
      case 'world_traveler':
      case 'multi_octave_pro':
      case 'scale_master':
        return 'learn';
      default:
        return 'progress';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final outerW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          final w = math.min(UITheme.maxContentWidth, outerW);
          // Self-scrolling root (PracticeHub/MainShell layout convention) so
          // the screen works standalone or inside any shell / IndexedStack.
          return SingleChildScrollView(
            key: const Key('badges_scroll'),
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
            child: Center(
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: UITheme.maxContentWidth),
                child: _BadgesBody(router: router, width: w),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BadgesBody extends StatelessWidget {
  const _BadgesBody({required this.router, required this.width});

  final MulingoRouter router;
  final double width;

  AppState get _app => AppState.instance;

  // Inner card content width (StorybookCard pads 18px on each side).
  double get _innerW => math.max(0.0, width - 36);

  @override
  Widget build(BuildContext context) {
    final p = _app.getActiveProfile();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildOverviewCard(p),
        const SizedBox(height: 16),
        _buildRhythmAndStatsCard(p),
        const SizedBox(height: 16),
        _buildMemoryCard(),
        const SizedBox(height: 16),
        _buildMasteryCard(context, p),
        const SizedBox(height: 16),
        _buildTrophyShelfCard(p),
        const SizedBox(height: 8),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Shared helpers
  // ---------------------------------------------------------------------------

  Widget _card({required Widget child, Key? key}) => StorybookCard(
        key: key,
        color: UITheme.bgSurface,
        borderColor: UITheme.borderHairline,
        radius: 20,
        child: child,
      );

  Text _heading(String text, double size, {Color color = UITheme.textDark}) =>
      Text(text, style: UITheme.displayStyle(size: size, color: color));

  Text _label(String text, double size,
          {Color color = UITheme.textMuted, bool bold = false, Key? key}) =>
      Text(
        text,
        key: key,
        style: bold
            ? UITheme.bodyBoldStyle(size: size, color: color)
            : UITheme.bodyStyle(size: size, color: color),
      );

  // ---------------------------------------------------------------------------
  // Card 1: Musician Overview & Daily Goal
  // ---------------------------------------------------------------------------

  Widget _buildOverviewCard(Map<String, dynamic> p) {
    final lvl = _app.getLevelInfo();
    final levelNum = (lvl['level'] as num?)?.toInt() ?? 1;
    final xpInLvl = (lvl['xp_in_level'] as num?)?.toInt() ?? 0;
    final xpForNext = (lvl['xp_for_next'] as num?)?.toInt() ?? 100;
    final totalXp = (p['xp'] as num?)?.toInt() ?? 0;
    final name = (p['name'] ?? 'Music Explorer').toString();
    final avatar = (p['avatar'] ?? 'pip').toString();

    final todayXp = _app.todayXp;
    final dailyGoal = _app.dailyXpGoal;
    final goalDone = _app.isDailyGoalComplete;

    final stackTop = _innerW < 540.0;
    final stackBars = _innerW < 640.0;

    final identity = Row(
      children: [
        AvatarBadgeWidget(avatar, key: const Key('badges_avatar'), size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$name · Level $levelNum',
                key: const Key('badges_player_name'),
                style: UITheme.displayStyle(size: 21),
              ),
              const SizedBox(height: 2),
              _label(
                '${math.max(0, xpForNext - xpInLvl)} XP to Level ${levelNum + 1} · $totalXp Total XP',
                13,
                key: const Key('badges_player_sub'),
              ),
            ],
          ),
        ),
      ],
    );

    final settingsBtn = StorybookSoftButton(
      key: const Key('badges_profile_settings_btn'),
      label: 'Profiles & Settings',
      onPressed: router.openProfile,
      tintBg: UITheme.bgSubtle,
      textColor: UITheme.textDark,
      fontSize: 13,
      radius: 14,
      height: stackTop ? 48 : 42,
      expand: stackTop,
      leading: const NavIconWidget('settings', size: 16, color: UITheme.textDark),
    );

    final levelBar = _barBlock(
      icon: const NavIconWidget('xp', size: 16, color: UITheme.yellowShadow),
      title: 'Level Progress',
      value: '$xpInLvl / $xpForNext XP',
      valueColor: UITheme.textMuted,
      ratio: xpInLvl / math.max(1, xpForNext),
      fill: UITheme.yellow,
      key: const Key('badges_level_bar'),
    );

    final goalBar = _barBlock(
      icon: goalDone
          ? const NavIconWidget('check', size: 16, color: UITheme.green)
          : const NavIconWidget('practice', size: 16, color: UITheme.blue),
      title: 'Daily Goal',
      value: goalDone
          ? '$todayXp / $dailyGoal XP · Met!'
          : '$todayXp / $dailyGoal XP',
      valueColor: goalDone ? UITheme.greenShadow : UITheme.textMuted,
      ratio: math.min(todayXp, dailyGoal) / math.max(1, dailyGoal),
      fill: goalDone ? UITheme.green : UITheme.blue,
      key: const Key('badges_goal_bar'),
    );

    return _card(
      key: const Key('badges_overview_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stackTop) ...[
            identity,
            const SizedBox(height: 12),
            settingsBtn,
          ] else
            Row(
              children: [
                Expanded(child: identity),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 176),
                  child: settingsBtn,
                ),
              ],
            ),
          const SizedBox(height: 14),
          if (stackBars) ...[
            levelBar,
            const SizedBox(height: 16),
            goalBar,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: levelBar),
                const SizedBox(width: 16),
                Expanded(child: goalBar),
              ],
            ),
        ],
      ),
    );
  }

  Widget _barBlock({
    required Widget icon,
    required String title,
    required String value,
    required Color valueColor,
    required double ratio,
    required Color fill,
    Key? key,
  }) {
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            icon,
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UITheme.bodyBoldStyle(size: 13),
              ),
            ),
            const SizedBox(width: 6),
            Text(value,
                style: UITheme.bodyStyle(size: 13, color: valueColor)),
          ],
        ),
        const SizedBox(height: 6),
        StorybookProgressBar(value: ratio, fillColor: fill, height: 14),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Card 2: 7-Day Rhythm + Stat Tiles
  // ---------------------------------------------------------------------------

  Widget _buildRhythmAndStatsCard(Map<String, dynamic> p) {
    final streak = (p['streak'] as num?)?.toInt() ?? 0;
    final days = _app.getRecent7Days();
    final daySep = _innerW < 520.0 ? 5.0 : 8.0;
    final singleLetter = _innerW < 500.0;

    final dayTiles = <Widget>[];
    for (int i = 0; i < days.length; i++) {
      if (i > 0) dayTiles.add(SizedBox(width: daySep));
      dayTiles.add(Expanded(child: _dayTile(days[i], i, singleLetter)));
    }

    final statCols = _innerW >= 860.0 ? 5 : (_innerW >= 500.0 ? 3 : 2);

    return _card(
      key: const Key('badges_rhythm_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _heading('7-Day Practice Rhythm', 18)),
              const SizedBox(width: 10),
              StorybookPill(
                key: const Key('badges_streak_pill'),
                text: streak > 0 ? '$streak-day streak' : 'Start your streak!',
                backgroundColor: UITheme.goldTint,
                textColor: UITheme.orangeShadow,
                fontSize: 12,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: dayTiles,
          ),
          const SizedBox(height: 14),
          storybookGrid(_buildStatTiles(p), statCols, hGap: 10, vGap: 10),
        ],
      ),
    );
  }

  Widget _dayTile(Map<String, dynamic> d, int index, bool singleLetter) {
    final met = d['met_goal'] == true;
    final practiced = d['practiced'] == true;
    final isToday = d['is_today'] == true;
    final dayXp = (d['xp'] as num?)?.toInt() ?? 0;
    final shortTxt = (d['day_short'] ?? 'Mon').toString();

    final bg = met
        ? UITheme.sageTint
        : (practiced ? UITheme.goldTint : UITheme.bgSubtle);
    var border = UITheme.borderHairline;
    if (isToday) {
      border = met
          ? UITheme.green
          : (practiced ? UITheme.orange : UITheme.blue);
    }

    Widget indicator;
    if (met) {
      indicator = const NavIconWidget('check', size: 20, color: UITheme.green);
    } else if (practiced) {
      indicator = Container(
        width: 14,
        height: 14,
        decoration: const BoxDecoration(
            color: UITheme.yellow, shape: BoxShape.circle),
      );
    } else {
      indicator = Container(
        width: 10,
        height: 10,
        decoration: const BoxDecoration(
            color: Color(0xFFDBD0BE), shape: BoxShape.circle),
      );
    }

    final xpText = dayXp > 0 ? '$dayXp XP' : (isToday ? 'Today' : '·');
    final xpColor = met
        ? UITheme.greenShadow
        : (practiced ? UITheme.orangeShadow : UITheme.textMuted);

    return Container(
      key: Key('badges_day_tile_$index'),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: isToday ? 2 : 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              singleLetter ? shortTxt.substring(0, 1) : shortTxt,
              maxLines: 1,
              style: isToday
                  ? UITheme.displayStyle(size: 12, color: UITheme.textDark)
                  : UITheme.bodyBoldStyle(size: 12, color: UITheme.textMuted),
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(height: 22, child: Center(child: indicator)),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              xpText,
              maxLines: 1,
              style: dayXp > 0
                  ? UITheme.bodyBoldStyle(size: 11, color: xpColor)
                  : UITheme.bodyStyle(size: 11, color: xpColor),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStatTiles(Map<String, dynamic> p) {
    // Sum completed lessons & earned stars across each instrument's isolated
    // progress (falls back to the legacy profile-level map).
    int totalLessons = 0;
    int totalStars = 0;
    final ip = p['instrument_progress'];
    if (ip is Map && ip.isNotEmpty) {
      for (final entry in ip.values) {
        if (entry is! Map) continue;
        final cl = entry['completed_lessons'];
        if (cl is! Map) continue;
        for (final l in cl.values) {
          if (l is Map) {
            final st = ((l['stars'] as num?)?.toInt() ?? 0).clamp(0, 3);
            if (st > 0) {
              totalLessons++;
              totalStars += st;
            }
          }
        }
      }
    } else {
      final completed = p['completed_lessons'];
      if (completed is Map) {
        totalLessons = completed.length;
        for (final e in completed.values) {
          if (e is Map) {
            totalStars += ((e['stars'] as num?)?.toInt() ?? 0).clamp(0, 3);
          }
        }
      }
    }

    return [
      _statTile('Total XP', '${(p['xp'] as num?)?.toInt() ?? 0}', 'xp',
          UITheme.yellowShadow),
      _statTile('Streak', '${(p['streak'] as num?)?.toInt() ?? 0}d', 'streak',
          UITheme.orange),
      _statTile('Best Streak', '${(p['best_streak'] as num?)?.toInt() ?? 0}d',
          'streak', UITheme.red),
      _statTile('Lessons', '$totalLessons', 'check', UITheme.green),
      _statTile('Stars', '$totalStars', 'progress', UITheme.blue),
    ];
  }

  Widget _statTile(String title, String val, String iconId, Color col) {
    return Container(
      key: Key('badges_stat_${title.toLowerCase().replaceAll(' ', '_')}'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: UITheme.bgSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: UITheme.borderHairline, width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                NavIconWidget(iconId, size: 18, color: col),
                const SizedBox(width: 6),
                Text(val, style: UITheme.displayStyle(size: 19)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title,
                maxLines: 1,
                style: UITheme.bodyStyle(size: 12, color: UITheme.textMuted)),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Card 2b: Memory Strength & Smart Review
  // ---------------------------------------------------------------------------

  Widget _buildMemoryCard() {
    final activeInst = _app.activeInstrument;
    final mod = InstrumentRegistry.getModuleOrNull(activeInst);
    final instName = mod != null
        ? (mod.getMetadata()['name'] ?? activeInst).toString()
        : capitalizeFirst(activeInst);

    final summary = BadgesScreen.computeMemorySummary(activeInst);
    final rows = (summary['rows'] as List).cast<Map<String, dynamic>>();
    final strong = summary['strong'] as int;
    final fading = summary['fading'] as int;
    final due = summary['due'] as int;
    final hasRows = rows.isNotEmpty;
    final itemCount = math.min(BadgesScreen.memoryMaxRows, rows.length);

    final maxCols = _innerW >= 1000.0 ? 3 : (_innerW >= 600.0 ? 2 : 1);
    final cols = math.max(1, math.min(math.max(1, itemCount), maxCols));
    final narrowCta = _innerW < 600.0;

    final cta = StorybookButton(
      key: const Key('badges_smart_review_btn'),
      label: due > 0
          ? 'Start Smart Review →  ($due due)'
          : 'Start Smart Review →',
      onPressed: router.startSmartReview,
      fillColor: UITheme.rose,
      shadowColor: UITheme.roseShadow,
      textColor: Colors.white,
      fontSize: 15,
      radius: 14,
      height: narrowCta ? 52 : 48,
      expand: narrowCta,
    );

    return _card(
      key: const Key('badges_memory_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const NavIconWidget('learn', size: 18, color: UITheme.rose),
              const SizedBox(width: 8),
              Expanded(
                  child: _heading('Memory Strength & Smart Review', 18)),
            ],
          ),
          const SizedBox(height: 12),
          _label(
            'How well your $instName skills are sticking. Review fading ones before they slip away.',
            13,
            key: const Key('badges_memory_sub'),
          ),
          if (hasRows) ...[
            const SizedBox(height: 12),
            Wrap(
              key: const Key('badges_memory_pills'),
              spacing: 8,
              runSpacing: 6,
              children: [
                StorybookPill(
                  key: const Key('badges_memory_strong'),
                  text: 'Strong: $strong',
                  backgroundColor: UITheme.sageTint,
                  textColor: UITheme.greenShadow,
                ),
                StorybookPill(
                  key: const Key('badges_memory_fading'),
                  text: 'Fading: $fading',
                  backgroundColor: UITheme.goldTint,
                  textColor: UITheme.yellowShadow,
                ),
                StorybookPill(
                  key: const Key('badges_memory_due'),
                  text: 'Due Now: $due',
                  backgroundColor:
                      due > 0 ? UITheme.rose : BadgesScreen.memoryRoseTint,
                  textColor: due > 0 ? Colors.white : UITheme.roseShadow,
                ),
              ],
            ),
            const SizedBox(height: 12),
            storybookGrid(
              [for (int i = 0; i < itemCount; i++) _memoryRow(rows[i])],
              cols,
              hGap: 10,
              vGap: 10,
            ),
          ] else ...[
            const SizedBox(height: 12),
            _label(
              'Complete a lesson or Smart Review to start building your long-term memory map!',
              14,
              key: const Key('badges_memory_empty'),
            ),
          ],
          const SizedBox(height: 12),
          if (narrowCta)
            cta
          else
            Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 240),
                child: cta,
              ),
            ),
        ],
      ),
    );
  }

  Widget _memoryRow(Map<String, dynamic> row) {
    final strength = (row['strength'] as num?)?.toDouble() ?? 0.0;
    final col = BadgesScreen.memoryTierColor(strength);
    final pct = (strength * 100.0).round();
    return Container(
      key: Key('badges_memory_row_${row['concept_id']}'),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        color: UITheme.bgSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: UITheme.borderHairline, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  (row['label'] ?? 'Skill').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.bodyBoldStyle(size: 14),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$pct%',
                style: UITheme.displayStyle(
                    size: 14, color: UITheme.darken(col, 0.25)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          StorybookProgressBar(value: pct / 100.0, fillColor: col, height: 8),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Card 3: Instrument Mastery
  // ---------------------------------------------------------------------------

  List<String> _shownInstruments(Map<String, dynamic> p) {
    final activeInst = _app.activeInstrument;
    final enabled = _app.enabledInstruments;
    final played = (p['instruments_played'] as List?) ?? const [];
    final instProg =
        p['instrument_progress'] is Map ? p['instrument_progress'] as Map : const {};
    // Show enabled instruments only (active first, then ones with progress, then remaining enabled)
    // so Progress stays clutter-free even when dozens of instrument modules exist.
    final shown = <String>[];
    if (enabled.contains(activeInst)) shown.add(activeInst);
    for (final iid in enabled) {
      if (!shown.contains(iid) &&
          (played.contains(iid) || instProg.containsKey(iid))) {
        shown.add(iid);
      }
    }
    for (final iid in enabled) {
      if (!shown.contains(iid)) shown.add(iid);
    }
    return shown;
  }

  Widget _buildMasteryCard(BuildContext context, Map<String, dynamic> p) {
    final shown = _shownInstruments(p);
    final totalCount = InstrumentRegistry.getAllIds().length;
    final maxCols = _innerW >= 880.0 ? 3 : (_innerW >= 560.0 ? 2 : 1);
    final cols = math.max(1, math.min(shown.length, maxCols));
    final activeInst = _app.activeInstrument;

    return _card(
      key: const Key('badges_mastery_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _heading('Instrument Mastery', 18)),
              const SizedBox(width: 8),
              StorybookSoftButton(
                key: const Key('badges_manage_inst_btn'),
                label: 'Manage (${shown.length}/$totalCount)',
                tintBg: UITheme.purpleTint,
                textColor: UITheme.purpleShadow,
                fontSize: 12.5,
                radius: 12,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                onPressed: () => InstrumentCatalogDialog.showManage(context),
              ),
            ],
          ),
          const SizedBox(height: 2),
          _label(
              shown.length < totalCount
                  ? 'Your rank, completed lessons, and stars across your ${shown.length} active instruments.'
                  : 'Your rank, completed lessons, and stars across all instruments.',
              13),
          const SizedBox(height: 12),
          storybookGrid(
            [for (final iid in shown) _masteryTile(iid, iid == activeInst)],
            cols,
            hGap: 12,
            vGap: 12,
          ),
        ],
      ),
    );
  }

  Widget _masteryTile(String iid, bool isActive) {
    final mod = InstrumentRegistry.getModule(iid);
    final info = mod.getMetadata();
    final instCol = info['color'] is Color ? info['color'] as Color : mod.color;
    final m = _app.getInstrumentMastery(iid);
    final bg = isActive ? UITheme.bgSurface : UITheme.bgSubtle;
    final border = isActive
        ? (Color.lerp(instCol, UITheme.borderHairline, 0.35) ?? instCol)
        : UITheme.borderHairline;
    final tint = Color.lerp(instCol, UITheme.bgSurface, 0.84) ?? UITheme.bgSurface;
    final percent = (m['percent'] as num?)?.toDouble() ?? 0.0;

    return StorybookCard(
      key: Key('badges_mastery_$iid'),
      color: bg,
      borderColor: border,
      radius: 16,
      elevated: isActive,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              InstrumentIconWidget(iid, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  (info['name'] ?? iid).toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.displayStyle(size: 16),
                ),
              ),
              const SizedBox(width: 6),
              StorybookPill(
                key: Key('badges_mastery_rank_$iid'),
                text: (m['rank_title'] ?? 'Starter').toString(),
                backgroundColor: tint,
                textColor: UITheme.darken(instCol, 0.24),
                fontSize: 11,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
            ],
          ),
          const SizedBox(height: 10),
          StorybookProgressBar(
              value: percent / 100.0, fillColor: instCol, height: 10),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${m['completed'] ?? 0}/${m['total'] ?? 0} · ★ ${m['stars'] ?? 0} · ${m['xp'] ?? 0} XP',
                  key: Key('badges_mastery_meta_$iid'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.bodyStyle(size: 12, color: UITheme.textMuted),
                ),
              ),
              const SizedBox(width: 8),
              StorybookSoftButton(
                key: Key('badges_mastery_continue_$iid'),
                label: 'Continue →',
                onPressed: () {
                  _app.setActiveInstrument(iid);
                  router.switchTab(MulingoRouter.tabLearn);
                },
                tintBg: tint,
                textColor: UITheme.darken(instCol, 0.22),
                fontSize: 13,
                radius: 12,
                height: 36,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Card 4: Trophy Shelf
  // ---------------------------------------------------------------------------

  Widget _buildTrophyShelfCard(Map<String, dynamic> p) {
    final catalog = AppState.getBadgeCatalog();
    final owned = (p['badges'] as List?) ?? const [];
    final unlocked = <String>[];
    final locked = <String>[];
    for (final bid in catalog.keys) {
      if (owned.contains(bid)) {
        unlocked.add(bid);
      } else {
        locked.add(bid);
      }
    }
    final ordered = [...unlocked, ...locked];
    final cols = _innerW >= 1040.0
        ? 4
        : (_innerW >= 740.0 ? 3 : (_innerW >= 480.0 ? 2 : 1));

    return _card(
      key: const Key('badges_trophy_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _heading('Trophy Shelf', 18)),
              const SizedBox(width: 10),
              StorybookPill(
                key: const Key('badges_trophy_count'),
                text: '${unlocked.length} / ${ordered.length} Unlocked',
                backgroundColor: UITheme.goldTint,
                textColor: UITheme.yellowShadow,
                fontSize: 12,
              ),
            ],
          ),
          const SizedBox(height: 12),
          storybookGrid(
            [
              for (final bid in ordered)
                _trophyTile(bid, catalog[bid]!, owned.contains(bid)),
            ],
            cols,
            hGap: 12,
            vGap: 12,
          ),
        ],
      ),
    );
  }

  Widget _trophyTile(String bid, Map<String, dynamic> info, bool unlocked) {
    final bcol = info['color'] is Color ? info['color'] as Color : UITheme.yellow;
    final goldBorder =
        Color.lerp(UITheme.yellow, UITheme.borderHairline, 0.35) ?? UITheme.yellow;
    final decoration = unlocked
        ? BoxDecoration(
            color: UITheme.bgSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              top: BorderSide(color: goldBorder, width: 2),
              left: BorderSide(color: goldBorder, width: 1.2),
              right: BorderSide(color: goldBorder, width: 1.2),
              bottom: BorderSide(color: goldBorder, width: 1.2),
            ),
            boxShadow: const [
              BoxShadow(
                  color: UITheme.shadowWarm,
                  blurRadius: 10,
                  offset: Offset(0, 3)),
            ],
          )
        : BoxDecoration(
            color: UITheme.bgSubtle,
            borderRadius: BorderRadius.circular(16),
            border: const Border(
              bottom: BorderSide(color: UITheme.borderHairline, width: 1),
            ),
          );
    final mutedDesc = UITheme.textMuted.withValues(alpha: 0.85);

    return Container(
      key: Key('badges_trophy_$bid'),
      padding: const EdgeInsets.all(12),
      decoration: decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: unlocked ? bcol : const Color(0xFFE5DAC7),
                  shape: BoxShape.circle,
                ),
                child: unlocked
                    ? NavIconWidget(BadgesScreen.badgeIconId(bid),
                        size: 18, color: Colors.white)
                    : const NavIconWidget('lock',
                        size: 16, color: UITheme.textMuted),
              ),
              const Spacer(),
              if (unlocked)
                const NavIconWidget('check', size: 16, color: UITheme.green)
              else
                Text('Locked',
                    style:
                        UITheme.bodyStyle(size: 11, color: UITheme.textMuted)),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            (info['title'] ?? '').toString(),
            style: UITheme.displayStyle(
                size: 15,
                color: unlocked ? UITheme.textDark : UITheme.textMuted),
          ),
          const SizedBox(height: 7),
          Text(
            (info['desc'] ?? '').toString(),
            style: UITheme.bodyStyle(
                size: 12, color: unlocked ? UITheme.textMuted : mutedDesc),
          ),
        ],
      ),
    );
  }
}

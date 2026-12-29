import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/ui_theme.dart';
import '../state/app_state.dart';
import 'celebration_particles.dart';
import 'mascot_widget.dart';
import 'nav_icon_widget.dart';

/// End-of-lesson celebration & progression summary (1:1 port of Godot
/// `LessonSummaryView`).
///
/// Renders confetti ([CelebrationParticles]), an excited companion, a 1–3 golden
/// star rating, `+XP` / `+Gems` / Accuracy / Streak pills, Level & Daily Goal
/// progress meters (with a "Daily Goal Complete!" pill when reached), the
/// **Skills Strengthened Today** spaced-repetition chips, newly unlocked badge
/// pills, and `NEXT LESSON →` / `BACK TO PATH` CTAs.
class LessonSummaryView extends StatefulWidget {
  const LessonSummaryView({
    super.key,
    this.sessionTitle = 'Lesson',
    this.sessionId = '',
    this.instrumentId,
    this.accuracy = 1.0,
    this.stars = 1,
    this.xpEarned = 35,
    this.gemsEarned = 15,
    this.streak = 1,
    this.todayXp,
    this.dailyXpGoal,
    this.dailyGoalReached,
    this.leveledUp = false,
    this.newBadges = const <String>[],
    this.practicedSkills = const <Map<String, dynamic>>[],
    this.nextLesson,
    this.isDailyPitch = false,
    this.celebrate = true,
    this.onNextLesson,
    this.onFinish,
  });

  /// Builds the view from a Godot-style `show_summary(params)` dictionary
  /// (`outcome`, `accuracy`, `total_xp`, `base_gems`, `session_title`,
  /// `session_id`, `instrument_id`, `is_daily_pitch`, `session_skills`).
  factory LessonSummaryView.fromParams(
    Map<String, dynamic> params, {
    Key? key,
    void Function(Map<String, dynamic> nextLesson)? onNextLesson,
    VoidCallback? onFinish,
  }) {
    final outcome = params['outcome'] is Map
        ? Map<String, dynamic>.from(params['outcome'] as Map)
        : <String, dynamic>{};
    final rawSkills = params['session_skills'] ?? params['practiced_skills'];
    return LessonSummaryView(
      key: key,
      sessionTitle: '${params['session_title'] ?? 'Lesson'}',
      sessionId: '${params['session_id'] ?? ''}',
      instrumentId: params['instrument_id']?.toString(),
      accuracy: (params['accuracy'] as num?)?.toDouble() ?? 1.0,
      stars: (outcome['stars'] as num?)?.toInt() ?? 1,
      xpEarned: (params['total_xp'] as num?)?.toInt() ?? 35,
      gemsEarned: (params['base_gems'] as num?)?.toInt() ?? 15,
      streak: (outcome['streak'] as num?)?.toInt() ?? 1,
      todayXp: (outcome['today_xp'] as num?)?.toInt(),
      dailyXpGoal: (outcome['daily_xp_goal'] as num?)?.toInt(),
      dailyGoalReached: outcome['daily_goal_reached'] as bool?,
      leveledUp: outcome['leveled_up'] == true,
      newBadges: [
        if (outcome['new_badges'] is List)
          for (final b in outcome['new_badges'] as List) '$b',
      ],
      practicedSkills: [
        if (rawSkills is List)
          for (final s in rawSkills)
            if (s is Map) Map<String, dynamic>.from(s),
      ],
      nextLesson: params['next_lesson'] is Map
          ? Map<String, dynamic>.from(params['next_lesson'] as Map)
          : null,
      isDailyPitch: params['is_daily_pitch'] == true,
      onNextLesson: onNextLesson,
      onFinish: onFinish,
    );
  }

  final String sessionTitle;
  final String sessionId;
  final String? instrumentId;
  final double accuracy;
  final int stars;
  final int xpEarned;
  final int gemsEarned;
  final int streak;
  final int? todayXp;
  final int? dailyXpGoal;
  final bool? dailyGoalReached;
  final bool leveledUp;
  final List<String> newBadges;

  /// `[{concept_id, kind, label, correct, strength (0–1 or 0–100)}]`. When
  /// empty, the most recently practiced SRS `skill_memory` entries are shown.
  final List<Map<String, dynamic>> practicedSkills;

  /// Explicit following lesson; when null (and not Daily Pitch) it is resolved
  /// via [AppState.getFollowingLesson].
  final Map<String, dynamic>? nextLesson;
  final bool isDailyPitch;
  final bool celebrate;
  final void Function(Map<String, dynamic> nextLesson)? onNextLesson;
  final VoidCallback? onFinish;

  static const int skillsMaxShown = 4;
  static const int skillLabelMaxChars = 22;
  static const Color skillRoseTint = Color(0xFFF9EEF2);
  static const String skillsTitle = 'Skills Strengthened Today';

  /// Strength tiers shared by chips: sage (>= 70%), honey (45–69%), rose (< 45%).
  static String skillStrengthTier(double strength) {
    if (strength >= 0.70) return 'strong';
    if (strength >= 0.45) return 'fading';
    return 'review';
  }

  static double normalizeStrength(dynamic raw) {
    double s = raw is num ? raw.toDouble() : 0.5;
    if (s > 1.0) s = s / 100.0;
    return s.clamp(0.0, 1.0);
  }

  static String shortSkillLabel(String label) {
    var t = label.trim();
    if (t.length > skillLabelMaxChars) {
      t = '${t.substring(0, skillLabelMaxChars - 1).trim()}…';
    }
    return t;
  }

  /// Resolves the skills to celebrate: explicit [practicedSkills] first, else
  /// the most-recently-practiced `skill_memory` entries for [instrumentId].
  static List<Map<String, dynamic>> resolveSessionSkills(
    List<Map<String, dynamic>> practiced,
    String instrumentId,
  ) {
    final out = <Map<String, dynamic>>[];
    final seen = <String, int>{};
    for (final item in practiced) {
      final cid = '${item['concept_id'] ?? item['label'] ?? ''}'.trim();
      final label = '${item['label'] ?? cid}'.trim();
      if (label.isEmpty) continue;
      final key = cid.isNotEmpty ? cid : label;
      final existing = seen[key];
      if (existing != null) {
        out[existing]['strength'] =
            normalizeStrength(item['strength'] ?? out[existing]['strength']);
        out[existing]['correct'] = item['correct'] ?? out[existing]['correct'];
        continue;
      }
      seen[key] = out.length;
      out.add({
        'concept_id': cid,
        'kind': '${item['kind'] ?? ''}',
        'label': label,
        'correct': item['correct'] != false,
        'strength': normalizeStrength(item['strength'] ?? 0.5),
      });
    }
    if (out.isNotEmpty) {
      return out.length > skillsMaxShown ? out.sublist(0, skillsMaxShown) : out;
    }

    final prog = AppState.instance.getInstrumentProgress(instrumentId);
    final sm = prog['skill_memory'];
    if (sm is! Map) return out;
    final nowTs = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final recent = <Map<String, dynamic>>[];
    sm.forEach((rawCid, rawE) {
      if (rawE is! Map) return;
      final e = Map<String, dynamic>.from(rawE);
      final lastTs = (e['last_ts'] as num?)?.toInt() ?? 0;
      if (lastTs <= 0) return;
      final cidS = '$rawCid';
      recent.add({
        'concept_id': cidS,
        'kind': '${e['kind'] ?? ''}',
        'label': '${e['label'] ?? cidS}',
        'correct': ((e['hits'] as num?)?.toInt() ?? 0) >=
            ((e['misses'] as num?)?.toInt() ?? 0),
        'strength': AppState.computeDecayedStrength(e, nowTs),
        'last_ts': lastTs,
      });
    });
    recent.sort((a, b) {
      final la = a['last_ts'] as int;
      final lb = b['last_ts'] as int;
      if (la != lb) return lb.compareTo(la);
      return '${a['concept_id']}'.compareTo('${b['concept_id']}');
    });
    for (int i = 0; i < math.min(skillsMaxShown, recent.length); i++) {
      out.add(recent[i]..remove('last_ts'));
    }
    return out;
  }

  @override
  State<LessonSummaryView> createState() => LessonSummaryViewState();
}

class LessonSummaryViewState extends State<LessonSummaryView> {
  final CelebrationController _confetti = CelebrationController();
  late List<Map<String, dynamic>> _skills;
  late Map<String, dynamic> _next;
  String _skillsFooter = '';

  List<Map<String, dynamic>> get skillsShown =>
      [for (final s in _skills) Map<String, dynamic>.from(s)];
  String get skillsFooterText => _skillsFooter;
  Map<String, dynamic> get nextLesson => Map<String, dynamic>.from(_next);

  String get _instrumentId =>
      widget.instrumentId ?? AppState.instance.activeInstrument;

  @override
  void initState() {
    super.initState();
    _resolve();
    if (widget.celebrate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _confetti.burst(count: 46);
      });
    }
  }

  @override
  void didUpdateWidget(covariant LessonSummaryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _resolve();
  }

  void _resolve() {
    _skills = LessonSummaryView.resolveSessionSkills(
        widget.practicedSkills, _instrumentId);
    if (widget.isDailyPitch) {
      _next = {};
    } else if (widget.nextLesson != null) {
      _next = Map<String, dynamic>.from(widget.nextLesson!);
    } else {
      _next = AppState.instance
          .getFollowingLesson(widget.sessionId, _instrumentId);
    }
    final due = AppState.instance.getDueReviewCount(instrumentId: _instrumentId);
    _skillsFooter = due > 0
        ? '$due ${due == 1 ? 'skill' : 'skills'} ready for Smart Review!'
        : 'Smart Review will remind you before these fade.';
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: UITheme.bgMain,
      child: LayoutBuilder(builder: (context, constraints) {
        final vpW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final smallMob = vpW < UITheme.breakpointSmallPhone;
        final isMob = vpW < UITheme.breakpointMobile;
        return Stack(
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                key: const Key('summary_scroll'),
                padding: EdgeInsets.fromLTRB(
                  smallMob ? 10 : 12,
                  smallMob ? 12 : 18,
                  smallMob ? 10 : 12,
                  smallMob ? 14 : 18,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: _buildCard(smallMob, isMob),
                  ),
                ),
              ),
            ),
            Positioned.fill(child: CelebrationParticles(controller: _confetti)),
          ],
        );
      }),
    );
  }

  Widget _buildCard(bool smallMob, bool isMob) {
    final gap = smallMob ? 10.0 : 12.0;
    final padH = smallMob ? 14.0 : (isMob ? 16.0 : 26.0);
    return Container(
      key: const Key('summary_card'),
      padding: EdgeInsets.fromLTRB(
          padH, smallMob ? 16 : 20, padH, smallMob ? 18 : 22),
      decoration: BoxDecoration(
        color: UITheme.bgSurface,
        borderRadius: BorderRadius.circular(24),
        border: const Border(
          top: BorderSide(color: UITheme.yellow, width: 2),
          left: BorderSide(color: UITheme.yellow, width: 2),
          right: BorderSide(color: UITheme.yellow, width: 2),
          bottom: BorderSide(color: UITheme.yellow, width: 4),
        ),
        boxShadow: const [
          BoxShadow(color: UITheme.shadowWarm, blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: MascotWidget(
              mood: 'excited',
              size: smallMob ? 74 : (isMob ? 86 : 104),
              tappable: false,
            ),
          ),
          SizedBox(height: gap),
          Text(
            widget.isDailyPitch ? 'Daily Pitch Complete!' : 'Lesson Complete!',
            textAlign: TextAlign.center,
            style: UITheme.displayStyle(
              size: smallMob ? 24 : (isMob ? 26 : 30),
              color: UITheme.greenShadow,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.sessionTitle,
            textAlign: TextAlign.center,
            style: UITheme.bodyStyle(size: 16, color: UITheme.textMuted),
          ),
          SizedBox(height: gap),
          _buildStars(smallMob),
          SizedBox(height: gap),
          _buildRewardPills(),
          SizedBox(height: gap),
          _buildProgressBox(smallMob, isMob),
          if (_skills.isNotEmpty) ...[
            SizedBox(height: gap),
            _buildSkillsCard(smallMob),
          ],
          if (widget.newBadges.isNotEmpty) ...[
            SizedBox(height: gap),
            _buildBadgesCard(),
          ],
          SizedBox(height: gap + 2),
          _buildActions(smallMob),
        ],
      ),
    );
  }

  Widget _buildStars(bool smallMob) {
    final n = widget.stars.clamp(0, 3);
    final sz = smallMob ? 40.0 : 46.0;
    return Row(
      key: const Key('summary_stars'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Icon(
              i < n ? Icons.star_rounded : Icons.star_outline_rounded,
              key: Key(i < n ? 'summary_star_filled_$i' : 'summary_star_empty_$i'),
              size: sz,
              color: i < n ? UITheme.yellow : UITheme.borderSoft,
              shadows: i < n
                  ? const [Shadow(color: UITheme.yellowShadow, offset: Offset(0, 2))]
                  : null,
            ),
          ),
      ],
    );
  }

  Widget _buildRewardPills() {
    const fs = 16.0;
    const pad = EdgeInsets.symmetric(horizontal: 14, vertical: 7);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        StorybookPill(
          text: '+${widget.xpEarned} XP',
          backgroundColor: UITheme.goldTint,
          textColor: UITheme.yellowShadow,
          fontSize: fs,
          padding: pad,
          leading: const NavIconWidget('xp', size: 16, color: UITheme.yellowShadow),
        ),
        StorybookPill(
          text: '+${widget.gemsEarned} Gems',
          backgroundColor: UITheme.skyTint,
          textColor: UITheme.blueShadow,
          fontSize: fs,
          padding: pad,
          leading: const NavIconWidget('gems', size: 16, color: UITheme.blueShadow),
        ),
        StorybookPill(
          text: '${(widget.accuracy.clamp(0.0, 1.0) * 100).round()}% Accuracy',
          backgroundColor: UITheme.sageTint,
          textColor: UITheme.greenShadow,
          fontSize: fs,
          padding: pad,
          leading: const NavIconWidget('check', size: 16, color: UITheme.greenShadow),
        ),
        StorybookPill(
          text: '${widget.streak}-Day Streak',
          backgroundColor: const Color(0xFFFDF0E6),
          textColor: UITheme.orangeShadow,
          fontSize: fs,
          padding: pad,
          leading: const NavIconWidget('streak', size: 16, color: UITheme.orangeShadow),
        ),
      ],
    );
  }

  Widget _meterHeader({
    required String icon,
    required Color iconColor,
    required String label,
    required String value,
    required Color valueColor,
    Widget? inlinePill,
  }) {
    return Row(
      children: [
        NavIconWidget(icon, size: 18, color: iconColor),
        const SizedBox(width: 6),
        Expanded(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UITheme.bodyBoldStyle(size: 16)),
        ),
        if (inlinePill != null) ...[inlinePill, const SizedBox(width: 6)],
        Text(value, style: UITheme.bodyBoldStyle(size: 15, color: valueColor)),
      ],
    );
  }

  Widget _buildProgressBox(bool smallMob, bool isMob) {
    final lvl = AppState.instance.getLevelInfo();
    final xpIn = (lvl['xp_in_level'] as num?)?.toInt() ?? 0;
    final xpNext = math.max(1, (lvl['xp_for_next'] as num?)?.toInt() ?? 100);
    final todayXp = widget.todayXp ?? AppState.instance.todayXp;
    final goal = math.max(1, widget.dailyXpGoal ?? AppState.instance.dailyXpGoal);
    final reached = widget.dailyGoalReached ?? todayXp >= goal;
    final leveled = widget.leveledUp;

    const levelUpPill = StorybookPill(
      key: Key('summary_level_up_pill'),
      text: 'LEVEL UP!',
      backgroundColor: UITheme.yellow,
      textColor: UITheme.textDark,
      fontSize: 12,
    );
    const goalPill = StorybookPill(
      key: Key('summary_goal_complete_pill'),
      text: 'Daily Goal Complete!',
      backgroundColor: UITheme.green,
      textColor: Colors.white,
      fontSize: 12,
    );

    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: smallMob ? 12 : 14, vertical: smallMob ? 10 : 12),
      decoration: BoxDecoration(
        color: UITheme.bgSubtle,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: UITheme.borderHairline, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _meterHeader(
            icon: 'xp',
            iconColor: UITheme.yellowShadow,
            label: 'Level ${(lvl['level'] as num?)?.toInt() ?? 1}',
            value: '$xpIn / $xpNext XP',
            valueColor: UITheme.textMuted,
            inlinePill: leveled && !isMob ? levelUpPill : null,
          ),
          if (leveled && isMob) ...[
            const SizedBox(height: 6),
            const Align(alignment: Alignment.centerLeft, child: levelUpPill),
          ],
          const SizedBox(height: 8),
          StorybookProgressBar(
            value: xpIn / xpNext,
            fillColor: leveled ? UITheme.yellow : UITheme.blue,
            height: 14,
          ),
          SizedBox(height: smallMob ? 10 : 12),
          _meterHeader(
            icon: reached ? 'check' : 'practice',
            iconColor: reached ? UITheme.green : UITheme.orange,
            label: 'Daily Goal',
            value: '$todayXp / $goal XP',
            valueColor: reached ? UITheme.greenShadow : UITheme.textMuted,
            inlinePill: reached && !isMob ? goalPill : null,
          ),
          if (reached && isMob) ...[
            const SizedBox(height: 6),
            const Align(alignment: Alignment.centerLeft, child: goalPill),
          ],
          const SizedBox(height: 8),
          StorybookProgressBar(
            key: const Key('summary_goal_bar'),
            value: math.min(todayXp, goal) / goal,
            fillColor: reached ? UITheme.green : UITheme.orange,
            height: 14,
          ),
        ],
      ),
    );
  }

  Widget _skillChip(Map<String, dynamic> skill, int index, bool smallMob) {
    final strength = (skill['strength'] as num?)?.toDouble() ?? 0.5;
    final tier = LessonSummaryView.skillStrengthTier(strength);
    Color bg = UITheme.sageTint;
    Color fg = UITheme.greenShadow;
    Color dot = UITheme.green;
    if (tier == 'fading') {
      bg = UITheme.goldTint;
      fg = UITheme.yellowShadow;
      dot = UITheme.yellow;
    } else if (tier == 'review') {
      bg = LessonSummaryView.skillRoseTint;
      fg = UITheme.roseShadow;
      dot = UITheme.rose;
    }
    final label =
        '${LessonSummaryView.shortSkillLabel('${skill['label'] ?? 'Skill'}')} · ${(strength * 100).round()}%';
    return Container(
      key: Key('summary_skill_chip_$index'),
      padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Color.lerp(dot, UITheme.borderHairline, 0.55)!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UITheme.bodyBoldStyle(size: smallMob ? 14 : 13, color: fg),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkillsCard(bool smallMob) {
    final due = _skillsFooter.contains('ready');
    return Container(
      key: const Key('summary_skills_card'),
      padding: EdgeInsets.symmetric(
          horizontal: smallMob ? 12 : 14, vertical: smallMob ? 10 : 12),
      decoration: BoxDecoration(
        color: UITheme.bgSubtle,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: UITheme.borderHairline, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const NavIconWidget('learn', size: 18, color: UITheme.greenShadow),
              const SizedBox(width: 6),
              Expanded(
                child: Text(LessonSummaryView.skillsTitle,
                    style: UITheme.bodyBoldStyle(size: 16)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (int i = 0; i < _skills.length; i++)
                _skillChip(_skills[i], i, smallMob),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _skillsFooter,
            style: due
                ? UITheme.bodyBoldStyle(size: 13, color: UITheme.roseShadow)
                : UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgesCard() {
    final catalog = AppState.getBadgeCatalog();
    return Container(
      key: const Key('summary_badges_card'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: UITheme.goldTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: Color.lerp(UITheme.yellow, UITheme.borderHairline, 0.4)!,
            width: 1.2),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const NavIconWidget('progress', size: 18, color: UITheme.yellowShadow),
              const SizedBox(width: 6),
              Flexible(
                child: Text('New Trophy Unlocked!',
                    style: UITheme.displayStyle(size: 15, color: UITheme.yellowShadow)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final bid in widget.newBadges)
                if (catalog.containsKey(bid))
                  StorybookPill(
                    text: '${catalog[bid]!['title'] ?? bid}',
                    backgroundColor: catalog[bid]!['color'] is Color
                        ? catalog[bid]!['color'] as Color
                        : UITheme.yellow,
                    fontSize: 12,
                  ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActions(bool smallMob) {
    final hasNext = _next.isNotEmpty;
    void finish() => widget.onFinish?.call();
    if (hasNext) {
      final title = '${_next['title'] ?? 'Continue'}';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StorybookButton(
            key: const Key('summary_next_btn'),
            label: 'NEXT LESSON →  $title',
            onPressed: () => widget.onNextLesson
                ?.call(Map<String, dynamic>.from(_next)),
            fillColor: UITheme.green,
            shadowColor: UITheme.greenShadow,
            fontSize: 17,
            height: 56,
            expand: true,
          ),
          SizedBox(height: smallMob ? 8 : 10),
          StorybookOutlineButton(
            key: const Key('summary_back_btn'),
            label: 'BACK TO PATH',
            onPressed: finish,
            fontSize: 16,
            height: 48,
            expand: true,
          ),
        ],
      );
    }
    return StorybookButton(
      key: const Key('summary_back_btn'),
      label: widget.isDailyPitch ? 'DONE' : 'BACK TO PATH',
      onPressed: finish,
      fillColor: UITheme.green,
      shadowColor: UITheme.greenShadow,
      fontSize: 17,
      height: smallMob ? 56 : 52,
      expand: true,
    );
  }
}

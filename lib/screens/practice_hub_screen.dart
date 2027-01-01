import 'package:flutter/material.dart';

import '../core/ui_theme.dart';
import 'daily_pitch_screen.dart';
import 'navigation_callbacks.dart';
import 'practice_studio_screen.dart';
import 'screen_helpers.dart';
import 'sight_reading_sprint_screen.dart';
import 'theory_screen.dart';

/// Unified "Practice" Hub combining:
///  1. Daily Pitch      (ear training, live mic pitch drills & vocal warm-ups)
///  2. Sight-Read       (60s Sight-Reading Sprint & Weak-Notes Focus Trainer)
///  3. Free Studio      (multi-instrument sandbox, chords, scales & intonation tools)
///  4. Compose & Scales (Melody Composer & 9 World Cultural Scales)
///
/// Sub-screens live in an [IndexedStack] so switching tabs is instant; inactive
/// tabs keep their state (including unsaved composer melodies) with muted tickers.
class PracticeHubScreen extends StatefulWidget {
  const PracticeHubScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.subtabNotifier,
    this.onLaunchDailyPitch,
    this.onCelebrate,
  });

  final MulingoRouter router;

  /// Optional external sub-tab controller (`MulingoRouter.practiceSub*`).
  final ValueNotifier<int>? subtabNotifier;

  /// Optional mode-aware Daily Pitch launcher forwarded to [DailyPitchScreen].
  final ValueChanged<String>? onLaunchDailyPitch;

  /// Optional celebration callback forwarded to [TheoryScreen] (Melody Composer).
  final VoidCallback? onCelebrate;

  static const List<Map<String, dynamic>> modeDefs = [
    {'id': 'daily', 'label': 'Daily Pitch', 'short': 'Daily', 'color': UITheme.blue},
    {'id': 'sprint', 'label': 'Sight-Read', 'short': 'Sprint', 'color': UITheme.teal},
    {'id': 'studio', 'label': 'Free Studio', 'short': 'Studio', 'color': UITheme.purple},
    {'id': 'compose', 'label': 'Compose & Scales', 'short': 'Compose', 'color': UITheme.orange},
  ];

  @override
  State<PracticeHubScreen> createState() => PracticeHubScreenState();
}

class PracticeHubScreenState extends State<PracticeHubScreen> {
  final GlobalKey<DailyPitchScreenState> dailyKey = GlobalKey<DailyPitchScreenState>();
  final GlobalKey<SightReadingSprintScreenState> sprintKey = GlobalKey<SightReadingSprintScreenState>();
  final GlobalKey<PracticeStudioScreenState> studioKey = GlobalKey<PracticeStudioScreenState>();
  final GlobalKey<TheoryScreenState> theoryKey = GlobalKey<TheoryScreenState>();

  int _activeIndex = MulingoRouter.practiceSubDailyPitch;

  int get activeIndex => _activeIndex;
  String get activeMode => PracticeHubScreen.modeDefs[_activeIndex]['id'] as String;

  @override
  void initState() {
    super.initState();
    final n = widget.subtabNotifier;
    if (n != null) {
      _activeIndex = n.value.clamp(0, PracticeHubScreen.modeDefs.length - 1);
      n.addListener(_onExternalSubtab);
    }
  }

  @override
  void didUpdateWidget(covariant PracticeHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subtabNotifier != widget.subtabNotifier) {
      oldWidget.subtabNotifier?.removeListener(_onExternalSubtab);
      widget.subtabNotifier?.addListener(_onExternalSubtab);
    }
  }

  @override
  void dispose() {
    widget.subtabNotifier?.removeListener(_onExternalSubtab);
    super.dispose();
  }

  void _onExternalSubtab() {
    final v = widget.subtabNotifier?.value;
    if (v != null && v != _activeIndex) selectIndex(v);
  }

  /// Selects a sub-mode by id (`daily` | `sprint` | `studio` | `compose`).
  void selectMode(String modeId) {
    final idx = PracticeHubScreen.modeDefs.indexWhere((m) => m['id'] == modeId);
    selectIndex(idx < 0 ? 0 : idx);
  }

  /// Opens the Compose & Scales sub-tab directly on Melody Composer.
  void openCompose() {
    selectIndex(MulingoRouter.practiceSubCompose);
    theoryKey.currentState?.selectSubtab(TheoryScreen.subtabCompose);
  }

  /// Opens the Compose & Scales sub-tab directly on World Cultural Scales.
  void openWorldScales() {
    selectIndex(MulingoRouter.practiceSubCompose);
    theoryKey.currentState?.selectSubtab(TheoryScreen.subtabWorld);
  }

  void selectIndex(int index) {
    final target = index.clamp(0, PracticeHubScreen.modeDefs.length - 1);
    stopAll();
    setState(() => _activeIndex = target);
    final n = widget.subtabNotifier;
    if (n != null && n.value != target) n.value = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refresh();
    });
  }

  /// Refreshes every sub-screen (re-reads AppState active instrument, XP, etc.).
  void refresh() {
    dailyKey.currentState?.refresh();
    sprintKey.currentState?.refresh();
    studioKey.currentState?.refresh();
  }

  /// Stops all mic tests, sprints, metronome, drones & composer playback.
  void stopAll() {
    dailyKey.currentState?.stopMicTest();
    sprintKey.currentState?.stopSprint();
    studioKey.currentState?.stopAllMics();
    theoryKey.currentState?.stopPlayback();
  }

  Widget _buildTabs(double w) {
    final smallMob = w < UITheme.breakpointSmallPhone;
    final ultraNarrow = w < 400.0;
    final fontSize = ultraNarrow ? 14.5 : (smallMob ? 15.0 : 14.0);
    final btnH = smallMob ? 48.0 : 42.0;
    return storybookSegmentedTray(
      key: const Key('practice_hub_tabs'),
      padding: EdgeInsets.all(smallMob ? 4 : 5),
      gap: smallMob ? 4 : 6,
      children: [
        for (var i = 0; i < PracticeHubScreen.modeDefs.length; i++)
          _buildTabButton(
            i,
            smallMob: smallMob,
            fontSize: fontSize,
            btnH: btnH,
          ),
      ],
    );
  }

  Widget _buildTabButton(
    int index, {
    required bool smallMob,
    required double fontSize,
    required double btnH,
  }) {
    final def = PracticeHubScreen.modeDefs[index];
    final accent = def['color'] as Color;
    final active = index == _activeIndex;
    final label = (smallMob ? def['short'] : def['label']) as String;
    final fg = active
        ? (accent.computeLuminance() > 0.65 ? UITheme.textDark : Colors.white)
        : UITheme.textMuted;
    return Material(
      key: Key('practice_tab_${def['id']}'),
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: btnH, minWidth: double.infinity),
        child: Ink(
          decoration: BoxDecoration(
            color: active ? accent : UITheme.bgSubtle,
            borderRadius: BorderRadius.circular(12),
            border: active
                ? Border(
                    bottom: BorderSide(
                      color: UITheme.darken(accent, 0.2),
                      width: 2.2,
                    ),
                  )
                : Border.all(color: Colors.transparent, width: 1),
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: UITheme.shadowWarm,
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => selectIndex(index),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                smallMob ? 5 : 12,
                active ? 7 : 6,
                smallMob ? 5 : 12,
                active ? 5 : 6,
              ),
              child: Center(
                heightFactor: 1.0,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: UITheme.displayStyle(
                    size: fontSize,
                    color: fg,
                    weight: active ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabChild(int index, Widget child) {
    final active = index == _activeIndex;
    return Visibility.maintain(
      visible: active,
      child: TickerMode(enabled: active, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.hasBoundedWidth ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
      final stack = IndexedStack(
        key: const Key('practice_hub_stack'),
        index: _activeIndex,
        sizing: StackFit.expand,
        children: [
          _tabChild(
            0,
            DailyPitchScreen(key: dailyKey, router: widget.router, onLaunchDailyPitch: widget.onLaunchDailyPitch),
          ),
          _tabChild(1, SightReadingSprintScreen(key: sprintKey, router: widget.router)),
          _tabChild(2, PracticeStudioScreen(key: studioKey, router: widget.router)),
          _tabChild(
            3,
            TheoryScreen(
              key: theoryKey,
              router: widget.router,
              showTrackTab: false,
              onCelebrationRequested: widget.onCelebrate,
            ),
          ),
        ],
      );
      final bounded = constraints.hasBoundedHeight;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTabs(w),
          const SizedBox(height: 10),
          if (bounded)
            Expanded(child: stack)
          else
            SizedBox(height: MediaQuery.sizeOf(context).height, child: stack),
        ],
      );
    });
  }
}

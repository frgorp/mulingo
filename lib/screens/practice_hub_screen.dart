import 'package:flutter/material.dart';

import '../core/ui_theme.dart';
import 'daily_pitch_screen.dart';
import 'navigation_callbacks.dart';
import 'practice_studio_screen.dart';
import 'sight_reading_sprint_screen.dart';

/// Unified "Practice" Hub (1:1 port of Godot `PracticeHubScreen`) combining:
///  1. Daily Pitch  (ear training, live mic pitch drills & vocal warm-ups)
///  2. Sight-Read   (60s Sight-Reading Sprint & Weak-Notes Focus Trainer)
///  3. Free Studio  (9-instrument sandbox, chords, scales & intonation tools)
///
/// Sub-screens live in an [IndexedStack] so switching tabs is instant; inactive
/// tabs keep their state but have tickers muted.
class PracticeHubScreen extends StatefulWidget {
  const PracticeHubScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.subtabNotifier,
    this.onLaunchDailyPitch,
  });

  final MulingoRouter router;

  /// Optional external sub-tab controller (`MulingoRouter.practiceSub*`).
  final ValueNotifier<int>? subtabNotifier;

  /// Optional mode-aware Daily Pitch launcher forwarded to [DailyPitchScreen].
  final ValueChanged<String>? onLaunchDailyPitch;

  static const List<Map<String, dynamic>> modeDefs = [
    {'id': 'daily', 'label': 'Daily Pitch', 'short': 'Daily', 'color': UITheme.blue},
    {'id': 'sprint', 'label': 'Sight-Read', 'short': 'Sight-Read', 'color': UITheme.teal},
    {'id': 'studio', 'label': 'Free Studio', 'short': 'Studio', 'color': UITheme.purple},
  ];

  @override
  State<PracticeHubScreen> createState() => PracticeHubScreenState();
}

class PracticeHubScreenState extends State<PracticeHubScreen> {
  final GlobalKey<DailyPitchScreenState> dailyKey = GlobalKey<DailyPitchScreenState>();
  final GlobalKey<SightReadingSprintScreenState> sprintKey = GlobalKey<SightReadingSprintScreenState>();
  final GlobalKey<PracticeStudioScreenState> studioKey = GlobalKey<PracticeStudioScreenState>();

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

  /// Selects a sub-mode by id (`daily` | `sprint` | `studio`).
  void selectMode(String modeId) {
    final idx = PracticeHubScreen.modeDefs.indexWhere((m) => m['id'] == modeId);
    selectIndex(idx < 0 ? 0 : idx);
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

  /// Stops all mic tests, sprints, metronome & drones (hub mode / main tab switch).
  void stopAll() {
    dailyKey.currentState?.stopMicTest();
    sprintKey.currentState?.stopSprint();
    studioKey.currentState?.stopAllMics();
  }

  Widget _buildTabs(double w) {
    final smallMob = w < UITheme.breakpointSmallPhone;
    final ultraNarrow = w < 400.0;
    final fontSize = ultraNarrow ? 15.0 : (smallMob ? 16.0 : 14.0);
    final btnH = smallMob ? 48.0 : 42.0;
    return Container(
      key: const Key('practice_hub_tabs'),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFEDE4D5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: UITheme.borderHairline),
      ),
      child: Row(
        children: [
          for (var i = 0; i < PracticeHubScreen.modeDefs.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: StorybookSegmentedButton(
                key: Key('practice_tab_${PracticeHubScreen.modeDefs[i]['id']}'),
                label: (smallMob ? PracticeHubScreen.modeDefs[i]['short'] : PracticeHubScreen.modeDefs[i]['label'])
                    as String,
                active: i == _activeIndex,
                accent: PracticeHubScreen.modeDefs[i]['color'] as Color,
                fontSize: fontSize,
                height: btnH,
                expand: true,
                onPressed: () => selectIndex(i),
              ),
            ),
          ],
        ],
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

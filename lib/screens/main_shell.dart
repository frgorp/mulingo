import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../data/exercise_generator.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/midi_input_engine.dart';
import '../state/app_state.dart';
import '../widgets/avatar_badge_widget.dart';
import '../widgets/celebration_particles.dart';
import '../widgets/instrument_catalog_dialog.dart';
import '../widgets/instrument_icon_widget.dart';
import '../widgets/nav_icon_widget.dart';
import '../widgets/onboarding_overlay.dart';
import 'badges_screen.dart';
import 'learn_path_screen.dart';
import 'lesson_session_screen.dart';
import 'navigation_callbacks.dart';
import 'practice_hub_screen.dart';
import 'profile_screen.dart';
import 'screen_helpers.dart';
import 'songs_hub_screen.dart';

class _NavDestination {
  const _NavDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.accent,
  });

  final String id;
  final String label;
  final String icon;
  final Color accent;
}

/// Responsive 4-destination Koriko storybook application shell with native
/// edge-to-edge SafeArea, instant IndexedStack tab switching, and zero idle
/// hidden tickers.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.initialTab = 0,
    this.suppressAutoOnboarding = false,
  });

  final int initialTab;
  final bool suppressAutoOnboarding;

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> {
  static const List<_NavDestination> _destinations = [
    _NavDestination(
      id: 'learn',
      label: 'Learn',
      icon: 'learn',
      accent: UITheme.green,
    ),
    _NavDestination(
      id: 'songs',
      label: 'Songs',
      icon: 'songs',
      accent: UITheme.red,
    ),
    _NavDestination(
      id: 'practice',
      label: 'Practice',
      icon: 'practice',
      accent: UITheme.purple,
    ),
    _NavDestination(
      id: 'progress',
      label: 'Progress',
      icon: 'progress',
      accent: UITheme.orange,
    ),
  ];

  late int _tabIndex;
  bool _showOnboarding = false;

  // Sub-hub controllers & keys for instant navigation and clean audio/mic stops
  final GlobalKey<SongsHubScreenState> songsHubKey =
      GlobalKey<SongsHubScreenState>();
  final GlobalKey<PracticeHubScreenState> practiceHubKey =
      GlobalKey<PracticeHubScreenState>();
  final ValueNotifier<int> _songsSubtab = ValueNotifier<int>(0);
  final ValueNotifier<int> _practiceSubtab = ValueNotifier<int>(0);
  final ValueNotifier<String?> _pendingSongId = ValueNotifier<String?>(null);
  final ValueNotifier<String?> _pendingKaraokeId = ValueNotifier<String?>(null);
  final CelebrationController _celebration = CelebrationController();

  // Active full-screen overlay state (LessonSession or Profile)
  Map<String, dynamic>? _activeLesson;
  String? _activeLessonInstrument;
  List<Map<String, dynamic>>? _activeLessonExercises;
  bool _activeLessonIsDaily = false;
  bool _activeLessonIsSmartReview = false;
  bool _showProfile = false;

  late final MulingoRouter _router;
  final FocusNode _shortcutFocus = FocusNode(debugLabel: 'MainShellShortcuts');

  int get currentTab => _tabIndex;
  bool get isInLesson => _activeLesson != null;
  bool get isShowingProfile => _showProfile;
  bool get isShowingOnboarding => _showOnboarding;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, _destinations.length - 1);
    _showOnboarding = !widget.suppressAutoOnboarding &&
        !AppState.instance.isOnboardingCompleted;
    _router = MulingoRouter(
      onStartLesson: openLesson,
      onStartDailyPitch: () => openDailyPitch(),
      onStartSmartReview: openSmartReview,
      onOpenSongsSubtab: openSongsSubtab,
      onOpenPracticeSubtab: openPracticeSubtab,
      onOpenProfile: openProfile,
      onSwitchTab: selectTab,
      onOpenKaraokeSong: openKaraokeSong,
      onOpenSongbookSong: openSongbookSong,
      onOpenWorldScales: openWorldScales,
    );
  }

  @override
  void dispose() {
    _songsSubtab.dispose();
    _practiceSubtab.dispose();
    _pendingSongId.dispose();
    _pendingKaraokeId.dispose();
    _celebration.dispose();
    _shortcutFocus.dispose();
    super.dispose();
  }

  void _stopBackgroundHubs() {
    songsHubKey.currentState?.stopAll();
    practiceHubKey.currentState?.stopAll();
    teardownLiveAudio(stopMic: true, stopDrone: true);
  }

  void selectTab(int index) {
    final target = index.clamp(0, _destinations.length - 1);
    if (target == _tabIndex && !_showProfile && _activeLesson == null) return;
    _stopBackgroundHubs();
    setState(() {
      _tabIndex = target;
      _showProfile = false;
      _activeLesson = null;
    });
  }

  void openSongsSubtab(int subIndex) {
    _stopBackgroundHubs();
    _songsSubtab.value = subIndex;
    setState(() {
      _tabIndex = MulingoRouter.tabSongs;
      _showProfile = false;
      _activeLesson = null;
    });
  }

  void openPracticeSubtab(int subIndex) {
    _stopBackgroundHubs();
    _practiceSubtab.value = subIndex;
    setState(() {
      _tabIndex = MulingoRouter.tabPractice;
      _showProfile = false;
      _activeLesson = null;
    });
    if (subIndex == MulingoRouter.practiceSubCompose) {
      final hub = practiceHubKey.currentState;
      if (hub != null) {
        hub.openCompose();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) practiceHubKey.currentState?.openCompose();
        });
      }
    }
  }

  void openWorldScales() {
    _stopBackgroundHubs();
    _practiceSubtab.value = MulingoRouter.practiceSubCompose;
    setState(() {
      _tabIndex = MulingoRouter.tabPractice;
      _showProfile = false;
      _activeLesson = null;
    });
    final hub = practiceHubKey.currentState;
    if (hub != null) {
      hub.openWorldScales();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) practiceHubKey.currentState?.openWorldScales();
      });
    }
  }

  void openSongbookSong([String? songId]) {
    _stopBackgroundHubs();
    _songsSubtab.value = MulingoRouter.songsSubSongbook;
    if (songId != null && songId.isNotEmpty) {
      _pendingSongId.value = songId;
    }
    setState(() {
      _tabIndex = MulingoRouter.tabSongs;
      _showProfile = false;
      _activeLesson = null;
    });
  }

  void openKaraokeSong([String? songId]) {
    _stopBackgroundHubs();
    _songsSubtab.value = MulingoRouter.songsSubKaraoke;
    if (songId != null && songId.isNotEmpty) {
      _pendingKaraokeId.value = songId;
    }
    setState(() {
      _tabIndex = MulingoRouter.tabSongs;
      _showProfile = false;
      _activeLesson = null;
    });
  }

  void openProfile() {
    _stopBackgroundHubs();
    setState(() {
      _showProfile = true;
      _activeLesson = null;
    });
  }

  void closeProfile() {
    setState(() => _showProfile = false);
  }

  void openOnboarding() {
    _stopBackgroundHubs();
    setState(() {
      _showProfile = false;
      _activeLesson = null;
      _showOnboarding = true;
    });
  }

  void openLesson(Map<String, dynamic> lesson, {String? instrumentId}) {
    // Redirect Karaoke milestones straight into Karaoke!
    final gen = (lesson['generator'] ?? '').toString();
    final type = (lesson['type'] ?? '').toString();
    if (gen == 'karaoke_milestone' || type == 'karaoke_milestone') {
      openKaraokeSong(lesson['karaoke_song_id']?.toString());
      return;
    }
    _stopBackgroundHubs();
    setState(() {
      _showProfile = false;
      _activeLesson = Map<String, dynamic>.from(lesson);
      _activeLessonInstrument = instrumentId ?? AppState.instance.activeInstrument;
      _activeLessonExercises = null;
      _activeLessonIsDaily = false;
      _activeLessonIsSmartReview = false;
    });
  }

  void openDailyPitch([String mode = 'mixed']) {
    _stopBackgroundHubs();
    final inst = AppState.instance.activeInstrument;
    final vr = AppState.instance.vocalRangeId;
    final exercises = ExerciseGenerator.generateDailyPitch(
      mode: mode,
      instrumentId: inst,
      vocalRangeId: vr,
    );
    final xp = mode == 'mic' ? 55 : (mode == 'ear' ? 45 : 50);
    setState(() {
      _showProfile = false;
      _activeLesson = {
        'id': 'daily_pitch_$mode',
        'title': 'Daily Pitch Training',
        'subtitle': '2-minute ear & intonation boost',
        'xp': xp,
        'gems': 15,
      };
      _activeLessonInstrument = inst;
      _activeLessonExercises = exercises;
      _activeLessonIsDaily = true;
      _activeLessonIsSmartReview = false;
    });
  }

  void openSmartReview() {
    _stopBackgroundHubs();
    final inst = AppState.instance.activeInstrument;
    final vr = AppState.instance.vocalRangeId;
    final exercises = ExerciseGenerator.generateSmartReviewSession(
      inst,
      vocalRangeId: vr,
      count: 5,
    );
    setState(() {
      _showProfile = false;
      _activeLesson = {
        'id': 'smart_review_$inst',
        'title': 'Smart Memory Review',
        'subtitle': 'Strengthen fading notes, chords & skills',
        'xp': 35,
        'gems': 15,
      };
      _activeLessonInstrument = inst;
      _activeLessonExercises = exercises;
      _activeLessonIsDaily = false;
      _activeLessonIsSmartReview = true;
    });
  }

  void closeLesson() {
    teardownLiveAudio(stopMic: true, stopDrone: true);
    setState(() {
      _activeLesson = null;
      _activeLessonExercises = null;
      _activeLessonIsDaily = false;
      _activeLessonIsSmartReview = false;
    });
  }

  Future<void> _showInstrumentPickerPopover(BuildContext context) async {
    final initialCurrent = AppState.instance.activeInstrument;
    final chosen = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) {
        var search = '';
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return ListenableBuilder(
              listenable: AppState.instance,
              builder: (ctx, _) {
                final app = AppState.instance;
                final enabledIds = app.enabledInstruments;
                final totalCount = InstrumentRegistry.getAllIds().length;
                final current = app.activeInstrument;
                final showSearch = enabledIds.length > 6;
                final q = search.trim().toLowerCase();
                final visibleIds = q.isEmpty
                    ? enabledIds
                    : [
                        for (final iid in enabledIds)
                          if (InstrumentRegistry.getModule(iid)
                                  .displayName
                                  .toLowerCase()
                                  .contains(q) ||
                              InstrumentRegistry.getModule(iid)
                                  .familyLabel
                                  .toLowerCase()
                                  .contains(q))
                            iid,
                      ];

                final w = MediaQuery.of(ctx).size.width;
                final maxCols = w >= 720 ? 3 : (w >= 460 ? 2 : 1);
                final cols = visibleIds.isEmpty
                    ? 1
                    : (visibleIds.length < maxCols ? visibleIds.length : maxCols);

                return Dialog(
                  backgroundColor: UITheme.bgSurface,
                  insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: const BorderSide(color: UITheme.borderSoft, width: 1.5),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680, maxHeight: 620),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'My Instruments',
                                      style: UITheme.displayStyle(size: 20),
                                    ),
                                    StorybookPill(
                                      key: const Key('inst_pick_count_pill'),
                                      text: '${enabledIds.length} / $totalCount',
                                      backgroundColor: UITheme.skyTint,
                                      textColor: UITheme.blueShadow,
                                      fontSize: 12,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.of(ctx).pop(),
                                icon: const NavIconWidget(
                                  'close',
                                  size: 18,
                                  color: UITheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Each instrument keeps its own guided path, XP, stars & skill memory.',
                            style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
                          ),
                          if (showSearch) ...[
                            const SizedBox(height: 10),
                            TextField(
                              key: const Key('inst_pick_search'),
                              style: UITheme.bodyStyle(size: 14),
                              decoration: const InputDecoration(
                                isDense: true,
                                fillColor: UITheme.bgSubtle,
                                hintText: 'Filter my instruments...',
                                prefixIcon: Icon(Icons.search_rounded, size: 18, color: UITheme.textMuted),
                              ),
                              onChanged: (v) => setDlgState(() => search = v),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Flexible(
                            child: visibleIds.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 20),
                                    child: Center(
                                      child: Text(
                                        'No enabled instruments match "$search".',
                                        style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
                                      ),
                                    ),
                                  )
                                : SingleChildScrollView(
                                    child: LayoutBuilder(
                                      builder: (c2, box) {
                                        const gap = 10.0;
                                        final itemW =
                                            (box.maxWidth - gap * (cols - 1)) / cols;
                                        return Wrap(
                                          spacing: gap,
                                          runSpacing: gap,
                                          children: [
                                            for (final iid in visibleIds)
                                              _buildInstrumentChoiceTile(
                                                ctx,
                                                iid,
                                                iid == current,
                                                itemW,
                                              ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: StorybookSoftButton(
                                  key: const Key('inst_pick_manage_btn'),
                                  label: totalCount > enabledIds.length
                                      ? '+ Add / Manage Instruments (${totalCount - enabledIds.length} more)'
                                      : 'Manage Instruments (Turn On / Off)',
                                  tintBg: UITheme.purpleTint,
                                  textColor: UITheme.purpleShadow,
                                  fontSize: 13.5,
                                  height: 44,
                                  expand: true,
                                  onPressed: () => InstrumentCatalogDialog.showManage(ctx),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
    if (chosen != null && chosen != AppState.instance.activeInstrument) {
      _stopBackgroundHubs();
      AppState.instance.setActiveInstrument(chosen);
      AudioEngine.instance.preloadTimbre(
        InstrumentRegistry.getModule(chosen).timbre,
      );
      AudioEngine.instance.playSfx('tap');
    } else if (AppState.instance.activeInstrument != initialCurrent) {
      _stopBackgroundHubs();
      AudioEngine.instance.preloadTimbre(
        InstrumentRegistry.getModule(AppState.instance.activeInstrument).timbre,
      );
    }
  }

  Widget _buildInstrumentChoiceTile(
    BuildContext ctx,
    String iid,
    bool selected,
    double width,
  ) {
    final info = MusicTheory.getInstrumentInfo(iid);
    final name = (info['name'] ?? iid).toString();
    final tagline = (info['tagline'] ?? '').toString();
    final color = info['color'] is Color ? info['color'] as Color : UITheme.blue;
    final mastery = AppState.instance.getInstrumentMastery(iid);
    final pct = ((mastery['percent'] as num?)?.toDouble() ?? 0.0).round();

    return SizedBox(
      width: width,
      child: StorybookCard(
        key: Key('inst_pick_$iid'),
        onTap: () => Navigator.of(ctx).pop(iid),
        color: selected ? UITheme.tintSurface(color, 0.88) : UITheme.bgCard,
        borderColor: selected ? color : UITheme.borderHairline,
        borderWidth: selected ? 2.0 : 1.1,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        elevated: selected,
        child: Row(
          children: [
            InstrumentIconWidget(iid, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UITheme.displayStyle(
                            size: 15,
                            color: selected
                                ? UITheme.darken(color, 0.2)
                                : UITheme.textDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$pct%',
                        style: UITheme.bodyBoldStyle(
                          size: 11,
                          color: UITheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tagline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UITheme.bodyStyle(size: 11, color: UITheme.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_activeLesson != null || _showProfile || _showOnboarding) {
      return KeyEventResult.ignored;
    }
    // Don't hijack typing in TextFields
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && primary != _shortcutFocus) {
      final ctx = primary.context;
      if (ctx != null && ctx.widget is EditableText) {
        return KeyEventResult.ignored;
      }
    }
    const tabKeys = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ];
    final tabIdx = tabKeys.indexOf(event.logicalKey);
    if (tabIdx >= 0) {
      selectTab(tabIdx);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    // Full-screen distraction-free Lesson Runner
    if (_activeLesson != null) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: _systemOverlayStyle,
        child: Scaffold(
          backgroundColor: UITheme.bgMain,
          body: SafeArea(
            child: LessonSessionScreen(
              key: ValueKey('lesson_${_activeLesson!['id']}_${_activeLessonInstrument ?? ''}'),
              lesson: _activeLesson!,
              instrumentId: _activeLessonInstrument,
              exercisesOverride: _activeLessonExercises,
              isDailyPitch: _activeLessonIsDaily,
              isSmartReview: _activeLessonIsSmartReview,
              onExit: closeLesson,
              onNextLesson: (nextLesson) {
                openLesson(nextLesson, instrumentId: _activeLessonInstrument);
              },
            ),
          ),
        ),
      );
    }

    // Full-screen Profile & Settings view
    if (_showProfile) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: _systemOverlayStyle,
        child: Scaffold(
          backgroundColor: UITheme.bgMain,
          body: SafeArea(
            child: ProfileScreen(
              onClose: closeProfile,
              onQuickSetup: openOnboarding,
            ),
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _systemOverlayStyle,
      child: Focus(
        focusNode: _shortcutFocus,
        onKeyEvent: _handleKeyEvent,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isCompact = UITheme.isCompact(width);
            final isSmallPhone = UITheme.isSmallPhone(width);
            final isDesktop = UITheme.isDesktop(width);

            final mainBody = ListenableBuilder(
              listenable: Listenable.merge([
                AppState.instance,
                AudioEngine.instance,
                MidiInputEngine.instance,
              ]),
              builder: (context, _) {
                return Stack(
                  children: [
                    if (!isCompact)
                      Row(
                        children: [
                          _buildLeftRail(isDesktop ? 196.0 : 172.0),
                          Expanded(
                            child: Column(
                              children: [
                                _buildTopHud(
                                  isCompact: false,
                                  isSmallPhone: false,
                                ),
                                Expanded(child: _buildTabStack()),
                              ],
                            ),
                          ),
                        ],
                      )
                    else
                      Column(
                        children: [
                          _buildTopHud(
                            isCompact: true,
                            isSmallPhone: isSmallPhone,
                          ),
                          Expanded(child: _buildTabStack()),
                          _buildBottomNavBar(isSmallPhone: isSmallPhone),
                        ],
                      ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CelebrationParticles(controller: _celebration),
                      ),
                    ),
                    if (_showOnboarding)
                      Positioned.fill(
                        child: OnboardingOverlay(
                          onCompleted: (_) {
                            setState(() => _showOnboarding = false);
                          },
                          onSkipped: () {
                            setState(() => _showOnboarding = false);
                          },
                        ),
                      ),
                  ],
                );
              },
            );

            return Scaffold(
              backgroundColor: UITheme.bgMain,
              body: mainBody,
            );
          },
        ),
      ),
    );
  }

  static const SystemUiOverlayStyle _systemOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: UITheme.bgSurface,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );

  Widget _buildTabStack() {
    return IndexedStack(
      index: _tabIndex,
      children: [
        TickerMode(
          enabled: _tabIndex == 0,
          child: LearnPathScreen(router: _router),
        ),
        TickerMode(
          enabled: _tabIndex == 1,
          child: SongsHubScreen(
            key: songsHubKey,
            router: _router,
            subtabNotifier: _songsSubtab,
            pendingSongIdNotifier: _pendingSongId,
            pendingKaraokeIdNotifier: _pendingKaraokeId,
            onCelebrate: () => _celebration.burst(),
          ),
        ),
        TickerMode(
          enabled: _tabIndex == 2,
          child: PracticeHubScreen(
            key: practiceHubKey,
            router: _router,
            subtabNotifier: _practiceSubtab,
            onLaunchDailyPitch: openDailyPitch,
            onCelebrate: () => _celebration.burst(),
          ),
        ),
        TickerMode(
          enabled: _tabIndex == 3,
          child: BadgesScreen(router: _router),
        ),
      ],
    );
  }

  Widget _buildLeftRail(double railWidth) {
    final profile = AppState.instance.getActiveProfile();
    final name = (profile['name'] ?? 'Musician').toString();
    final avatarId = AppState.instance.companionId;

    return Container(
      width: railWidth,
      decoration: const BoxDecoration(
        color: UITheme.bgSurface,
        border: Border(
          right: BorderSide(color: UITheme.borderHairline, width: 1.2),
        ),
      ),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MULINGO',
                      style: UITheme.displayStyle(
                        size: 21,
                        color: UITheme.red,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Music Studio',
                      style: UITheme.bodyStyle(
                        size: 12,
                        color: UITheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              for (int i = 0; i < _destinations.length; i++) ...[
                _buildRailItem(i, _destinations[i]),
                const SizedBox(height: 6),
              ],
              const Spacer(),
              const Divider(color: UITheme.borderHairline),
              const SizedBox(height: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('rail_profile_btn'),
                  onTap: openProfile,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    child: Row(
                      children: [
                        AvatarBadgeWidget(avatarId, size: 36),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: UITheme.displayStyle(
                              size: 14,
                              color: UITheme.textDark,
                            ),
                          ),
                        ),
                        const NavIconWidget(
                          'settings',
                          size: 16,
                          color: UITheme.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRailItem(int index, _NavDestination dest) {
    final active = _tabIndex == index;
    final softBg = UITheme.tintSurface(dest.accent, 0.86);
    final fg = active ? UITheme.darken(dest.accent, 0.16) : UITheme.textMuted;

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: active ? softBg : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active
                ? dest.accent.withValues(alpha: 0.30)
                : Colors.transparent,
            width: 1.1,
          ),
        ),
        child: InkWell(
          key: Key('nav_rail_${dest.id}'),
          onTap: () => selectTab(index),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                NavIconWidget(
                  dest.icon,
                  size: 20,
                  color: active ? dest.accent : UITheme.textMuted,
                  filled: active,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    dest.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UITheme.displayStyle(
                      size: 14,
                      color: fg,
                      weight: active ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopHud({
    required bool isCompact,
    required bool isSmallPhone,
  }) {
    final app = AppState.instance;
    final profile = app.getActiveProfile();
    final instId = app.activeInstrument;
    final instInfo = MusicTheory.getInstrumentInfo(instId);
    final instName = (instInfo['name'] ?? 'Piano').toString();
    final instColor =
        instInfo['color'] is Color ? instInfo['color'] as Color : UITheme.blue;
    final todayXp = app.todayXp;
    final dailyGoal = app.dailyXpGoal;
    final streak = (profile['streak'] as num?)?.toInt() ?? 0;
    final gems = (profile['gems'] as num?)?.toInt() ?? 0;
    final muted = AudioEngine.instance.muted;
    final midiConnected = MidiInputEngine.instance.isConnected;

    final instPill = Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: UITheme.bgSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border(
            top: BorderSide(color: instColor, width: 1.5),
            left: BorderSide(color: instColor, width: 1.5),
            right: BorderSide(color: instColor, width: 1.5),
            bottom: BorderSide(color: instColor, width: 2.5),
          ),
          boxShadow: const [
            BoxShadow(
              color: UITheme.shadowWarm,
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: InkWell(
          key: const Key('hud_instrument_btn'),
          onTap: () => _showInstrumentPickerPopover(context),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: isSmallPhone ? 46 : 42,
            padding: EdgeInsets.symmetric(horizontal: isSmallPhone ? 9 : 12),
            child: Row(
              mainAxisSize:
                  isSmallPhone ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                InstrumentIconWidget(instId, size: isSmallPhone ? 24 : 26),
                SizedBox(width: isSmallPhone ? 6 : 8),
                Flexible(
                  child: Text(
                    '$instName ▾',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UITheme.displayStyle(
                      size: isSmallPhone
                          ? (instName.length > 10 ? 14.5 : 16)
                          : 14,
                      color: UITheme.textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final muteBtn = Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: muted ? UITheme.roseTint : UITheme.bgSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: muted
                ? UITheme.red.withValues(alpha: 0.35)
                : UITheme.borderSoft,
            width: 1.2,
          ),
        ),
        child: InkWell(
          key: const Key('hud_mute_btn'),
          onTap: () => AudioEngine.instance.toggleMute(),
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: isSmallPhone ? 46 : 40,
            height: isSmallPhone ? 46 : 40,
            child: Center(
              child: NavIconWidget(
                muted ? 'mute' : 'unmute',
                size: 19,
                color: muted ? UITheme.red : UITheme.textDark,
              ),
            ),
          ),
        ),
      ),
    );

    if (isSmallPhone) {
      // Mobile phone slim 4-control bar on warm surface extending behind Android status bar
      return Container(
        decoration: const BoxDecoration(
          color: UITheme.bgSurface,
          border: Border(
            bottom: BorderSide(color: UITheme.borderHairline, width: 1),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                GestureDetector(
                  key: const Key('hud_mobile_profile_btn'),
                  onTap: openProfile,
                  child: AvatarBadgeWidget(app.companionId, size: 46),
                ),
                const SizedBox(width: 8),
                Expanded(child: instPill),
                const SizedBox(width: 8),
                Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    color: UITheme.orangeTint,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: UITheme.orange.withValues(alpha: 0.32),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const NavIconWidget('flame', size: 16, color: UITheme.orange),
                      const SizedBox(width: 4),
                      Text(
                        '$streak',
                        style: UITheme.displayStyle(
                          size: 14,
                          color: UITheme.orangeShadow,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                muteBtn,
              ],
            ),
          ),
        ),
      );
    }

    // Tablet / Desktop Top HUD bar
    return Container(
      color: isCompact ? UITheme.bgSurface : UITheme.bgMain,
      child: SafeArea(
        bottom: false,
        left: isCompact,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            isCompact ? 14 : 18,
            10,
            isCompact ? 14 : 18,
            8,
          ),
          child: Row(
            children: [
              if (isCompact) ...[
                GestureDetector(
                  key: const Key('hud_compact_profile_btn'),
                  onTap: openProfile,
                  child: AvatarBadgeWidget(app.companionId, size: 40),
                ),
                const SizedBox(width: 10),
              ],
              instPill,
              if (midiConnected) ...[
                const SizedBox(width: 10),
                const StorybookPill(
                  text: 'MIDI',
                  backgroundColor: UITheme.sageTint,
                  textColor: UITheme.greenShadow,
                  borderColor: UITheme.green,
                  leading: NavIconWidget('midi', size: 14, color: UITheme.green),
                ),
              ],
              const Spacer(),
              StorybookPill(
                text: '$todayXp/$dailyGoal XP',
                backgroundColor: UITheme.goldTint,
                textColor: UITheme.textDark,
                borderColor: UITheme.yellow.withValues(alpha: 0.45),
                leading: const NavIconWidget(
                  'star',
                  size: 14,
                  color: UITheme.yellowShadow,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              ),
              const SizedBox(width: 8),
              StorybookPill(
                text: '$streak',
                backgroundColor: UITheme.orangeTint,
                textColor: UITheme.orangeShadow,
                borderColor: UITheme.orange.withValues(alpha: 0.35),
                leading: const NavIconWidget(
                  'flame',
                  size: 14,
                  color: UITheme.orange,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              ),
              const SizedBox(width: 8),
              StorybookPill(
                text: '$gems',
                backgroundColor: UITheme.skyTint,
                textColor: UITheme.blueShadow,
                borderColor: UITheme.blue.withValues(alpha: 0.32),
                leading: const NavIconWidget(
                  'gem',
                  size: 14,
                  color: UITheme.blue,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              ),
              const SizedBox(width: 8),
              muteBtn,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavBar({required bool isSmallPhone}) {
    return Container(
      decoration: const BoxDecoration(
        color: UITheme.bgSurface,
        border: Border(
          top: BorderSide(color: UITheme.borderHairline, width: 1.2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              for (int i = 0; i < _destinations.length; i++)
                Expanded(
                  child: _buildBottomNavItem(
                    i,
                    _destinations[i],
                    isSmallPhone: isSmallPhone,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem(
    int index,
    _NavDestination dest, {
    required bool isSmallPhone,
  }) {
    final active = _tabIndex == index;
    final softBg = UITheme.tintSurface(dest.accent, 0.86);
    final fg = active ? UITheme.darken(dest.accent, 0.16) : UITheme.textMuted;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color: active ? softBg : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active
                  ? dest.accent.withValues(alpha: 0.28)
                  : Colors.transparent,
              width: 1.1,
            ),
          ),
          child: InkWell(
            key: Key('nav_bottom_${dest.id}'),
            onTap: () => selectTab(index),
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: isSmallPhone ? 64 : 58,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  NavIconWidget(
                    dest.icon,
                    size: isSmallPhone ? 24 : 22,
                    color: active ? dest.accent : UITheme.textMuted,
                    filled: active,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    dest.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UITheme.displayStyle(
                      size: isSmallPhone ? 12.5 : 13,
                      color: fg,
                      weight: active ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

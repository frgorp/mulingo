import 'package:flutter/material.dart';

import '../core/ui_theme.dart';
import '../services/audio_engine.dart';
import 'duet_screen.dart';
import 'karaoke_screen.dart';
import 'navigation_callbacks.dart';
import 'pop_stage_screen.dart';
import 'songbook_screen.dart';

// ==============================================================================
// Unified "Songs" hub (1:1 port of `scripts/screens/songs_hub_screen.gd`)
// hosting all 4 play-along & social music modes:
//  1. Songbook   (22+ songs across Lv 1-4 & 8+ cultures + Sheet Photo OMR)
//  2. Pop Band   (Verse / Pre-Chorus / Chorus backing band, grooves & Capo)
//  3. Karaoke    (live singing pitch lane, trouble-note coach & YouTube import)
//  4. Duet (2P)  (split-screen 2-player harmonized duets)
//
// Calm segmented pill tray on top: 4 tabs on >= 560dp, and a chunky 48dp
// 3-tab `Songbook | Karaoke | Pop` switcher on small phones (Duet hidden but
// still reachable programmatically, with a dismissible tablet tip). Sub-screens
// live in an IndexedStack so switching is instant and state is preserved.
// ==============================================================================

class SongsHubScreen extends StatefulWidget {
  const SongsHubScreen({
    super.key,
    this.router = const MulingoRouter(),
    this.subtabNotifier,
    this.pendingSongIdNotifier,
    this.pendingKaraokeIdNotifier,
    this.onCelebrate,
  });

  final MulingoRouter router;

  /// Programmatic sub-tab switching (`MulingoRouter.songsSub*` indices). The
  /// hub also writes the user's own tab choice back into it.
  final ValueNotifier<int>? subtabNotifier;

  /// Song id to open in the Songbook (switches to the Songbook tab).
  final ValueNotifier<String?>? pendingSongIdNotifier;

  /// Karaoke song id to open (switches to the Karaoke tab).
  final ValueNotifier<String?>? pendingKaraokeIdNotifier;

  final VoidCallback? onCelebrate;

  static const double narrowMobileBreakpoint = 560.0;

  static const List<Map<String, dynamic>> modeDefs = [
    {'index': MulingoRouter.songsSubSongbook, 'id': 'songbook', 'label': 'Songbook', 'compact': 'Songbook', 'color': UITheme.red},
    {'index': MulingoRouter.songsSubPop, 'id': 'pop', 'label': 'Pop Band', 'compact': 'Pop', 'color': UITheme.yellow},
    {'index': MulingoRouter.songsSubKaraoke, 'id': 'karaoke', 'label': 'Karaoke', 'compact': 'Karaoke', 'color': UITheme.rose},
    {'index': MulingoRouter.songsSubDuet, 'id': 'duet', 'label': 'Duet (2P)', 'compact': 'Duet (2P)', 'color': UITheme.purple},
  ];

  @override
  State<SongsHubScreen> createState() => SongsHubScreenState();
}

class SongsHubScreenState extends State<SongsHubScreen> {
  final GlobalKey<SongbookScreenState> _songbookKey = GlobalKey<SongbookScreenState>();
  final GlobalKey<PopStageScreenState> _popKey = GlobalKey<PopStageScreenState>();
  final GlobalKey<KaraokeScreenState> _karaokeKey = GlobalKey<KaraokeScreenState>();
  final GlobalKey<DuetScreenState> _duetKey = GlobalKey<DuetScreenState>();

  int _active = MulingoRouter.songsSubSongbook;
  bool _duetNoticeDismissed = false;

  int get activeIndex => _active;
  String get activeMode => SongsHubScreen.modeDefs[_active]['id'] as String;

  SongbookScreenState? get songbook => _songbookKey.currentState;
  PopStageScreenState? get pop => _popKey.currentState;
  KaraokeScreenState? get karaoke => _karaokeKey.currentState;
  DuetScreenState? get duet => _duetKey.currentState;

  @override
  void initState() {
    super.initState();
    // Registered before the children so the hub sees pending ids first.
    widget.subtabNotifier?.addListener(_onSubtab);
    widget.pendingSongIdNotifier?.addListener(_onPendingSong);
    widget.pendingKaraokeIdNotifier?.addListener(_onPendingKaraoke);
    final initial = widget.subtabNotifier?.value;
    if (initial != null && initial >= 0 && initial < SongsHubScreen.modeDefs.length) _active = initial;
    if ((widget.pendingKaraokeIdNotifier?.value ?? '').isNotEmpty) _active = MulingoRouter.songsSubKaraoke;
    if ((widget.pendingSongIdNotifier?.value ?? '').isNotEmpty) _active = MulingoRouter.songsSubSongbook;
  }

  @override
  void didUpdateWidget(covariant SongsHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subtabNotifier != widget.subtabNotifier) {
      oldWidget.subtabNotifier?.removeListener(_onSubtab);
      widget.subtabNotifier?.addListener(_onSubtab);
    }
    if (oldWidget.pendingSongIdNotifier != widget.pendingSongIdNotifier) {
      oldWidget.pendingSongIdNotifier?.removeListener(_onPendingSong);
      widget.pendingSongIdNotifier?.addListener(_onPendingSong);
    }
    if (oldWidget.pendingKaraokeIdNotifier != widget.pendingKaraokeIdNotifier) {
      oldWidget.pendingKaraokeIdNotifier?.removeListener(_onPendingKaraoke);
      widget.pendingKaraokeIdNotifier?.addListener(_onPendingKaraoke);
    }
  }

  @override
  void dispose() {
    widget.subtabNotifier?.removeListener(_onSubtab);
    widget.pendingSongIdNotifier?.removeListener(_onPendingSong);
    widget.pendingKaraokeIdNotifier?.removeListener(_onPendingKaraoke);
    super.dispose();
  }

  void _onSubtab() {
    final v = widget.subtabNotifier?.value;
    if (v != null && v != _active) selectMode(v);
  }

  void _onPendingSong() {
    if ((widget.pendingSongIdNotifier?.value ?? '').isNotEmpty) selectMode(MulingoRouter.songsSubSongbook);
  }

  void _onPendingKaraoke() {
    if ((widget.pendingKaraokeIdNotifier?.value ?? '').isNotEmpty) selectMode(MulingoRouter.songsSubKaraoke);
  }

  /// Switches sub-tab by index (`MulingoRouter.songsSub*`), stopping any
  /// running playback first. Duet stays reachable on small phones.
  void selectMode(int index) {
    final target = (index >= 0 && index < SongsHubScreen.modeDefs.length) ? index : MulingoRouter.songsSubSongbook;
    stopAll();
    if (!mounted) return;
    setState(() {
      if (target != MulingoRouter.songsSubDuet) _duetNoticeDismissed = false;
      _active = target;
    });
    final n = widget.subtabNotifier;
    if (n != null && n.value != target) n.value = target;
    refresh();
  }

  /// Switches sub-tab by id (`songbook` | `pop` | `karaoke` | `duet`).
  void selectModeId(String id) {
    final idx = SongsHubScreen.modeDefs.indexWhere((m) => m['id'] == id);
    selectMode(idx < 0 ? MulingoRouter.songsSubSongbook : idx);
  }

  void refresh() {
    switch (_active) {
      case MulingoRouter.songsSubSongbook:
        songbook?.refresh();
      case MulingoRouter.songsSubPop:
        pop?.refresh();
      case MulingoRouter.songsSubKaraoke:
        karaoke?.refresh();
      case MulingoRouter.songsSubDuet:
        duet?.refresh();
    }
  }

  void stopAll() {
    songbook?.stopSong();
    pop?.stopPopJam();
    karaoke?.stopKaraoke();
    duet?.stopDuet();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.hasBoundedWidth ? constraints.maxWidth : 1280.0;
      final narrow = w < SongsHubScreen.narrowMobileBreakpoint;
      final showNotice = narrow && _active == MulingoRouter.songsSubDuet && !_duetNoticeDismissed;
      final stack = IndexedStack(
        index: _active,
        sizing: StackFit.expand,
        children: [
          SongbookScreen(
            key: _songbookKey,
            router: widget.router,
            pendingSongIdNotifier: widget.pendingSongIdNotifier,
            onCelebrate: widget.onCelebrate,
          ),
          PopStageScreen(key: _popKey, router: widget.router, onCelebrationRequested: widget.onCelebrate),
          KaraokeScreen(
            key: _karaokeKey,
            router: widget.router,
            pendingKaraokeIdNotifier: widget.pendingKaraokeIdNotifier,
            onCelebrationRequested: widget.onCelebrate,
          ),
          DuetScreen(key: _duetKey, router: widget.router, onCelebrationRequested: widget.onCelebrate),
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTray(narrow),
          if (showNotice) ...[
            SizedBox(height: narrow ? 5 : 8),
            _buildDuetNotice(),
          ],
          SizedBox(height: narrow ? 5 : 8),
          if (constraints.hasBoundedHeight) Expanded(child: stack) else SizedBox(height: 900, child: stack),
        ],
      );
    });
  }

  Widget _buildTray(bool narrow) {
    // Progressive disclosure on narrow portrait phones: Songbook | Karaoke | Pop.
    final order = narrow
        ? [MulingoRouter.songsSubSongbook, MulingoRouter.songsSubKaraoke, MulingoRouter.songsSubPop]
        : [
            MulingoRouter.songsSubSongbook,
            MulingoRouter.songsSubPop,
            MulingoRouter.songsSubKaraoke,
            MulingoRouter.songsSubDuet,
          ];
    return Container(
      key: const Key('songs_hub_tray'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEDE4D5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: UITheme.borderHairline, width: 1),
      ),
      child: Row(
        children: [
          for (var i = 0; i < order.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: _buildTab(order[i], narrow)),
          ],
        ],
      ),
    );
  }

  Widget _buildTab(int index, bool narrow) {
    final def = SongsHubScreen.modeDefs[index];
    final accent = def['color'] as Color;
    final active = index == _active;
    final label = (narrow ? def['compact'] : def['label']) as String;
    final fg = active ? (accent.computeLuminance() > 0.65 ? UITheme.textDark : Colors.white) : UITheme.textMuted;
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: active ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: active ? Border(bottom: BorderSide(color: UITheme.darken(accent, 0.2), width: 2.2)) : null,
          boxShadow: active
              ? const [BoxShadow(color: UITheme.shadowWarm, blurRadius: 3, offset: Offset(0, 1))]
              : null,
        ),
        child: InkWell(
          key: Key('songs_hub_tab_${def['id']}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (index == _active) return;
            AudioEngine.instance.playSfx('tap');
            selectMode(index);
          },
          child: Container(
            constraints: BoxConstraints(minHeight: narrow ? 48 : 38),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: narrow ? 6 : 14, vertical: 8),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UITheme.displayStyle(
                size: narrow ? 16 : 14,
                color: fg,
                weight: active ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDuetNotice() {
    return Container(
      key: const Key('songs_hub_duet_notice'),
      padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
      decoration: BoxDecoration(
        color: UITheme.goldTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color.lerp(UITheme.yellow, UITheme.borderHairline, 0.4)!),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text('Tip: Duet (2P) works best on Tablet or Landscape',
                style: UITheme.bodyStyle(size: 14, color: UITheme.orangeShadow)),
          ),
          const SizedBox(width: 8),
          StorybookSoftButton(
            key: const Key('songs_hub_duet_notice_dismiss'),
            label: '✕',
            onPressed: () => setState(() => _duetNoticeDismissed = true),
            tintBg: const Color(0xFFF6E7C8),
            textColor: UITheme.orangeShadow,
            fontSize: 14,
            radius: 10,
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          ),
        ],
      ),
    );
  }
}

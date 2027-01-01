import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/cloud_sync.dart';
import '../services/local_secrets.dart';
import '../services/midi_input_engine.dart';
import '../state/app_state.dart';
import '../widgets/avatar_badge_widget.dart';
import '../widgets/instrument_catalog_dialog.dart';
import '../widgets/instrument_icon_widget.dart';
import '../widgets/vocal_range_finder_dialog.dart';
import 'screen_helpers.dart';

/// Multi-profile learner switcher, preferences (Display Size, Daily XP Goal,
/// Companion, Reading Scaffolding, Practice Setup, Free Explore, Audio Mix,
/// MIDI), Family Cloud Sync, Offline Backup & Restore, and profile creator.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.onClose, this.onQuickSetup});

  /// Fired by the green "Done" button.
  final VoidCallback? onClose;

  /// Fired by "Run Quick Setup".
  final VoidCallback? onQuickSetup;

  @override
  State<ProfileScreen> createState() => ProfileScreenState();
}

class _Choice {
  const _Choice(this.id, this.label, this.color, [this.desc = '', this.sub = '']);
  final String id;
  final String label;
  final Color color;
  final String desc;
  final String sub;
}

class ProfileScreenState extends State<ProfileScreen> {
  static const List<_Choice> _uiScaleChoices = [
    _Choice('auto', 'Auto', UITheme.green,
        'Recommended crisp size matched to your screen density.'),
    _Choice('large', 'Large', UITheme.blue,
        'Larger text and buttons (+12%) for easier reading.'),
    _Choice('xlarge', 'XL', UITheme.purple,
        'Extra-large display (+22%) for maximum comfort.'),
  ];

  static const List<_Choice> _goalChoices = [
    _Choice('30', '30 XP · 5m', UITheme.teal),
    _Choice('50', '50 XP · 10m', UITheme.green),
    _Choice('100', '100 XP · 15m', UITheme.orange),
  ];

  static const List<_Choice> _companionChoices = [
    _Choice('pip', 'Pip', UITheme.red, '', 'Music Cat'),
    _Choice('bramble', 'Bramble', UITheme.green, '', 'Woodland Spirit'),
    _Choice('sootie', 'Sootie', UITheme.purple, '', 'Star-Dust Sprite'),
    _Choice('ember', 'Ember', UITheme.orange, '', 'Hearth Flame'),
    _Choice('mochi', 'Mochi', UITheme.teal, '', 'Leaf Guardian'),
    _Choice('koda', 'Koda', UITheme.blue, '', 'Echo Spirit'),
  ];

  static const List<_Choice> _cueStageChoices = [
    _Choice('0', 'Guided (Colors)', UITheme.green,
        'Rainbow note colors, note labels & on-screen instrument guides.'),
    _Choice('1', 'Bridge (Black Ink)', UITheme.blue,
        'Classic black-ink sheet music while keeping your instrument guide visible.'),
    _Choice('2', 'Sight-Read (Staff Only)', UITheme.purple,
        'Real black-ink sheet music only — hides keyboards & finger guides.'),
  ];

  static const List<_Choice> _practiceInputChoices = [
    _Choice('touch', 'On-Screen Touch', UITheme.teal,
        'Tap the on-screen keys & fretboards — multi-touch chords, roll chords & 1-tap guides.'),
    _Choice('mic', 'Real Instrument (Mic)', UITheme.rose,
        'Play your real instrument into the mic — arpeggio chord checks & a bigger sheet-music stand.'),
    _Choice('midi', 'MIDI Keyboard', UITheme.green,
        'Plug in a USB / Bluetooth MIDI keyboard — zero-latency polyphonic notes & full chords.'),
  ];

  static const List<_Choice> _mixChannels = [
    _Choice('music', 'Backing Music', UITheme.orange),
    _Choice('guide', 'Guide Melody', UITheme.blue),
    _Choice('sfx', 'SFX & Metronome', UITheme.teal),
  ];

  static const List<String> _vocalRangeIds = ['soprano', 'alto', 'low'];

  static const Color _offPillColor = Color(0xFFE5DCCB);
  static const Color _removeTint = Color(0xFFFCEEEA);

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _renameCtrl = TextEditingController();
  final TextEditingController _callbackCtrl = TextEditingController();
  final TextEditingController _backupCtrl = TextEditingController();
  final TextEditingController _geminiKeyCtrl = TextEditingController();

  late final Listenable _listenable = Listenable.merge([
    AppState.instance,
    CloudSync.instance,
    AudioEngine.instance,
    MidiInputEngine.instance,
    LocalSecrets.changes,
  ]);

  String _selectedAvatar = 'pip';
  String _selectedInstrument = MusicTheory.instrumentPiano;
  String _selectedRange = 'soprano';

  bool _restoreOpen = false;
  String _backupStatus = '';
  bool _backupStatusOk = true;
  bool _geminiKeyObscured = true;
  String _geminiKeyStatus = '';
  bool _geminiKeyStatusOk = true;

  // Inline Audio-Visual Sync Test calibrator (4 beats, 0 idle tickers).
  static const int syncTestTotalBeats = 4;
  static const Duration syncTestBeatInterval = Duration(milliseconds: 600);
  static const Duration syncTestFlashDuration = Duration(milliseconds: 140);
  bool _syncTestRunning = false;
  int _syncTestBeat = 0;
  bool _syncDotLit = false;
  Timer? _syncBeatTimer;
  Timer? _syncDotOnTimer;
  Timer? _syncDotOffTimer;

  bool get isSyncTestRunning => _syncTestRunning;
  bool get isSyncDotLit => _syncDotLit;
  int get syncTestBeat => _syncTestBeat;

  // Responsive metrics recomputed each build.
  double _vpW = 1280;
  bool get _isMobile => UITheme.isMobile(_vpW);
  bool get _isNarrow => _vpW < 420.0;
  double get _btnH => _isMobile ? UITheme.mobileMinTouch : 42;
  double get _btnFs => _isMobile ? 15 : 14;
  double get _bodyFs => _isMobile ? 15 : 13;
  double get _subFs => _isMobile ? 16 : 15;
  double get _cardFs => _isMobile ? 20 : 18;

  @override
  void dispose() {
    _cancelSyncTestTimers();
    _nameCtrl.dispose();
    _renameCtrl.dispose();
    _callbackCtrl.dispose();
    _backupCtrl.dispose();
    _geminiKeyCtrl.dispose();
    super.dispose();
  }

  void _cancelSyncTestTimers() {
    _syncBeatTimer?.cancel();
    _syncBeatTimer = null;
    _syncDotOnTimer?.cancel();
    _syncDotOnTimer = null;
    _syncDotOffTimer?.cancel();
    _syncDotOffTimer = null;
  }

  /// Toggles the 4-beat inline A/V sync calibrator (click + latency-delayed flash).
  void toggleAudioSyncTest() {
    if (_syncTestRunning) {
      stopAudioSyncTest();
    } else {
      startAudioSyncTest();
    }
  }

  void startAudioSyncTest() {
    _cancelSyncTestTimers();
    setState(() {
      _syncTestRunning = true;
      _syncTestBeat = 0;
      _syncDotLit = false;
    });
    _fireSyncTestBeat();
  }

  void stopAudioSyncTest() {
    _cancelSyncTestTimers();
    if (!_syncTestRunning && !_syncDotLit && _syncTestBeat == 0) return;
    if (mounted) {
      setState(() {
        _syncTestRunning = false;
        _syncTestBeat = 0;
        _syncDotLit = false;
      });
    } else {
      _syncTestRunning = false;
      _syncTestBeat = 0;
      _syncDotLit = false;
    }
  }

  void _fireSyncTestBeat() {
    if (!mounted || !_syncTestRunning) return;
    final beat = _syncTestBeat + 1;
    if (beat > syncTestTotalBeats) {
      stopAudioSyncTest();
      return;
    }
    _syncTestBeat = beat;
    final isAccent = beat == 1;
    final isLast = beat >= syncTestTotalBeats;
    AudioEngine.instance.playClick(accent: isAccent);

    final delayMs = (AudioEngine.instance.outputLatencySec * 1000.0)
        .round()
        .clamp(0, AppState.audioSyncMaxMs);
    _syncDotOnTimer?.cancel();
    _syncDotOffTimer?.cancel();

    void triggerFlash() {
      if (!mounted || !_syncTestRunning) return;
      setState(() => _syncDotLit = true);
      _syncDotOffTimer = Timer(syncTestFlashDuration, () {
        if (!mounted) return;
        if (isLast) {
          stopAudioSyncTest();
        } else {
          setState(() => _syncDotLit = false);
        }
      });
    }

    if (delayMs <= 0) {
      triggerFlash();
    } else {
      setState(() => _syncDotLit = false);
      _syncDotOnTimer = Timer(Duration(milliseconds: delayMs), triggerFlash);
    }

    if (!isLast) {
      _syncBeatTimer = Timer(syncTestBeatInterval, _fireSyncTestBeat);
    }
  }

  // ===========================================================================
  // Public API
  // ===========================================================================

  /// Rebuilds the profile list, preferences, and cloud status.
  void refresh() {
    if (mounted) setState(() {});
  }

  /// Compact JSON backup of the entire local save (all profiles).
  String exportBackupJson() => jsonEncode(AppState.instance.data);

  /// Validates and conflict-free merges a pasted backup JSON into local save.
  /// Returns `{ok, message, profile_count?}`.
  Map<String, dynamic> mergeBackupJsonText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return {'ok': false, 'message': 'Paste a Mulingo backup JSON code first.'};
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      decoded = null;
    }
    if (decoded is! Map) {
      return {
        'ok': false,
        'message':
            'Could not parse backup JSON — copy the full backup code and try again.',
      };
    }
    final imported = Map<String, dynamic>.from(decoded);
    final profs = imported['profiles'];
    if (profs is! List || profs.isEmpty) {
      return {
        'ok': false,
        'message': "Invalid Mulingo backup — missing 'profiles' list.",
      };
    }
    var valid = 0;
    for (final p in profs) {
      if (p is Map) {
        final id = (p['id'] ?? '').toString().trim();
        final name = (p['name'] ?? '').toString().trim();
        if (id.isNotEmpty || name.isNotEmpty) valid++;
      }
    }
    if (valid <= 0) {
      return {
        'ok': false,
        'message': 'Invalid Mulingo backup — no valid learner profiles found.',
      };
    }

    final app = AppState.instance;
    app.data = CloudSync.mergeSaveData(app.data, imported);
    app.migrateProfiles();
    final profiles = app.getProfiles();
    if (app.getActiveProfile().isEmpty && profiles.isNotEmpty) {
      app.data['active_profile_id'] = (profiles.first['id'] ?? '').toString();
    }
    app.saveState();
    // selectProfile re-saves and notifies all AppState listeners.
    app.selectProfile((app.data['active_profile_id'] ?? '').toString());
    final total = app.getProfiles().length;
    return {
      'ok': true,
      'message':
          'Merged backup safely! $total learner profile(s) synced with zero local progress lost.',
      'profile_count': total,
    };
  }

  // ===========================================================================
  // Actions
  // ===========================================================================

  void _tap() => AudioEngine.instance.playSfx('tap');

  void _setBackupStatus(String msg, bool ok) {
    setState(() {
      _backupStatus = msg;
      _backupStatusOk = ok;
    });
  }

  void _onCopyBackupCode() {
    final compact = exportBackupJson();
    Clipboard.setData(ClipboardData(text: compact)).catchError((_) {});
    _tap();
    final n = AppState.instance.getProfiles().length;
    _setBackupStatus(
      'Copied backup code to clipboard! ($n profile(s), ${compact.length} chars)',
      true,
    );
  }

  void _onMergeBackupPressed() {
    final res = mergeBackupJsonText(_backupCtrl.text);
    if (res['ok'] == true) {
      _backupCtrl.clear();
      _restoreOpen = false;
      AudioEngine.instance.playSfx('correct');
      _setBackupStatus((res['message'] ?? 'Backup merged!').toString(), true);
    } else {
      _tap();
      _setBackupStatus(
          (res['message'] ?? 'Could not merge backup JSON.').toString(), false);
    }
  }

  void _onCreateProfile() {
    final app = AppState.instance;
    var nm = _nameCtrl.text.trim();
    if (nm.isEmpty) nm = 'Player ${app.getProfiles().length + 1}';
    app.createProfile(
      nm,
      avatarId: _selectedAvatar,
      instrumentId: _selectedInstrument,
      vocalRangeId: _selectedRange,
      enabledInstruments: [_selectedInstrument],
    );
    _nameCtrl.clear();
    AudioEngine.instance.playSfx('correct');
    refresh();
  }

  void _onRename() {
    final nm = _renameCtrl.text.trim();
    if (nm.isEmpty) return;
    AppState.instance.setProfileName(nm);
    _renameCtrl.clear();
    _tap();
    FocusScope.of(context).unfocus();
  }

  // ===========================================================================
  // Build
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return Material(
      color: UITheme.bgMain,
      child: LayoutBuilder(
        builder: (context, constraints) {
          var w = constraints.maxWidth;
          if (!w.isFinite || w <= 1) w = MediaQuery.sizeOf(context).width;
          if (!w.isFinite || w <= 1) w = 1280;
          _vpW = w;
          final pad = _isNarrow ? 8.0 : (_isMobile ? 10.0 : 20.0);
          return ListenableBuilder(
            listenable: _listenable,
            builder: (context, _) {
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    pad, _isMobile ? 12 : 16, pad, _isMobile ? 24 : 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 16),
                        _buildSwitchPlayerCard(),
                        const SizedBox(height: 16),
                        _buildPreferencesCard(),
                        const SizedBox(height: 16),
                        _buildCloudCard(),
                        const SizedBox(height: 16),
                        _buildCreateCard(),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // --- Small building blocks -------------------------------------------------

  Widget _heading(String text, double size, {Color color = UITheme.textDark}) =>
      Text(text, style: UITheme.displayStyle(size: size, color: color));

  Widget _body(String text, {double? size, Color color = UITheme.textMuted, Key? key}) =>
      Text(text, key: key, style: UITheme.bodyStyle(size: size ?? _bodyFs, color: color));

  Widget _vgap(double h) => SizedBox(height: h);

  Widget _subPanel(Widget child, {Color color = UITheme.bgSubtle}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: UITheme.borderHairline, width: 1),
        ),
        child: child,
      );

  /// Segmented choice: filled accent when selected, ivory hairline otherwise.
  Widget _choiceButton({
    required Key key,
    required String label,
    required bool active,
    required Color accent,
    required VoidCallback onTap,
    double? height,
    double? fontSize,
    bool expand = true,
  }) {
    final h = height ?? _btnH;
    final fs = fontSize ?? (_isMobile ? 15 : 13);
    if (active) {
      return StorybookSegmentedButton(
        key: key,
        label: label,
        active: true,
        accent: accent,
        fontSize: fs,
        height: h,
        expand: expand,
        onPressed: onTap,
      );
    }
    return StorybookOutlineButton(
      key: key,
      label: label,
      borderColor: UITheme.borderHairline,
      textColor: UITheme.textMuted,
      fillColor: UITheme.bgSurface,
      fontSize: fs,
      height: h,
      radius: 12,
      expand: expand,
      onPressed: onTap,
    );
  }

  Widget _togglePill(Key key, bool on, ValueChanged<bool> onChanged) {
    final w = _isMobile ? 84.0 : 78.0;
    final h = _isMobile ? UITheme.mobileMinTouch : 44.0;
    final fs = _isMobile ? 15.0 : 14.0;
    return SizedBox(
      width: w,
      child: on
          ? StorybookButton(
              key: key,
              label: 'ON',
              fillColor: UITheme.green,
              shadowColor: UITheme.greenShadow,
              fontSize: fs,
              radius: 12,
              height: h,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              expand: true,
              onPressed: () => onChanged(false),
            )
          : StorybookSoftButton(
              key: key,
              label: 'OFF',
              tintBg: _offPillColor,
              textColor: UITheme.textMuted,
              fontSize: fs,
              radius: 12,
              height: h,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              expand: true,
              onPressed: () => onChanged(true),
            ),
    );
  }

  Widget _toggleRow(String title, String desc, Widget toggle) {
    return _subPanel(
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _heading(title, _subFs),
                _vgap(2),
                _body(desc, size: _isMobile ? 15 : 12),
              ],
            ),
          ),
          const SizedBox(width: 12),
          toggle,
        ],
      ),
    );
  }

  // --- HEADER ----------------------------------------------------------------

  Widget _buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Profiles & Settings',
            style: UITheme.displayStyle(size: _isMobile ? 22 : 24),
          ),
        ),
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 92),
          child: StorybookButton(
            key: const Key('profile_done_btn'),
            label: 'Done',
            fillColor: UITheme.green,
            shadowColor: UITheme.greenShadow,
            fontSize: 15,
            height: _isMobile ? UITheme.mobileMinTouch : 48,
            onPressed: () {
              _tap();
              widget.onClose?.call();
            },
          ),
        ),
      ],
    );
  }

  // --- CARD 1: SWITCH PLAYER -------------------------------------------------

  Widget _buildSwitchPlayerCard() {
    final app = AppState.instance;
    final profiles = app.getProfiles();
    final activeId = (app.getActiveProfile()['id'] ?? '').toString();
    final activeName = (app.getActiveProfile()['name'] ?? 'Learner').toString();
    final stackRow = _vpW < 500.0;

    final rows = <Widget>[];
    for (final p in profiles) {
      final pid = (p['id'] ?? '').toString();
      final isActive = pid == activeId;
      final instId = (p['instrument'] ?? MusicTheory.instrumentPiano).toString();
      final instName = InstrumentRegistry.getModule(instId).displayName;
      final xp = (p['xp'] as num?)?.toInt() ?? 0;
      final streak = (p['streak'] as num?)?.toInt() ?? 0;

      final left = Row(
        children: [
          AvatarBadgeWidget((p['avatar'] ?? 'pip').toString(), size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (p['name'] ?? 'Learner').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.displayStyle(size: _isMobile ? 19 : 17),
                ),
                _vgap(2),
                _body('$instName  ·  $xp XP  ·  $streak-day streak'),
              ],
            ),
          ),
        ],
      );

      final actions = Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (isActive)
            StorybookPill(
              key: Key('profile_active_$pid'),
              text: 'ACTIVE',
              backgroundColor: UITheme.green,
              fontSize: _isMobile ? 13 : 12,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: _isMobile ? 92 : 78),
              child: StorybookButton(
                key: Key('profile_select_$pid'),
                label: 'Select',
                fillColor: UITheme.blue,
                shadowColor: UITheme.blueShadow,
                fontSize: _isMobile ? 15 : 14,
                height: _isMobile ? UITheme.mobileMinTouch : 38,
                onPressed: () {
                  app.selectProfile(pid);
                  _tap();
                  refresh();
                },
              ),
            ),
          if (profiles.length > 1)
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: _isMobile ? 96 : 82),
              child: StorybookSoftButton(
                key: Key('profile_remove_$pid'),
                label: 'Remove',
                tintBg: _removeTint,
                textColor: UITheme.redShadow,
                fontSize: _isMobile ? 15 : 13,
                radius: 12,
                height: _isMobile ? UITheme.mobileMinTouch : 38,
                onPressed: () {
                  app.deleteProfile(pid);
                  refresh();
                },
              ),
            ),
        ],
      );

      rows.add(StorybookCard(
        key: Key('profile_row_$pid'),
        color: isActive ? UITheme.sageTint : UITheme.bgSurface,
        borderColor: isActive ? UITheme.green : UITheme.borderHairline,
        radius: 16,
        elevated: false,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: stackRow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [left, _vgap(10), actions],
              )
            : Row(
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 10),
                  actions,
                ],
              ),
      ));
    }

    final rename = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: SizedBox(
            height: _btnH,
            child: TextField(
              key: const Key('rename_profile_input'),
              controller: _renameCtrl,
              style: UITheme.bodyStyle(size: _isMobile ? 16 : 14),
              textAlignVertical: TextAlignVertical.center,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _onRename(),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Rename $activeName...',
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        StorybookSoftButton(
          key: const Key('rename_profile_btn'),
          label: 'Save',
          tintBg: UITheme.skyTint,
          textColor: UITheme.blueShadow,
          fontSize: _btnFs,
          radius: 12,
          height: _btnH,
          onPressed: _onRename,
        ),
      ],
    );

    return StorybookCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Switch Player', _cardFs),
          _vgap(10),
          ...spacedWidgets(rows, gap: 8),
          _vgap(12),
          _body('Rename Active Player', size: _isMobile ? 15 : 14),
          _vgap(6),
          rename,
        ],
      ),
    );
  }

  // --- CARD 2: ACTIVE PLAYER PREFERENCES -------------------------------------

  Widget _buildPreferencesCard() {
    final app = AppState.instance;

    final setupBtn = StorybookSoftButton(
      key: const Key('quick_setup_btn'),
      label: 'Run Quick Setup',
      tintBg: UITheme.skyTint,
      textColor: UITheme.blueShadow,
      fontSize: _isMobile ? _btnFs : 13,
      radius: 12,
      height: _isMobile ? _btnH : 38,
      expand: _isNarrow,
      onPressed: () {
        _tap();
        widget.onQuickSetup?.call();
      },
    );
    final prefTitle = _heading('Active Player Preferences', _cardFs);
    final prefHdr = _isNarrow
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [prefTitle, _vgap(8), setupBtn],
          )
        : Row(children: [Expanded(child: prefTitle), const SizedBox(width: 8), setupBtn]);

    // Display & Text Size
    final curScale = app.uiScaleMode;
    final scaleSel = _uiScaleChoices.firstWhere((c) => c.id == curScale,
        orElse: () => _uiScaleChoices.first);
    final scalePanel = _subPanel(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Display & Text Size', _subFs),
        _vgap(8),
        _body(scaleSel.desc, key: const Key('ui_scale_desc_lbl')),
        _vgap(8),
        storybookGrid([
          for (final c in _uiScaleChoices)
            _choiceButton(
              key: Key('ui_scale_btn_${c.id}'),
              label: c.label,
              active: c.id == curScale,
              accent: c.color,
              fontSize: _isMobile ? 15 : 14,
              onTap: () {
                app.setUiScaleMode(c.id);
                _tap();
              },
            ),
        ], 3),
      ],
    ));

    // Daily XP Goal
    final curGoal = app.dailyXpGoal;
    final goalSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _body('Daily Practice Goal', size: _isMobile ? 15 : 14),
        _vgap(6),
        storybookGrid([
          for (final g in _goalChoices)
            _choiceButton(
              key: Key('goal_btn_${g.id}'),
              label: g.label,
              active: int.parse(g.id) == curGoal,
              accent: g.color,
              onTap: () {
                app.setDailyXpGoal(int.parse(g.id));
                _tap();
              },
            ),
        ], _vpW >= 480 ? 3 : 1),
      ],
    );

    // Companion selector (6 original storybook companions)
    final curComp = app.companionId;
    final compCols = _vpW >= 720 ? 3 : (_vpW >= 460 ? 2 : 1);
    final compSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _body('Musical Companion (6 Storybook Friends)', size: _isMobile ? 15 : 14),
        _vgap(6),
        storybookGrid([for (final c in _companionChoices) _companionButton(c, c.id == curComp)],
            compCols),
      ],
    );

    // 3-Stage Reading Scaffolding
    final curStage = app.cueStage;
    final stageSel = _cueStageChoices.firstWhere((c) => int.parse(c.id) == curStage,
        orElse: () => _cueStageChoices.first);
    final cuePanel = _subPanel(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Reading Scaffolding (3-Stage Sheet Cues)', _subFs),
        _vgap(8),
        _body(stageSel.desc, size: _isMobile ? 15 : 12, key: const Key('cue_stage_desc_lbl')),
        _vgap(8),
        storybookGrid([
          for (final c in _cueStageChoices)
            _choiceButton(
              key: Key('cue_stage_btn_${c.id}'),
              label: c.label,
              active: int.parse(c.id) == curStage,
              accent: c.color,
              onTap: () {
                app.setCueStage(int.parse(c.id));
                _tap();
              },
            ),
        ], _vpW >= 620 ? 3 : 1),
      ],
    ));

    // Practice Setup
    final curPm = app.practiceInputMode;
    final pmSel = _practiceInputChoices.firstWhere((c) => c.id == curPm,
        orElse: () => _practiceInputChoices.first);
    final pmPanel = _subPanel(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('Practice Setup (How You Play)', _subFs),
        _vgap(8),
        _body(pmSel.desc, key: const Key('practice_mode_desc_lbl')),
        _vgap(8),
        storybookGrid([
          for (final c in _practiceInputChoices)
            _choiceButton(
              key: Key('practice_mode_btn_${c.id}'),
              label: c.label,
              active: c.id == curPm,
              accent: c.color,
              onTap: () {
                app.setPracticeInputMode(c.id);
                _tap();
              },
            ),
        ], _vpW >= 660 ? 3 : 1),
      ],
    ));

    final colorRow = _toggleRow(
      'Rainbow Note Colors',
      'Color-coded piano keys & sheet noteheads in Guided stage — great for beginners and learners!',
      _togglePill(const Key('color_keys_toggle'), app.colorKeysEnabled, (on) {
        app.setColorKeysEnabled(on);
        _tap();
      }),
    );
    final exploreRow = _toggleRow(
      'Free Explore Mode (Unlock All Lessons)',
      'Unlock every curriculum unit immediately — ideal for parents, teachers & explorers.',
      _togglePill(const Key('free_explore_toggle'), app.freeExploreMode, (on) {
        app.setFreeExploreMode(on);
        _tap();
      }),
    );
    final awakeRow = _toggleRow(
      'Keep Screen Awake',
      'Keeps your screen lit hands-free while reading sheet music or playing your instrument.',
      _togglePill(const Key('keep_screen_awake_toggle'), app.keepScreenAwake, (on) {
        app.setKeepScreenAwake(on);
        _tap();
      }),
    );

    // Vocal Range
    final curRange = app.vocalRangeId;
    final pr = app.getPersonalVocalRange();
    final calibrated = pr['calibrated'] == true;
    final rangeSummary = MusicTheory.formatVocalRangeSummary(pr);
    final testRangeBtn = StorybookButton(
      key: const Key('profile_test_vocal_range_btn'),
      label: 'Test My Vocal Range',
      fillColor: UITheme.rose,
      shadowColor: UITheme.roseShadow,
      fontSize: _isMobile ? _btnFs : 13.5,
      radius: 12,
      height: _isMobile ? _btnH : 40,
      expand: _vpW < 540.0,
      onPressed: () async {
        _tap();
        await VocalRangeFinderDialog.show(context);
        if (mounted) refresh();
      },
    );
    final rangeHeader = Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _heading('Singing Voice Range', _subFs),
        if (calibrated)
          fitPill(StorybookPill(
            key: const Key('profile_vocal_range_pill'),
            text: MusicTheory.formatVocalRangeSummary(pr, compact: true),
            backgroundColor: UITheme.sageTint,
            textColor: UITheme.greenShadow,
            fontSize: 12,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          )),
      ],
    );
    final rangeDesc = _body(
      calibrated
          ? 'Calibrated Voice Range: $rangeSummary — Singing lessons, Karaoke & Daily Pitch auto-fit your voice.'
          : 'Pitch targets for Singing, Karaoke & Daily Pitch: '
              '${MusicTheory.vocalRanges[curRange]?['name'] ?? ''} '
              '(${MusicTheory.vocalRanges[curRange]?['label'] ?? ''}).',
      size: _isMobile ? 15 : 12,
      key: const Key('profile_vocal_range_summary'),
    );
    final rangePanel = _subPanel(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_vpW < 540.0) ...[
          rangeHeader,
          _vgap(6),
          rangeDesc,
          _vgap(8),
          testRangeBtn,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [rangeHeader, _vgap(4), rangeDesc],
                ),
              ),
              const SizedBox(width: 10),
              testRangeBtn,
            ],
          ),
        _vgap(8),
        storybookGrid([
          for (final rid in _vocalRangeIds)
            _choiceButton(
              key: Key('vocal_range_btn_$rid'),
              label: _rangeShortLabel(rid),
              active: rid == curRange,
              accent: UITheme.rose,
              onTap: () {
                if (app.getPersonalVocalRange()['calibrated'] == true) {
                  app.clearPersonalVocalRange();
                }
                app.setVocalRangeId(rid);
                _tap();
              },
            ),
        ], 3),
      ],
    ));

    return StorybookCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          prefHdr,
          _vgap(12),
          _buildMyInstrumentsPanel(),
          _vgap(12),
          scalePanel,
          _vgap(12),
          goalSection,
          _vgap(12),
          compSection,
          _vgap(12),
          cuePanel,
          _vgap(12),
          pmPanel,
          _vgap(12),
          colorRow,
          _vgap(12),
          exploreRow,
          _vgap(12),
          awakeRow,
          _vgap(12),
          rangePanel,
          _vgap(12),
          _buildAudioMixPanel(),
          _vgap(12),
          _buildAudioSyncPanel(),
          _vgap(12),
          _buildMidiPanel(),
        ],
      ),
    );
  }

  static const int _maxVisibleInstChips = 5;

  Widget _buildMyInstrumentsPanel() {
    final app = AppState.instance;
    final enabled = app.enabledInstruments;
    final totalCount = InstrumentRegistry.getAllIds().length;
    final visible = enabled.take(_maxVisibleInstChips).toList();
    final extraCount = enabled.length - visible.length;
    final vertical = _vpW < 540.0;

    final chips = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final iid in visible)
          Builder(builder: (_) {
            final mod = InstrumentRegistry.getModule(iid);
            final isCur = iid == app.activeInstrument;
            return Container(
              key: Key('profile_inst_chip_$iid'),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: isCur ? UITheme.tintSurface(mod.color, 0.88) : UITheme.bgSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isCur ? mod.color : UITheme.borderHairline,
                  width: isCur ? 1.4 : 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InstrumentIconWidget(iid, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    mod.displayName,
                    style: UITheme.bodyBoldStyle(
                      size: _isMobile ? 13 : 12.5,
                      color: isCur ? UITheme.darken(mod.color, 0.2) : UITheme.textDark,
                    ),
                  ),
                ],
              ),
            );
          }),
        if (extraCount > 0)
          StorybookPill(
            key: const Key('profile_inst_more_pill'),
            text: '+$extraCount more',
            backgroundColor: UITheme.bgSurface,
            textColor: UITheme.textMuted,
            fontSize: 12,
          ),
      ],
    );

    final manageBtn = StorybookButton(
      key: const Key('profile_manage_inst_btn'),
      label: 'Manage Instruments',
      fillColor: UITheme.purple,
      shadowColor: UITheme.purpleShadow,
      fontSize: _isMobile ? _btnFs : 13,
      radius: 12,
      height: _isMobile ? _btnH : 40,
      expand: vertical,
      onPressed: () {
        _tap();
        InstrumentCatalogDialog.showManage(context);
      },
    );

    final header = Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _heading('My Instruments', _subFs),
        StorybookPill(
          key: const Key('profile_enabled_inst_pill'),
          text: '${enabled.length} / $totalCount active',
          backgroundColor: UITheme.purpleTint,
          textColor: UITheme.purpleShadow,
          fontSize: 11.5,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        ),
      ],
    );

    return _subPanel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (vertical) ...[
            header,
            _vgap(4),
            _body(
              'Turn instruments on or off anytime — hidden instruments keep all XP & stars safely saved.',
              size: _isMobile ? 14.5 : 12,
            ),
            _vgap(8),
            chips,
            _vgap(10),
            manageBtn,
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      header,
                      _vgap(3),
                      _body(
                        'Turn instruments on or off anytime — hidden instruments keep all XP & stars safely saved.',
                        size: 12,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                manageBtn,
              ],
            ),
            _vgap(8),
            chips,
          ],
        ],
      ),
    );
  }

  static String _rangeShortLabel(String rid) {
    switch (rid) {
      case 'soprano':
        return 'Soprano';
      case 'alto':
        return 'Alto';
      default:
        return 'Low';
    }
  }

  Widget _companionButton(_Choice c, bool selected) {
    final fs = _isMobile ? 15.0 : 13.0;
    final h = _isMobile ? 52.0 : 48.0;
    final label = '${c.label} · ${c.sub}';
    final avatar = AvatarBadgeWidget(c.id, size: 30);
    final key = Key('companion_btn_${c.id}');
    void onTap() {
      AppState.instance.setCompanionId(c.id);
      _tap();
    }

    if (selected) {
      return StorybookButton(
        key: key,
        label: label,
        fillColor: UITheme.tintSurface(c.color, 0.86),
        shadowColor: c.color,
        textColor: UITheme.darken(c.color, 0.18),
        fontSize: fs,
        radius: 14,
        height: h,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        leading: avatar,
        expand: true,
        onPressed: onTap,
      );
    }
    return StorybookOutlineButton(
      key: key,
      label: label,
      borderColor: UITheme.borderHairline,
      textColor: UITheme.textDark,
      fontSize: fs,
      height: h,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      leading: avatar,
      expand: true,
      onPressed: onTap,
    );
  }

  // --- Audio Mix ---------------------------------------------------------------

  Widget _buildAudioMixPanel() {
    final ae = AudioEngine.instance;
    double valueFor(String id) {
      switch (id) {
        case 'music':
          return ae.musicVolume;
        case 'guide':
          return ae.guideVolume;
        default:
          return ae.sfxVolume;
      }
    }

    void setFor(String id, double v) {
      switch (id) {
        case 'music':
          ae.musicVolume = v;
        case 'guide':
          ae.guideVolume = v;
        default:
          ae.sfxVolume = v;
      }
    }

    final cells = <Widget>[];
    for (final ch in _mixChannels) {
      final v = valueFor(ch.id);
      final pct = (v * 100).round();
      cells.add(Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
        decoration: BoxDecoration(
          color: UITheme.bgSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: UITheme.borderHairline, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    ch.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UITheme.displayStyle(size: _isMobile ? 15 : 13),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  pct <= 0 ? 'OFF' : '$pct%',
                  key: Key('mix_pct_${ch.id}'),
                  style: UITheme.displayStyle(
                      size: _isMobile ? 15 : 12, color: UITheme.darken(ch.color, 0.12)),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 6,
                activeTrackColor: ch.color,
                inactiveTrackColor: UITheme.progressTrack,
                thumbColor: ch.color,
                overlayColor: ch.color.withValues(alpha: 0.14),
              ),
              child: SizedBox(
                height: _isMobile ? UITheme.mobileMinTouch : 36,
                child: Slider(
                  key: Key('mix_slider_${ch.id}'),
                  value: v.clamp(0.0, 1.0),
                  min: 0,
                  max: 1,
                  divisions: 20,
                  onChanged: ae.muted ? null : (nv) => setFor(ch.id, nv),
                ),
              ),
            ),
          ],
        ),
      ));
    }

    return _subPanel(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _heading('Audio Balance Mix', _subFs),
                  _vgap(4),
                  _body('Fine-tune Backing Music, Guide Melody, and SFX levels independently.',
                      size: _isMobile ? 15 : 12),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Mute',
                    style: UITheme.bodyBoldStyle(
                        size: _isMobile ? 13 : 12, color: UITheme.textMuted)),
                _vgap(4),
                _togglePill(const Key('mute_toggle'), ae.muted, (on) {
                  ae.setMuted(on);
                }),
              ],
            ),
          ],
        ),
        _vgap(8),
        storybookGrid(cells, _vpW >= 680 ? 3 : 1),
      ],
    ));
  }

  // --- Audio-Visual Sync (Headsets) --------------------------------------------

  Widget _buildAudioSyncPanel() {
    final app = AppState.instance;
    final ae = AudioEngine.instance;
    final savedMs = app.audioSyncOffsetMs;
    final effectiveMs = ae.effectiveSyncOffsetMs;
    final sliderVal = (savedMs < 0 ? effectiveMs : savedMs).clamp(0, AppState.audioSyncMaxMs).toDouble();
    final valueText = savedMs < 0 ? 'Auto ($effectiveMs ms)' : '$savedMs ms';

    return _subPanel(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _heading('Audio–Visual Sync (Headsets)', _subFs),
                  _vgap(4),
                  _body(
                    'Delays the visual playhead slightly so notes line up with what you hear — great for Bluetooth earbuds!',
                    size: _isMobile ? 15 : 12,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StorybookPill(
              key: const Key('audio_sync_value_lbl'),
              text: valueText,
              backgroundColor: UITheme.skyTint,
              textColor: UITheme.blueShadow,
              fontSize: _isMobile ? 13 : 12,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
          ],
        ),
        _vgap(8),
        storybookGrid([
          for (final p in AppState.audioSyncPresets)
            _choiceButton(
              key: Key('audio_sync_preset_${p['ms']}'),
              label: '${p['label']}',
              active: savedMs == (p['ms'] as int),
              accent: (p['ms'] as int) == 180 ? UITheme.purple : UITheme.blue,
              fontSize: _isMobile ? 14 : 12.5,
              onTap: () {
                app.setAudioSyncOffsetMs(p['ms'] as int);
                _tap();
              },
            ),
        ], _vpW >= 540 ? 4 : 2),
        _vgap(6),
        Row(
          children: [
            Text('0 ms', style: UITheme.bodyStyle(size: 12, color: UITheme.textMuted)),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 6,
                  activeTrackColor: UITheme.blue,
                  inactiveTrackColor: UITheme.progressTrack,
                  thumbColor: UITheme.blue,
                  overlayColor: UITheme.blue.withValues(alpha: 0.14),
                ),
                child: SizedBox(
                  height: _isMobile ? UITheme.mobileMinTouch : 36,
                  child: Slider(
                    key: const Key('audio_sync_slider'),
                    value: sliderVal,
                    min: 0,
                    max: AppState.audioSyncMaxMs.toDouble(),
                    divisions: AppState.audioSyncMaxMs ~/ 10,
                    onChanged: (nv) => app.setAudioSyncOffsetMs((nv / 10).round() * 10),
                  ),
                ),
              ),
            ),
            Text('${AppState.audioSyncMaxMs} ms', style: UITheme.bodyStyle(size: 12, color: UITheme.textMuted)),
          ],
        ),
        _vgap(8),
        _buildAudioSyncTester(effectiveMs),
      ],
    ));
  }

  Widget _buildAudioSyncTester(int effectiveMs) {
    final activeDotColor = _syncTestBeat == 1 ? UITheme.yellow : UITheme.green;
    final dotColor = _syncDotLit ? activeDotColor : UITheme.borderSoft;
    final dot = Container(
      key: const Key('audio_sync_test_dot'),
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: dotColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: _syncDotLit ? UITheme.darken(activeDotColor, 0.22) : UITheme.borderHairline,
          width: 1.5,
        ),
        boxShadow: _syncDotLit
            ? [BoxShadow(color: activeDotColor.withValues(alpha: 0.55), blurRadius: 8, spreadRadius: 1)]
            : null,
      ),
    );

    final statusText = _syncTestRunning
        ? 'Beat ${_syncTestBeat.clamp(1, syncTestTotalBeats)} / $syncTestTotalBeats · flash +$effectiveMs ms'
        : 'Hear 4 clicks & watch the dot flash at +$effectiveMs ms';

    final btn = _syncTestRunning
        ? StorybookButton(
            key: const Key('audio_sync_test_btn'),
            label: 'Stop Test',
            fillColor: UITheme.red,
            shadowColor: UITheme.redShadow,
            fontSize: _isMobile ? 14 : 13,
            radius: 12,
            height: _isMobile ? 44 : 38,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            onPressed: toggleAudioSyncTest,
          )
        : StorybookSoftButton(
            key: const Key('audio_sync_test_btn'),
            label: 'Test Sync',
            tintBg: UITheme.goldTint,
            textColor: UITheme.orangeShadow,
            fontSize: _isMobile ? 14 : 13,
            radius: 12,
            height: _isMobile ? 44 : 38,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            onPressed: toggleAudioSyncTest,
          );

    return Container(
      key: const Key('audio_sync_tester_row'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: UITheme.bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: UITheme.borderHairline, width: 1),
      ),
      child: Row(
        children: [
          dot,
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              statusText,
              key: const Key('audio_sync_test_status'),
              style: UITheme.bodyStyle(
                size: _isMobile ? 13.5 : 12.5,
                color: _syncTestRunning ? UITheme.textDark : UITheme.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          btn,
        ],
      ),
    );
  }

  // --- MIDI ------------------------------------------------------------------------

  Widget _buildMidiPanel() {
    final midi = MidiInputEngine.instance;
    final connected = midi.isConnected;
    final vertical = _vpW < 540.0;
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _heading(_isNarrow ? 'USB / BT MIDI Keyboard' : 'USB / Bluetooth MIDI Keyboard',
                _subFs),
            StorybookPill(
              key: const Key('midi_badge'),
              text: connected ? 'Connected' : 'Offline',
              backgroundColor: connected ? UITheme.green : _offPillColor,
              textColor: connected ? Colors.white : UITheme.textMuted,
              fontSize: 11,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
          ],
        ),
        _vgap(4),
        _body(
          connected
              ? 'Connected: ${midi.deviceNames.join(', ')}'
              : 'No MIDI keyboard detected — plug in USB-C or pair Bluetooth MIDI and tap Refresh',
          size: _isMobile ? 15 : 12,
          key: const Key('midi_status_lbl'),
        ),
      ],
    );
    final refreshBtn = StorybookSoftButton(
      key: const Key('midi_refresh_btn'),
      label: 'Refresh MIDI',
      tintBg: UITheme.skyTint,
      textColor: UITheme.blueShadow,
      fontSize: _isMobile ? _btnFs : 13,
      radius: 12,
      height: _isMobile ? _btnH : 40,
      expand: vertical,
      onPressed: () {
        _tap();
        refresh();
      },
    );
    return _subPanel(vertical
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [info, _vgap(10), refreshBtn],
          )
        : Row(children: [Expanded(child: info), const SizedBox(width: 10), refreshBtn]));
  }

  // --- CARD 3: FAMILY CLOUD SYNC + OFFLINE BACKUP ------------------------------

  Widget _buildCloudCard() {
    final cs = CloudSync.instance;
    final st = cs.getStatus();
    final signed = st['signed_in'] == true;
    final pending = st['auth_pending'] == true;
    final syncing = st['syncing'] == true;
    final needsUri = st['needs_manual_uri'] == true;
    final lblFs = _isMobile ? _btnFs : 14.0;

    final buttons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (!signed)
          StorybookButton(
            key: const Key('cloud_signin_btn'),
            label: 'Sign in with Google',
            fillColor: UITheme.blue,
            shadowColor: UITheme.blueShadow,
            fontSize: lblFs,
            height: _btnH,
            onPressed: () => cs.startGoogleSignIn(),
          ),
        if (!signed && pending)
          StorybookSoftButton(
            key: const Key('cloud_cancel_btn'),
            label: 'Cancel',
            tintBg: UITheme.bgSurface,
            textColor: UITheme.textMuted,
            fontSize: _isMobile ? _btnFs : 13,
            radius: 12,
            height: _btnH,
            onPressed: () => cs.cancelPendingSignIn(),
          ),
        if (signed)
          StorybookButton(
            key: const Key('cloud_sync_btn'),
            label: syncing ? 'Syncing...' : 'Sync Now',
            fillColor: UITheme.green,
            shadowColor: UITheme.greenShadow,
            fontSize: lblFs,
            height: _btnH,
            onPressed: syncing ? null : () => cs.syncNow(),
          ),
        if (signed)
          StorybookOutlineButton(
            key: const Key('cloud_signout_btn'),
            label: 'Sign Out',
            borderColor: UITheme.red,
            textColor: UITheme.red,
            fontSize: lblFs,
            height: _btnH,
            onPressed: syncing ? null : () => cs.signOut(),
          ),
      ],
    );

    Widget? callbackRow;
    if (!signed && pending && needsUri) {
      final input = TextField(
        key: const Key('cloud_callback_input'),
        controller: _callbackCtrl,
        style: UITheme.bodyStyle(size: _isMobile ? 15 : 13),
        decoration: InputDecoration(
          isDense: true,
          hintText:
              "Optional fallback: paste browser redirect URL here if it didn't return automatically...",
          constraints: BoxConstraints(minHeight: _isMobile ? _btnH : 40),
        ),
      );
      final completeBtn = StorybookButton(
        key: const Key('cloud_callback_btn'),
        label: 'Complete Sign-In',
        fillColor: UITheme.green,
        shadowColor: UITheme.greenShadow,
        fontSize: _isMobile ? _btnFs : 13,
        height: _isMobile ? _btnH : 40,
        expand: _vpW < 560,
        onPressed: () => cs.completeGoogleSignInFromUri(_callbackCtrl.text),
      );
      callbackRow = _vpW < 560
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [input, _vgap(8), completeBtn],
            )
          : Row(children: [Expanded(child: input), const SizedBox(width: 8), completeBtn]);
    }

    return StorybookCard(
      color: UITheme.skyTint,
      borderColor: UITheme.blue,
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Family Cloud Sync (Google via Firebase)', _cardFs),
          _vgap(10),
          _body((st['message'] ?? '').toString(),
              size: _isMobile ? 15 : 14, key: const Key('cloud_status_lbl')),
          _vgap(10),
          buttons,
          if (callbackRow != null) ...[_vgap(10), callbackRow],
          _vgap(10),
          _buildBackupPanel(),
          _vgap(10),
          _buildGeminiKeyPanel(),
        ],
      ),
    );
  }

  void _onSaveGeminiKey() {
    final raw = _geminiKeyCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _geminiKeyStatus = 'Paste a Gemini API key first, or tap Clear Key.';
        _geminiKeyStatusOk = false;
      });
      return;
    }
    LocalSecrets.setUserGeminiApiKey(raw);
    _geminiKeyCtrl.clear();
    AudioEngine.instance.playSfx('correct');
    setState(() {
      _geminiKeyStatus =
          'Saved locally (${LocalSecrets.getMaskedGeminiApiKey()}) — AI Sheet Scan is now unlocked!';
      _geminiKeyStatusOk = true;
    });
  }

  void _onClearGeminiKey() {
    LocalSecrets.clearUserGeminiApiKey();
    _geminiKeyCtrl.clear();
    _tap();
    setState(() {
      _geminiKeyStatus = 'Cleared your saved Gemini API key from this browser/device.';
      _geminiKeyStatusOk = true;
    });
  }

  Widget _buildGeminiKeyPanel() {
    final hasAny = LocalSecrets.hasGeminiApiKey();
    final hasUser = LocalSecrets.hasUserGeminiApiKey();
    final masked = LocalSecrets.getMaskedGeminiApiKey();
    final fs = _isMobile ? _btnFs : 13.0;
    final h = _isMobile ? _btnH : 40.0;

    final desc = hasUser
        ? 'Using your local Gemini key ($masked) — stored only in this browser/device storage, never sent to Mulingo servers.'
        : (hasAny
            ? 'Gemini AI Scan is active ($masked). Paste a personal key below to override it locally.'
            : 'Offline Sheet Photo OMR & MusicXML/MIDI work 100% free with no key. Paste your own Google AI Studio Gemini API key to unlock ✨ AI Scan (saved only locally on this browser/device).');

    final input = TextField(
      key: const Key('gemini_key_input'),
      controller: _geminiKeyCtrl,
      obscureText: _geminiKeyObscured,
      autocorrect: false,
      enableSuggestions: false,
      style: UITheme.bodyStyle(size: _isMobile ? 15 : 13),
      decoration: InputDecoration(
        isDense: true,
        fillColor: UITheme.bgSubtle,
        hintText: 'Paste your Gemini API key (AIza...)...',
        constraints: BoxConstraints(minHeight: h),
        suffixIcon: IconButton(
          key: const Key('gemini_key_eye_btn'),
          tooltip: _geminiKeyObscured ? 'Show key' : 'Hide key',
          icon: Icon(
            _geminiKeyObscured ? Icons.visibility_rounded : Icons.visibility_off_rounded,
            size: 18,
            color: UITheme.textMuted,
          ),
          onPressed: () => setState(() => _geminiKeyObscured = !_geminiKeyObscured),
        ),
      ),
      onSubmitted: (_) => _onSaveGeminiKey(),
    );

    final saveBtn = StorybookButton(
      key: const Key('gemini_key_save_btn'),
      label: 'Save Key',
      fillColor: UITheme.purple,
      shadowColor: UITheme.purpleShadow,
      fontSize: fs,
      radius: 12,
      height: h,
      expand: _vpW < 520,
      onPressed: _onSaveGeminiKey,
    );

    final clearBtn = hasUser
        ? StorybookSoftButton(
            key: const Key('gemini_key_clear_btn'),
            label: 'Clear Key',
            tintBg: _removeTint,
            textColor: UITheme.redShadow,
            fontSize: fs,
            radius: 12,
            height: h,
            expand: _vpW < 520,
            onPressed: _onClearGeminiKey,
          )
        : null;

    return _subPanel(
      color: UITheme.bgSurface,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _heading('AI Sheet Scanner (Optional Gemini Key)', _subFs),
              StorybookPill(
                key: const Key('gemini_key_badge'),
                text: hasAny ? 'AI Scan Ready' : 'Optional',
                backgroundColor: hasAny ? UITheme.purple : _offPillColor,
                textColor: hasAny ? Colors.white : UITheme.textMuted,
                fontSize: 11,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
            ],
          ),
          _vgap(6),
          _body(desc, size: _isMobile ? 14.5 : 12, key: const Key('gemini_key_desc')),
          _vgap(8),
          if (_vpW < 520) ...[
            input,
            _vgap(8),
            saveBtn,
            if (clearBtn != null) ...[_vgap(6), clearBtn],
          ] else
            Row(
              children: [
                Expanded(child: input),
                const SizedBox(width: 8),
                saveBtn,
                if (clearBtn != null) ...[const SizedBox(width: 6), clearBtn],
              ],
            ),
          if (_geminiKeyStatus.isNotEmpty) ...[
            _vgap(6),
            Text(
              _geminiKeyStatus,
              key: const Key('gemini_key_status_lbl'),
              style: UITheme.bodyStyle(
                size: _isMobile ? 14 : 12,
                color: _geminiKeyStatusOk ? UITheme.greenShadow : UITheme.redShadow,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBackupPanel() {
    final fs = _isMobile ? _btnFs : 13.0;
    final h = _isMobile ? _btnH : 40.0;
    final restoreToggle = _restoreOpen
        ? StorybookSegmentedButton(
            key: const Key('backup_restore_toggle'),
            label: 'Restore / Merge Backup',
            active: true,
            accent: UITheme.purple,
            fontSize: fs,
            height: h,
            onPressed: () {
              _tap();
              setState(() => _restoreOpen = false);
            },
          )
        : StorybookSoftButton(
            key: const Key('backup_restore_toggle'),
            label: 'Restore / Merge Backup',
            tintBg: UITheme.purpleTint,
            textColor: UITheme.purpleShadow,
            fontSize: fs,
            radius: 12,
            height: h,
            onPressed: () {
              _tap();
              setState(() => _restoreOpen = true);
            },
          );

    return _subPanel(
      color: UITheme.bgSurface,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Offline Backup & Restore', _subFs),
          _vgap(8),
          _body(
            'Copy or merge your save JSON across devices anytime — works 100% offline with zero account setup.',
            size: _isMobile ? 15 : 12,
          ),
          _vgap(8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StorybookSoftButton(
                key: const Key('backup_copy_btn'),
                label: 'Copy Backup Code',
                tintBg: UITheme.skyTint,
                textColor: UITheme.blueShadow,
                fontSize: fs,
                radius: 12,
                height: h,
                onPressed: _onCopyBackupCode,
              ),
              restoreToggle,
            ],
          ),
          if (_backupStatus.isNotEmpty) ...[
            _vgap(8),
            Text(
              _backupStatus,
              key: const Key('backup_status_lbl'),
              style: UITheme.bodyStyle(
                size: _isMobile ? 15 : 12,
                color: _backupStatusOk ? UITheme.greenShadow : UITheme.redShadow,
              ),
            ),
          ],
          if (_restoreOpen) ...[
            _vgap(8),
            TextField(
              key: const Key('backup_json_input'),
              controller: _backupCtrl,
              minLines: 4,
              maxLines: 6,
              keyboardType: TextInputType.multiline,
              style: UITheme.bodyStyle(size: _isMobile ? 14 : 12),
              decoration: const InputDecoration(
                fillColor: UITheme.bgSubtle,
                hintText:
                    'Paste your Mulingo backup JSON here (merges conflict-free without losing local progress)...',
              ),
            ),
            _vgap(8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StorybookButton(
                  key: const Key('backup_merge_btn'),
                  label: 'Merge Backup JSON',
                  fillColor: UITheme.green,
                  shadowColor: UITheme.greenShadow,
                  fontSize: fs,
                  radius: 12,
                  height: h,
                  onPressed: _onMergeBackupPressed,
                ),
                StorybookSoftButton(
                  key: const Key('backup_cancel_btn'),
                  label: 'Cancel',
                  tintBg: UITheme.bgSubtle,
                  textColor: UITheme.textMuted,
                  fontSize: fs,
                  radius: 12,
                  height: h,
                  onPressed: () => setState(() => _restoreOpen = false),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // --- CARD 4: CREATE NEW LEARNER PROFILE --------------------------------------

  Widget _buildCreateCard() {
    final pickH = _isMobile ? UITheme.mobileMinTouch : 44.0;
    final pickFs = _isMobile ? 15.0 : 14.0;

    Widget picker({
      required Key key,
      required String label,
      required Widget leading,
      required bool selected,
      required Color color,
      required double minWidth,
      required double height,
      required double fontSize,
      required VoidCallback onTap,
    }) {
      final child = selected
          ? StorybookButton(
              key: key,
              label: label,
              fillColor: UITheme.tintSurface(color, 0.84),
              shadowColor: color,
              textColor: UITheme.darken(color, 0.20),
              fontSize: fontSize,
              radius: 14,
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              leading: leading,
              onPressed: onTap,
            )
          : StorybookOutlineButton(
              key: key,
              label: label,
              borderColor: UITheme.borderHairline,
              textColor: UITheme.textDark,
              fontSize: fontSize,
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              leading: leading,
              onPressed: onTap,
            );
      return ConstrainedBox(constraints: BoxConstraints(minWidth: minWidth), child: child);
    }

    final avatarRow = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final a in AppState.avatars)
          picker(
            key: Key('create_avatar_${a['id']}'),
            label: (a['label'] as String).split(' ').first,
            leading: AvatarBadgeWidget(a['id'] as String, size: 28),
            selected: a['id'] == _selectedAvatar,
            color: a['color'] as Color,
            minWidth: _isMobile ? 138 : 108,
            height: pickH,
            fontSize: pickFs,
            onTap: () {
              _tap();
              setState(() => _selectedAvatar = a['id'] as String);
            },
          ),
      ],
    );

    final selMod = InstrumentRegistry.getModule(_selectedInstrument);
    final instRow = _subPanel(
      color: UITheme.bgSurface,
      Row(
        children: [
          InstrumentIconWidget(selMod.id, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  selMod.displayName,
                  key: const Key('create_inst_selected_lbl'),
                  style: UITheme.displayStyle(size: _isMobile ? 16 : 15),
                ),
                Text(
                  '${selMod.familyLabel} · ${selMod.tagline}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UITheme.bodyStyle(size: _isMobile ? 13 : 12, color: UITheme.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StorybookSoftButton(
            key: const Key('create_inst_picker_btn'),
            label: 'Choose…',
            tintBg: UITheme.skyTint,
            textColor: UITheme.blueShadow,
            fontSize: _isMobile ? _btnFs : 13,
            radius: 12,
            height: _isMobile ? _btnH : 40,
            onPressed: () async {
              _tap();
              final picked = await InstrumentCatalogDialog.showPicker(
                context,
                selectedId: _selectedInstrument,
                title: 'Choose Starter Instrument',
                subtitle: 'New profiles start cleanly with this instrument — you can turn on more anytime.',
              );
              if (picked != null && mounted) {
                setState(() => _selectedInstrument = picked);
              }
            },
          ),
        ],
      ),
    );

    final rangeRow = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final rid in _vocalRangeIds)
          _choiceButton(
            key: Key('create_range_$rid'),
            label:
                '${MusicTheory.vocalRanges[rid]?['name'] ?? rid} (${MusicTheory.vocalRanges[rid]?['label'] ?? ''})',
            active: rid == _selectedRange,
            accent: UITheme.purple,
            height: _isMobile ? pickH : 40,
            fontSize: _isMobile ? pickFs : 13,
            expand: false,
            onTap: () {
              _tap();
              setState(() => _selectedRange = rid);
            },
          ),
      ],
    );

    return StorybookCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Add a New Learner Profile', _cardFs),
          _vgap(12),
          TextField(
            key: const Key('create_profile_name'),
            controller: _nameCtrl,
            style: UITheme.bodyStyle(size: 16),
            decoration: const InputDecoration(
              fillColor: UITheme.bgSubtle,
              hintText: "Enter learner's name (e.g., Leo, Maya)...",
              constraints: BoxConstraints(minHeight: 48),
            ),
          ),
          _vgap(12),
          _body('Pick an Avatar:', size: _isMobile ? 15 : 14),
          _vgap(8),
          avatarRow,
          _vgap(12),
          _body('Starting Instrument (changeable anytime):', size: _isMobile ? 15 : 14),
          _vgap(8),
          instRow,
          _vgap(12),
          _body('Singing Voice Range:', size: _isMobile ? 15 : 14),
          _vgap(8),
          rangeRow,
          _vgap(14),
          StorybookButton(
            key: const Key('create_profile_btn'),
            label: '+ Create Learner Profile',
            fillColor: UITheme.blue,
            shadowColor: UITheme.blueShadow,
            fontSize: 16,
            height: _isMobile ? UITheme.mobileCtaHeight : 48,
            expand: true,
            onPressed: _onCreateProfile,
          ),
        ],
      ),
    );
  }
}

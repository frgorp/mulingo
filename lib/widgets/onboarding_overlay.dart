import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/music_theory.dart';
import '../core/ui_theme.dart';
import '../instruments/instrument_module.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../state/app_state.dart';
import 'instrument_icon_widget.dart';
import 'mascot_widget.dart';
import 'nav_icon_widget.dart';
import 'vocal_range_finder_dialog.dart';

/// Warm, skippable 2-step first-run storybook setup overlay:
///
/// * **Step 1** — welcome companion, learner name field and the 9-instrument
///   visual card grid ([InstrumentIconWidget] + tagline; tapping previews it).
/// * **Step 2** — the 6 storybook companions with real portraits, Daily XP Goal
///   (`30 / 50 / 100 XP`) and **"How will you practice?"**
///   (`On-Screen Touch` | `Real Instrument (Mic)` | `MIDI Keyboard`, defaulting
///   to Mic for Singing/Violin/Cello/Flute/Dizi/Trumpet and Touch otherwise).
///
/// Completing persists name, instrument, companion, daily goal, practice input
/// mode and `onboarding_completed = true` through [AppState.instance]. The body
/// scrolls while the footer CTA stays pinned — zero overflow from `360×740`.
class OnboardingOverlay extends StatefulWidget {
  const OnboardingOverlay({
    super.key,
    this.onCompleted,
    this.onSkipped,
  });

  final ValueChanged<String>? onCompleted;
  final VoidCallback? onSkipped;

  static const List<Map<String, dynamic>> goalOptions = [
    {
      'xp': 30,
      'headline': '30 XP · 5 min Casual',
      'sub': 'A light, joyful daily warm-up',
      'color': UITheme.teal,
    },
    {
      'xp': 50,
      'headline': '50 XP · 10 min Regular',
      'sub': 'Balanced pace for steady progress',
      'color': UITheme.green,
    },
    {
      'xp': 100,
      'headline': '100 XP · 15 min Serious',
      'sub': 'Fast mastery & extra songs',
      'color': UITheme.orange,
    },
  ];

  static const List<Map<String, dynamic>> companionOptions = [
    {'id': 'pip', 'name': 'Pip', 'role': 'Music Cat', 'desc': 'Playful rhythm buddy who cheers every note!', 'color': UITheme.red},
    {'id': 'bramble', 'name': 'Bramble', 'role': 'Woodland Spirit', 'desc': 'Calm, cozy mentor in an acorn beret.', 'color': UITheme.green},
    {'id': 'sootie', 'name': 'Sootie', 'role': 'Star-Dust Sprite', 'desc': 'Fluffy musical dust puff carrying star candies!', 'color': UITheme.purple},
    {'id': 'ember', 'name': 'Ember', 'role': 'Hearth Flame', 'desc': 'Cozy crackling melody spirit full of spark!', 'color': UITheme.orange},
    {'id': 'mochi', 'name': 'Mochi', 'role': 'Leaf Guardian', 'desc': 'Gentle mossy friend with a wooden ocarina.', 'color': UITheme.teal},
    {'id': 'koda', 'name': 'Koda', 'role': 'Echo Spirit', 'desc': 'Forest chime keeper with bright ears.', 'color': UITheme.blue},
  ];

  static const List<Map<String, dynamic>> practiceModeOptions = [
    {'id': AppState.practiceModeTouch, 'label': 'On-Screen Touch', 'icon': 'play', 'color': UITheme.blue},
    {'id': AppState.practiceModeMic, 'label': 'Real Instrument (Mic)', 'icon': 'mic', 'color': UITheme.rose},
    {'id': AppState.practiceModeMidi, 'label': 'MIDI Keyboard', 'icon': 'midi', 'color': UITheme.purple},
  ];

  /// Instruments that default to live microphone practice.
  static const Set<String> micDefaultInstruments = {
    MusicTheory.instrumentVoice,
    MusicTheory.instrumentViolin,
    MusicTheory.instrumentCello,
    MusicTheory.instrumentFlute,
    MusicTheory.instrumentDizi,
    MusicTheory.instrumentTrumpet,
  };

  static String defaultPracticeModeFor(String instrumentId) =>
      micDefaultInstruments.contains(instrumentId)
          ? AppState.practiceModeMic
          : AppState.practiceModeTouch;

  @override
  State<OnboardingOverlay> createState() => OnboardingOverlayState();
}

class OnboardingOverlayState extends State<OnboardingOverlay> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _instSearch = TextEditingController();
  final ScrollController _scroll = ScrollController();
  int _step = 1;
  String _familyFilter = 'all';
  String _instQuery = '';
  late String _instrument;
  late String _companion;
  late int _goal;
  late String _practiceMode;

  int get currentStep => _step;
  String get selectedInstrument => _instrument;
  String get selectedCompanion => _companion;
  int get selectedDailyGoal => _goal;
  String get selectedPracticeMode => _practiceMode;

  @override
  void initState() {
    super.initState();
    final app = AppState.instance;
    _instrument = app.activeInstrument;
    if (!InstrumentRegistry.hasModule(_instrument)) {
      final ids = InstrumentRegistry.getAllIds();
      _instrument = ids.isNotEmpty ? ids.first : MusicTheory.instrumentPiano;
    }
    _companion = app.companionId;
    _goal = app.dailyXpGoal;
    if (_goal != 30 && _goal != 50 && _goal != 100) _goal = AppState.defaultDailyXpGoal;
    _practiceMode = OnboardingOverlay.defaultPracticeModeFor(_instrument);
    final current = '${app.getActiveProfile()['name'] ?? ''}';
    if (current != 'Music Explorer' && current != 'Learner Musician') {
      _name.text = current;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _instSearch.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void setStep(int step) {
    setState(() => _step = step >= 2 ? 2 : 1);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void pickInstrument(String id) {
    setState(() {
      _instrument = id;
      _practiceMode = OnboardingOverlay.defaultPracticeModeFor(id);
    });
    _playInstrumentWelcome(id);
  }

  void pickCompanion(String cid) {
    setState(() => _companion = AppState.companionIds.contains(cid) ? cid : 'pip');
    final ae = AudioEngine.instance;
    ae.stopAll();
    switch (_companion) {
      case 'bramble':
        ae.playNote(74, duration: 0.14, timbre: 'voice', volume: 0.62);
        ae.playNote(81, duration: 0.20, timbre: 'voice', volume: 0.58, delay: 0.12);
      case 'sootie':
        ae.playNote(76, duration: 0.11, timbre: 'marimba', volume: 0.60);
        ae.playNote(83, duration: 0.16, timbre: 'marimba', volume: 0.54, delay: 0.1);
      case 'ember':
        ae.playNote(69, duration: 0.14, timbre: 'trumpet', volume: 0.45);
        ae.playNote(76, duration: 0.18, timbre: 'marimba', volume: 0.52, delay: 0.12);
      case 'mochi':
        ae.playNote(72, duration: 0.15, timbre: 'flute', volume: 0.55);
        ae.playNote(79, duration: 0.20, timbre: 'flute', volume: 0.52, delay: 0.12);
      case 'koda':
        ae.playNote(79, duration: 0.14, timbre: 'dizi', volume: 0.48);
        ae.playNote(86, duration: 0.18, timbre: 'marimba', volume: 0.50, delay: 0.12);
      default:
        ae.playNote(72, duration: 0.13, timbre: 'marimba', volume: 0.62);
        ae.playNote(79, duration: 0.18, timbre: 'marimba', volume: 0.58, delay: 0.1);
    }
  }

  void pickGoal(int xp) {
    setState(() => _goal = xp);
    AudioEngine.instance.playSfx('click');
  }

  void pickPracticeMode(String mode) {
    if (!AppState.practiceInputModes.contains(mode)) return;
    setState(() => _practiceMode = mode);
    AudioEngine.instance.playSfx('click');
  }

  void _playInstrumentWelcome(String id) {
    final ae = AudioEngine.instance;
    ae.stopAll();
    final InstrumentModule? mod = InstrumentRegistry.getModuleOrNull(id);
    final timbre = mod?.timbre ?? 'piano';
    if (id == MusicTheory.instrumentGuitar) {
      ae.playGuitarChord('C', duration: 0.95);
    } else if (id == MusicTheory.instrumentUkulele) {
      ae.playUkuleleChord('C', duration: 0.85);
    } else if (mod != null && mod.supportsTwoHand) {
      ae.playChord(const [60, 64, 67], duration: 0.75, timbre: timbre, strumStep: 0.055);
    } else {
      final demos = mod?.studioDemoNotes ?? const [60];
      final m = demos.isNotEmpty ? demos[demos.length ~/ 2] : 60;
      ae.playNote(m, duration: 0.55, timbre: timbre, volume: 0.78);
    }
  }

  void _onPrimary() {
    if (_step == 1) {
      AudioEngine.instance.playSfx('click');
      setStep(2);
      return;
    }
    complete();
  }

  /// Persists every selection and marks onboarding completed.
  void complete() {
    final app = AppState.instance;
    if (!app.hasCustomEnabledInstruments) {
      app.setEnabledInstruments([_instrument]);
    }
    app.setActiveInstrument(_instrument);
    app.setCompanionId(_companion);
    app.setDailyXpGoal(_goal);
    app.setPracticeInputMode(_practiceMode);
    final entered = _name.text.trim();
    if (entered.isNotEmpty) app.setProfileName(entered);
    app.setOnboardingCompleted(true);
    AudioEngine.instance.playSfx('correct');
    widget.onCompleted?.call(_instrument);
  }

  void skip() {
    AppState.instance.setOnboardingCompleted(true);
    AudioEngine.instance.playSfx('click');
    widget.onSkipped?.call();
  }

  // ===========================================================================
  // UI
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final vp = Size(
        constraints.maxWidth.isFinite ? constraints.maxWidth : MediaQuery.sizeOf(context).width,
        constraints.maxHeight.isFinite ? constraints.maxHeight : MediaQuery.sizeOf(context).height,
      );
      final smallMob = vp.width < 560;
      final narrow = vp.width < 640;
      final compact = vp.width < 880;
      final marginX = smallMob ? 16.0 : (narrow ? 20.0 : (compact ? 40.0 : 64.0));
      final marginY = narrow ? 24.0 : 48.0;
      final maxW = narrow ? 544.0 : (compact ? 840.0 : 940.0);
      double idealH = _step == 1 ? 600.0 : 720.0;
      if (narrow) idealH = vp.height - marginY;
      final cardW = (vp.width - marginX).clamp(280.0, maxW);
      final avail = (vp.height - marginY).clamp(320.0, double.infinity);
      final cardH = idealH.clamp(320.0, avail);

      return Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            const Positioned.fill(
              child: ModalBarrier(
                dismissible: false,
                color: Color.fromRGBO(46, 36, 31, 0.56),
              ),
            ),
            Center(
              child: SizedBox(
                width: cardW.toDouble(),
                height: cardH.toDouble(),
                child: Container(
                  key: const Key('onboarding_card'),
                  padding: smallMob
                      ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                      : const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                  decoration: BoxDecoration(
                    color: UITheme.bgMain,
                    borderRadius: BorderRadius.circular(smallMob ? 20 : 22),
                    border: Border.all(color: UITheme.borderSoft, width: 2),
                    boxShadow: const [
                      BoxShadow(color: Color.fromRGBO(61, 46, 31, 0.18), blurRadius: 24, offset: Offset(0, 6)),
                    ],
                  ),
                  child: _buildCardContent(smallMob, narrow),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildCardContent(bool smallMob, bool narrow) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(smallMob),
        SizedBox(height: smallMob ? 10 : 12),
        Expanded(
          child: SingleChildScrollView(
            key: const Key('onboarding_scroll'),
            controller: _scroll,
            child: _step == 1
                ? _buildStep1(smallMob, narrow)
                : _buildStep2(smallMob, narrow),
          ),
        ),
        const Divider(height: 1, color: UITheme.borderSoft),
        const SizedBox(height: 10),
        _buildFooter(smallMob, narrow),
      ],
    );
  }

  Widget _stepDot(bool active) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: active ? 24 : 10,
        height: 10,
        decoration: BoxDecoration(
          color: active ? UITheme.green : UITheme.borderSoft,
          borderRadius: BorderRadius.circular(999),
        ),
      );

  Widget _buildHeader(bool smallMob) {
    return Row(
      children: [
        StorybookPill(
          key: const Key('onboarding_step_pill'),
          text: 'Step $_step of 2',
          backgroundColor: UITheme.green,
          fontSize: smallMob ? 14 : 13,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        ),
        const SizedBox(width: 10),
        _stepDot(_step == 1),
        const SizedBox(width: 6),
        _stepDot(_step == 2),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: StorybookOutlineButton(
              key: const Key('onboarding_skip'),
              label: smallMob ? 'Skip' : 'Skip for now',
              onPressed: skip,
              textColor: UITheme.textMuted,
              fontSize: smallMob ? 14 : 13,
              height: smallMob ? 44 : 38,
              radius: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionHeader(String text, bool smallMob) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: UITheme.displayStyle(size: smallMob ? 16 : 15)),
      );

  Widget _selectableCard({
    required Key key,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
    required Widget child,
    double radius = 16,
    double minHeight = 0,
  }) {
    final bg = selected ? Color.lerp(accent, UITheme.bgCard, 0.88)! : UITheme.bgCard;
    final border = selected ? accent : UITheme.borderSoft;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(radius),
            border: Border(
              top: BorderSide(color: border, width: 2),
              left: BorderSide(color: border, width: 2),
              right: BorderSide(color: border, width: 2),
              bottom: BorderSide(color: border, width: selected ? 4 : 2.5),
            ),
            boxShadow: const [BoxShadow(color: UITheme.shadowWarm, blurRadius: 6, offset: Offset(0, 2))],
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _grid({required int cols, required double gap, required List<Widget> children}) {
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final ch in children) SizedBox(width: w, child: ch)],
      );
    });
  }

  Widget _buildStep1(bool smallMob, bool narrow) {
    final allMods = InstrumentRegistry.getAllModules();
    final families = InstrumentRegistry.getFamilies();
    final q = _instQuery.trim().toLowerCase();
    final mods = [
      for (final m in allMods)
        if ((_familyFilter == 'all' || m.familyId == _familyFilter) &&
            (q.isEmpty ||
                m.displayName.toLowerCase().contains(q) ||
                m.tagline.toLowerCase().contains(q) ||
                m.familyLabel.toLowerCase().contains(q)))
          m,
    ];
    final cols = narrow ? 2 : 3;
    return Column(
      key: const Key('onboarding_step1'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            MascotWidget(
              companionId: _companion,
              mood: 'happy',
              size: narrow ? 54 : 68,
              tappable: false,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Welcome to Mulingo! Pick your first instrument',
                      style: UITheme.displayStyle(size: smallMob ? 22 : 24)),
                  const SizedBox(height: 3),
                  Text(
                    'Tap to hear its voice — start focused on one, and turn on any of the ${allMods.length} instruments anytime!',
                    style: UITheme.bodyStyle(size: smallMob ? 15 : 14, color: UITheme.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _sectionHeader('What should we call you? (Optional)', smallMob),
        SizedBox(
          height: smallMob ? 48 : 44,
          child: TextField(
            key: const Key('onboarding_name'),
            controller: _name,
            inputFormatters: [LengthLimitingTextInputFormatter(28)],
            style: UITheme.bodyStyle(size: 16),
            decoration: const InputDecoration(
              isDense: true,
              hintText: 'Enter a learner name (e.g., Maya, Leo)...',
            ),
          ),
        ),
        const SizedBox(height: 14),
        _sectionHeader('Choose your first instrument', smallMob),
        if (allMods.length > 6) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _onboardFamChip('all', 'All (${allMods.length})'),
                for (final f in families) ...[
                  const SizedBox(width: 6),
                  _onboardFamChip(f.id, f.label),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (allMods.length > 10) ...[
          SizedBox(
            height: 40,
            child: TextField(
              key: const Key('onboarding_inst_search'),
              controller: _instSearch,
              style: UITheme.bodyStyle(size: 14),
              decoration: const InputDecoration(
                isDense: true,
                fillColor: UITheme.bgSubtle,
                hintText: 'Search instruments...',
                prefixIcon: Icon(Icons.search_rounded, size: 18, color: UITheme.textMuted),
              ),
              onChanged: (v) => setState(() => _instQuery = v),
            ),
          ),
          const SizedBox(height: 8),
        ],
        _grid(
          cols: cols,
          gap: narrow ? 8 : 12,
          children: [
            for (final mod in mods) _instrumentCard(mod, smallMob, narrow),
          ],
        ),
      ],
    );
  }

  Widget _onboardFamChip(String id, String label) {
    final active = _familyFilter == id;
    return GestureDetector(
      key: Key('onboarding_fam_$id'),
      onTap: () => setState(() => _familyFilter = id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? UITheme.blue : UITheme.bgSubtle,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? UITheme.blue : UITheme.borderHairline,
            width: 1.1,
          ),
        ),
        child: Text(
          label,
          style: UITheme.bodyBoldStyle(
            size: 12,
            color: active ? Colors.white : UITheme.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _instrumentCard(InstrumentModule mod, bool smallMob, bool narrow) {
    final selected = mod.id == _instrument;
    return _selectableCard(
      key: Key('onboarding_inst_${mod.id}'),
      selected: selected,
      accent: mod.color,
      onTap: () => pickInstrument(mod.id),
      minHeight: smallMob ? 92 : 86,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: smallMob ? 10 : 12, vertical: smallMob ? 8 : 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InstrumentIconWidget(mod.id, size: smallMob ? 22 : 26),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    mod.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UITheme.displayStyle(size: narrow ? 15 : 17),
                  ),
                ),
                if (selected)
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(color: mod.color, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              mod.tagline,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: UITheme.bodyStyle(size: smallMob ? 13 : 12, color: UITheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep2(bool smallMob, bool narrow) {
    final cols = narrow ? 2 : 3;
    final gap = narrow ? 8.0 : 10.0;
    return Column(
      key: const Key('onboarding_step2'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Set your Daily Rhythm & Companion', style: UITheme.displayStyle(size: smallMob ? 22 : 24)),
        const SizedBox(height: 3),
        Text(
          'Pick a storybook companion to cheer you on, a cozy daily XP goal, and how you will practice.',
          style: UITheme.bodyStyle(size: smallMob ? 15 : 14, color: UITheme.textMuted),
        ),
        const SizedBox(height: 14),
        _sectionHeader('1. Choose your Musical Companion', smallMob),
        _grid(
          cols: cols,
          gap: gap,
          children: [
            for (final c in OnboardingOverlay.companionOptions) _companionCard(c, smallMob, narrow),
          ],
        ),
        const SizedBox(height: 14),
        _sectionHeader('2. Pick your Daily Practice Goal', smallMob),
        _grid(
          cols: narrow ? 1 : 3,
          gap: gap,
          children: [
            for (final g in OnboardingOverlay.goalOptions) _goalCard(g, smallMob),
          ],
        ),
        const SizedBox(height: 14),
        _sectionHeader('3. How will you practice?', smallMob),
        _buildPracticeModes(smallMob),
        const SizedBox(height: 6),
        Text(
          _practiceMode == AppState.practiceModeMic
              ? 'Mulingo listens to your real instrument or voice through the microphone.'
              : (_practiceMode == AppState.practiceModeMidi
                  ? 'Plug in a USB / Bluetooth MIDI keyboard for zero-latency chords.'
                  : 'Tap the on-screen keys, frets & note pads — works anywhere!'),
          style: UITheme.bodyStyle(size: 13, color: UITheme.textMuted),
        ),
        if (_instrument == MusicTheory.instrumentVoice) ...[
          const SizedBox(height: 12),
          _buildOnboardingVoiceRangeStrip(smallMob),
        ],
      ],
    );
  }

  Widget _buildOnboardingVoiceRangeStrip(bool smallMob) {
    final pr = AppState.instance.getPersonalVocalRange();
    final calibrated = pr['calibrated'] == true;
    final rangeSummary = MusicTheory.formatVocalRangeSummary(pr, compact: true);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: smallMob ? 10 : 12, vertical: 8),
      decoration: BoxDecoration(
        color: calibrated ? UITheme.sageTint : UITheme.roseTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: calibrated ? UITheme.green : UITheme.rose.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NavIconWidget(
                calibrated ? 'check' : 'mic',
                size: 16,
                color: calibrated ? UITheme.greenShadow : UITheme.roseShadow,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  calibrated
                      ? 'My Range: $rangeSummary'
                      : 'Optional: Find your exact vocal range (60s)',
                  style: UITheme.bodyBoldStyle(
                    size: smallMob ? 13 : 13.5,
                    color: calibrated ? UITheme.greenShadow : UITheme.roseShadow,
                  ),
                ),
              ),
            ],
          ),
          StorybookSoftButton(
            key: const Key('onboarding_test_range_btn'),
            label: calibrated ? 'Retest Range' : 'Test My Range',
            tintBg: UITheme.bgSurface,
            textColor: UITheme.roseShadow,
            fontSize: smallMob ? 13 : 13.5,
            radius: 999,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            onPressed: () async {
              AudioEngine.instance.playSfx('tap');
              await VocalRangeFinderDialog.show(context);
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
    );
  }

  Widget _companionCard(Map<String, dynamic> c, bool smallMob, bool narrow) {
    final cid = '${c['id']}';
    final color = c['color'] as Color;
    final selected = cid == _companion;
    return _selectableCard(
      key: Key('onboarding_companion_$cid'),
      selected: selected,
      accent: color,
      radius: 18,
      onTap: () => pickCompanion(cid),
      minHeight: smallMob ? 86 : 96,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: smallMob ? 8 : 12, vertical: 8),
        child: Row(
          children: [
            MascotWidget(
              companionId: cid,
              mood: selected ? 'happy' : 'idle',
              size: smallMob ? 46 : 60,
              tappable: false,
            ),
            SizedBox(width: smallMob ? 6 : 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${c['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UITheme.displayStyle(size: narrow ? 15 : 16),
                        ),
                      ),
                      if (selected)
                        smallMob
                            ? Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                              )
                            : StorybookPill(
                                text: 'Chosen',
                                backgroundColor: color,
                                fontSize: 11,
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${c['role']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UITheme.bodyStyle(size: smallMob ? 13 : 12, color: color),
                  ),
                  if (!narrow) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${c['desc']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: UITheme.bodyStyle(size: 11, color: UITheme.textMuted),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _goalCard(Map<String, dynamic> g, bool smallMob) {
    final xp = g['xp'] as int;
    final color = g['color'] as Color;
    final selected = xp == _goal;
    return _selectableCard(
      key: Key('onboarding_goal_$xp'),
      selected: selected,
      accent: color,
      onTap: () => pickGoal(xp),
      minHeight: smallMob ? 64 : 76,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('${g['headline']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UITheme.displayStyle(size: 16)),
                ),
                if (selected)
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    child: const Icon(Icons.star_rounded, size: 14, color: Colors.white),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text('${g['sub']}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: UITheme.bodyStyle(size: smallMob ? 14 : 12, color: UITheme.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _buildPracticeModes(bool smallMob) {
    Widget pill(Map<String, dynamic> m) {
      final id = '${m['id']}';
      final active = id == _practiceMode;
      final color = m['color'] as Color;
      return StorybookSegmentedButton(
        key: Key('onboarding_mode_$id'),
        label: '${m['label']}',
        active: active,
        onPressed: () => pickPracticeMode(id),
        accent: color,
        fontSize: smallMob ? 15 : 14,
        height: smallMob ? 48 : 44,
        expand: true,
        leading: NavIconWidget('${m['icon']}', size: 18, color: active ? Colors.white : color),
      );
    }

    final opts = OnboardingOverlay.practiceModeOptions;
    if (smallMob) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < opts.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            pill(opts[i]),
          ],
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: UITheme.bgSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: UITheme.borderHairline),
      ),
      child: Row(
        children: [
          for (int i = 0; i < opts.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: pill(opts[i])),
          ],
        ],
      ),
    );
  }

  Widget _buildFooter(bool smallMob, bool narrow) {
    final isStep1 = _step == 1;
    final ctaH = smallMob ? 54.0 : 46.0;
    final mod = InstrumentRegistry.getModuleOrNull(_instrument);
    final hint = isStep1
        ? 'First instrument: ${mod?.displayName ?? _instrument}'
        : 'Practice: ${AppState.practiceInputModeLabels[_practiceMode] ?? _practiceMode}';
    final primary = StorybookButton(
      key: const Key('onboarding_primary'),
      label: isStep1 ? 'Next: Daily Goal →' : 'Start Learning →',
      onPressed: _onPrimary,
      fillColor: UITheme.green,
      shadowColor: UITheme.greenShadow,
      fontSize: smallMob ? 17 : 16,
      height: ctaH,
      expand: smallMob,
    );
    return Row(
      children: [
        if (!isStep1) ...[
          StorybookOutlineButton(
            key: const Key('onboarding_back'),
            label: '← Back',
            onPressed: () {
              AudioEngine.instance.playSfx('click');
              setStep(1);
            },
            fontSize: 15,
            height: ctaH,
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          ),
          const SizedBox(width: 10),
        ],
        if (!smallMob)
          Expanded(
            child: Text(
              hint,
              key: const Key('onboarding_hint'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UITheme.bodyStyle(size: 14, color: UITheme.textMuted),
            ),
          ),
        if (smallMob)
          Expanded(child: primary)
        else
          ConstrainedBox(constraints: const BoxConstraints(minWidth: 196), child: primary),
      ],
    );
  }
}

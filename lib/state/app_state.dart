import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../core/map_utils.dart';
import '../core/music_theory.dart';
import '../core/platform_io.dart';
import '../core/ui_theme.dart';
import '../core/web_bridge.dart';

/// Offline-first multi-profile local persistence & gamification state manager.
/// Uses the SAVE_VERSION = 2 schema with strict per-instrument progress, SM-2 SRS
/// `skill_memory`, Practice Input Modes, personal vocal range, 7-day calendar,
/// 6 storybook companions, and conflict-free offline backup.
class AppState extends ChangeNotifier {
  static final AppState instance = AppState();

  static const int saveVersion = 2;
  static const String webSaveStorageKey = 'mulingo_save_v2';
  static VoidCallback? onStateSavedHook;
  static const int cueStageGuided = 0;
  static const int cueStageBridge = 1;
  static const int cueStageSightRead = 2;
  static const List<String> cueStageLabels = ['Guided', 'Bridge', 'Sight-Read'];

  static const Map<String, double> uiScaleModes = {
    'auto': 1.0,
    'large': 1.12,
    'xlarge': 1.22,
  };

  /// Audio-visual sync latency compensation in milliseconds (`-1` = Auto:
  /// 100 ms on Android to compensate AudioFlinger/headset output lag, 0 ms elsewhere).
  static const int audioSyncAuto = -1;
  static const int audioSyncMaxMs = 350;
  static const List<Map<String, dynamic>> audioSyncPresets = [
    {'ms': -1, 'label': 'Auto', 'desc': '100 ms on Android · 0 ms desktop'},
    {'ms': 60, 'label': 'Wired 60ms', 'desc': 'Speakers & wired earbuds'},
    {'ms': 180, 'label': 'BT 180ms', 'desc': 'Bluetooth headphones / earbuds'},
    {'ms': 0, 'label': 'Off 0ms', 'desc': 'No visual delay offset'},
  ];

  static const String practiceModeTouch = 'touch';
  static const String practiceModeMic = 'mic';
  static const String practiceModeMidi = 'midi';
  static const List<String> practiceInputModes = ['touch', 'mic', 'midi'];
  static const Map<String, String> practiceInputModeLabels = {
    'touch': 'On-Screen Touch',
    'mic': 'Real Instrument (Mic)',
    'midi': 'MIDI Keyboard',
  };

  static const List<double> srsIntervalsDays = [0.5, 1.0, 3.0, 7.0, 14.0, 30.0];
  static const int defaultDailyXpGoal = 50;
  static const List<Map<String, dynamic>> dailyXpGoalPresets = [
    {'xp': 30, 'label': 'Casual', 'minutes': '5 min'},
    {'xp': 50, 'label': 'Regular', 'minutes': '10 min'},
    {'xp': 100, 'label': 'Serious', 'minutes': '15 min'},
  ];

  static const List<String> dayShorts = [
    'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'
  ];
  static const List<String> companionIds = [
    'pip', 'bramble', 'sootie', 'ember', 'mochi', 'koda'
  ];

  static const List<Map<String, dynamic>> avatars = [
    {'id': 'pip', 'label': 'Pip the Music Cat', 'color': Color(0xFFC84B4B), 'glyph': 'PIP'},
    {'id': 'bramble', 'label': 'Bramble Spirit', 'color': Color(0xFF5A9367), 'glyph': 'BRM'},
    {'id': 'sootie', 'label': 'Sootie Star-Dust', 'color': Color(0xFF6D5B8F), 'glyph': 'SOT'},
    {'id': 'ember', 'label': 'Ember Hearth Flame', 'color': Color(0xFFD97E4A), 'glyph': 'EMB'},
    {'id': 'mochi', 'label': 'Mochi Leaf Guardian', 'color': Color(0xFF4A9894), 'glyph': 'MCH'},
    {'id': 'koda', 'label': 'Koda Echo Spirit', 'color': Color(0xFF4E89AE), 'glyph': 'KOD'},
    {'id': 'coro', 'label': 'Coro Bakery Owl', 'color': Color(0xFFD97E4A), 'glyph': 'COR'},
    {'id': 'lulu', 'label': 'Lulu Sea Gull', 'color': Color(0xFF4E89AE), 'glyph': 'LUL'},
    {'id': 'momo', 'label': 'Momo Twilight', 'color': Color(0xFF6D5B8F), 'glyph': 'MOM'},
  ];

  static const Map<String, Map<String, dynamic>> badgeCatalog = {
    'first_lesson': {'title': 'First Note!', 'desc': 'Complete your very first music lesson.', 'color': Color(0xFF5A9367), 'icon': '1ST'},
    'daily_pitch_hero': {'title': 'Daily Pitch Hero', 'desc': 'Finish a Daily Pitch Training session.', 'color': Color(0xFF4E89AE), 'icon': 'EAR'},
    'streak_3': {'title': '3-Day Groove', 'desc': 'Keep your practice streak alive for 3 days.', 'color': Color(0xFFD97E4A), 'icon': '3D'},
    'streak_7': {'title': 'Weekly Virtuoso', 'desc': 'Practice 7 days in a row!', 'color': Color(0xFFC84B4B), 'icon': '7D'},
    'piano_pro': {'title': 'Piano Explorer', 'desc': 'Complete a Piano track lesson.', 'color': Color(0xFF4E89AE), 'icon': 'PNO'},
    'guitar_hero': {'title': 'Guitar Strummer', 'desc': 'Complete a Guitar track lesson.', 'color': Color(0xFFD97E4A), 'icon': 'GTR'},
    'ukulele_star': {'title': 'Island Strummer', 'desc': 'Complete a Ukulele track lesson.', 'color': Color(0xFF4A9894), 'icon': 'UKE'},
    'violin_virtuoso': {'title': 'Violin Virtuoso', 'desc': 'Complete a Violin intonation or play-along lesson.', 'color': Color(0xFFC84B4B), 'icon': 'VLN'},
    'cello_champ': {'title': 'Cello Champion', 'desc': 'Complete a Cello intonation or play-along lesson.', 'color': Color(0xFF6D5B8F), 'icon': 'CLO'},
    'songbird': {'title': 'Super Songbird', 'desc': 'Complete a Singing lesson with pitch tracking.', 'color': Color(0xFFB85D7A), 'icon': 'VOX'},
    'karaoke_star': {'title': 'Karaoke Star', 'desc': 'Finish a song in Singing Karaoke Mode!', 'color': Color(0xFFB85D7A), 'icon': 'KAR'},
    'chord_combo_pro': {'title': 'Chord Combo Pro', 'desc': 'Master a Chord Combinations transition drill.', 'color': Color(0xFF4A9894), 'icon': 'CMB'},
    'scale_master': {'title': 'Scale Climber', 'desc': 'Complete a Major or Minor Scale exercise.', 'color': Color(0xFF5A9367), 'icon': 'SCL'},
    'young_composer': {'title': 'Young Composer', 'desc': 'Compose your own original melody in Theory & Compose!', 'color': Color(0xFF6D5B8F), 'icon': 'CMP'},
    'pitch_perfect': {'title': 'Pitch Perfect', 'desc': 'Finish any lesson with 100% accuracy!', 'color': Color(0xFFE3A845), 'icon': '100'},
    'xp_300': {'title': 'Rising Star', 'desc': 'Earn 300 total XP.', 'color': Color(0xFFE3A845), 'icon': 'XP'},
    'multi_instrument': {'title': 'One-Learner Band', 'desc': 'Complete lessons on at least 2 different instruments.', 'color': Color(0xFF4A9894), 'icon': 'BND'},
    'duet_partner': {'title': 'Duet Harmony', 'desc': 'Perform a 2-instrument song together in Duet Mode!', 'color': Color(0xFFC84B4B), 'icon': 'DUE'},
    'multi_octave_pro': {'title': 'Multi-Octave Explorer', 'desc': 'Complete a 2-Octave or Extended Range mastery lesson!', 'color': Color(0xFF6D5B8F), 'icon': '2X8'},
    'pop_star': {'title': 'Pop Band Star', 'desc': 'Perform a Pop Song Workshop track or Pop Bootcamp lesson!', 'color': Color(0xFFE3A845), 'icon': 'POP'},
    'wind_virtuoso': {'title': 'Flute & Dizi Wind Star', 'desc': 'Complete a Concert Flute or Chinese Bamboo Dizi lesson!', 'color': Color(0xFF5B8FA8), 'icon': 'WND'},
    'brass_hero': {'title': 'Trumpet Brass Hero', 'desc': 'Complete a Trumpet valve & brass lesson!', 'color': Color(0xFFD4952A), 'icon': 'TPT'},
    'world_traveler': {'title': 'World Music Traveler', 'desc': 'Complete a Cultural Scales & World Music lesson!', 'color': Color(0xFFB85D7A), 'icon': 'WLD'},
    'songbook_star': {'title': 'Global Songbook Star', 'desc': 'Perform a full song in the Global Songbook!', 'color': Color(0xFFE3A845), 'icon': 'SNG'},
  };

  // Optional external providers wired by Curriculum & InstrumentRegistry on init
  static List<Map<String, dynamic>> Function(String instrumentId)?
      unitsForInstrumentProvider;
  static List<Map<String, dynamic>> Function()? theoryUnitsProvider;
  static Map<String, Map<String, dynamic>> Function()?
      moduleBadgeDefsProvider;
  static List<String> Function(String sessionId, String instrumentUsed)?
      moduleUnlockedBadgesProvider;
  static List<String> Function()? registeredInstrumentIdsProvider;

  String? saveFilePathOverride;
  bool persistenceEnabled = true;
  String todayOverride = '';
  final List<String> _recentUnlockedBadges = [];

  Map<String, dynamic> data = {
    'version': saveVersion,
    'active_profile_id': '',
    'profiles': <Map<String, dynamic>>[],
  };

  String? _resolvedSavePath;
  bool _initialized = false;

  bool get isInitialized => _initialized;
  List<String> get recentUnlockedBadges =>
      List.unmodifiable(_recentUnlockedBadges);

  bool get _useWebKvStorage =>
      saveFilePathOverride == null && (kIsWeb || WebBridge.memoryStoreForTesting != null);

  Future<void> initialize() async {
    if (!_useWebKvStorage && persistenceEnabled) {
      if (saveFilePathOverride != null) {
        _resolvedSavePath = saveFilePathOverride;
      } else {
        try {
          final dir = await getApplicationDocumentsDirectory();
          _resolvedSavePath = '${dir.path}/mulingo_save.json';
        } catch (_) {
          _resolvedSavePath = null;
        }
      }
    }
    loadStateSync();
    _initialized = true;
  }

  void loadStateSync() {
    if (persistenceEnabled) {
      String? raw;
      if (_useWebKvStorage) {
        raw = WebBridge.kvGet(webSaveStorageKey);
      } else if (_resolvedSavePath != null) {
        raw = readFileStringSync(_resolvedSavePath!);
      }
      if (raw != null && raw.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic> && decoded.containsKey('profiles')) {
            data = decoded;
            migrateProfiles();
          }
        } catch (_) {}
      }
    }

    final profiles = getProfiles();
    if (profiles.isEmpty) {
      final defaultId = createProfile(
        'Music Explorer',
        avatarId: 'pip',
        instrumentId: MusicTheory.instrumentPiano,
        vocalRangeId: 'soprano',
        markOnboarded: false,
      );
      data['active_profile_id'] = defaultId;
      saveState();
    } else if (getActiveProfile().isEmpty) {
      data['active_profile_id'] = profiles.first['id'];
      saveState();
    }
    notifyListeners();
  }

  void saveState() {
    if (!persistenceEnabled) return;
    if (_useWebKvStorage) {
      try {
        WebBridge.kvSet(webSaveStorageKey, jsonEncode(data));
      } catch (_) {}
    } else if (_resolvedSavePath != null) {
      try {
        writeFileStringSync(
          _resolvedSavePath!,
          const JsonEncoder.withIndent('\t').convert(data),
          createParent: true,
        );
      } catch (_) {}
    } else {
      return;
    }
    onStateSavedHook?.call();
  }

  String getTodayStr() {
    if (todayOverride.isNotEmpty) return todayOverride;
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  static Map<String, Map<String, dynamic>> getBadgeCatalog() {
    final out = <String, Map<String, dynamic>>{
      for (final e in badgeCatalog.entries) e.key: Map<String, dynamic>.from(e.value)
    };
    final extra = moduleBadgeDefsProvider?.call();
    if (extra != null) {
      for (final e in extra.entries) {
        if (e.key.trim().isNotEmpty) {
          out[e.key.trim()] = Map<String, dynamic>.from(e.value);
        }
      }
    }
    return out;
  }

  static Map<String, dynamic> makeEmptyInstrumentProgress() => {
        'xp': 0,
        'sessions': 0,
        'last_played_date': '',
        'completed_lessons': <String, dynamic>{},
        'note_mastery': <String, dynamic>{},
        'skill_memory': <String, dynamic>{},
        'custom_settings': <String, dynamic>{},
      };

  static Map<String, dynamic> _normalizeLessonRecord(dynamic raw) {
    if (raw is! Map) {
      return {'stars': 0, 'best_accuracy': 0.0, 'completions': 0};
    }
    final stars = ((raw['stars'] as num?)?.toInt() ?? 0).clamp(0, 3);
    final bestAcc = math.max(0.0, (raw['best_accuracy'] as num?)?.toDouble() ?? 0.0);
    final completions = math.max(
      (raw['completions'] as num?)?.toInt() ?? 0,
      stars > 0 ? 1 : 0,
    );
    return {
      'stars': stars,
      'best_accuracy': bestAcc,
      'completions': completions,
    };
  }

  static Map<String, dynamic> _normalizeNoteMasteryMap(dynamic raw) {
    final out = <String, dynamic>{};
    if (raw is! Map) return out;
    for (final e in raw.entries) {
      final k = e.key.toString().trim();
      if (k.isEmpty || e.value is! Map) continue;
      final v = e.value as Map;
      out[k] = {
        'hits': math.max(0, (v['hits'] as num?)?.toInt() ?? 0),
        'misses': math.max(0, (v['misses'] as num?)?.toInt() ?? 0),
      };
    }
    return out;
  }

  static Map<String, dynamic> _normalizeSkillMemoryMap(dynamic raw) {
    final out = <String, dynamic>{};
    if (raw is! Map) return out;
    for (final e in raw.entries) {
      final k = e.key.toString().trim();
      if (k.isEmpty || e.value is! Map) continue;
      final v = e.value as Map;
      out[k] = {
        'kind': (v['kind'] ?? 'note').toString(),
        'label': (v['label'] ?? k).toString(),
        'strength': ((v['strength'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
        'interval_days': math.max(0.25, (v['interval_days'] as num?)?.toDouble() ?? 1.0),
        'last_ts': math.max(0, (v['last_ts'] as num?)?.toInt() ?? 0),
        'due_ts': math.max(0, (v['due_ts'] as num?)?.toInt() ?? 0),
        'hits': math.max(0, (v['hits'] as num?)?.toInt() ?? 0),
        'misses': math.max(0, (v['misses'] as num?)?.toInt() ?? 0),
        'meta': v['meta'] is Map
            ? Map<String, dynamic>.from(v['meta'] as Map)
            : <String, dynamic>{},
      };
    }
    return out;
  }

  static Map<String, dynamic> _normalizeInstrumentProgressEntry(dynamic raw) {
    final out = makeEmptyInstrumentProgress();
    if (raw is! Map) return out;
    for (final e in raw.entries) {
      final k = e.key.toString();
      if (!out.containsKey(k)) {
        out[k] = e.value;
      }
    }
    out['xp'] = math.max(0, (raw['xp'] as num?)?.toInt() ?? 0);
    out['sessions'] = math.max(0, (raw['sessions'] as num?)?.toInt() ?? 0);
    out['last_played_date'] = (raw['last_played_date'] ?? '').toString();

    final clOut = <String, dynamic>{};
    if (raw['completed_lessons'] is Map) {
      for (final e in (raw['completed_lessons'] as Map).entries) {
        final lid = e.key.toString().trim();
        if (lid.isNotEmpty) clOut[lid] = _normalizeLessonRecord(e.value);
      }
    }
    out['completed_lessons'] = clOut;
    out['note_mastery'] = _normalizeNoteMasteryMap(raw['note_mastery']);
    out['skill_memory'] = _normalizeSkillMemoryMap(raw['skill_memory']);
    out['custom_settings'] = raw['custom_settings'] is Map
        ? Map<String, dynamic>.from(raw['custom_settings'] as Map)
        : <String, dynamic>{};
    return out;
  }

  static String _inferInstrumentForLesson(
      String lessonId, String fallbackInstrument) {
    if (lessonId.startsWith('sight_read_sprint_')) {
      final suffix = lessonId.substring('sight_read_sprint_'.length).trim();
      if (suffix.isNotEmpty) return suffix;
    }
    for (final iid in MusicTheory.getInstrumentOrder()) {
      if (lessonId.startsWith('${iid}_')) return iid;
    }
    if (lessonId.startsWith('sing_') ||
        lessonId.startsWith('voice_') ||
        lessonId.startsWith('karaoke_')) {
      return MusicTheory.instrumentVoice;
    }
    return fallbackInstrument.isNotEmpty
        ? fallbackInstrument
        : MusicTheory.instrumentPiano;
  }

  Map<String, dynamic> _ensureInstrumentProgress(
      Map<String, dynamic> p, String instrumentId) {
    if (p['instrument_progress'] is! Map) {
      p['instrument_progress'] = <String, dynamic>{};
    }
    final ip = p['instrument_progress'] as Map<String, dynamic>;
    if (ip[instrumentId] is! Map) {
      ip[instrumentId] = makeEmptyInstrumentProgress();
    } else {
      final cur = ip[instrumentId] as Map<String, dynamic>;
      cur.putIfAbsent('xp', () => 0);
      cur.putIfAbsent('sessions', () => 0);
      cur.putIfAbsent('last_played_date', () => '');
      if (cur['completed_lessons'] is! Map) {
        cur['completed_lessons'] = <String, dynamic>{};
      }
      if (cur['note_mastery'] is! Map) {
        cur['note_mastery'] = <String, dynamic>{};
      }
      if (cur['skill_memory'] is! Map) {
        cur['skill_memory'] = <String, dynamic>{};
      }
      if (cur['custom_settings'] is! Map) {
        cur['custom_settings'] = <String, dynamic>{};
      }
    }
    return ip[instrumentId] as Map<String, dynamic>;
  }

  Map<String, dynamic> getInstrumentProgress(String instrumentId) {
    final iid = instrumentId.trim();
    final p = getActiveProfile();
    if (p.isEmpty || iid.isEmpty) return makeEmptyInstrumentProgress();
    final ip = p['instrument_progress'];
    if (ip is! Map || !ip.containsKey(iid)) return makeEmptyInstrumentProgress();
    return _normalizeInstrumentProgressEntry(ip[iid]);
  }

  dynamic getInstrumentSetting(String instrumentId, String key,
      [dynamic defaultVal]) {
    final p = getActiveProfile();
    if (p.isEmpty || instrumentId.trim().isEmpty || key.trim().isEmpty) {
      return defaultVal;
    }
    final ip = p['instrument_progress'];
    if (ip is! Map || ip[instrumentId] is! Map) return defaultVal;
    final cs = (ip[instrumentId] as Map)['custom_settings'];
    if (cs is Map && cs.containsKey(key)) return cs[key];
    return defaultVal;
  }

  void setInstrumentSetting(String instrumentId, String key, dynamic value) {
    final p = getActiveProfile();
    if (p.isEmpty || instrumentId.trim().isEmpty || key.trim().isEmpty) return;
    final entry = _ensureInstrumentProgress(p, instrumentId.trim());
    (entry['custom_settings'] as Map<String, dynamic>)[key.trim()] = value;
    saveState();
    notifyListeners();
  }

  void migrateProfiles() {
    data['version'] = saveVersion;
    final rawProfiles = data['profiles'];
    if (rawProfiles is! List) {
      data['profiles'] = <Map<String, dynamic>>[];
      return;
    }
    final normalized = <Map<String, dynamic>>[];
    for (final rawP in rawProfiles) {
      if (rawP is! Map) continue;
      final p = Map<String, dynamic>.from(rawP);
      p.putIfAbsent('instrument', () => MusicTheory.instrumentPiano);
      if (!MusicTheory.vocalRanges.containsKey(p['vocal_range']?.toString())) {
        p['vocal_range'] = 'soprano';
      }
      p.putIfAbsent('color_keys', () => true);
      p.putIfAbsent('hide_visual_cues', () => false);
      if (!p.containsKey('cue_stage')) {
        p['cue_stage'] =
            (p['hide_visual_cues'] == true) ? cueStageSightRead : cueStageGuided;
      } else {
        p['cue_stage'] =
            ((p['cue_stage'] as num?)?.toInt() ?? cueStageGuided)
                .clamp(cueStageGuided, cueStageSightRead);
      }
      if (p['cue_stage'] == cueStageSightRead) {
        p['hide_visual_cues'] = true;
      } else if (p['hide_visual_cues'] == true) {
        p['cue_stage'] = cueStageSightRead;
      }
      p['note_mastery'] = _normalizeNoteMasteryMap(p['note_mastery']);
      p['xp'] = math.max(0, (p['xp'] as num?)?.toInt() ?? 0);
      p['gems'] = math.max(0, (p['gems'] as num?)?.toInt() ?? 25);
      p['streak'] = math.max(0, (p['streak'] as num?)?.toInt() ?? 0);
      p['best_streak'] = math.max(0, (p['best_streak'] as num?)?.toInt() ?? 0);
      p['last_active_date'] = (p['last_active_date'] ?? '').toString();
      p['daily_pitch_dates'] = (p['daily_pitch_dates'] is List)
          ? List<String>.from(
              (p['daily_pitch_dates'] as List).map((e) => e.toString()))
          : <String>[];
      p['completed_lessons'] = (p['completed_lessons'] is Map)
          ? Map<String, dynamic>.from(p['completed_lessons'] as Map)
          : <String, dynamic>{};
      p['badges'] = (p['badges'] is List)
          ? List<String>.from((p['badges'] as List).map((e) => e.toString()))
          : <String>[];
      p['instruments_played'] = (p['instruments_played'] is List)
          ? List<String>.from(
              (p['instruments_played'] as List).map((e) => e.toString()))
          : <String>[];
      if (p['enabled_instruments'] is List) {
        final clean = <String>[];
        for (final item in (p['enabled_instruments'] as List)) {
          final s = item.toString().trim();
          if (s.isNotEmpty && !clean.contains(s)) clean.add(s);
        }
        p['enabled_instruments'] = clean.isEmpty ? null : clean;
      } else {
        p['enabled_instruments'] = null;
      }
      p['enabled_instruments_updated_at'] =
          math.max(0, (p['enabled_instruments_updated_at'] as num?)?.toInt() ?? 0);
      final goal = (p['daily_xp_goal'] as num?)?.toInt() ?? 0;
      p['daily_xp_goal'] = goal > 0 ? goal : defaultDailyXpGoal;
      p['daily_xp_by_date'] = (p['daily_xp_by_date'] is Map)
          ? Map<String, dynamic>.from(p['daily_xp_by_date'] as Map)
          : <String, dynamic>{};
      p['free_explore_mode'] = p['free_explore_mode'] == true;
      p['keep_screen_awake'] = p['keep_screen_awake'] != false;
      final sm = (p['ui_scale_mode'] ?? 'auto').toString().trim().toLowerCase();
      p['ui_scale_mode'] = uiScaleModes.containsKey(sm) ? sm : 'auto';
      final rawSync = (p['audio_sync_offset_ms'] as num?)?.toInt();
      p['audio_sync_offset_ms'] = (rawSync == null || rawSync < 0)
          ? audioSyncAuto
          : rawSync.clamp(0, audioSyncMaxMs);
      final pm =
          (p['practice_input_mode'] ?? practiceModeTouch).toString().trim().toLowerCase();
      p['practice_input_mode'] =
          practiceInputModes.contains(pm) ? pm : practiceModeTouch;
      p['vocal_range_low_midi'] =
          (p['vocal_range_low_midi'] as num?)?.toInt() ?? -1;
      p['vocal_range_high_midi'] =
          (p['vocal_range_high_midi'] as num?)?.toInt() ?? -1;
      p['vocal_range_home_midi'] =
          (p['vocal_range_home_midi'] as num?)?.toInt() ?? -1;
      final rawVt =
          (p['vocal_range_voice_type'] ?? '').toString().trim().toLowerCase();
      p['vocal_range_voice_type'] =
          MusicTheory.vocalVoiceTypes.containsKey(rawVt) ? rawVt : '';
      p['vocal_range_updated_at'] =
          math.max(0, (p['vocal_range_updated_at'] as num?)?.toInt() ?? 0);
      if (!p.containsKey('onboarding_completed')) {
        p['onboarding_completed'] = (p['xp'] as int) > 0 ||
            (p['completed_lessons'] as Map).isNotEmpty;
      }
      final compStr = (p['companion'] ?? '').toString();
      if (!companionIds.contains(compStr)) {
        final avS = (p['avatar'] ?? 'pip').toString();
        p['companion'] = companionIds.contains(avS) ? avS : 'pip';
      }

      // Lossless v1 -> v2 instrument_progress backfill
      final ip = <String, dynamic>{};
      if (p['instrument_progress'] is Map) {
        for (final e in (p['instrument_progress'] as Map).entries) {
          final iid = e.key.toString().trim();
          if (iid.isNotEmpty) {
            ip[iid] = _normalizeInstrumentProgressEntry(e.value);
          }
        }
      }
      var activeInst = (p['instrument'] ?? MusicTheory.instrumentPiano)
          .toString()
          .trim();
      if (activeInst.isEmpty) activeInst = MusicTheory.instrumentPiano;
      final played = p['instruments_played'] as List<String>;
      var primaryInst = activeInst;
      if (played.isNotEmpty && !played.contains(activeInst)) {
        primaryInst = played.first;
      }
      final lastActive = p['last_active_date'] as String;

      for (final iid in played) {
        if (iid.isEmpty) continue;
        ip.putIfAbsent(iid, makeEmptyInstrumentProgress);
        final entry = ip[iid] as Map<String, dynamic>;
        if ((entry['last_played_date'] as String).isEmpty &&
            lastActive.isNotEmpty &&
            (iid == primaryInst || played.length == 1)) {
          entry['last_played_date'] = lastActive;
        }
      }

      final trackedLessons = <String>{};
      int totalIpXp = 0;
      bool hasAnyIpNoteMastery = false;
      for (final entry in ip.values.cast<Map<String, dynamic>>()) {
        totalIpXp += (entry['xp'] as int);
        trackedLessons.addAll((entry['completed_lessons'] as Map).keys.cast<String>());
        if ((entry['note_mastery'] as Map).isNotEmpty) {
          hasAnyIpNoteMastery = true;
        }
      }

      final flatCompleted = p['completed_lessons'] as Map<String, dynamic>;
      for (final e in flatCompleted.entries) {
        final lid = e.key.trim();
        if (lid.isEmpty || trackedLessons.contains(lid)) continue;
        final ownerInst = _inferInstrumentForLesson(lid, primaryInst);
        ip.putIfAbsent(ownerInst, makeEmptyInstrumentProgress);
        final ownerEntry = ip[ownerInst] as Map<String, dynamic>;
        final normL = _normalizeLessonRecord(e.value);
        (ownerEntry['completed_lessons'] as Map<String, dynamic>)[lid] = normL;
        ownerEntry['sessions'] = math.max(
          ownerEntry['sessions'] as int,
          normL['completions'] as int,
        );
        trackedLessons.add(lid);
      }

      if (totalIpXp == 0 && (p['xp'] as int) > 0) {
        ip.putIfAbsent(primaryInst, makeEmptyInstrumentProgress);
        final primEntry = ip[primaryInst] as Map<String, dynamic>;
        primEntry['xp'] = p['xp'];
        primEntry['sessions'] = math.max(1, primEntry['sessions'] as int);
        if ((primEntry['last_played_date'] as String).isEmpty &&
            lastActive.isNotEmpty) {
          primEntry['last_played_date'] = lastActive;
        }
      }

      final flatNm = p['note_mastery'] as Map<String, dynamic>;
      if (!hasAnyIpNoteMastery && flatNm.isNotEmpty) {
        ip.putIfAbsent(primaryInst, makeEmptyInstrumentProgress);
        (ip[primaryInst] as Map<String, dynamic>)['note_mastery'] =
            deepCopyMap(flatNm);
      }

      p['instrument_progress'] = ip;
      normalized.add(p);
    }
    data['profiles'] = normalized;
  }

  List<Map<String, dynamic>> getProfiles() {
    final raw = data['profiles'];
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    return <Map<String, dynamic>>[];
  }

  Map<String, dynamic> getActiveProfile() {
    final activeId = (data['active_profile_id'] ?? '').toString();
    for (final p in getProfiles()) {
      if ((p['id'] ?? '').toString() == activeId) return p;
    }
    return <String, dynamic>{};
  }

  String createProfile(
    String profileName, {
    String avatarId = 'pip',
    String instrumentId = MusicTheory.instrumentPiano,
    String vocalRangeId = 'soprano',
    bool markOnboarded = true,
    List<String>? enabledInstruments,
  }) {
    var cleanName = profileName.trim();
    if (cleanName.isEmpty) cleanName = 'Learner Musician';
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final newId = 'prof_${nowSec}_${math.Random().nextInt(99999)}';
    final companionId = companionIds.contains(avatarId) ? avatarId : 'pip';
    List<String>? cleanEnabled;
    if (enabledInstruments != null) {
      cleanEnabled = <String>[];
      for (final raw in enabledInstruments) {
        final s = raw.trim();
        if (s.isNotEmpty && !cleanEnabled.contains(s)) cleanEnabled.add(s);
      }
      if (!cleanEnabled.contains(instrumentId)) {
        cleanEnabled.insert(0, instrumentId);
      }
    }
    final profile = <String, dynamic>{
      'id': newId,
      'name': cleanName,
      'avatar': avatarId,
      'companion': companionId,
      'instrument': instrumentId,
      'enabled_instruments': cleanEnabled,
      'enabled_instruments_updated_at': cleanEnabled != null ? nowSec : 0,
      'vocal_range': vocalRangeId,
      'color_keys': true,
      'hide_visual_cues': false,
      'cue_stage': cueStageGuided,
      'note_mastery': <String, dynamic>{},
      'daily_xp_goal': defaultDailyXpGoal,
      'daily_xp_by_date': <String, dynamic>{},
      'free_explore_mode': false,
      'keep_screen_awake': true,
      'ui_scale_mode': 'auto',
      'audio_sync_offset_ms': audioSyncAuto,
      'practice_input_mode': practiceModeTouch,
      'vocal_range_low_midi': -1,
      'vocal_range_high_midi': -1,
      'vocal_range_home_midi': -1,
      'vocal_range_voice_type': '',
      'vocal_range_updated_at': 0,
      'onboarding_completed': markOnboarded,
      'xp': 0,
      'gems': 25,
      'streak': 0,
      'best_streak': 0,
      'last_active_date': '',
      'daily_pitch_dates': <String>[],
      'completed_lessons': <String, dynamic>{},
      'badges': <String>[],
      'instruments_played': <String>[],
      'instrument_progress': <String, dynamic>{},
    };
    final profiles = (data['profiles'] as List);
    profiles.add(profile);
    data['active_profile_id'] = newId;
    saveState();
    notifyListeners();
    return newId;
  }

  void selectProfile(String profileId) {
    for (final p in getProfiles()) {
      if ((p['id'] ?? '').toString() == profileId) {
        data['active_profile_id'] = profileId;
        saveState();
        notifyListeners();
        return;
      }
    }
  }

  bool deleteProfile(String profileId) {
    final profiles = data['profiles'] as List;
    if (profiles.length <= 1) return false;
    final idx = profiles.indexWhere(
        (e) => e is Map && (e['id'] ?? '').toString() == profileId);
    if (idx < 0) return false;
    profiles.removeAt(idx);
    if (data['active_profile_id'] == profileId) {
      data['active_profile_id'] = (profiles.first as Map)['id'];
    }
    saveState();
    notifyListeners();
    return true;
  }

  String get activeInstrument =>
      (getActiveProfile()['instrument'] ?? MusicTheory.instrumentPiano)
          .toString();

  List<String> _allRegisteredInstrumentIds() {
    final ids = registeredInstrumentIdsProvider?.call();
    if (ids != null && ids.isNotEmpty) return List<String>.from(ids);
    return List<String>.from(MusicTheory.instrumentOrder);
  }

  /// True when the active profile has explicitly curated its enabled instruments list.
  bool get hasCustomEnabledInstruments {
    final raw = getActiveProfile()['enabled_instruments'];
    return raw is List && raw.isNotEmpty;
  }

  /// Ordered list of enabled instruments for the active profile.
  /// Always non-empty and always contains [activeInstrument].
  /// When a profile has not customized its list, all registered instruments are enabled.
  List<String> get enabledInstruments {
    final registered = _allRegisteredInstrumentIds();
    final active = activeInstrument;
    final raw = getActiveProfile()['enabled_instruments'];
    if (raw is! List || raw.isEmpty) {
      final all = List<String>.from(registered);
      if (active.isNotEmpty && !all.contains(active)) all.insert(0, active);
      return all;
    }
    final regSet = registered.toSet();
    final out = <String>[];
    for (final item in raw) {
      final id = item.toString().trim();
      if (id.isNotEmpty && regSet.contains(id) && !out.contains(id)) {
        out.add(id);
      }
    }
    if (active.isNotEmpty && regSet.contains(active) && !out.contains(active)) {
      out.insert(0, active);
    }
    if (out.isEmpty && registered.isNotEmpty) {
      out.add(registered.first);
    }
    return out;
  }

  bool isInstrumentEnabled(String instrumentId) =>
      enabledInstruments.contains(instrumentId.trim());

  /// Turns [instrumentId] ON or OFF for the active profile without erasing any progress.
  /// Returns `false` if turning it off would leave zero enabled instruments.
  bool setInstrumentEnabled(String instrumentId, bool enabled) {
    final iid = instrumentId.trim();
    final p = getActiveProfile();
    if (p.isEmpty || iid.isEmpty) return false;
    final current = List<String>.from(enabledInstruments);
    if (enabled) {
      if (!current.contains(iid)) current.add(iid);
    } else {
      if (current.length <= 1 && current.contains(iid)) return false;
      current.remove(iid);
      if (current.isEmpty) return false;
      if (activeInstrument == iid) {
        p['instrument'] = current.first;
      }
    }
    p['enabled_instruments'] = current;
    p['enabled_instruments_updated_at'] =
        DateTime.now().millisecondsSinceEpoch ~/ 1000;
    saveState();
    notifyListeners();
    return true;
  }

  /// Replaces the active profile's enabled instrument set (always keeps at least 1).
  void setEnabledInstruments(Iterable<String> ids) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    final registered = _allRegisteredInstrumentIds().toSet();
    final next = <String>[];
    for (final raw in ids) {
      final id = raw.trim();
      if (id.isNotEmpty && registered.contains(id) && !next.contains(id)) {
        next.add(id);
      }
    }
    if (next.isEmpty) return;
    if (!next.contains(activeInstrument)) {
      p['instrument'] = next.first;
    }
    p['enabled_instruments'] = next;
    p['enabled_instruments_updated_at'] =
        DateTime.now().millisecondsSinceEpoch ~/ 1000;
    saveState();
    notifyListeners();
  }

  /// Enables every currently registered instrument module on the active profile.
  void enableAllInstruments() =>
      setEnabledInstruments(_allRegisteredInstrumentIds());

  void setActiveInstrument(String instrumentId) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['instrument'] = instrumentId;
    final raw = p['enabled_instruments'];
    if (raw is List && raw.isNotEmpty) {
      final cur = [for (final e in raw) e.toString()];
      if (!cur.contains(instrumentId)) {
        cur.add(instrumentId);
        p['enabled_instruments'] = cur;
        p['enabled_instruments_updated_at'] =
            DateTime.now().millisecondsSinceEpoch ~/ 1000;
      }
    }
    saveState();
    notifyListeners();
  }

  String get vocalRangeId {
    final rid = (getActiveProfile()['vocal_range'] ?? 'soprano').toString();
    return MusicTheory.vocalRanges.containsKey(rid) ? rid : 'soprano';
  }

  void setVocalRangeId(String rangeId) {
    if (!MusicTheory.vocalRanges.containsKey(rangeId)) return;
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['vocal_range'] = rangeId;
    saveState();
    notifyListeners();
  }

  bool get colorKeysEnabled => getActiveProfile()['color_keys'] != false;

  void setColorKeysEnabled(bool enabled) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['color_keys'] = enabled;
    saveState();
    notifyListeners();
  }

  bool get hideVisualCues => getActiveProfile()['hide_visual_cues'] == true;

  void setHideVisualCues(bool enabled) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['hide_visual_cues'] = enabled;
    if (enabled) {
      p['cue_stage'] = cueStageSightRead;
    } else if ((p['cue_stage'] as int? ?? 0) == cueStageSightRead) {
      p['cue_stage'] = cueStageGuided;
    }
    saveState();
    notifyListeners();
  }

  int get cueStage {
    final p = getActiveProfile();
    if (p.isEmpty) return cueStageGuided;
    if (p['hide_visual_cues'] == true) return cueStageSightRead;
    return ((p['cue_stage'] as num?)?.toInt() ?? cueStageGuided)
        .clamp(cueStageGuided, cueStageSightRead);
  }

  void setCueStage(int stage) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    final clamped = stage.clamp(cueStageGuided, cueStageSightRead);
    p['cue_stage'] = clamped;
    p['hide_visual_cues'] = clamped == cueStageSightRead;
    saveState();
    notifyListeners();
  }

  String getCueStageLabel([int? stage]) =>
      cueStageLabels[(stage ?? cueStage).clamp(0, 2)];

  bool get shouldUseColorNotes => colorKeysEnabled && cueStage == cueStageGuided;

  String get uiScaleMode {
    final mode =
        (getActiveProfile()['ui_scale_mode'] ?? 'auto').toString().toLowerCase();
    return uiScaleModes.containsKey(mode) ? mode : 'auto';
  }

  void setUiScaleMode(String mode) {
    final clean = mode.trim().toLowerCase();
    if (!uiScaleModes.containsKey(clean)) return;
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['ui_scale_mode'] = clean;
    saveState();
    notifyListeners();
  }

  double get uiScaleMultiplier => uiScaleModes[uiScaleMode] ?? 1.0;

  /// Persisted audio-visual sync offset in milliseconds (`-1` = Auto, else `0..350`).
  int get audioSyncOffsetMs {
    final raw = (getActiveProfile()['audio_sync_offset_ms'] as num?)?.toInt();
    if (raw == null || raw < 0) return audioSyncAuto;
    return raw.clamp(0, audioSyncMaxMs);
  }

  void setAudioSyncOffsetMs(int ms) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    final clean = ms < 0 ? audioSyncAuto : ms.clamp(0, audioSyncMaxMs);
    if (p['audio_sync_offset_ms'] == clean) return;
    p['audio_sync_offset_ms'] = clean;
    saveState();
    notifyListeners();
  }

  String get practiceInputMode {
    final m = (getActiveProfile()['practice_input_mode'] ?? practiceModeTouch)
        .toString()
        .toLowerCase();
    return practiceInputModes.contains(m) ? m : practiceModeTouch;
  }

  void setPracticeInputMode(String mode) {
    final clean = mode.trim().toLowerCase();
    if (!practiceInputModes.contains(clean)) return;
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['practice_input_mode'] = clean;
    saveState();
    notifyListeners();
  }

  String getPracticeInputModeLabel([String? mode]) =>
      practiceInputModeLabels[mode ?? practiceInputMode] ?? 'On-Screen Touch';

  Map<String, dynamic> getPersonalVocalRange() {
    final p = getActiveProfile();
    final lo = (p['vocal_range_low_midi'] as num?)?.toInt() ?? -1;
    final hi = (p['vocal_range_high_midi'] as num?)?.toInt() ?? -1;
    final calibrated = lo >= 36 && hi <= 96 && hi >= lo + 5;
    final updatedAt =
        math.max(0, (p['vocal_range_updated_at'] as num?)?.toInt() ?? 0);
    if (calibrated) {
      final savedHome = (p['vocal_range_home_midi'] as num?)?.toInt() ?? -1;
      final validHome =
          (savedHome >= lo && savedHome <= hi) ? savedHome : null;
      final info = MusicTheory.classifyVocalRange(
        lo,
        hi,
        comfortableHome: validHome,
      );
      final savedVt =
          (p['vocal_range_voice_type'] ?? '').toString().trim().toLowerCase();
      final hasOverrideVt = MusicTheory.vocalVoiceTypes.containsKey(savedVt);
      final vt = hasOverrideVt ? savedVt : info['voice_type'] as String;
      final vtMeta = MusicTheory.vocalVoiceTypes[vt]!;
      final bucketId = hasOverrideVt
          ? (vtMeta['bucket_id'] as String)
          : (info['bucket_id'] as String);
      return {
        ...info,
        'voice_type': vt,
        'voice_type_label': vtMeta['name'] as String,
        'desc': vtMeta['desc'] as String,
        'bucket_id': bucketId,
        'calibrated': true,
        'updated_at': updatedAt,
      };
    }
    final vr = MusicTheory.getVocalRange(vocalRangeId);
    final bLo = vr['min_midi'] as int;
    final bHi = vr['max_midi'] as int;
    final bHome = vr['home_midi'] as int;
    final info = MusicTheory.classifyVocalRange(
      bLo,
      bHi,
      comfortableHome: bHome,
    );
    return {
      ...info,
      'bucket_id': vocalRangeId,
      'calibrated': false,
      'updated_at': updatedAt,
    };
  }

  void setPersonalVocalRange(
    int lowMidi,
    int highMidi, {
    int? comfortableHome,
    String? voiceType,
    int? updatedAt,
  }) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    final lo = math.min(lowMidi, highMidi).clamp(36, 84);
    final hi = math.max(lowMidi, highMidi).clamp(lo + 5, 96);
    final validHome = (comfortableHome != null &&
            comfortableHome >= 24 &&
            comfortableHome <= 108)
        ? comfortableHome.clamp(lo, hi)
        : null;
    final info = MusicTheory.classifyVocalRange(
      lo,
      hi,
      comfortableHome: validHome,
    );
    final rawVt = (voiceType ?? '').trim().toLowerCase();
    final hasValidVt = MusicTheory.vocalVoiceTypes.containsKey(rawVt);
    final resolvedVt = hasValidVt ? rawVt : (info['voice_type'] as String);
    final resolvedBucket = hasValidVt
        ? (MusicTheory.vocalVoiceTypes[resolvedVt]!['bucket_id'] as String)
        : (info['bucket_id'] as String);
    final ts = updatedAt ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);

    p['vocal_range_low_midi'] = lo;
    p['vocal_range_high_midi'] = hi;
    p['vocal_range_home_midi'] =
        validHome ?? (info['comfortable_home'] as int);
    p['vocal_range_voice_type'] = resolvedVt;
    p['vocal_range_updated_at'] = math.max(0, ts);
    p['vocal_range'] = MusicTheory.vocalRanges.containsKey(resolvedBucket)
        ? resolvedBucket
        : MusicTheory.detectVocalRangeForMidi((lo + hi) * 0.5);
    saveState();
    notifyListeners();
  }

  void clearPersonalVocalRange() {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['vocal_range_low_midi'] = -1;
    p['vocal_range_high_midi'] = -1;
    p['vocal_range_home_midi'] = -1;
    p['vocal_range_voice_type'] = '';
    p['vocal_range_updated_at'] =
        DateTime.now().millisecondsSinceEpoch ~/ 1000;
    saveState();
    notifyListeners();
  }

  // --- Per-Instrument SM-2 Spaced Repetition (SRS) Skill Memory ---
  Map<String, dynamic> _getEffectiveSkillMemory(
      Map<String, dynamic> p, String instrumentId) {
    if (p.isEmpty) return {};
    final iid = instrumentId.trim().isEmpty ? activeInstrument : instrumentId.trim();
    final ip = p['instrument_progress'];
    if (ip is Map && ip[iid] is Map) {
      return _normalizeSkillMemoryMap((ip[iid] as Map)['skill_memory']);
    }
    return {};
  }

  void recordSkillAttempt(
    String conceptId,
    String kind,
    String label,
    bool correct, {
    Map<String, dynamic> meta = const {},
    String instrumentId = '',
    int? nowUnix,
  }) {
    final cid = conceptId.trim();
    final p = getActiveProfile();
    if (cid.isEmpty || p.isEmpty) return;
    final iid = instrumentId.trim().isEmpty ? activeInstrument : instrumentId.trim();
    final ts = nowUnix ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final instProg = _ensureInstrumentProgress(p, iid);
    final sm = instProg['skill_memory'] as Map<String, dynamic>;
    final cur = sm[cid] is Map
        ? Map<String, dynamic>.from(sm[cid] as Map)
        : <String, dynamic>{};

    final prevStrength = (cur['strength'] as num?)?.toDouble() ?? 0.45;
    final prevInterval =
        math.max(0.25, (cur['interval_days'] as num?)?.toDouble() ?? 0.5);
    int hits = math.max(0, (cur['hits'] as num?)?.toInt() ?? 0);
    int misses = math.max(0, (cur['misses'] as num?)?.toInt() ?? 0);
    double newStrength = prevStrength;
    double newInterval = prevInterval;

    if (correct) {
      hits += 1;
      newStrength = (prevStrength + (1.0 - prevStrength) * 0.38).clamp(0.25, 1.0);
      double nextStep = 30.0;
      for (final iv in srsIntervalsDays) {
        if (iv > prevInterval + 0.05) {
          nextStep = iv;
          break;
        }
      }
      newInterval = nextStep;
    } else {
      misses += 1;
      newStrength = (prevStrength * 0.52).clamp(0.08, 0.65);
      newInterval = 0.5;
    }

    final mergedMeta = cur['meta'] is Map
        ? Map<String, dynamic>.from(cur['meta'] as Map)
        : <String, dynamic>{};
    mergedMeta.addAll(meta);

    final dueTs = correct ? ts + (newInterval * 86400.0).round() : ts;
    sm[cid] = {
      'kind': kind.isNotEmpty ? kind : (cur['kind'] ?? 'note').toString(),
      'label': label.isNotEmpty ? label : (cur['label'] ?? cid).toString(),
      'strength': newStrength,
      'interval_days': newInterval,
      'last_ts': ts,
      'due_ts': dueTs,
      'hits': hits,
      'misses': misses,
      'meta': mergedMeta,
    };
    saveState();
    notifyListeners();
  }

  static double computeDecayedStrength(
      Map<String, dynamic> entry, int nowUnix) {
    final base = ((entry['strength'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0);
    final lastTs = math.max(0, (entry['last_ts'] as num?)?.toInt() ?? 0);
    if (lastTs <= 0 || nowUnix <= lastTs) return base;
    final elapsedDays = (nowUnix - lastTs) / 86400.0;
    final iv = math.max(0.5, (entry['interval_days'] as num?)?.toDouble() ?? 1.0);
    final ratio = elapsedDays / math.max(1.0, iv * 1.45);
    return (base * math.exp(-0.42 * ratio)).clamp(0.05, 1.0);
  }

  List<Map<String, dynamic>> getDueReviewSkills({
    int limit = 8,
    String instrumentId = '',
    int? nowUnix,
  }) {
    if (limit <= 0) return [];
    final p = getActiveProfile();
    if (p.isEmpty) return [];
    final iid = instrumentId.trim().isEmpty ? activeInstrument : instrumentId.trim();
    final ts = nowUnix ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final sm = _getEffectiveSkillMemory(p, iid);
    final candidates = <Map<String, dynamic>>[];

    for (final e in sm.entries) {
      final entry = e.value as Map<String, dynamic>;
      final decayed = computeDecayedStrength(entry, ts);
      final dueTs = (entry['due_ts'] as num?)?.toInt() ?? 0;
      final hits = (entry['hits'] as num?)?.toInt() ?? 0;
      final misses = (entry['misses'] as num?)?.toInt() ?? 0;
      final isDue = ts >= dueTs || decayed < 0.68 || misses > hits;
      if (!isDue) continue;
      final overdueDays = math.max(0.0, (ts - dueTs) / 86400.0);
      var urgency = (1.0 - decayed) * 2.0 + math.min(2.0, overdueDays * 0.25);
      if (misses > 0) urgency += 0.35;
      candidates.add({
        'concept_id': e.key,
        'kind': (entry['kind'] ?? 'note').toString(),
        'label': (entry['label'] ?? e.key).toString(),
        'strength': decayed,
        'overdue_days': overdueDays,
        'urgency': urgency,
        'hits': hits,
        'misses': misses,
        'meta': entry['meta'] is Map
            ? Map<String, dynamic>.from(entry['meta'] as Map)
            : <String, dynamic>{},
      });
    }

    final nm = _getEffectiveNoteMastery(p, iid);
    for (final e in nm.entries) {
      final mVal = int.tryParse(e.key);
      if (mVal == null) continue;
      final cidNote = 'note_$mVal';
      if (sm.containsKey(cidNote)) continue;
      final ne = e.value as Map<String, dynamic>;
      final nh = (ne['hits'] as num?)?.toInt() ?? 0;
      final nmis = (ne['misses'] as num?)?.toInt() ?? 0;
      if (nmis <= 0) continue;
      final acc = nh / math.max(1, nh + nmis);
      if (acc < 0.78) {
        candidates.add({
          'concept_id': cidNote,
          'kind': 'note',
          'label': MusicTheory.midiToFullName(mVal),
          'strength': acc.clamp(0.1, 0.75),
          'overdue_days': 1.0,
          'urgency': (1.0 - acc) * 2.0 + 0.3,
          'hits': nh,
          'misses': nmis,
          'meta': {'midi': mVal},
        });
      }
    }

    candidates.sort((a, b) {
      final ua = a['urgency'] as double;
      final ub = b['urgency'] as double;
      if ((ua - ub).abs() > 0.0001) return ub.compareTo(ua);
      return (a['concept_id'] as String).compareTo(b['concept_id'] as String);
    });
    return candidates.take(limit).toList();
  }

  int getDueReviewCount({String instrumentId = '', int? nowUnix}) =>
      getDueReviewSkills(limit: 24, instrumentId: instrumentId, nowUnix: nowUnix)
          .length;

  Map<String, dynamic> _getEffectiveNoteMastery(
      Map<String, dynamic> p, String instrumentId) {
    final activeInst =
        (p['instrument'] ?? MusicTheory.instrumentPiano).toString().trim();
    final iid = instrumentId.trim().isEmpty ? activeInst : instrumentId.trim();
    final ip = p['instrument_progress'];
    if (ip is Map && ip[iid] is Map) {
      return _normalizeNoteMasteryMap((ip[iid] as Map)['note_mastery']);
    }
    if ((ip is! Map || ip.isEmpty) && iid == activeInst) {
      return _normalizeNoteMasteryMap(p['note_mastery']);
    }
    return {};
  }

  void recordNoteAttempt(int midi, bool correct, {String instrumentId = ''}) {
    if (midi < 0 || midi > 127) return;
    final p = getActiveProfile();
    if (p.isEmpty) return;
    final iid = instrumentId.trim().isEmpty ? activeInstrument : instrumentId.trim();
    final key = '$midi';

    final nm = p['note_mastery'] is Map
        ? Map<String, dynamic>.from(p['note_mastery'] as Map)
        : <String, dynamic>{};
    final entry = nm[key] is Map
        ? Map<String, dynamic>.from(nm[key] as Map)
        : {'hits': 0, 'misses': 0};
    entry[correct ? 'hits' : 'misses'] =
        ((entry[correct ? 'hits' : 'misses'] as num?)?.toInt() ?? 0) + 1;
    nm[key] = entry;
    p['note_mastery'] = nm;

    final instProg = _ensureInstrumentProgress(p, iid);
    final instNm = instProg['note_mastery'] as Map<String, dynamic>;
    final instEntry = instNm[key] is Map
        ? Map<String, dynamic>.from(instNm[key] as Map)
        : {'hits': 0, 'misses': 0};
    instEntry[correct ? 'hits' : 'misses'] =
        ((instEntry[correct ? 'hits' : 'misses'] as num?)?.toInt() ?? 0) + 1;
    instNm[key] = instEntry;

    saveState();
    notifyListeners();
  }

  double getNoteAccuracy(int midi, {String instrumentId = ''}) {
    final p = getActiveProfile();
    if (p.isEmpty) return -1.0;
    final nm = _getEffectiveNoteMastery(p, instrumentId);
    final entry = nm['$midi'];
    if (entry is! Map) return -1.0;
    final h = (entry['hits'] as num?)?.toInt() ?? 0;
    final m = (entry['misses'] as num?)?.toInt() ?? 0;
    if (h + m <= 0) return -1.0;
    return h / (h + m);
  }

  Map<String, dynamic> _readingProfileForInstrument(String instrumentId) {
    switch (instrumentId) {
      case MusicTheory.instrumentCello:
        return {'min': 36, 'max': 62, 'anchors': [48, 50, 52, 53, 55, 43, 45, 47, 57]};
      case MusicTheory.instrumentViolin:
        return {'min': 55, 'max': 81, 'anchors': [62, 64, 65, 67, 69, 71, 72, 74, 76]};
      case MusicTheory.instrumentGuitar:
        return {'min': 48, 'max': 72, 'anchors': [60, 62, 64, 65, 67, 69, 55, 57, 59, 71]};
      case MusicTheory.instrumentUkulele:
        return {'min': 60, 'max': 76, 'anchors': [60, 62, 64, 65, 67, 69, 71, 72]};
      case MusicTheory.instrumentFlute:
        return {'min': 62, 'max': 84, 'anchors': [71, 69, 67, 72, 74, 65, 64, 76]};
      case MusicTheory.instrumentDizi:
        return {'min': 69, 'max': 86, 'anchors': [74, 76, 78, 79, 81, 83, 69, 71]};
      case MusicTheory.instrumentTrumpet:
        return {'min': 58, 'max': 74, 'anchors': [60, 62, 64, 65, 67, 58, 63, 69, 70]};
      case MusicTheory.instrumentVoice:
        final pr = getPersonalVocalRange();
        if (pr['calibrated'] == true) {
          final lo = pr['low'] as int;
          final hi = pr['high'] as int;
          final root = MusicTheory.resolveVocalExerciseRoot(
            lo,
            hi,
            comfortableHome: pr['comfortable_home'] as int?,
            requiredUpwardSpan: math.min(12, hi - lo),
          );
          final anchors = <int>[
            for (final m in MusicTheory.getScaleMidis(root, scaleId: 'major'))
              if (m >= lo && m <= hi) m,
          ];
          for (var m = lo; m <= hi && anchors.length < 8; m++) {
            if (!MusicTheory.isBlackKey(m) && !anchors.contains(m)) {
              anchors.add(m);
            }
          }
          if (anchors.isEmpty) anchors.add(root);
          return {'min': lo, 'max': hi, 'anchors': anchors};
        }
        return {'min': 55, 'max': 74, 'anchors': [60, 62, 64, 65, 67, 69, 71, 72]};
      default:
        return {'min': 48, 'max': 79, 'anchors': [60, 62, 64, 65, 67, 69, 71, 72, 55, 57, 59]};
    }
  }

  List<int> getWeakNotes(String instrumentId, {int limit = 6}) {
    if (limit <= 0) return [];
    final rprof = _readingProfileForInstrument(instrumentId);
    final minM = rprof['min'] as int;
    final maxM = rprof['max'] as int;
    final anchors = (rprof['anchors'] as List).cast<int>();
    final candidates = <Map<String, dynamic>>[];
    final nm = _getEffectiveNoteMastery(getActiveProfile(), instrumentId);

    for (final e in nm.entries) {
      final m = int.tryParse(e.key);
      if (m == null || m < minM || m > maxM || e.value is! Map) continue;
      final hits = ((e.value as Map)['hits'] as num?)?.toInt() ?? 0;
      final misses = ((e.value as Map)['misses'] as num?)?.toInt() ?? 0;
      if (hits + misses <= 0) continue;
      candidates.add({
        'midi': m,
        'hits': hits,
        'misses': misses,
        'acc': hits / (hits + misses),
      });
    }

    candidates.sort((a, b) {
      final aMiss = (a['misses'] as int) > 0;
      final bMiss = (b['misses'] as int) > 0;
      if (aMiss != bMiss) return aMiss ? -1 : 1;
      final accCmp = (a['acc'] as double).compareTo(b['acc'] as double);
      if (accCmp != 0) return accCmp;
      final mCmp = (b['misses'] as int).compareTo(a['misses'] as int);
      if (mCmp != 0) return mCmp;
      return (a['midi'] as int).compareTo(b['midi'] as int);
    });

    final result = <int>[];
    for (final c in candidates) {
      if (result.length >= limit) break;
      result.add(c['midi'] as int);
    }
    for (final a in anchors) {
      if (result.length >= limit) break;
      if (!result.contains(a)) result.add(a);
    }
    return result;
  }

  int getMasteredNoteCount({String instrumentId = ''}) {
    final nm = _getEffectiveNoteMastery(getActiveProfile(), instrumentId);
    int count = 0;
    for (final v in nm.values) {
      if (v is! Map) continue;
      final hits = (v['hits'] as num?)?.toInt() ?? 0;
      final misses = (v['misses'] as num?)?.toInt() ?? 0;
      final total = hits + misses;
      if (hits >= 3 && total > 0 && hits * 5 >= total * 4) count++;
    }
    return count;
  }

  void setProfileName(String newName) {
    final clean = newName.trim();
    final p = getActiveProfile();
    if (clean.isEmpty || p.isEmpty) return;
    p['name'] = clean;
    saveState();
    notifyListeners();
  }

  int get dailyXpGoal {
    final g = (getActiveProfile()['daily_xp_goal'] as num?)?.toInt() ??
        defaultDailyXpGoal;
    return g > 0 ? g : defaultDailyXpGoal;
  }

  void setDailyXpGoal(int goal) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['daily_xp_goal'] = goal.clamp(10, 500);
    saveState();
    notifyListeners();
  }

  int get todayXp {
    final dm = getActiveProfile()['daily_xp_by_date'];
    if (dm is! Map) return 0;
    return math.max(0, (dm[getTodayStr()] as num?)?.toInt() ?? 0);
  }

  double get dailyGoalRatio =>
      (todayXp / math.max(1, dailyXpGoal)).clamp(0.0, 1.0);

  bool get isDailyGoalComplete => todayXp >= dailyXpGoal;

  List<Map<String, dynamic>> getRecent7Days() {
    final p = getActiveProfile();
    final today = DateTime.tryParse('${getTodayStr()}T12:00:00') ?? DateTime.now();
    final dailyMap = p['daily_xp_by_date'] is Map
        ? p['daily_xp_by_date'] as Map
        : const {};
    final pitchDates = (p['daily_pitch_dates'] as List?)?.cast<String>() ?? const [];
    final lastActive = (p['last_active_date'] ?? '').toString();
    final hasStreak = ((p['streak'] as num?)?.toInt() ?? 0) > 0;
    final goal = dailyXpGoal;

    final out = <Map<String, dynamic>>[];
    for (int daysAgo = 6; daysAgo >= 0; daysAgo--) {
      final dt = today.subtract(Duration(days: daysAgo));
      final dateStr =
          '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      final dayShort = dayShorts[dt.weekday % 7];
      final xp = math.max(0, (dailyMap[dateStr] as num?)?.toInt() ?? 0);
      final practiced =
          xp > 0 || pitchDates.contains(dateStr) || (hasStreak && lastActive == dateStr);
      out.add({
        'date': dateStr,
        'day_short': dayShort,
        'xp': xp,
        'met_goal': xp >= goal,
        'practiced': practiced,
        'is_today': daysAgo == 0,
      });
    }
    return out;
  }

  bool get freeExploreMode => getActiveProfile()['free_explore_mode'] == true;

  void setFreeExploreMode(bool enabled) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['free_explore_mode'] = enabled;
    saveState();
    notifyListeners();
  }

  bool get keepScreenAwake => getActiveProfile()['keep_screen_awake'] != false;

  void setKeepScreenAwake(bool enabled) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    if ((p['keep_screen_awake'] != false) == enabled &&
        p.containsKey('keep_screen_awake')) {
      return;
    }
    p['keep_screen_awake'] = enabled;
    saveState();
    notifyListeners();
  }

  bool get isOnboardingCompleted {
    final p = getActiveProfile();
    if (p.isEmpty) return true;
    return p['onboarding_completed'] == true;
  }

  void setOnboardingCompleted(bool done) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    p['onboarding_completed'] = done;
    saveState();
    notifyListeners();
  }

  String get companionId {
    final p = getActiveProfile();
    final cid = (p['companion'] ?? '').toString();
    if (companionIds.contains(cid)) return cid;
    final av = (p['avatar'] ?? 'pip').toString();
    if (companionIds.contains(av)) return av;
    return 'pip';
  }

  void setCompanionId(String cid) {
    final p = getActiveProfile();
    if (p.isEmpty) return;
    final clean = companionIds.contains(cid) ? cid : 'pip';
    p['companion'] = clean;
    final curAv = (p['avatar'] ?? 'pip').toString();
    if (companionIds.contains(curAv) || curAv.isEmpty) {
      p['avatar'] = clean;
    }
    saveState();
    notifyListeners();
  }

  bool get isDailyPitchDoneToday {
    final dates = (getActiveProfile()['daily_pitch_dates'] as List?) ?? const [];
    return dates.contains(getTodayStr());
  }

  /// Strict per-instrument lesson stars (0..3). Never shared across instruments.
  int getLessonStars(String lessonId, {String instrumentId = ''}) {
    final p = getActiveProfile();
    if (p.isEmpty) return 0;
    final instKey =
        instrumentId.trim().isEmpty ? activeInstrument : instrumentId.trim();
    final ip = p['instrument_progress'];
    if (ip is Map && ip[instKey] is Map) {
      final cl = (ip[instKey] as Map)['completed_lessons'];
      if (cl is Map && cl[lessonId] is Map) {
        return (((cl[lessonId] as Map)['stars'] as num?)?.toInt() ?? 0)
            .clamp(0, 3);
      }
    }
    return 0;
  }

  bool isLessonCompleted(String lessonId, {String instrumentId = ''}) =>
      getLessonStars(lessonId, instrumentId: instrumentId) > 0;

  Map<String, dynamic> getUnitProgress(Map<String, dynamic> unit,
      {String instrumentId = ''}) {
    final instKey =
        instrumentId.trim().isEmpty ? activeInstrument : instrumentId.trim();
    final lessons = (unit['lessons'] as List? ?? const []);
    final total = lessons.length;
    int completed = 0;
    int stars = 0;
    for (final rawL in lessons) {
      final lid = ((rawL as Map)['id'] ?? '').toString();
      final s = getLessonStars(lid, instrumentId: instKey);
      if (s > 0) completed++;
      stars += s;
    }
    return {
      'completed': completed,
      'total': total,
      'stars': stars,
      'max_stars': total * 3,
      'percent': total > 0 ? (completed / total) * 100.0 : 0.0,
      'mastered': total > 0 && completed >= total,
    };
  }

  static Map<String, dynamic> _rankFromPercent(double percent) {
    if (percent >= 92.0) return {'title': 'Maestro', 'level': 5};
    if (percent >= 70.0) return {'title': 'Virtuoso', 'level': 4};
    if (percent >= 45.0) return {'title': 'Performer', 'level': 3};
    if (percent >= 20.0) return {'title': 'Apprentice', 'level': 2};
    if (percent > 0.0) return {'title': 'Explorer', 'level': 1};
    return {'title': 'Starter', 'level': 0};
  }

  Map<String, dynamic> getInstrumentMastery(String instrumentId) {
    final units = unitsForInstrumentProvider?.call(instrumentId) ?? const [];
    int completed = 0;
    int total = 0;
    int stars = 0;
    int maxStars = 0;
    Map<String, dynamic> nextLesson = {};
    String nextUnitTitle = '';
    int nextUnitIndex = 0;
    Map<String, dynamic> firstFallback = {};
    String firstUnitTitle = '';

    for (int uIdx = 0; uIdx < units.length; uIdx++) {
      final unit = units[uIdx];
      final uTitle = (unit['title'] ?? '').toString();
      final uColor = unit['color'] is Color ? unit['color'] as Color : UITheme.green;
      for (final rawL in (unit['lessons'] as List? ?? const [])) {
        final lesson = Map<String, dynamic>.from(rawL as Map);
        total++;
        maxStars += 3;
        final lid = (lesson['id'] ?? '').toString();
        final s = getLessonStars(lid, instrumentId: instrumentId);
        stars += s;
        if (firstFallback.isEmpty) {
          firstFallback = Map<String, dynamic>.from(lesson)
            ..['unit_title'] = uTitle
            ..['unit_color'] = uColor;
          firstUnitTitle = uTitle;
        }
        if (s > 0) {
          completed++;
        } else if (nextLesson.isEmpty) {
          nextLesson = Map<String, dynamic>.from(lesson)
            ..['unit_title'] = uTitle
            ..['unit_color'] = uColor;
          nextUnitTitle = uTitle;
          nextUnitIndex = uIdx;
        }
      }
    }

    if (nextLesson.isEmpty && firstFallback.isNotEmpty) {
      nextLesson = firstFallback;
      nextUnitTitle = firstUnitTitle;
      nextUnitIndex = 0;
    }

    final percent = total > 0 ? (completed / total) * 100.0 : 0.0;
    final rank = _rankFromPercent(percent);
    final instProg = getInstrumentProgress(instrumentId);
    return {
      'instrument_id': instrumentId,
      'completed': completed,
      'total': total,
      'stars': stars,
      'max_stars': maxStars,
      'percent': percent,
      'xp': (instProg['xp'] as num?)?.toInt() ?? 0,
      'rank_title': rank['title'],
      'rank_level': rank['level'],
      'next_lesson': nextLesson,
      'next_unit_title': nextUnitTitle,
      'next_unit_index': nextUnitIndex,
    };
  }

  String getLessonProgressionState(String lessonId, String instrumentId) {
    if (getLessonStars(lessonId, instrumentId: instrumentId) > 0) {
      return 'completed';
    }
    final units = unitsForInstrumentProvider?.call(instrumentId) ?? const [];
    String firstUncompletedId = '';
    int currentUnitIdx = -1;
    int targetUnitIdx = -1;
    String prevLessonId = '';
    String runningPrevId = '';

    for (int uIdx = 0; uIdx < units.length; uIdx++) {
      for (final rawL in (units[uIdx]['lessons'] as List? ?? const [])) {
        final lid = ((rawL as Map)['id'] ?? '').toString();
        if (firstUncompletedId.isEmpty &&
            getLessonStars(lid, instrumentId: instrumentId) <= 0) {
          firstUncompletedId = lid;
          currentUnitIdx = uIdx;
        }
        if (lid == lessonId && targetUnitIdx == -1) {
          targetUnitIdx = uIdx;
          prevLessonId = runningPrevId;
        }
        runningPrevId = lid;
      }
    }

    if (lessonId == firstUncompletedId) return 'current';
    if (freeExploreMode) return 'unlocked';
    if (targetUnitIdx == -1) return 'unlocked';
    if (targetUnitIdx == 0 ||
        (currentUnitIdx >= 0 && targetUnitIdx == currentUnitIdx)) {
      return 'unlocked';
    }
    if (prevLessonId.isNotEmpty &&
        isLessonCompleted(prevLessonId, instrumentId: instrumentId)) {
      return 'unlocked';
    }
    return 'locked';
  }

  Map<String, dynamic> getNextRecommendedLesson(String instrumentId) {
    return Map<String, dynamic>.from(
        getInstrumentMastery(instrumentId)['next_lesson'] as Map);
  }

  Map<String, dynamic> getFollowingLesson(
      String currentLessonId, String instrumentId) {
    if (currentLessonId.isEmpty || currentLessonId.startsWith('daily_pitch')) {
      return {};
    }
    final units = unitsForInstrumentProvider?.call(instrumentId) ?? const [];
    final res = _findFollowingInUnits(currentLessonId, units);
    if (res.isNotEmpty) return res;
    return _findFollowingInUnits(
        currentLessonId, theoryUnitsProvider?.call() ?? const []);
  }

  Map<String, dynamic> _findFollowingInUnits(
      String currentLessonId, List<Map<String, dynamic>> units) {
    bool found = false;
    for (final unit in units) {
      final uTitle = (unit['title'] ?? '').toString();
      final uColor =
          unit['color'] is Color ? unit['color'] as Color : UITheme.green;
      for (final rawL in (unit['lessons'] as List? ?? const [])) {
        final lesson = Map<String, dynamic>.from(rawL as Map);
        if (found) {
          return lesson
            ..['unit_title'] = uTitle
            ..['unit_color'] = uColor;
        }
        if ((lesson['id'] ?? '').toString() == currentLessonId) found = true;
      }
    }
    return {};
  }

  Map<String, dynamic> getLevelInfo() {
    final xp = (getActiveProfile()['xp'] as num?)?.toInt() ?? 0;
    return {
      'level': 1 + (xp ~/ 100),
      'xp': xp,
      'xp_in_level': xp % 100,
      'xp_for_next': 100,
    };
  }

  Map<String, dynamic> recordSessionComplete({
    required String sessionId,
    required bool isDailyPitch,
    required double accuracy,
    required int xpEarned,
    required int gemsEarned,
    required String instrumentUsed,
  }) {
    final p = getActiveProfile();
    if (p.isEmpty) {
      return {
        'stars': 0,
        'new_badges': <String>[],
        'streak': 0,
        'total_xp': 0,
        'xp_earned': 0,
        'today_xp': 0,
        'daily_xp_goal': defaultDailyXpGoal,
        'daily_goal_reached': false,
        'daily_goal_just_completed': false,
        'level_before': 1,
        'level_after': 1,
        'leveled_up': false,
      };
    }

    final stars = accuracy >= 0.95 ? 3 : (accuracy >= 0.75 ? 2 : 1);
    final xpBefore = (p['xp'] as num?)?.toInt() ?? 0;
    final levelBefore = 1 + (xpBefore ~/ 100);
    final today = getTodayStr();
    final goal = dailyXpGoal;
    final dailyMap = p['daily_xp_by_date'] is Map
        ? Map<String, dynamic>.from(p['daily_xp_by_date'] as Map)
        : <String, dynamic>{};
    final todayXpBefore = math.max(0, (dailyMap[today] as num?)?.toInt() ?? 0);

    p['xp'] = xpBefore + xpEarned;
    p['gems'] = ((p['gems'] as num?)?.toInt() ?? 0) + gemsEarned;
    final todayXpAfter = todayXpBefore + math.max(0, xpEarned);
    dailyMap[today] = todayXpAfter;
    p['daily_xp_by_date'] = dailyMap;

    final levelAfter = 1 + ((p['xp'] as int) ~/ 100);
    final leveledUp = levelAfter > levelBefore;
    final dailyGoalReached = todayXpAfter >= goal;
    final dailyGoalJustCompleted = (todayXpBefore < goal) && dailyGoalReached;

    _updateDailyStreak(p);

    final instKey =
        instrumentUsed.trim().isEmpty ? activeInstrument : instrumentUsed.trim();
    final played = List<String>.from(
        (p['instruments_played'] as List? ?? const []).map((e) => e.toString()));
    if (instKey.isNotEmpty && !played.contains(instKey)) played.add(instKey);
    p['instruments_played'] = played;

    if (isDailyPitch) {
      final dates = List<String>.from(
          (p['daily_pitch_dates'] as List? ?? const []).map((e) => e.toString()));
      if (!dates.contains(today)) dates.add(today);
      p['daily_pitch_dates'] = dates;
    } else {
      final completed = p['completed_lessons'] is Map
          ? Map<String, dynamic>.from(p['completed_lessons'] as Map)
          : <String, dynamic>{};
      final prev = completed[sessionId] is Map
          ? Map<String, dynamic>.from(completed[sessionId] as Map)
          : {'stars': 0, 'best_accuracy': 0.0, 'completions': 0};
      prev['stars'] = math.max((prev['stars'] as num?)?.toInt() ?? 0, stars);
      prev['best_accuracy'] = math.max(
          (prev['best_accuracy'] as num?)?.toDouble() ?? 0.0, accuracy);
      prev['completions'] = ((prev['completions'] as num?)?.toInt() ?? 0) + 1;
      completed[sessionId] = prev;
      p['completed_lessons'] = completed;
    }

    if (instKey.isNotEmpty) {
      final instProg = _ensureInstrumentProgress(p, instKey);
      instProg['xp'] = ((instProg['xp'] as num?)?.toInt() ?? 0) + math.max(0, xpEarned);
      instProg['sessions'] = ((instProg['sessions'] as num?)?.toInt() ?? 0) + 1;
      instProg['last_played_date'] = today;
      if (!isDailyPitch && sessionId.isNotEmpty) {
        final instCompleted = instProg['completed_lessons'] as Map<String, dynamic>;
        final prev = instCompleted[sessionId] is Map
            ? Map<String, dynamic>.from(instCompleted[sessionId] as Map)
            : {'stars': 0, 'best_accuracy': 0.0, 'completions': 0};
        prev['stars'] = math.max((prev['stars'] as num?)?.toInt() ?? 0, stars);
        prev['best_accuracy'] = math.max(
            (prev['best_accuracy'] as num?)?.toDouble() ?? 0.0, accuracy);
        prev['completions'] = ((prev['completions'] as num?)?.toInt() ?? 0) + 1;
        instCompleted[sessionId] = prev;
      }
    }

    final newBadges =
        _checkAndAwardBadges(p, sessionId, isDailyPitch, accuracy, instKey);
    _recentUnlockedBadges
      ..clear()
      ..addAll(newBadges);
    saveState();
    notifyListeners();

    return {
      'stars': stars,
      'new_badges': newBadges,
      'streak': p['streak'] as int,
      'total_xp': p['xp'] as int,
      'xp_earned': xpEarned,
      'today_xp': todayXpAfter,
      'daily_xp_goal': goal,
      'daily_goal_reached': dailyGoalReached,
      'daily_goal_just_completed': dailyGoalJustCompleted,
      'level_before': levelBefore,
      'level_after': levelAfter,
      'leveled_up': leveledUp,
    };
  }

  void _updateDailyStreak(Map<String, dynamic> p) {
    final today = getTodayStr();
    final lastDate = (p['last_active_date'] ?? '').toString();
    if (lastDate == today) return;

    if (lastDate.isEmpty) {
      p['streak'] = 1;
    } else {
      final a = DateTime.tryParse('${lastDate}T12:00:00');
      final b = DateTime.tryParse('${today}T12:00:00');
      final diff = (a != null && b != null) ? b.difference(a).inDays : 999;
      if (diff == 1) {
        p['streak'] = ((p['streak'] as num?)?.toInt() ?? 0) + 1;
      } else if (diff > 1 || ((p['streak'] as num?)?.toInt() ?? 0) == 0) {
        p['streak'] = 1;
      }
    }
    p['best_streak'] = math.max(
        (p['best_streak'] as num?)?.toInt() ?? 0, p['streak'] as int);
    p['last_active_date'] = today;
  }

  List<String> _checkAndAwardBadges(
    Map<String, dynamic> p,
    String sessionId,
    bool isDailyPitch,
    double accuracy,
    String instrumentUsed,
  ) {
    final unlocked = <String>[];
    final badges = List<String>.from(
        (p['badges'] as List? ?? const []).map((e) => e.toString()));
    final candidates = <String>[];

    if (!isDailyPitch) candidates.add('first_lesson');
    if (isDailyPitch) candidates.add('daily_pitch_hero');
    if ((p['streak'] as int) >= 3) candidates.add('streak_3');
    if ((p['streak'] as int) >= 7) candidates.add('streak_7');
    if (accuracy >= 0.999) candidates.add('pitch_perfect');
    if ((p['xp'] as int) >= 300) candidates.add('xp_300');
    if (sessionId.startsWith('karaoke_')) candidates.add('karaoke_star');
    if (sessionId.contains('combo') || sessionId.contains('progression')) {
      candidates.add('chord_combo_pro');
    }
    if (sessionId.contains('scale')) candidates.add('scale_master');
    if (sessionId.startsWith('compose_')) candidates.add('young_composer');
    if (sessionId.startsWith('duet_')) candidates.add('duet_partner');
    if (sessionId.startsWith('multi_oct_') || sessionId == 'staff_ledger_lines') {
      candidates.add('multi_octave_pro');
    }
    if (sessionId.startsWith('pop_')) candidates.add('pop_star');
    if (sessionId.startsWith('world_')) candidates.add('world_traveler');
    if (sessionId.startsWith('songbook_')) candidates.add('songbook_star');
    if ((p['instruments_played'] as List).length >= 2) {
      candidates.add('multi_instrument');
    }

    final modBadges =
        moduleUnlockedBadgesProvider?.call(sessionId, instrumentUsed) ?? const [];
    for (final mb in modBadges) {
      if (mb.isNotEmpty && !candidates.contains(mb)) candidates.add(mb);
    }

    // Built-in fallbacks
    if (sessionId.startsWith('piano_') || instrumentUsed == MusicTheory.instrumentPiano) {
      candidates.add('piano_pro');
    }
    if (sessionId.startsWith('guitar_') || instrumentUsed == MusicTheory.instrumentGuitar) {
      candidates.add('guitar_hero');
    }
    if (sessionId.startsWith('ukulele_') || instrumentUsed == MusicTheory.instrumentUkulele) {
      candidates.add('ukulele_star');
    }
    if (sessionId.startsWith('violin_') || instrumentUsed == MusicTheory.instrumentViolin) {
      candidates.add('violin_virtuoso');
    }
    if (sessionId.startsWith('cello_') || instrumentUsed == MusicTheory.instrumentCello) {
      candidates.add('cello_champ');
    }
    if (sessionId.startsWith('sing_') || instrumentUsed == MusicTheory.instrumentVoice) {
      candidates.add('songbird');
    }
    if (sessionId.startsWith('flute_') || sessionId.startsWith('dizi_') ||
        instrumentUsed == MusicTheory.instrumentFlute ||
        instrumentUsed == MusicTheory.instrumentDizi) {
      candidates.add('wind_virtuoso');
    }
    if (sessionId.startsWith('trumpet_') || instrumentUsed == MusicTheory.instrumentTrumpet) {
      candidates.add('brass_hero');
    }

    for (final b in candidates) {
      if (!badges.contains(b)) {
        badges.add(b);
        unlocked.add(b);
      }
    }
    p['badges'] = badges;
    return unlocked;
  }

  String exportBackupJson() =>
      const JsonEncoder.withIndent('  ').convert(data);

  static Map<String, dynamic> getAvatarInfo(String avatarId) {
    for (final a in avatars) {
      if (a['id'] == avatarId) return a;
    }
    return avatars.first;
  }
}

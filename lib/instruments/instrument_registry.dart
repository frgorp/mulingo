import '../core/music_theory.dart';
import '../data/curriculum.dart';
import '../state/app_state.dart';
import 'cello_module.dart';
import 'dizi_module.dart';
import 'flute_module.dart';
import 'guitar_module.dart';
import 'instrument_module.dart';
import 'otamatone_module.dart';
import 'piano_module.dart';
import 'theory_module.dart';
import 'trumpet_module.dart';
import 'ukulele_module.dart';
import 'violin_module.dart';
import 'voice_module.dart';

/// Central plugin registry for all Mulingo [InstrumentModule]s.
///
/// Adding a new instrument to Mulingo:
///   1. Create `lib/instruments/<id>_module.dart` extending [InstrumentModule].
///   2. Add it to [_builtinFactories] below (or call [registerModule] at runtime!).
///
/// Every screen, audio synth, mic coach, curriculum, songbook, duet, sprint,
/// icon and Firebase v2 save discovers registered instruments from here.
class InstrumentRegistry {
  InstrumentRegistry._();

  static final List<InstrumentModule Function()> _builtinFactories = [
    () => const PianoModule(),
    () => const GuitarModule(),
    () => const UkuleleModule(),
    () => const ViolinModule(),
    () => const CelloModule(),
    () => const FluteModule(),
    () => const DiziModule(),
    () => const TrumpetModule(),
    () => const VoiceModule(),
    () => const OtamatoneModule(),
    () => const TheoryModule(),
  ];

  static bool _initialized = false;
  static bool _hooksAttached = false;
  static final Map<String, InstrumentModule> _modules = {};
  static final List<String> _order = [];
  static final Map<String, InstrumentModule> _byTimbre = {};
  static InstrumentModule? _fallbackModule;

  /// Loads built-in modules (idempotent) and wires [MusicTheory] + [AppState]
  /// registry hooks so the core layers delegate to modules & curriculum.
  static void initialize() {
    _ensureInitialized();
    attachHooks();
  }

  /// Wires `MusicTheory.attachRegistryHooks(...)` and `AppState` providers.
  static void attachHooks() {
    _hooksAttached = true;
    MusicTheory.attachRegistryHooks(
      orderProvider: getAllIds,
      metadataProvider: (String iid) => getModuleOrNull(iid)?.metadata,
      notationProvider: (String iid) => getModuleOrNull(iid)?.notationMode,
      intonationProvider: (String iid, double centsErr, double tolerance) =>
          getModuleOrNull(iid)
              ?.getIntonationTip(centsErr, tolerance: tolerance),
    );
    AppState.unitsForInstrumentProvider =
        (String instrumentId) => Curriculum.getUnitsForInstrument(instrumentId);
    AppState.theoryUnitsProvider =
        () => Curriculum.getTheoryAndCompositionUnits();
    AppState.moduleBadgeDefsProvider = getAllBadgeDefinitions;
    AppState.registeredInstrumentIdsProvider = getAllIds;
    AppState.moduleUnlockedBadgesProvider =
        (String sessionId, String instrumentUsed) {
      final out = <String>[];
      for (final mod in getAllModules()) {
        for (final b
            in mod.getUnlockedBadgesForSession(sessionId, instrumentUsed)) {
          if (!out.contains(b)) out.add(b);
        }
      }
      return out;
    };
  }

  static bool get hooksAttached => _hooksAttached;

  static void _ensureInitialized() {
    if (_initialized && _modules.isNotEmpty) return;
    _initialized = true;
    _modules.clear();
    _order.clear();
    _byTimbre.clear();
    for (final make in _builtinFactories) {
      _registerInternal(make(), -1);
    }
  }

  static void _registerInternal(InstrumentModule module, int insertIndex) {
    final iid = module.id.trim();
    if (iid.isEmpty) return;
    final existed = _modules.containsKey(iid);
    if (existed) {
      final old = _modules[iid]!;
      if (identical(_byTimbre[old.timbre], old)) {
        _byTimbre.remove(old.timbre);
      }
    }
    _modules[iid] = module;
    final timbreId = module.timbre.trim();
    if (timbreId.isNotEmpty &&
        (!_byTimbre.containsKey(timbreId) || module.id == timbreId)) {
      _byTimbre[timbreId] = module;
    }
    if (!existed) {
      if (insertIndex >= 0 && insertIndex < _order.length) {
        _order.insert(insertIndex, iid);
      } else {
        _order.add(iid);
      }
    }
  }

  static void registerModule(InstrumentModule module, {int insertIndex = -1}) {
    _ensureInitialized();
    _registerInternal(module, insertIndex);
  }

  static bool unregisterModule(String instrumentId) {
    _ensureInitialized();
    final old = _modules.remove(instrumentId);
    if (old == null) return false;
    _order.remove(instrumentId);
    final oldTimbre = old.timbre;
    if (identical(_byTimbre[oldTimbre], old)) {
      _byTimbre.remove(oldTimbre);
      for (final iid in _order) {
        final other = _modules[iid];
        if (other != null && other.timbre == oldTimbre) {
          _byTimbre[oldTimbre] = other;
          break;
        }
      }
    }
    return true;
  }

  static void resetDefaults() {
    _initialized = false;
    _modules.clear();
    _order.clear();
    _byTimbre.clear();
    _ensureInitialized();
  }

  static List<String> getAllIds() {
    _ensureInitialized();
    return List<String>.from(_order);
  }

  static List<InstrumentModule> getAllModules() {
    _ensureInitialized();
    return [
      for (final iid in _order)
        if (_modules[iid] != null) _modules[iid]!,
    ];
  }

  /// Dynamically derives distinct instrument families from all registered modules
  /// in registration order so the catalog scales automatically as new modules are added.
  static List<({String id, String label})> getFamilies() {
    final seen = <String>{};
    final out = <({String id, String label})>[];
    for (final mod in getAllModules()) {
      if (seen.add(mod.familyId)) {
        out.add((id: mod.familyId, label: mod.familyLabel));
      }
    }
    return out;
  }

  static bool hasModule(String instrumentId) {
    _ensureInitialized();
    return _modules.containsKey(instrumentId);
  }

  static InstrumentModule? getModuleOrNull(String instrumentId) {
    _ensureInitialized();
    return _modules[instrumentId];
  }

  /// Returns the module for [instrumentId], falling back to Piano, then the
  /// first registered module, then a bare default [InstrumentModule].
  static InstrumentModule getModule(String instrumentId) {
    _ensureInitialized();
    final m = _modules[instrumentId];
    if (m != null) return m;
    final piano = _modules[MusicTheory.instrumentPiano];
    if (piano != null) return piano;
    if (_order.isNotEmpty) return _modules[_order.first]!;
    return _fallbackModule ??= const InstrumentModule();
  }

  static InstrumentModule? getModuleByTimbre(String timbre) {
    _ensureInitialized();
    return _byTimbre[timbre];
  }

  static Map<String, Map<String, dynamic>> getInstrumentsMap() {
    _ensureInitialized();
    return {for (final iid in _order) iid: _modules[iid]!.metadata};
  }

  static Map<String, Map<String, dynamic>> getAllBadgeDefinitions() {
    _ensureInitialized();
    final out = <String, Map<String, dynamic>>{};
    for (final iid in _order) {
      out.addAll(_modules[iid]!.getBadgeDefinitions());
    }
    return out;
  }

  static InstrumentModule? findModuleForGenerator(String genId) {
    _ensureInitialized();
    for (final iid in _order) {
      final mod = _modules[iid]!;
      if (mod.getSupportedGenerators().contains(genId)) return mod;
    }
    return null;
  }
}

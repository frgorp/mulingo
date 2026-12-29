import '../data/composition_evaluator.dart';
import '../dsp/acoustic_coach.dart';
import '../dsp/yin_detector.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/cloud_sync.dart';
import '../services/sheet_music_scanner.dart';
import '../services/youtube_importer.dart';
import '../state/app_state.dart';

/// Wires all Mulingo singletons and plugin hooks together cleanly once on startup.
class MulingoBootstrap {
  MulingoBootstrap._();

  static bool _initialized = false;

  static Future<void> initialize({bool testMode = false}) async {
    if (_initialized && !testMode) return;

    // 1. Register all 9 InstrumentModules and attach MusicTheory & AppState hooks.
    InstrumentRegistry.initialize();

    // 2. Wire AcousticCoach per-instrument overrides to InstrumentRegistry modules.
    AcousticCoach.techniqueProvider = (instrumentId, targetMidi, ctx) {
      final mod = InstrumentRegistry.getModuleOrNull(instrumentId);
      if (mod == null) return null;
      final res = mod.evaluateTechnique(targetMidi, ctx);
      return res.isEmpty ? null : res;
    };

    // 3. Reuse our fast Early-Exit YIN detector inside YouTubeImporter WAV pitch extraction.
    YouTubeImporter.pitchDetector = (samples, sr, minF, maxF, thresh, rmsGate) {
      return YinDetector.detectPitch(
        samples,
        sr.round(),
        minFreq: minF,
        maxFreq: maxF,
        threshold: thresh,
        minRms: rmsGate,
      );
    };

    if (testMode) {
      AppState.instance.persistenceEnabled = false;
      AudioEngine.testMode = true;
      AppState.instance.loadStateSync();
      return;
    }

    await AppState.instance.initialize();
    await AudioEngine.instance.init();
    await CloudSync.instance.initialize();
    await SheetMusicScanner.ensureStorageDir();
    await CompositionEvaluator.init();
    await YouTubeImporter.ensureStorageDir();
    _initialized = true;
  }
}

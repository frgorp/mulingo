import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../data/composition_evaluator.dart';
import '../instruments/instrument_registry.dart';
import '../services/audio_engine.dart';
import '../services/cloud_sync.dart';
import '../services/local_secrets.dart';
import '../services/sheet_music_scanner.dart';
import '../services/wake_lock_service.dart';
import '../services/youtube_importer.dart';
import '../state/app_state.dart';

/// Wires all Mulingo singletons and plugin hooks together cleanly once on startup.
class MulingoBootstrap {
  MulingoBootstrap._();

  static bool _initialized = false;
  static bool _syncListenerAttached = false;

  static void _attachSyncListener() {
    if (_syncListenerAttached) return;
    _syncListenerAttached = true;
    void sync() => AudioEngine.instance.setSyncOffsetMs(AppState.instance.audioSyncOffsetMs);
    sync();
    AppState.instance.addListener(sync);
  }

  static Future<void> initialize({bool testMode = false}) async {
    if (_initialized && !testMode) return;

    // 1. Register all built-in InstrumentModules and attach MusicTheory & AppState hooks.
    InstrumentRegistry.initialize();

    if (testMode) {
      AppState.instance.persistenceEnabled = false;
      AudioEngine.testMode = true;
      AppState.instance.loadStateSync();
      _attachSyncListener();
      return;
    }

    if (!kIsWeb) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        LocalSecrets.setUserDirectory(dir.path);
      } catch (_) {}
    }

    await AppState.instance.initialize();
    _attachSyncListener();
    await WakeLockService.instance.setEnabled(AppState.instance.keepScreenAwake);
    AppState.onStateSavedHook = CloudSync.instance.scheduleDebouncedAutoSync;
    await AudioEngine.instance.init();
    AudioEngine.instance.preloadTimbre(
      InstrumentRegistry.getModule(AppState.instance.activeInstrument).timbre,
    );
    await CloudSync.instance.initialize();
    await SheetMusicScanner.ensureStorageDir();
    await CompositionEvaluator.init();
    await YouTubeImporter.ensureStorageDir();
    _initialized = true;
  }
}

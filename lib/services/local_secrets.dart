import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../core/map_utils.dart';
import '../core/platform_io.dart';
import '../core/web_bridge.dart';

/// Centralized, gitignored `.env`-based secret & configuration loader for Mulingo.
/// Supports Gemini API (`gemini-3.8-flash` default with automatic deprecation upgrades)
/// and per-platform Pure Firebase REST Cloud Sync (`android`, `windows`, `linux`, `macos`, `web`, `ios`).
class LocalSecrets {
  LocalSecrets._();

  static const String defaultGeminiModel = 'gemini-3.8-flash';
  static const List<String> supportedGeminiModels = [
    'gemini-3.8-flash',
    'gemini-3.5-flash-lite',
  ];

  static const Map<String, String> deprecatedGeminiModelUpgrades = {
    'gemini-pro': 'gemini-3.8-flash',
    'gemini-1.0-pro': 'gemini-3.8-flash',
    'gemini-1.5-flash': 'gemini-3.5-flash-lite',
    'gemini-1.5-flash-8b': 'gemini-3.5-flash-lite',
    'gemini-1.5-pro': 'gemini-3.8-flash',
    'gemini-2.0-flash': 'gemini-3.5-flash-lite',
    'gemini-2.0-flash-lite': 'gemini-3.5-flash-lite',
    'gemini-2.0-pro': 'gemini-3.8-flash',
    'gemini-2.5-flash': 'gemini-3.5-flash-lite',
    'gemini-2.5-flash-lite': 'gemini-3.5-flash-lite',
    'gemini-2.5-pro': 'gemini-3.8-flash',
  };

  static const List<String> firebasePlatforms = [
    'android', 'windows', 'linux', 'macos', 'web', 'ios'
  ];
  static const List<String> firebaseFields = [
    'api_key', 'project_id', 'app_id', 'auth_domain', 'google_web_client_id'
  ];

  static const String webGeminiKeyStorageKey = 'mulingo_user_gemini_api_key';
  static const String userSecretsFileName = 'mulingo_user_secrets.json';

  /// Emits an incremented counter whenever the user saves or clears their own Gemini API key.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static bool _cachedLoaded = false;
  static String _cachedPlatform = '';
  static Map<String, dynamic> _cachedData = {};
  static String? _userDirOverride;
  static String? _memoryUserGeminiKey;

  static void setUserDirectory(String? dirPath) {
    _userDirOverride = dirPath;
    clearCache();
  }

  static void clearCache() {
    _cachedLoaded = false;
    _cachedPlatform = '';
    _cachedData = {};
  }

  /// Reads an optionally user-entered Gemini API key stored locally (browser `localStorage`
  /// on Web, or `<appDocs>/mulingo_user_secrets.json` on native). Never sent to Mulingo servers.
  static String getUserGeminiApiKey() {
    if (kIsWeb || WebBridge.memoryStoreForTesting != null) {
      return (WebBridge.kvGet(webGeminiKeyStorageKey) ?? '').trim();
    }
    if (_userDirOverride != null && _userDirOverride!.isNotEmpty) {
      final m = _readJsonFile('$_userDirOverride/$userSecretsFileName');
      final k = (m['gemini_api_key'] ?? '').toString().trim();
      if (k.isNotEmpty) return k;
    }
    return (_memoryUserGeminiKey ?? '').trim();
  }

  static bool hasUserGeminiApiKey() => getUserGeminiApiKey().isNotEmpty;

  /// Persists the user's own Gemini API key locally (browser `localStorage` on Web or
  /// `<appDocs>/mulingo_user_secrets.json` on native). Passing an empty string clears it.
  static bool setUserGeminiApiKey(String rawKey) {
    final clean = rawKey.trim();
    if (clean.isEmpty) return clearUserGeminiApiKey();
    var ok = false;
    if (kIsWeb || WebBridge.memoryStoreForTesting != null) {
      ok = WebBridge.kvSet(webGeminiKeyStorageKey, clean);
    } else {
      _memoryUserGeminiKey = clean;
      ok = true;
      if (_userDirOverride != null && _userDirOverride!.isNotEmpty) {
        final path = '$_userDirOverride/$userSecretsFileName';
        final existing = _readJsonFile(path);
        existing['gemini_api_key'] = clean;
        ok = writeFileStringSync(path, jsonEncode(existing), createParent: true);
      }
    }
    clearCache();
    changes.value++;
    return ok;
  }

  static bool clearUserGeminiApiKey() {
    var ok = true;
    if (kIsWeb || WebBridge.memoryStoreForTesting != null) {
      ok = WebBridge.kvRemove(webGeminiKeyStorageKey);
    } else {
      _memoryUserGeminiKey = null;
      if (_userDirOverride != null && _userDirOverride!.isNotEmpty) {
        final path = '$_userDirOverride/$userSecretsFileName';
        if (fileExistsSync(path)) {
          final existing = _readJsonFile(path)..remove('gemini_api_key');
          if (existing.isEmpty) {
            ok = deleteFileSync(path);
          } else {
            ok = writeFileStringSync(path, jsonEncode(existing), createParent: true);
          }
        }
      }
    }
    clearCache();
    changes.value++;
    return ok;
  }

  /// Returns a safe redacted preview of the active Gemini key (e.g. `AIza...x9Q2`), or `''`.
  static String getMaskedGeminiApiKey({bool forceReload = false}) {
    final k = getGeminiApiKey(forceReload: forceReload);
    if (k.isEmpty) return '';
    if (k.length <= 8) return '${k.substring(0, 2)}••••';
    return '${k.substring(0, 4)}••••${k.substring(k.length - 4)}';
  }

  static String normalizePlatformKey(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'android':
        return 'android';
      case 'windows':
      case 'win':
      case 'win64':
      case 'win32':
        return 'windows';
      case 'linux':
      case 'linuxbsd':
      case 'x11':
        return 'linux';
      case 'macos':
      case 'osx':
      case 'darwin':
      case 'mac':
        return 'macos';
      case 'web':
      case 'html5':
      case 'javascript':
        return 'web';
      case 'ios':
        return 'ios';
      default:
        return '';
    }
  }

  static String detectPlatformKey() {
    if (kIsWeb) return 'web';
    if (platformIsAndroid) return 'android';
    if (platformIsIOS) return 'ios';
    if (platformIsWindows) return 'windows';
    if (platformIsMacOS) return 'macos';
    if (platformIsLinux) return 'linux';
    return 'linux';
  }

  static bool isDeprecatedGeminiModel(String modelId) {
    final clean = modelId.trim().toLowerCase();
    if (clean.isEmpty) return false;
    if (deprecatedGeminiModelUpgrades.containsKey(clean)) return true;
    return clean.startsWith('gemini-1.') ||
        clean.startsWith('gemini-2.0') ||
        clean.startsWith('gemini-2.5');
  }

  static String normalizeGeminiModel(String modelId) {
    final clean = modelId.trim();
    if (clean.isEmpty) return defaultGeminiModel;
    final low = clean.toLowerCase();
    if (deprecatedGeminiModelUpgrades.containsKey(low)) {
      return deprecatedGeminiModelUpgrades[low]!;
    }
    if (low.startsWith('gemini-1.') ||
        low.startsWith('gemini-2.0') ||
        low.startsWith('gemini-2.5')) {
      if (low.contains('lite') || low.contains('flash')) {
        return 'gemini-3.5-flash-lite';
      }
      return defaultGeminiModel;
    }
    return clean;
  }

  static Map<String, String> parseDotenv(String text) {
    final out = <String, String>{};
    if (text.isEmpty) return out;
    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    for (final rawLine in normalized.split('\n')) {
      var line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line.startsWith('export ')) line = line.substring(7).trim();
      final eqIdx = line.indexOf('=');
      if (eqIdx <= 0) continue;
      final key = line.substring(0, eqIdx).trim();
      if (key.isEmpty) continue;
      var val = line.substring(eqIdx + 1).trim();
      if (val.length >= 2 && val.startsWith('"')) {
        final endQ = val.indexOf('"', 1);
        val = endQ >= 1 ? val.substring(1, endQ) : val.substring(1);
      } else if (val.length >= 2 && val.startsWith("'")) {
        final endSq = val.indexOf("'", 1);
        val = endSq >= 1 ? val.substring(1, endSq) : val.substring(1);
      } else {
        if (val.startsWith('#')) {
          val = '';
        } else {
          final hashIdx = val.indexOf(' #');
          if (hashIdx >= 0) val = val.substring(0, hashIdx).trim();
        }
      }
      if (val.isNotEmpty) out[key] = val;
    }
    return out;
  }

  static Map<String, dynamic> loadAll({
    bool forceReload = false,
    String platformOverride = '',
  }) {
    var plat = normalizePlatformKey(platformOverride);
    if (plat.isEmpty) plat = detectPlatformKey();
    if (_cachedLoaded && !forceReload && _cachedPlatform == plat) {
      return deepCopyMap(_cachedData);
    }

    final merged = _emptySchema();

    // 1. Compile-time --dart-define values (used when building APK/Desktop/Web with .env or CI)
    const defineEnv = <String, String>{
      'GEMINI_API_KEY': String.fromEnvironment('GEMINI_API_KEY'),
      'GEMINI_MODEL': String.fromEnvironment('GEMINI_MODEL'),
      'FIREBASE_API_KEY': String.fromEnvironment('FIREBASE_API_KEY'),
      'FIREBASE_PROJECT_ID': String.fromEnvironment('FIREBASE_PROJECT_ID'),
      'FIREBASE_APP_ID': String.fromEnvironment('FIREBASE_APP_ID'),
      'FIREBASE_AUTH_DOMAIN': String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
      'FIREBASE_GOOGLE_WEB_CLIENT_ID':
          String.fromEnvironment('FIREBASE_GOOGLE_WEB_CLIENT_ID'),
      'FIREBASE_ANDROID_API_KEY':
          String.fromEnvironment('FIREBASE_ANDROID_API_KEY'),
      'FIREBASE_ANDROID_PROJECT_ID':
          String.fromEnvironment('FIREBASE_ANDROID_PROJECT_ID'),
      'FIREBASE_ANDROID_APP_ID':
          String.fromEnvironment('FIREBASE_ANDROID_APP_ID'),
      'FIREBASE_WEB_API_KEY': String.fromEnvironment('FIREBASE_WEB_API_KEY'),
      'FIREBASE_WEB_PROJECT_ID':
          String.fromEnvironment('FIREBASE_WEB_PROJECT_ID'),
      'FIREBASE_WEB_APP_ID': String.fromEnvironment('FIREBASE_WEB_APP_ID'),
      'FIREBASE_WEB_AUTH_DOMAIN':
          String.fromEnvironment('FIREBASE_WEB_AUTH_DOMAIN'),
      'FIREBASE_WEB_GOOGLE_WEB_CLIENT_ID':
          String.fromEnvironment('FIREBASE_WEB_GOOGLE_WEB_CLIENT_ID'),
    };
    _applyEnvMap(merged, defineEnv);

    // 2. Local working directory / user directory files (non-web)
    if (!kIsWeb) {
      final dirs = <String>[];
      final cwd = currentDirectoryPath;
      if (cwd.isNotEmpty) dirs.add(cwd);
      if (_userDirOverride != null && _userDirOverride!.isNotEmpty) {
        dirs.add(_userDirOverride!);
      }
      for (final dir in dirs) {
        final jsonMap = _readJsonFile('$dir/secrets.json');
        if (jsonMap.isNotEmpty) _applySecretsDict(merged, jsonMap);
        final envMap = _readDotenvFile('$dir/.env');
        if (envMap.isNotEmpty) _applyEnvMap(merged, envMap);
        final platEnvMap = _readDotenvFile('$dir/.env.$plat');
        if (platEnvMap.isNotEmpty) {
          _applyPlatformScopedEnv(merged, platEnvMap, plat);
        }
      }

      // 3. OS Environment variable overrides
      if (platformEnvironment.isNotEmpty) {
        _applyEnvMap(merged, platformEnvironment);
      }
    }

    // 4. User-entered Gemini API key saved in browser localStorage / app settings
    final userGemini = getUserGeminiApiKey();
    if (userGemini.isNotEmpty) {
      merged['gemini_api_key'] = userGemini;
    }

    merged['gemini_model'] =
        normalizeGeminiModel((merged['gemini_model'] ?? '').toString());
    _cachedData = merged;
    _cachedPlatform = plat;
    _cachedLoaded = true;
    return deepCopyMap(_cachedData);
  }

  static String getGeminiApiKey({bool forceReload = false}) =>
      (loadAll(forceReload: forceReload)['gemini_api_key'] ?? '')
          .toString()
          .trim();

  static String getGeminiModel({bool forceReload = false}) =>
      normalizeGeminiModel(
          (loadAll(forceReload: forceReload)['gemini_model'] ?? '')
              .toString());

  static bool hasGeminiApiKey({bool forceReload = false}) =>
      getGeminiApiKey(forceReload: forceReload).isNotEmpty;

  static Map<String, dynamic> resolveFirebaseForPlatform(
    Map<String, dynamic> secretsDict, {
    String platformOverride = '',
  }) {
    var plat = normalizePlatformKey(platformOverride);
    if (plat.isEmpty) plat = detectPlatformKey();
    final fb = secretsDict['firebase'] is Map
        ? Map<String, dynamic>.from(secretsDict['firebase'] as Map)
        : <String, dynamic>{};

    final resolved = <String, dynamic>{
      'platform': plat,
      'api_key': (fb['api_key'] ?? '').toString().trim(),
      'project_id': (fb['project_id'] ?? '').toString().trim(),
      'app_id': (fb['app_id'] ?? '').toString().trim(),
      'auth_domain': (fb['auth_domain'] ?? '').toString().trim(),
      'google_web_client_id':
          (fb['google_web_client_id'] ?? '').toString().trim(),
      'has_platform_override': false,
    };

    if (fb['platforms'] is Map) {
      final plats = fb['platforms'] as Map;
      if (plats[plat] is Map) {
        final platEntry = plats[plat] as Map;
        for (final field in firebaseFields) {
          final pv = (platEntry[field] ?? '').toString().trim();
          if (pv.isNotEmpty) {
            resolved[field] = pv;
            resolved['has_platform_override'] = true;
          }
        }
      }
    }

    if ((resolved['auth_domain'] as String).isEmpty &&
        (resolved['project_id'] as String).isNotEmpty) {
      resolved['auth_domain'] = '${resolved['project_id']}.firebaseapp.com';
    }
    return resolved;
  }

  static Map<String, dynamic> getFirebaseConfig({
    bool forceReload = false,
    String platformOverride = '',
  }) {
    return resolveFirebaseForPlatform(
      loadAll(forceReload: forceReload, platformOverride: platformOverride),
      platformOverride: platformOverride,
    );
  }

  static bool hasFirebaseConfig({
    bool forceReload = false,
    String platformOverride = '',
  }) {
    final fb = getFirebaseConfig(
      forceReload: forceReload,
      platformOverride: platformOverride,
    );
    return (fb['api_key'] as String).isNotEmpty &&
        (fb['project_id'] as String).isNotEmpty;
  }

  static Map<String, dynamic> mergeDotenvText(
    Map<String, dynamic> base,
    String dotenvText, {
    String platformScope = '',
  }) {
    final out = base.isEmpty ? _emptySchema() : deepCopyMap(base);
    _ensureFirebaseSchema(out);
    final parsed = parseDotenv(dotenvText);
    final plat = normalizePlatformKey(platformScope);
    if (plat.isEmpty) {
      _applyEnvMap(out, parsed);
    } else {
      _applyPlatformScopedEnv(out, parsed, plat);
    }
    out['gemini_model'] =
        normalizeGeminiModel((out['gemini_model'] ?? '').toString());
    return out;
  }

  static Map<String, dynamic> _emptyPlatformEntry() => {
        'api_key': '',
        'project_id': '',
        'app_id': '',
        'auth_domain': '',
        'google_web_client_id': '',
      };

  static Map<String, dynamic> _emptySchema() => {
        'gemini_api_key': '',
        'gemini_model': defaultGeminiModel,
        'firebase': {
          'api_key': '',
          'project_id': '',
          'app_id': '',
          'auth_domain': '',
          'google_web_client_id': '',
          'platforms': {
            for (final p in firebasePlatforms) p: _emptyPlatformEntry(),
          },
        },
      };

  static void _ensureFirebaseSchema(Map<String, dynamic> target) {
    if (target['firebase'] is! Map) {
      target['firebase'] = _emptySchema()['firebase'];
    }
    final fb = target['firebase'] as Map<String, dynamic>;
    for (final field in firebaseFields) {
      fb.putIfAbsent(field, () => '');
    }
    if (fb['platforms'] is! Map) fb['platforms'] = <String, dynamic>{};
    final plats = fb['platforms'] as Map<String, dynamic>;
    for (final p in firebasePlatforms) {
      if (plats[p] is! Map) {
        plats[p] = _emptyPlatformEntry();
      } else {
        final pe = plats[p] as Map<String, dynamic>;
        for (final field in firebaseFields) {
          pe.putIfAbsent(field, () => '');
        }
      }
    }
  }

  static Map<String, dynamic> _readJsonFile(String path) {
    try {
      final raw = readFileStringSync(path);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {};
  }

  static Map<String, String> _readDotenvFile(String path) {
    try {
      final raw = readFileStringSync(path);
      if (raw == null || raw.isEmpty) return {};
      return parseDotenv(raw);
    } catch (_) {}
    return {};
  }

  static void _applySecretsDict(
      Map<String, dynamic> target, Map<String, dynamic> src) {
    _ensureFirebaseSchema(target);
    for (final gkey in ['gemini_api_key', 'GEMINI_API_KEY', 'google_api_key']) {
      final v = (src[gkey] ?? '').toString().trim();
      if (v.isNotEmpty) {
        target['gemini_api_key'] = v;
        break;
      }
    }
    final modelVal =
        (src['gemini_model'] ?? src['GEMINI_MODEL'] ?? '').toString().trim();
    if (modelVal.isNotEmpty) {
      target['gemini_model'] = normalizeGeminiModel(modelVal);
    }
    if (src['firebase'] is Map) {
      final fbSrc = src['firebase'] as Map;
      final fbDst = target['firebase'] as Map<String, dynamic>;
      for (final field in firebaseFields) {
        final fv = (fbSrc[field] ?? '').toString().trim();
        if (fv.isNotEmpty) fbDst[field] = fv;
      }
      if (fbSrc['platforms'] is Map) {
        final srcPlats = fbSrc['platforms'] as Map;
        final dstPlats = fbDst['platforms'] as Map<String, dynamic>;
        for (final entry in srcPlats.entries) {
          final pk = normalizePlatformKey(entry.key.toString());
          if (pk.isEmpty || entry.value is! Map) continue;
          final sp = entry.value as Map;
          final dp = dstPlats[pk] as Map<String, dynamic>? ??
              _emptyPlatformEntry();
          for (final field in firebaseFields) {
            final pv = (sp[field] ?? '').toString().trim();
            if (pv.isNotEmpty) dp[field] = pv;
          }
          dstPlats[pk] = dp;
        }
      }
    }
  }

  static void _applyEnvMap(
      Map<String, dynamic> target, Map<String, String> envMap) {
    _ensureFirebaseSchema(target);
    var gkey = (envMap['GEMINI_API_KEY'] ?? '').trim();
    if (gkey.isEmpty) gkey = (envMap['GOOGLE_API_KEY'] ?? '').trim();
    if (gkey.isNotEmpty) target['gemini_api_key'] = gkey;

    final gmod = (envMap['GEMINI_MODEL'] ?? '').trim();
    if (gmod.isNotEmpty) target['gemini_model'] = normalizeGeminiModel(gmod);

    final fb = target['firebase'] as Map<String, dynamic>;
    const envFb = {
      'api_key': 'FIREBASE_API_KEY',
      'project_id': 'FIREBASE_PROJECT_ID',
      'app_id': 'FIREBASE_APP_ID',
      'auth_domain': 'FIREBASE_AUTH_DOMAIN',
      'google_web_client_id': 'FIREBASE_GOOGLE_WEB_CLIENT_ID',
    };
    for (final e in envFb.entries) {
      final v = (envMap[e.value] ?? '').trim();
      if (v.isNotEmpty) fb[e.key] = v;
    }

    final plats = fb['platforms'] as Map<String, dynamic>;
    for (final p in firebasePlatforms) {
      final up = p.toUpperCase();
      final dp = plats[p] as Map<String, dynamic>? ?? _emptyPlatformEntry();
      final kMap = {
        'api_key': 'FIREBASE_${up}_API_KEY',
        'project_id': 'FIREBASE_${up}_PROJECT_ID',
        'app_id': 'FIREBASE_${up}_APP_ID',
        'auth_domain': 'FIREBASE_${up}_AUTH_DOMAIN',
        'google_web_client_id': 'FIREBASE_${up}_GOOGLE_WEB_CLIENT_ID',
      };
      for (final e in kMap.entries) {
        final pv = (envMap[e.value] ?? '').trim();
        if (pv.isNotEmpty) dp[e.key] = pv;
      }
      plats[p] = dp;
    }
  }

  static void _applyPlatformScopedEnv(
    Map<String, dynamic> target,
    Map<String, String> envMap,
    String plat,
  ) {
    _ensureFirebaseSchema(target);
    final filtered = Map<String, String>.from(envMap)
      ..remove('FIREBASE_API_KEY')
      ..remove('FIREBASE_PROJECT_ID')
      ..remove('FIREBASE_APP_ID')
      ..remove('FIREBASE_AUTH_DOMAIN')
      ..remove('FIREBASE_GOOGLE_WEB_CLIENT_ID');
    _applyEnvMap(target, filtered);

    final fb = target['firebase'] as Map<String, dynamic>;
    final plats = fb['platforms'] as Map<String, dynamic>;
    final dp = plats[plat] as Map<String, dynamic>? ?? _emptyPlatformEntry();
    const scopedMap = {
      'api_key': 'FIREBASE_API_KEY',
      'project_id': 'FIREBASE_PROJECT_ID',
      'app_id': 'FIREBASE_APP_ID',
      'auth_domain': 'FIREBASE_AUTH_DOMAIN',
      'google_web_client_id': 'FIREBASE_GOOGLE_WEB_CLIENT_ID',
    };
    for (final e in scopedMap.entries) {
      final v = (envMap[e.value] ?? '').trim();
      if (v.isNotEmpty) dp[e.key] = v;
    }
    plats[plat] = dp;
  }
}

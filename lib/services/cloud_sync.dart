import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/map_utils.dart';
import '../core/music_theory.dart';
import '../core/platform_io.dart';
import '../core/web_bridge.dart';
import '../state/app_state.dart';
import 'audio_engine.dart';
import 'local_secrets.dart';

/// Offline-first 100% Pure Firebase Google Sign-In + Cloud Firestore v2 Sync.
/// Talks ONLY to Firebase Auth REST API + Cloud Firestore REST over `package:http`:
/// zero email/password auth, zero anonymous auth, zero Google Cloud Console OAuth client keys!
class CloudSync extends ChangeNotifier {
  static final CloudSync instance = CloudSync();

  static const String firebaseAuthBase =
      'https://identitytoolkit.googleapis.com/v1';
  static const String firebaseTokenUrl =
      'https://securetoken.googleapis.com/v1/token';
  static const String webAuthStorageKey = 'mulingo_auth_v1';

  Map<String, dynamic> config = {};
  String activePlatform = '';
  bool isConfigured = false;
  bool isSignedIn = false;
  String userUid = '';
  String userEmail = '';
  String userName = '';
  String _idToken = '';
  String _refreshToken = '';
  int _tokenExpiryUnix = 0;
  String lastSyncStatus = 'Offline (Local Save)';

  LoopbackAuthServer? _callbackServer;
  Timer? _autoSyncTimer;
  String _pendingState = '';
  String _pendingSessionId = '';
  bool _authPending = false;
  bool _syncInProgress = false;
  String? _authCachePath;

  bool get _useWebKvAuth => kIsWeb || WebBridge.memoryStoreForTesting != null;

  bool get authPending => _authPending;
  bool get syncInProgress => _syncInProgress;
  bool get needsManualUri => _pendingSessionId.isNotEmpty;

  Future<void> initialize() async {
    if (!_useWebKvAuth) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        _authCachePath = '${dir.path}/mulingo_auth.json';
      } catch (_) {}
    }
    loadConfig();
    _loadCachedAuth();

    // On Web, automatically finish any pending Firebase signInWithRedirect return.
    if ((kIsWeb || WebBridge.webRedirectOverrideForTesting != null) &&
        isConfigured &&
        !isSignedIn) {
      final res = await WebBridge.firebaseWebConsumeRedirectResult(
        apiKey: (config['api_key'] ?? '').toString().trim(),
        projectId: (config['project_id'] ?? '').toString().trim(),
        authDomain: normalizeAuthDomain(
          (config['auth_domain'] ?? '').toString(),
          (config['project_id'] ?? '').toString(),
        ),
      );
      if (res != null &&
          (res['idToken'] ?? '').toString().isNotEmpty &&
          (res['localId'] ?? '').toString().isNotEmpty) {
        _applyAuthResponse(res);
        unawaited(syncNow());
      }
    }
  }

  /// Schedules a gentle background sync after local state saves while signed in.
  void scheduleDebouncedAutoSync() {
    if (AudioEngine.testMode || !isConfigured || !isSignedIn) return;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(const Duration(seconds: 4), () {
      if (isConfigured && isSignedIn && !_syncInProgress) {
        unawaited(syncNow());
      }
    });
  }

  void loadConfig([String platformOverride = '']) {
    config = LocalSecrets.getFirebaseConfig(
      forceReload: true,
      platformOverride: platformOverride,
    );
    activePlatform =
        (config['platform'] ?? LocalSecrets.detectPlatformKey()).toString();
    isConfigured = (config['api_key'] ?? '').toString().trim().isNotEmpty &&
        (config['project_id'] ?? '').toString().trim().isNotEmpty;
    if (!isConfigured) {
      lastSyncStatus =
          'Offline Only (Run `make initenv` and add Firebase keys for $activePlatform in .env)';
    } else if (!isSignedIn) {
      lastSyncStatus =
          'Firebase Ready ($activePlatform) — sign in with Google to sync across devices.';
    }
    notifyListeners();
  }

  Map<String, dynamic> getStatus() => {
        'configured': isConfigured,
        'platform': activePlatform,
        'app_id': (config['app_id'] ?? '').toString(),
        'signed_in': isSignedIn,
        'auth_pending': _authPending,
        'syncing': _syncInProgress,
        'needs_manual_uri': _pendingSessionId.isNotEmpty,
        'uid': userUid,
        'email': userEmail,
        'name': userName,
        'message': lastSyncStatus,
      };

  void _loadCachedAuth() {
    String? raw;
    if (_useWebKvAuth) {
      raw = WebBridge.kvGet(webAuthStorageKey);
    } else if (_authCachePath != null) {
      raw = readFileStringSync(_authCachePath!);
    }
    if (raw == null || raw.isEmpty) return;
    try {
      final d = jsonDecode(raw);
      if (d is Map && (d['refresh_token'] ?? '').toString().isNotEmpty) {
        userUid = (d['uid'] ?? '').toString();
        userEmail = (d['email'] ?? '').toString();
        userName = (d['name'] ?? '').toString();
        _refreshToken = (d['refresh_token'] ?? '').toString();
        isSignedIn = userUid.isNotEmpty;
        if (isSignedIn) {
          final who = userEmail.isNotEmpty ? userEmail : userUid;
          lastSyncStatus =
              'Signed in with Google via Firebase as $who (Ready to sync)';
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  void _saveCachedAuth() {
    final payload = jsonEncode({
      'uid': userUid,
      'email': userEmail,
      'name': userName,
      'refresh_token': _refreshToken,
    });
    if (_useWebKvAuth) {
      WebBridge.kvSet(webAuthStorageKey, payload);
      return;
    }
    if (_authCachePath == null) return;
    writeFileStringSync(_authCachePath!, payload, createParent: true);
  }

  Future<void> cancelPendingSignIn() async {
    await _callbackServer?.close();
    _callbackServer = null;
    _pendingState = '';
    _pendingSessionId = '';
    _authPending = false;
    if (!isSignedIn) {
      lastSyncStatus = 'Google Sign-In cancelled (Local offline save active)';
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    await cancelPendingSignIn();
    _syncInProgress = false;
    isSignedIn = false;
    userUid = '';
    userEmail = '';
    userName = '';
    _idToken = '';
    _refreshToken = '';
    _tokenExpiryUnix = 0;
    lastSyncStatus = 'Signed out (Local offline save active)';
    if (_useWebKvAuth) {
      WebBridge.kvRemove(webAuthStorageKey);
      if (kIsWeb) unawaited(WebBridge.firebaseWebSignOut());
    } else if (_authCachePath != null) {
      deleteFileSync(_authCachePath!);
    }
    notifyListeners();
  }

  static Map<String, dynamic> buildCreateAuthUriPayload(String continueUri) => {
        'providerId': 'google.com',
        'continueUri': continueUri.trim(),
        'authFlowType': 'CODE_FLOW',
        'customParameter': {'prompt': 'select_account'},
      };

  static Map<String, dynamic> buildSignInWithIdpPayload(
          String requestUri, String sessionId) =>
      {
        'requestUri': requestUri.trim(),
        'sessionId': sessionId.trim(),
        'returnIdpCredential': true,
        'returnSecureToken': true,
      };

  static String normalizeAuthDomain(String rawDomain, String projectId) {
    var d = rawDomain.trim();
    if (d.startsWith('https://')) d = d.substring(8);
    if (d.startsWith('http://')) d = d.substring(7);
    final slash = d.indexOf('/');
    if (slash >= 0) d = d.substring(0, slash);
    d = d.trim();
    if (d.isEmpty && projectId.trim().isNotEmpty) {
      return '${projectId.trim()}.firebaseapp.com';
    }
    return d;
  }

  static String formatFirebaseAuthError(String rawCode) {
    var code = rawCode.trim().toUpperCase();
    if (code.contains(':')) code = code.split(':').first.trim();
    switch (code) {
      case 'CONFIGURATION_NOT_FOUND':
        return 'Firebase Auth is not initialized yet — enable Google Sign-In in Firebase Console.';
      case 'OPERATION_NOT_ALLOWED':
      case 'WEB_CLIENT_IS_DISABLED':
      case 'INVALID_PROVIDER_ID':
        return 'Enable Google Sign-In in Firebase Console -> Authentication -> Sign-in method -> Google.';
      case 'UNAUTHORIZED_DOMAIN':
      case 'INVALID_CONTINUE_URI':
        return 'Ensure localhost is listed under Firebase Console -> Authentication -> Authorized domains.';
      case 'INVALID_IDP_RESPONSE':
      case 'SESSION_EXPIRED':
        return 'Google Sign-In session expired — tap Sign in with Google to try again.';
      default:
        return 'Firebase Auth error (${code.isEmpty ? "UNKNOWN" : code}).';
    }
  }

  static String buildLocalFirebaseLoginHtml(
    String apiKey,
    String projectId,
    String authDomain,
    String stateNonce,
  ) {
    final cfgJson = jsonEncode({
      'apiKey': apiKey.trim(),
      'authDomain': normalizeAuthDomain(authDomain, projectId),
      'projectId': projectId.trim(),
      'state': stateNonce.trim(),
    }).replaceAll('<', r'\u003c');

    return '''<!doctype html>
<html lang="en"><head><meta charset="utf-8" /><meta name="viewport" content="width=device-width,initial-scale=1" />
<title>Mulingo — Sign in with Google</title>
<style>
body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#F7F1E3;color:#3A2D28;font-family:system-ui,sans-serif;padding:24px;box-sizing:border-box}
.card{max-width:420px;width:100%;background:#FFFDF7;border:2px solid #DDD0B8;border-radius:20px;padding:30px 26px;text-align:center}
h1{margin:0 0 8px;font-size:24px;color:#C84B4B}
p{margin:0 0 20px;font-size:15px;color:#7B6B60}
button{width:100%;padding:14px 18px;border-radius:14px;border:none;background:#4E89AE;color:#FFFDF7;font-size:16px;font-weight:700;cursor:pointer;box-shadow:0 4px 0 #356585}
.status{margin-top:16px;font-size:14px;min-height:22px}.ok{color:#3F6F4A;font-weight:700}.err{color:#9A3232}
</style>
<script src="https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js"></script>
<script src="https://www.gstatic.com/firebasejs/10.14.1/firebase-auth-compat.js"></script>
</head><body><div class="card"><h1>Mulingo Family Sync</h1>
<p>Sign in with your Google account via Firebase to sync your musical progress across devices.</p>
<button id="goBtn" type="button">Continue with Google</button>
<div id="status" class="status">Ready to sign in.</div></div>
<script>(function(){
var cfg=$cfgJson,btn=document.getElementById("goBtn"),st=document.getElementById("status");
function setS(m,c){st.textContent=m;st.className="status"+(c?" "+c:"");}
firebase.initializeApp({apiKey:cfg.apiKey,authDomain:cfg.authDomain,projectId:cfg.projectId});
var auth=firebase.auth(),prov=new firebase.auth.GoogleAuthProvider();
prov.setCustomParameters({prompt:"select_account"});
async function done(u){
  var tok=await u.getIdToken();
  var r=await fetch("/complete",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({state:cfg.state,idToken:tok,refreshToken:u.refreshToken||"",localId:u.uid||"",email:u.email||"",displayName:u.displayName||""})});
  if(!r.ok)throw new Error("Callback rejected");
  btn.style.display="none";setS("Signed in! You can return to Mulingo.","ok");
}
auth.getRedirectResult().then(function(r){if(r&&r.user)return done(r.user);}).catch(function(e){setS(e.message||"Failed","err");});
btn.addEventListener("click",async function(){btn.disabled=true;try{var r=await auth.signInWithPopup(prov);await done(r.user);}catch(e){if(e&&e.code==="auth/popup-blocked"){auth.signInWithRedirect(prov);return;}setS(e.message||"Failed","err");btn.disabled=false;}});
})();</script></body></html>''';
  }

  Future<void> startGoogleSignIn() async {
    if (!isConfigured) {
      lastSyncStatus = kIsWeb
          ? 'Firebase Web config is not set on this build — progress is saved locally in your browser.'
          : 'Configure FIREBASE_API_KEY & FIREBASE_PROJECT_ID in .env first.';
      notifyListeners();
      return;
    }

    await _callbackServer?.close();
    _callbackServer = null;

    // Web (GitHub Pages / browser): invoke Firebase JS Auth popup directly in-page
    // (with automatic redirect fallback on popup-blocked mobile browsers).
    if (kIsWeb || WebBridge.webSignInOverrideForTesting != null) {
      _authPending = true;
      lastSyncStatus = 'Opening Google Sign-In...';
      notifyListeners();
      final res = await WebBridge.firebaseWebSignIn(
        apiKey: (config['api_key'] ?? '').toString().trim(),
        projectId: (config['project_id'] ?? '').toString().trim(),
        authDomain: normalizeAuthDomain(
          (config['auth_domain'] ?? '').toString(),
          (config['project_id'] ?? '').toString(),
        ),
      );
      if (res != null && res['redirecting'] == true) {
        lastSyncStatus = 'Redirecting to Google Sign-In...';
        notifyListeners();
        return;
      }
      _authPending = false;
      if (res != null &&
          (res['idToken'] ?? '').toString().isNotEmpty &&
          (res['localId'] ?? '').toString().isNotEmpty) {
        _applyAuthResponse(res);
        await syncNow();
        return;
      }
      final errCode = (res?['code'] ?? '').toString();
      final errMsg = (res?['error'] ?? '').toString().trim();
      if (errCode.contains('popup-closed-by-user') ||
          errCode.contains('cancelled-popup-request')) {
        lastSyncStatus = 'Google Sign-In cancelled (Browser save active)';
      } else if (errCode.contains('unauthorized-domain')) {
        lastSyncStatus =
            'Add this site domain under Firebase Console -> Authentication -> Authorized domains.';
      } else if (errMsg.isNotEmpty) {
        lastSyncStatus = 'Google Sign-In failed: $errMsg';
      } else {
        lastSyncStatus = 'Google Sign-In did not complete (Browser save active).';
      }
      notifyListeners();
      return;
    }

    if (!kIsWeb) {
      _pendingState =
          '${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(999999)}';
      final server = await LoopbackAuthServer.start(
        buildLoginHtml: () => buildLocalFirebaseLoginHtml(
          (config['api_key'] ?? '').toString(),
          (config['project_id'] ?? '').toString(),
          (config['auth_domain'] ?? '').toString(),
          _pendingState,
        ),
        onCompletePost: (bodyStr) async {
          try {
            final d = jsonDecode(bodyStr) as Map<String, dynamic>;
            if (d['state'] == _pendingState &&
                (d['idToken'] ?? '').toString().isNotEmpty &&
                (d['localId'] ?? '').toString().isNotEmpty) {
              _authPending = false;
              _pendingState = '';
              _applyAuthResponse(d);
              _callbackServer = null;
              unawaited(syncNow());
              return true;
            }
          } catch (_) {}
          return false;
        },
      );
      if (server != null) {
        _callbackServer = server;
        _authPending = true;
        lastSyncStatus =
            'Finish Google Sign-In in your browser (click Continue with Google)...';
        notifyListeners();
        final uri = Uri.parse('http://localhost:${server.port}/login');
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    // Fallback Firebase REST createAuthUri
    final authDom = normalizeAuthDomain(
      (config['auth_domain'] ?? '').toString(),
      (config['project_id'] ?? '').toString(),
    );
    final apiKey = (config['api_key'] ?? '').toString().trim();
    final url = Uri.parse(
        '$firebaseAuthBase/accounts:createAuthUri?key=${Uri.encodeQueryComponent(apiKey)}');
    try {
      final resp = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(buildCreateAuthUriPayload('https://$authDom/__/auth/handler')),
      );
      final parsed = jsonDecode(resp.body);
      if (resp.statusCode == 200 && parsed is Map && parsed['authUri'] != null) {
        _pendingSessionId = (parsed['sessionId'] ?? '').toString();
        _authPending = true;
        lastSyncStatus =
            'Complete Google Sign-In in your browser, then paste the redirected URL below.';
        notifyListeners();
        await launchUrl(Uri.parse(parsed['authUri'].toString()),
            mode: LaunchMode.externalApplication);
      } else {
        lastSyncStatus =
            'Could not start Firebase Google Sign-In (HTTP ${resp.statusCode}).';
        notifyListeners();
      }
    } catch (e) {
      lastSyncStatus = 'Offline — could not reach Firebase ($e).';
      notifyListeners();
    }
  }

  Future<void> completeGoogleSignInFromUri(String callbackUri) async {
    if (!isConfigured || callbackUri.trim().isEmpty || _pendingSessionId.isEmpty) {
      return;
    }
    final apiKey = (config['api_key'] ?? '').toString().trim();
    final url = Uri.parse(
        '$firebaseAuthBase/accounts:signInWithIdp?key=${Uri.encodeQueryComponent(apiKey)}');
    final sessionId = _pendingSessionId;
    _authPending = false;
    _pendingSessionId = '';
    try {
      final resp = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(buildSignInWithIdpPayload(callbackUri, sessionId)),
      );
      final parsed = jsonDecode(resp.body);
      if (resp.statusCode == 200 && parsed is Map<String, dynamic> && parsed['idToken'] != null) {
        _applyAuthResponse(parsed);
        await syncNow();
      } else {
        lastSyncStatus = 'Firebase Sign-In failed (HTTP ${resp.statusCode}).';
        notifyListeners();
      }
    } catch (e) {
      lastSyncStatus = 'Sign-In failed: $e';
      notifyListeners();
    }
  }

  void _applyAuthResponse(Map<String, dynamic> parsed) {
    _idToken = (parsed['idToken'] ?? '').toString();
    _refreshToken = (parsed['refreshToken'] ?? _refreshToken).toString();
    userUid = (parsed['localId'] ?? userUid).toString();
    userEmail = (parsed['email'] ?? '').toString();
    userName = (parsed['displayName'] ?? '').toString();
    final expiresIn =
        int.tryParse((parsed['expiresIn'] ?? '3500').toString()) ?? 3500;
    _tokenExpiryUnix =
        (DateTime.now().millisecondsSinceEpoch ~/ 1000) + expiresIn - 60;
    isSignedIn = userUid.isNotEmpty && _idToken.isNotEmpty;
    _saveCachedAuth();
    final who = userEmail.isNotEmpty ? userEmail : userUid;
    lastSyncStatus = 'Signed in with Google via Firebase ($who)';
    notifyListeners();
  }

  Future<bool> _ensureFreshToken({bool forceRefresh = false}) async {
    if (!isConfigured || !isSignedIn) return false;
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (!forceRefresh && _idToken.isNotEmpty && nowSec < _tokenExpiryUnix) {
      return true;
    }
    if (_refreshToken.isEmpty) return !forceRefresh && _idToken.isNotEmpty;
    final apiKey = (config['api_key'] ?? '').toString().trim();
    try {
      final resp = await http.post(
        Uri.parse('$firebaseTokenUrl?key=${Uri.encodeQueryComponent(apiKey)}'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body:
            'grant_type=refresh_token&refresh_token=${Uri.encodeQueryComponent(_refreshToken)}',
      );
      final parsed = jsonDecode(resp.body);
      if (resp.statusCode == 200 && parsed is Map && parsed['id_token'] != null) {
        _idToken = parsed['id_token'].toString();
        _refreshToken = (parsed['refresh_token'] ?? _refreshToken).toString();
        final exp = int.tryParse((parsed['expires_in'] ?? '3500').toString()) ?? 3500;
        _tokenExpiryUnix = nowSec + exp - 60;
        _saveCachedAuth();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<bool> syncNow() async {
    if (_syncInProgress) return false;
    if (!isConfigured || !isSignedIn) {
      lastSyncStatus = 'Offline only — local save is up to date.';
      notifyListeners();
      return false;
    }
    _syncInProgress = true;
    lastSyncStatus = 'Syncing with Google via Firebase...';
    notifyListeners();

    final okTok = await _ensureFreshToken();
    if (!okTok) {
      _syncInProgress = false;
      lastSyncStatus =
          'Could not refresh Firebase session — please sign in with Google again.';
      notifyListeners();
      return false;
    }

    final projectId = (config['project_id'] ?? '').toString().trim();
    final docUrl = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents/users/$userUid/mulingo/save_v1');
    final headers = {
      'Authorization': 'Bearer $_idToken',
      'Content-Type': 'application/json',
    };

    try {
      var remoteData = <String, dynamic>{};
      final getResp = await http.get(docUrl, headers: headers);
      if (getResp.statusCode == 200) {
        final parsed = jsonDecode(getResp.body);
        if (parsed is Map<String, dynamic>) {
          remoteData = parseFirestoreDocument(parsed);
        }
      }
      final merged = mergeSaveData(AppState.instance.data, remoteData);
      AppState.instance.data = merged;
      AppState.instance.migrateProfiles();
      AppState.instance.saveState();

      final docBody = buildFirestoreDocument(AppState.instance.data);
      final putResp =
          await http.patch(docUrl, headers: headers, body: jsonEncode(docBody));
      _syncInProgress = false;
      if (putResp.statusCode == 200) {
        final who = userEmail.isNotEmpty ? userEmail : userUid;
        final now = DateTime.now();
        final hhmm =
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
        lastSyncStatus = 'Synced with Google via Firebase ($who · $hhmm)';
        notifyListeners();
        return true;
      }
      lastSyncStatus = 'Offline — saved locally (Cloud HTTP ${putResp.statusCode})';
    } catch (_) {
      _syncInProgress = false;
      lastSyncStatus = 'Offline — saved locally.';
    }
    notifyListeners();
    return false;
  }

  static Map<String, dynamic> buildFirestoreDocument(
      Map<String, dynamic> saveData) {
    final instIds = <String>[...MusicTheory.getInstrumentOrder()];
    final summaries = <String, Map<String, int>>{};

    for (final rawP in (saveData['profiles'] as List? ?? const [])) {
      if (rawP is! Map) continue;
      final activeInst = (rawP['instrument'] ?? '').toString().trim();
      if (activeInst.isNotEmpty && !instIds.contains(activeInst)) {
        instIds.add(activeInst);
      }
      if (rawP['instrument_progress'] is Map) {
        for (final e in (rawP['instrument_progress'] as Map).entries) {
          final iid = e.key.toString().trim();
          if (iid.isEmpty || e.value is! Map) continue;
          if (!instIds.contains(iid)) instIds.add(iid);
          final entry = e.value as Map;
          final agg = summaries.putIfAbsent(
              iid, () => {'xp': 0, 'sessions': 0, 'lessons': 0});
          agg['xp'] = agg['xp']! + math.max(0, (entry['xp'] as num?)?.toInt() ?? 0);
          agg['sessions'] = agg['sessions']! +
              math.max(0, (entry['sessions'] as num?)?.toInt() ?? 0);
          if (entry['completed_lessons'] is Map) {
            agg['lessons'] =
                agg['lessons']! + (entry['completed_lessons'] as Map).length;
          }
        }
      }
    }

    return {
      'fields': {
        'schema_version': {'integerValue': '${AppState.saveVersion}'},
        'updated_at': {
          'integerValue': '${DateTime.now().millisecondsSinceEpoch ~/ 1000}'
        },
        'registered_instruments': {
          'arrayValue': {
            'values': [
              for (final iid in instIds) {'stringValue': iid}
            ]
          }
        },
        'instrument_summaries': {
          'mapValue': {
            'fields': {
              for (final e in summaries.entries)
                e.key: {
                  'mapValue': {
                    'fields': {
                      'xp': {'integerValue': '${e.value['xp']}'},
                      'sessions': {'integerValue': '${e.value['sessions']}'},
                      'lessons': {'integerValue': '${e.value['lessons']}'},
                    }
                  }
                }
            }
          }
        },
        'payload_json': {'stringValue': jsonEncode(saveData)},
      }
    };
  }

  static Map<String, dynamic> parseFirestoreDocument(Map<String, dynamic> doc) {
    final fields = doc['fields'];
    if (fields is! Map) return {};
    final payloadField = fields['payload_json'];
    if (payloadField is! Map) return {};
    final str = (payloadField['stringValue'] ?? '').toString();
    if (str.isEmpty) return {};
    try {
      final decoded = jsonDecode(str);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {};
  }

  /// Pure deterministic conflict-free merge of two AppState save dictionaries.
  static Map<String, dynamic> mergeSaveData(
    Map<String, dynamic> localData,
    Map<String, dynamic> remoteData,
  ) {
    if (remoteData.isEmpty) return deepCopyMap(localData);
    if (localData.isEmpty) return deepCopyMap(remoteData);

    final byId = <String, Map<String, dynamic>>{};
    for (final rawP in (remoteData['profiles'] as List? ?? const [])) {
      if (rawP is Map) {
        final pid = (rawP['id'] ?? '').toString();
        byId[pid] = deepCopyMap(rawP);
      }
    }
    for (final rawLp in (localData['profiles'] as List? ?? const [])) {
      if (rawLp is! Map) continue;
      final lp = Map<String, dynamic>.from(rawLp);
      final pid = (lp['id'] ?? '').toString();
      if (!byId.containsKey(pid)) {
        byId[pid] = deepCopyMap(lp);
      } else {
        byId[pid] = _mergeProfile(lp, byId[pid]!);
      }
    }

    final mergedProfiles = byId.values.toList();
    var activeId = (localData['active_profile_id'] ?? '').toString();
    if (!byId.containsKey(activeId) && mergedProfiles.isNotEmpty) {
      activeId = (mergedProfiles.first['id'] ?? '').toString();
    }
    return {
      'version': AppState.saveVersion,
      'active_profile_id': activeId,
      'profiles': mergedProfiles,
    };
  }

  static Map<String, dynamic> _mergeProfile(
      Map<String, dynamic> a, Map<String, dynamic> b) {
    final out = deepCopyMap(a);
    out['xp'] = math.max(
        (a['xp'] as num?)?.toInt() ?? 0, (b['xp'] as num?)?.toInt() ?? 0);
    out['gems'] = math.max(
        (a['gems'] as num?)?.toInt() ?? 0, (b['gems'] as num?)?.toInt() ?? 0);
    out['streak'] = math.max((a['streak'] as num?)?.toInt() ?? 0,
        (b['streak'] as num?)?.toInt() ?? 0);
    out['best_streak'] = math.max((a['best_streak'] as num?)?.toInt() ?? 0,
        (b['best_streak'] as num?)?.toInt() ?? 0);

    final aDate = (a['last_active_date'] ?? '').toString();
    final bDate = (b['last_active_date'] ?? '').toString();
    if (bDate.compareTo(aDate) > 0) out['last_active_date'] = bDate;

    for (final arrKey in ['badges', 'daily_pitch_dates', 'instruments_played']) {
      final merged = <String>[];
      for (final item in (a[arrKey] as List? ?? const [])) {
        final s = item.toString();
        if (!merged.contains(s)) merged.add(s);
      }
      for (final item in (b[arrKey] as List? ?? const [])) {
        final s = item.toString();
        if (!merged.contains(s)) merged.add(s);
      }
      out[arrKey] = merged;
    }

    out['completed_lessons'] = _mergeLessonMap(
        a['completed_lessons'], b['completed_lessons']);
    out['note_mastery'] =
        _mergeNoteMastery(a['note_mastery'], b['note_mastery']);

    // Daily XP map
    final dailyXp = <String, int>{};
    for (final src in [a['daily_xp_by_date'], b['daily_xp_by_date']]) {
      if (src is Map) {
        for (final e in src.entries) {
          final k = e.key.toString();
          final v = math.max(0, (e.value as num?)?.toInt() ?? 0);
          dailyXp[k] = math.max(dailyXp[k] ?? 0, v);
        }
      }
    }
    out['daily_xp_by_date'] = dailyXp;
    out['onboarding_completed'] =
        (a['onboarding_completed'] == true) || (b['onboarding_completed'] == true);

    // Enabled instruments preference (newer explicit toggle list wins across devices)
    final aEnTs = (a['enabled_instruments_updated_at'] as num?)?.toInt() ?? 0;
    final bEnTs = (b['enabled_instruments_updated_at'] as num?)?.toInt() ?? 0;
    final aEn = a['enabled_instruments'] is List
        ? [for (final e in a['enabled_instruments'] as List) e.toString()]
        : null;
    final bEn = b['enabled_instruments'] is List
        ? [for (final e in b['enabled_instruments'] as List) e.toString()]
        : null;
    if (bEn != null && bEn.isNotEmpty && (aEn == null || bEnTs > aEnTs)) {
      out['enabled_instruments'] = List<String>.from(bEn);
      out['enabled_instruments_updated_at'] = bEnTs;
    } else if (aEn != null && aEn.isNotEmpty && (bEn == null || aEnTs > bEnTs)) {
      out['enabled_instruments'] = List<String>.from(aEn);
      out['enabled_instruments_updated_at'] = aEnTs;
    } else if (aEn != null && bEn != null) {
      final union = <String>[...aEn];
      for (final item in bEn) {
        if (!union.contains(item)) union.add(item);
      }
      out['enabled_instruments'] = union.isEmpty ? null : union;
      out['enabled_instruments_updated_at'] = math.max(aEnTs, bEnTs);
    }

    // Personal vocal range (merge all 6 fields together by vocal_range_updated_at;
    // when both timestamps are 0, calibrated wins over uncalibrated).
    final aVrTs = (a['vocal_range_updated_at'] as num?)?.toInt() ?? 0;
    final bVrTs = (b['vocal_range_updated_at'] as num?)?.toInt() ?? 0;
    bool isVocalCalibrated(Map<String, dynamic> prof) {
      final lo = (prof['vocal_range_low_midi'] as num?)?.toInt() ?? -1;
      final hi = (prof['vocal_range_high_midi'] as num?)?.toInt() ?? -1;
      return lo >= 36 && hi <= 96 && hi >= lo + 5;
    }

    final aCal = isVocalCalibrated(a);
    final bCal = isVocalCalibrated(b);
    final pickVocalB =
        bVrTs > aVrTs || (aVrTs == 0 && bVrTs == 0 && bCal && !aCal);
    final vrSrc = pickVocalB ? b : a;
    for (final k in const [
      'vocal_range',
      'vocal_range_low_midi',
      'vocal_range_high_midi',
      'vocal_range_home_midi',
      'vocal_range_voice_type',
      'vocal_range_updated_at',
    ]) {
      if (vrSrc.containsKey(k)) {
        out[k] = vrSrc[k];
      } else {
        out.remove(k);
      }
    }

    // Modular per-instrument progress union (preserves unknown/future instruments!)
    final aIp = a['instrument_progress'] is Map
        ? a['instrument_progress'] as Map
        : const {};
    final bIp = b['instrument_progress'] is Map
        ? b['instrument_progress'] as Map
        : const {};
    final allIds = <String>{
      ...aIp.keys.map((e) => e.toString()),
      ...bIp.keys.map((e) => e.toString()),
    };
    final mergedIp = <String, dynamic>{};
    for (final iid in allIds) {
      final hasA = aIp[iid] is Map;
      final hasB = bIp[iid] is Map;
      if (hasA && hasB) {
        mergedIp[iid] = _mergeInstrumentProgress(
          Map<String, dynamic>.from(aIp[iid] as Map),
          Map<String, dynamic>.from(bIp[iid] as Map),
          aDate,
          bDate,
        );
      } else if (hasA) {
        mergedIp[iid] = deepCopyMap(aIp[iid] as Map);
      } else if (hasB) {
        mergedIp[iid] = deepCopyMap(bIp[iid] as Map);
      }
    }
    out['instrument_progress'] = mergedIp;
    return out;
  }

  static Map<String, dynamic> _mergeLessonMap(dynamic rawA, dynamic rawB) {
    final out = <String, dynamic>{};
    for (final src in [rawA, rawB]) {
      if (src is! Map) continue;
      for (final e in src.entries) {
        if (e.value is! Map) continue;
        final lid = e.key.toString();
        final incoming = e.value as Map;
        if (!out.containsKey(lid)) {
          out[lid] = {
            'stars': math.max(0, (incoming['stars'] as num?)?.toInt() ?? 0),
            'best_accuracy': math.max(
                0.0, (incoming['best_accuracy'] as num?)?.toDouble() ?? 0.0),
            'completions':
                math.max(0, (incoming['completions'] as num?)?.toInt() ?? 0),
          };
        } else {
          final cur = out[lid] as Map<String, dynamic>;
          cur['stars'] = math.max(
              cur['stars'] as int, (incoming['stars'] as num?)?.toInt() ?? 0);
          cur['best_accuracy'] = math.max(cur['best_accuracy'] as double,
              (incoming['best_accuracy'] as num?)?.toDouble() ?? 0.0);
          cur['completions'] = math.max(cur['completions'] as int,
              (incoming['completions'] as num?)?.toInt() ?? 0);
        }
      }
    }
    return out;
  }

  static Map<String, dynamic> _mergeNoteMastery(dynamic rawA, dynamic rawB) {
    final out = <String, dynamic>{};
    for (final src in [rawA, rawB]) {
      if (src is! Map) continue;
      for (final e in src.entries) {
        if (e.value is! Map) continue;
        final k = e.key.toString();
        final v = e.value as Map;
        final h = math.max(0, (v['hits'] as num?)?.toInt() ?? 0);
        final m = math.max(0, (v['misses'] as num?)?.toInt() ?? 0);
        if (!out.containsKey(k)) {
          out[k] = {'hits': h, 'misses': m};
        } else {
          final cur = out[k] as Map<String, dynamic>;
          cur['hits'] = math.max(cur['hits'] as int, h);
          cur['misses'] = math.max(cur['misses'] as int, m);
        }
      }
    }
    return out;
  }

  static Map<String, dynamic> _mergeInstrumentProgress(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
    String aProfileDate,
    String bProfileDate,
  ) {
    final aLpd = (a['last_played_date'] ?? '').toString();
    final bLpd = (b['last_played_date'] ?? '').toString();
    final bNewer =
        bLpd != aLpd ? bLpd.compareTo(aLpd) > 0 : bProfileDate.compareTo(aProfileDate) > 0;
    final out = deepCopyMap(a);
    out['xp'] = math.max(
        (a['xp'] as num?)?.toInt() ?? 0, (b['xp'] as num?)?.toInt() ?? 0);
    out['sessions'] = math.max((a['sessions'] as num?)?.toInt() ?? 0,
        (b['sessions'] as num?)?.toInt() ?? 0);
    out['last_played_date'] = bLpd.compareTo(aLpd) > 0 ? bLpd : aLpd;
    out['completed_lessons'] =
        _mergeLessonMap(a['completed_lessons'], b['completed_lessons']);
    out['note_mastery'] =
        _mergeNoteMastery(a['note_mastery'], b['note_mastery']);

    // Merge SM-2 skill_memory
    final sm = <String, dynamic>{};
    if (a['skill_memory'] is Map) {
      for (final e in (a['skill_memory'] as Map).entries) {
        if (e.value is Map) sm[e.key.toString()] = deepCopyMap(e.value as Map);
      }
    }
    if (b['skill_memory'] is Map) {
      for (final e in (b['skill_memory'] as Map).entries) {
        if (e.value is! Map) continue;
        final ck = e.key.toString();
        final bce = Map<String, dynamic>.from(e.value as Map);
        if (!sm.containsKey(ck)) {
          sm[ck] = deepCopyMap(bce);
        } else {
          final ace = sm[ck] as Map<String, dynamic>;
          final aTs = (ace['last_ts'] as num?)?.toInt() ?? 0;
          final bTs = (bce['last_ts'] as num?)?.toInt() ?? 0;
          final base = deepCopyMap(bTs >= aTs ? bce : ace);
          base['hits'] = math.max((ace['hits'] as num?)?.toInt() ?? 0,
              (bce['hits'] as num?)?.toInt() ?? 0);
          base['misses'] = math.max((ace['misses'] as num?)?.toInt() ?? 0,
              (bce['misses'] as num?)?.toInt() ?? 0);
          sm[ck] = base;
        }
      }
    }
    out['skill_memory'] = sm;

    // Merge custom_settings
    final cs = a['custom_settings'] is Map
        ? deepCopyMap(a['custom_settings'] as Map)
        : <String, dynamic>{};
    if (b['custom_settings'] is Map) {
      for (final e in (b['custom_settings'] as Map).entries) {
        final k = e.key.toString();
        if (!cs.containsKey(k) || bNewer) cs[k] = e.value;
      }
    }
    out['custom_settings'] = cs;
    return out;
  }
}

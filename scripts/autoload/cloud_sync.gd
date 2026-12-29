extends Node

# Offline-first 100% Pure Firebase Google Sign-In + Cloud Firestore Sync autoload.
# - Always works 100% offline with local user://mulingo_save.json.
# - Google Sign-In ONLY (no email/password, no anonymous accounts).
# - Talks ONLY to Firebase Auth REST API (`accounts:createAuthUri` -> `accounts:signInWithIdp`
#   -> `securetoken.googleapis.com/v1/token`) & Cloud Firestore over pure Godot HTTPRequest:
#   ZERO native C++ plugins and ZERO manual Google Cloud Console OAuth client setup!
# - Uses ONLY Firebase `api_key` + `project_id` (with per-platform `.env` overrides).

signal auth_changed(status: Dictionary)
signal sync_finished(ok: bool, message: String)

const CONFIG_RES_PATH := "res://.env"
const CONFIG_USER_PATH := "user://.env"
const LEGACY_CONFIG_RES_PATH := "res://secrets.json"
const AUTH_CACHE_PATH := "user://mulingo_auth.json"
const FIREBASE_AUTH_BASE := "https://identitytoolkit.googleapis.com/v1"
const FIREBASE_TOKEN_URL := "https://securetoken.googleapis.com/v1/token"

var config: Dictionary = {}
var active_platform: String = ""
var is_configured: bool = false
var is_signed_in: bool = false
var user_uid: String = ""
var user_email: String = ""
var user_name: String = ""
var _id_token: String = ""
var _refresh_token: String = ""
var _token_expiry_unix: int = 0
var last_sync_status: String = "Offline (Local Save)"

# Pure Firebase Google Sign-In state:
# - On Android: Native AndroidX Credential Manager plugin (`MulingoAndroidAuth`) -> zero browser/callback!
# - On Desktop: Local loopback Firebase Auth JS bridge.
var _android_auth: Object = null
var _callback_server: TCPServer
var _callback_port: int = 0
var _pending_state: String = ""
var _pending_session_id: String = ""
var _pending_continue_uri: String = ""
var _auth_pending: bool = false
var _sync_in_progress: bool = false
var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_init_android_auth_plugin()
	load_config()
	_load_cached_auth()


func _init_android_auth_plugin() -> void:
	if not Engine.has_singleton("MulingoAndroidAuth"):
		return
	_android_auth = Engine.get_singleton("MulingoAndroidAuth")
	if _android_auth == null:
		return
	if _android_auth.has_signal("google_id_token_received") and not _android_auth.is_connected("google_id_token_received", _on_android_google_id_token):
		_android_auth.connect("google_id_token_received", _on_android_google_id_token)
	if _android_auth.has_signal("auth_failed") and not _android_auth.is_connected("auth_failed", _on_android_auth_failed):
		_android_auth.connect("auth_failed", _on_android_auth_failed)


func has_native_android_auth() -> bool:
	return _android_auth != null


func _on_android_google_id_token(id_token: String, email: String, display_name: String) -> void:
	_auth_pending = false
	if not email.is_empty():
		user_email = email
	if not display_name.is_empty():
		user_name = display_name
	last_sync_status = "Completing Google Sign-In with Firebase..."
	auth_changed.emit(get_status())
	call_deferred("sign_in_with_google_id_token", id_token)


func _on_android_auth_failed(code: String, message: String) -> void:
	_auth_pending = false
	if code == "CANCELLED":
		last_sync_status = "Google Sign-In cancelled (Local offline save active)"
	else:
		last_sync_status = message if not message.is_empty() else ("Native Android Google Sign-In failed (%s)." % code)
	sync_finished.emit(false, last_sync_status)
	auth_changed.emit(get_status())


func load_config(platform_override: String = "") -> void:
	config = LocalSecrets.get_firebase_config(true, platform_override)
	active_platform = str(config.get("platform", LocalSecrets.detect_platform_key()))
	is_configured = (
		not str(config.get("api_key", "")).strip_edges().is_empty()
		and not str(config.get("project_id", "")).strip_edges().is_empty()
	)
	if not is_configured:
		last_sync_status = "Offline Only (Run `make initenv` and add Firebase keys for %s in .env)" % active_platform
	elif not is_signed_in:
		last_sync_status = "Firebase Ready (%s) — sign in with Google to sync across devices." % active_platform


func get_status() -> Dictionary:
	return {
		"configured": is_configured,
		"platform": active_platform,
		"app_id": str(config.get("app_id", "")),
		"native_android_auth": has_native_android_auth(),
		"signed_in": is_signed_in,
		"auth_pending": _auth_pending,
		"syncing": _sync_in_progress,
		"needs_manual_uri": not _pending_session_id.is_empty(),
		"uid": user_uid,
		"email": user_email,
		"name": user_name,
		"message": last_sync_status,
	}


func _load_cached_auth() -> void:
	if not FileAccess.file_exists(AUTH_CACHE_PATH):
		return
	var f := FileAccess.open(AUTH_CACHE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY and not str((parsed as Dictionary).get("refresh_token", "")).is_empty():
		var d: Dictionary = parsed as Dictionary
		user_uid = str(d.get("uid", ""))
		user_email = str(d.get("email", ""))
		user_name = str(d.get("name", ""))
		_refresh_token = str(d.get("refresh_token", ""))
		is_signed_in = not user_uid.is_empty()
		if is_signed_in:
			var who := user_email if not user_email.is_empty() else user_uid
			last_sync_status = "Signed in with Google via Firebase as %s (Ready to sync)" % who
			auth_changed.emit(get_status())


func _save_cached_auth() -> void:
	var f := FileAccess.open(AUTH_CACHE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"uid": user_uid,
		"email": user_email,
		"name": user_name,
		"refresh_token": _refresh_token,
	}, "\t"))
	f.close()


func cancel_pending_sign_in() -> void:
	if _callback_server != null:
		_callback_server.stop()
		_callback_server = null
	_callback_port = 0
	_pending_state = ""
	_pending_session_id = ""
	_pending_continue_uri = ""
	_auth_pending = false
	if not is_signed_in:
		last_sync_status = "Google Sign-In cancelled (Local offline save active)"
		auth_changed.emit(get_status())


func sign_out() -> void:
	cancel_pending_sign_in()
	if _android_auth != null and _android_auth.has_method("sign_out"):
		_android_auth.call("sign_out")
	_sync_in_progress = false
	is_signed_in = false
	user_uid = ""
	user_email = ""
	user_name = ""
	_id_token = ""
	_refresh_token = ""
	_token_expiry_unix = 0
	last_sync_status = "Signed out (Local offline save active)"
	if FileAccess.file_exists(AUTH_CACHE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTH_CACHE_PATH))
	auth_changed.emit(get_status())


# Pure Firebase Auth REST payload builders for Google Sign-In ONLY (zero Google Cloud OAuth clients!)
static func build_create_auth_uri_payload(continue_uri: String) -> Dictionary:
	return {
		"providerId": "google.com",
		"continueUri": continue_uri.strip_edges(),
		"authFlowType": "CODE_FLOW",
		"customParameter": {
			"prompt": "select_account",
		},
	}


static func build_sign_in_with_idp_payload(request_uri: String, session_id: String) -> Dictionary:
	return {
		"requestUri": request_uri.strip_edges(),
		"sessionId": session_id.strip_edges(),
		"returnIdpCredential": true,
		"returnSecureToken": true,
	}


static func build_google_id_token_payload(google_id_token: String) -> Dictionary:
	return {
		"postBody": "id_token=%s&providerId=google.com" % google_id_token.strip_edges().uri_encode(),
		"requestUri": "http://localhost",
		"returnIdpCredential": true,
		"returnSecureToken": true,
	}


static func format_firebase_auth_error(raw_code: String) -> String:
	var code := raw_code.strip_edges().to_upper()
	if code.contains(":"):
		code = code.split(":")[0].strip_edges()
	match code:
		"CONFIGURATION_NOT_FOUND":
			return "Firebase Authentication isn't initialized for this project yet. Open Firebase Console → Build → Authentication, click 'Get started', enable Google Sign-In, and ensure FIREBASE_API_KEY in .env is your project's Web API Key."
		"OPERATION_NOT_ALLOWED", "WEB_CLIENT_IS_DISABLED", "INVALID_PROVIDER_ID":
			return "Enable Google Sign-In in Firebase Console → Authentication → Sign-in method → Google."
		"UNAUTHORIZED_DOMAIN", "INVALID_CONTINUE_URI":
			return "Ensure 'localhost' is listed under Firebase Console → Authentication → Settings → Authorized domains."
		"INVALID_IDP_RESPONSE", "MISSING_OR_INVALID_NONCE", "SESSION_EXPIRED":
			return "Google Sign-In session expired or was cancelled — tap Sign in with Google to try again."
		"USER_DISABLED":
			return "This Google / Firebase account has been disabled."
		"TOO_MANY_ATTEMPTS_TRY_LATER":
			return "Too many attempts — please wait a moment and try again."
		"TOKEN_EXPIRED":
			return "Session expired — please sign in with Google again."
		_:
			return "Firebase Auth error (%s)." % (code if not code.is_empty() else "UNKNOWN")


func _extract_firebase_error_code(parsed: Variant) -> String:
	if typeof(parsed) == TYPE_DICTIONARY:
		var err_obj: Variant = (parsed as Dictionary).get("error", {})
		if typeof(err_obj) == TYPE_DICTIONARY:
			return str((err_obj as Dictionary).get("message", ""))
	return ""


func _apply_auth_response(parsed: Dictionary) -> void:
	_id_token = str(parsed.get("idToken", ""))
	_refresh_token = str(parsed.get("refreshToken", _refresh_token))
	user_uid = str(parsed.get("localId", user_uid))
	user_email = str(parsed.get("email", ""))
	user_name = str(parsed.get("displayName", ""))
	_token_expiry_unix = int(Time.get_unix_time_from_system()) + int(parsed.get("expiresIn", 3500)) - 60
	is_signed_in = not user_uid.is_empty() and not _id_token.is_empty()
	_save_cached_auth()


static func normalize_auth_domain(raw_domain: String, project_id: String) -> String:
	var d := raw_domain.strip_edges()
	if d.begins_with("https://"):
		d = d.substr(8)
	elif d.begins_with("http://"):
		d = d.substr(7)
	var slash := d.find("/")
	if slash >= 0:
		d = d.substr(0, slash)
	d = d.strip_edges()
	if d.is_empty():
		var pid := project_id.strip_edges()
		if not pid.is_empty():
			return "%s.firebaseapp.com" % pid
	return d


static func _generate_state_nonce() -> String:
	var crypto := Crypto.new()
	var bytes := crypto.generate_random_bytes(16)
	if not bytes.is_empty():
		return bytes.hex_encode()
	return "%d_%d" % [Time.get_unix_time_from_system(), randi()]


# Builds the local loopback HTML page that runs Firebase's own Web Auth SDK
# (`signInWithPopup` + automatic `signInWithRedirect` fallback) using Firebase's
# auto-registered `https://<authDomain>/__/auth/handler` redirect URI — so local
# Google Sign-In works on any `http://localhost:<port>` with ZERO `redirect_uri_mismatch`
# and ZERO Google Cloud Console OAuth client setup!
static func build_local_firebase_login_html(
	api_key: String,
	project_id: String,
	auth_domain: String,
	state_nonce: String
) -> String:
	var cfg_json := JSON.stringify({
		"apiKey": api_key.strip_edges(),
		"authDomain": normalize_auth_domain(auth_domain, project_id),
		"projectId": project_id.strip_edges(),
		"state": state_nonce.strip_edges(),
	}).replace("<", "\\u003c")

	return """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>Mulingo — Sign in with Google</title>
<style>
  body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#F7F1E3;color:#3A2D28;font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;padding:24px;box-sizing:border-box}
  .card{max-width:420px;width:100%;background:#FFFDF7;border:2px solid #DDD0B8;border-radius:20px;padding:30px 26px;text-align:center;box-shadow:0 12px 30px rgba(58,45,40,.08)}
  h1{margin:0 0 8px;font-size:24px;color:#C84B4B}
  p{margin:0 0 20px;font-size:15px;line-height:1.5;color:#7B6B60}
  button{width:100%;padding:14px 18px;border-radius:14px;border:none;background:#4E89AE;color:#FFFDF7;font-size:16px;font-weight:700;cursor:pointer;box-shadow:0 4px 0 #356585}
  button:hover{filter:brightness(1.04)}
  button:disabled{opacity:.65;cursor:wait}
  .status{margin-top:16px;font-size:14px;line-height:1.45;color:#3A2D28;min-height:22px}
  .ok{color:#3F6F4A;font-weight:700}
  .err{color:#9A3232;font-weight:600}
</style>
<script src="https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js"></script>
<script src="https://www.gstatic.com/firebasejs/10.14.1/firebase-auth-compat.js"></script>
</head>
<body>
<div class="card">
  <h1>Mulingo Family Sync</h1>
  <p>Sign in with your Google account via Firebase to sync your musical progress across devices.</p>
  <button id="goBtn" type="button">Continue with Google</button>
  <div id="status" class="status">Ready to sign in.</div>
</div>
<script>
(function(){
  var cfg = __MULINGO_FIREBASE_CFG__;
  var btn = document.getElementById("goBtn");
  var st = document.getElementById("status");
  function setStatus(msg, cls){ st.textContent = msg; st.className = "status" + (cls ? " " + cls : ""); }
  if (typeof firebase === "undefined") {
    setStatus("Could not load Firebase Auth SDK. Check your internet connection.", "err");
    btn.disabled = true;
    return;
  }
  firebase.initializeApp({ apiKey: cfg.apiKey, authDomain: cfg.authDomain, projectId: cfg.projectId });
  var auth = firebase.auth();
  var provider = new firebase.auth.GoogleAuthProvider();
  provider.setCustomParameters({ prompt: "select_account" });

  function startAutoClose(who){
    btn.style.display = "none";
    var secs = 5;
    function tick(){
      if (secs <= 0) {
        setStatus("Signed in as " + who + "! Closing this tab...", "ok");
        try { window.open("", "_self"); } catch (_) {}
        try { window.close(); } catch (_) {}
        setTimeout(function(){
          setStatus("Signed in as " + who + "! You can close this tab and return to Mulingo.", "ok");
        }, 450);
        return;
      }
      setStatus("Signed in as " + who + "! Returning to Mulingo — closing in " + secs + "s...", "ok");
      secs -= 1;
      setTimeout(tick, 1000);
    }
    tick();
  }

  async function sendToMulingo(user){
    setStatus("Finishing sign-in with Mulingo...", "");
    var idToken = await user.getIdToken();
    var res = await fetch("/complete", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        state: cfg.state,
        idToken: idToken,
        refreshToken: user.refreshToken || "",
        localId: user.uid || "",
        email: user.email || "",
        displayName: user.displayName || ""
      })
    });
    if (!res.ok) throw new Error("Mulingo rejected the callback (HTTP " + res.status + ").");
    startAutoClose(user.email || user.displayName || "Google Account");
  }

  function formatErr(e){
    var code = (e && e.code) ? String(e.code) : "";
    if (code === "auth/configuration-not-found") return "Firebase Auth is not initialized yet — click 'Get started' under Build -> Authentication and enable Google Sign-In.";
    if (code === "auth/operation-not-allowed") return "Enable Google Sign-In under Firebase Console -> Authentication -> Sign-in method -> Google.";
    if (code === "auth/unauthorized-domain") return "Add 'localhost' under Firebase Console -> Authentication -> Settings -> Authorized domains.";
    if (code === "auth/popup-closed-by-user") return "Sign-in window closed — click Continue with Google to try again.";
    return (e && e.message) ? e.message : "Google Sign-In failed.";
  }

  auth.getRedirectResult().then(function(res){
    if (res && res.user) {
      btn.disabled = true;
      return sendToMulingo(res.user);
    }
  }).catch(function(e){
    setStatus(formatErr(e), "err");
    btn.disabled = false;
  });

  btn.addEventListener("click", async function(){
    btn.disabled = true;
    setStatus("Opening Google Sign-In...", "");
    try {
      var res = await auth.signInWithPopup(provider);
      await sendToMulingo(res.user);
    } catch (e) {
      if (e && e.code === "auth/popup-blocked") {
        setStatus("Popup blocked — redirecting to Google Sign-In...", "");
        auth.signInWithRedirect(provider);
        return;
      }
      setStatus(formatErr(e), "err");
      btn.disabled = false;
    }
  });
})();
</script>
</body>
</html>""".replace("__MULINGO_FIREBASE_CFG__", cfg_json)


static func validate_bridge_payload(payload: Variant, expected_state: String) -> Dictionary:
	if typeof(payload) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = payload as Dictionary
	var got_state := str(d.get("state", "")).strip_edges()
	if expected_state.is_empty() or got_state != expected_state:
		return {}
	var id_tok := str(d.get("idToken", "")).strip_edges()
	var uid := str(d.get("localId", "")).strip_edges()
	if id_tok.is_empty() or uid.is_empty():
		return {}
	return {
		"idToken": id_tok,
		"refreshToken": str(d.get("refreshToken", "")).strip_edges(),
		"localId": uid,
		"email": str(d.get("email", "")).strip_edges(),
		"displayName": str(d.get("displayName", "")).strip_edges(),
		"expiresIn": int(d.get("expiresIn", 3500)),
	}


# Starts 100% Pure Firebase Google Sign-In via a local loopback Firebase Auth JS bridge!
# Because Firebase's own Web SDK routes Google OAuth through Firebase's pre-authorized
# `https://<authDomain>/__/auth/handler` URI, local sign-in on any `http://localhost:<port>`
# works with ZERO `redirect_uri_mismatch` and ZERO Google Cloud Console OAuth setup!
func start_google_sign_in() -> void:
	if not is_configured:
		last_sync_status = "Configure FIREBASE_API_KEY & FIREBASE_PROJECT_ID in .env first (run `make initenv`, see docs/FIREBASE_SETUP.md)."
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())
		return

	if _callback_server != null:
		_callback_server.stop()
		_callback_server = null

	# Native Android Google Sign-In (AndroidX Credential Manager -> zero browser / zero callback!)
	if _android_auth != null and _android_auth.has_method("sign_in"):
		_auth_pending = true
		last_sync_status = "Choose your Google account..."
		auth_changed.emit(get_status())
		var web_client_id: String = str(config.get("google_web_client_id", "")).strip_edges()
		_android_auth.call("sign_in", web_client_id)
		return

	if not OS.has_feature("web"):
		_callback_server = TCPServer.new()
		var err := _callback_server.listen(0, "127.0.0.1")
		if err == OK:
			_callback_port = _callback_server.get_local_port()
			_pending_state = _generate_state_nonce()
			_pending_continue_uri = "http://localhost:%d/login" % _callback_port
			_auth_pending = true
			last_sync_status = "Finish Google Sign-In in your browser (click Continue with Google)..."
			auth_changed.emit(get_status())
			OS.shell_open(_pending_continue_uri)
			return
		_callback_server = null
		_callback_port = 0

	# Fallback when a local loopback server cannot bind (e.g., restricted environments)
	var auth_dom := normalize_auth_domain(str(config.get("auth_domain", "")), str(config.get("project_id", "")))
	var continue_uri := "https://%s/__/auth/handler" % auth_dom
	_pending_continue_uri = continue_uri
	var api_key := str(config.get("api_key", "")).strip_edges()
	var url := "%s/accounts:createAuthUri?key=%s" % [FIREBASE_AUTH_BASE, api_key.uri_encode()]
	last_sync_status = "Starting Google Sign-In via Firebase..."
	auth_changed.emit(get_status())

	_http.request(
		url,
		["Content-Type: application/json"],
		HTTPClient.METHOD_POST,
		JSON.stringify(build_create_auth_uri_payload(continue_uri))
	)
	var resp: Array = await _http.request_completed
	var status: int = int(resp[1])
	var parsed: Variant = JSON.parse_string((resp[3] as PackedByteArray).get_string_from_utf8())
	if status == 200 and typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("authUri"):
		var d: Dictionary = parsed as Dictionary
		var auth_uri := str(d.get("authUri", ""))
		_pending_session_id = str(d.get("sessionId", ""))
		_auth_pending = true
		last_sync_status = "Complete Google Sign-In in your browser, then paste the redirected URL below."
		auth_changed.emit(get_status())
		OS.shell_open(auth_uri)
	else:
		var code := _extract_firebase_error_code(parsed)
		last_sync_status = format_firebase_auth_error(code) if not code.is_empty() else ("Could not start Firebase Google Sign-In (HTTP %d)." % status)
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())


func _process(_delta: float) -> void:
	if not _auth_pending or _callback_server == null:
		return
	while _callback_server != null and _callback_server.is_connection_available():
		var peer := _callback_server.take_connection()
		if peer != null:
			_handle_firebase_callback(peer)


func _read_http_request(peer: StreamPeerTCP) -> Dictionary:
	var buf := PackedByteArray()
	var header_end := -1
	var content_length := 0
	var tries := 0
	while tries < 80:
		peer.poll()
		var avail := peer.get_available_bytes()
		if avail > 0:
			var chunk := peer.get_partial_data(avail)
			if chunk.size() >= 2 and int(chunk[0]) == OK:
				buf.append_array(chunk[1] as PackedByteArray)
		var txt := buf.get_string_from_utf8()
		if header_end < 0:
			var sep := txt.find("\r\n\r\n")
			if sep >= 0:
				header_end = sep + 4
				var hdrs := txt.substr(0, sep)
				for line in hdrs.split("\r\n"):
					if line.to_lower().begins_with("content-length:"):
						content_length = maxi(0, int(line.substr(15).strip_edges()))
		if header_end >= 0:
			var hdr_bytes := txt.substr(0, header_end).to_utf8_buffer().size()
			if buf.size() >= hdr_bytes + content_length:
				break
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED and avail <= 0:
			break
		OS.delay_msec(10)
		tries += 1

	var raw := buf.get_string_from_utf8()
	var method := ""
	var path := ""
	var body := ""
	var sep_idx := raw.find("\r\n\r\n")
	if sep_idx >= 0:
		var head := raw.substr(0, sep_idx)
		body = raw.substr(sep_idx + 4)
		var lines := head.split("\r\n")
		if not lines.is_empty():
			var parts := lines[0].split(" ")
			if parts.size() >= 2:
				method = parts[0].strip_edges().to_upper()
				path = parts[1].strip_edges()
	return {"method": method, "path": path, "body": body}


func _send_http_response(peer: StreamPeerTCP, status_line: String, content_type: String, body_str: String) -> void:
	var body_bytes := body_str.to_utf8_buffer()
	var hdr := "HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % [
		status_line, content_type, body_bytes.size()
	]
	peer.put_data(hdr.to_utf8_buffer())
	if not body_bytes.is_empty():
		peer.put_data(body_bytes)
	peer.disconnect_from_host()


func _handle_firebase_callback(peer: StreamPeerTCP) -> void:
	var req := _read_http_request(peer)
	var method := str(req.get("method", ""))
	var path := str(req.get("path", ""))
	var clean_path := path.split("?")[0]

	if method == "GET" and (clean_path == "/" or clean_path == "/login"):
		var html := build_local_firebase_login_html(
			str(config.get("api_key", "")),
			str(config.get("project_id", "")),
			str(config.get("auth_domain", "")),
			_pending_state
		)
		_send_http_response(peer, "200 OK", "text/html; charset=utf-8", html)
		return

	if method == "GET" and clean_path == "/favicon.ico":
		_send_http_response(peer, "204 No Content", "text/plain", "")
		return

	if method == "OPTIONS":
		_send_http_response(peer, "204 No Content", "text/plain", "")
		return

	if method == "POST" and clean_path == "/complete":
		var parsed: Variant = JSON.parse_string(str(req.get("body", "")))
		var valid := validate_bridge_payload(parsed, _pending_state)
		if valid.is_empty():
			_send_http_response(peer, "400 Bad Request", "application/json", "{\"ok\":false}")
			return
		_send_http_response(peer, "200 OK", "application/json", "{\"ok\":true}")
		_complete_from_bridge(valid)
		return

	_send_http_response(peer, "404 Not Found", "text/plain", "Not Found")


func _complete_from_bridge(valid_payload: Dictionary) -> void:
	_auth_pending = false
	_pending_state = ""
	if _callback_server != null:
		_callback_server.stop()
		_callback_server = null
	_apply_auth_response(valid_payload)
	var who := user_email if not user_email.is_empty() else (user_name if not user_name.is_empty() else user_uid)
	last_sync_status = "Signed in with Google via Firebase (%s)" % who
	auth_changed.emit(get_status())
	await sync_now()


# Completes Firebase Google Sign-In using the redirect URI returned by Firebase/Google
# (called automatically by the local loopback listener, or manually if pasted on mobile/restricted networks).
func complete_google_sign_in_from_uri(callback_uri: String) -> void:
	var clean_uri := callback_uri.strip_edges()
	if not is_configured:
		last_sync_status = "Configure FIREBASE_API_KEY & FIREBASE_PROJECT_ID in .env first."
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())
		return
	if clean_uri.is_empty() or _pending_session_id.is_empty():
		last_sync_status = "Tap Sign in with Google first to start a Firebase sign-in session."
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())
		return

	var api_key := str(config.get("api_key", "")).strip_edges()
	var url := "%s/accounts:signInWithIdp?key=%s" % [FIREBASE_AUTH_BASE, api_key.uri_encode()]
	var session_id := _pending_session_id
	_auth_pending = false
	_pending_session_id = ""
	if _callback_server != null:
		_callback_server.stop()
		_callback_server = null

	last_sync_status = "Completing Google Sign-In with Firebase..."
	auth_changed.emit(get_status())

	_http.request(
		url,
		["Content-Type: application/json"],
		HTTPClient.METHOD_POST,
		JSON.stringify(build_sign_in_with_idp_payload(clean_uri, session_id))
	)
	var resp: Array = await _http.request_completed
	var status: int = int(resp[1])
	var parsed: Variant = JSON.parse_string((resp[3] as PackedByteArray).get_string_from_utf8())
	if status == 200 and typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("idToken"):
		_apply_auth_response(parsed as Dictionary)
		last_sync_status = "Signed in with Google via Firebase (%s)" % user_email
		auth_changed.emit(get_status())
		await sync_now()
	else:
		var code := _extract_firebase_error_code(parsed)
		last_sync_status = format_firebase_auth_error(code) if not code.is_empty() else ("Firebase Google Sign-In failed (HTTP %d)." % status)
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())


# Direct Firebase Auth REST exchange for callers that already hold a Google OIDC ID token
# (used automatically by the native Android Credential Manager plugin!).
func sign_in_with_google_id_token(google_id_token: String) -> void:
	if not is_configured or google_id_token.strip_edges().is_empty():
		return
	var api_key := str(config.get("api_key", "")).strip_edges()
	var url := "%s/accounts:signInWithIdp?key=%s" % [FIREBASE_AUTH_BASE, api_key.uri_encode()]
	var res := await _do_http_request(
		url,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST,
		JSON.stringify(build_google_id_token_payload(google_id_token))
	)
	var status: int = int(res.get("status", 0))
	var parsed: Variant = res.get("parsed", null)
	if status == 200 and typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("idToken"):
		_apply_auth_response(parsed as Dictionary)
		var who := user_email if not user_email.is_empty() else user_uid
		last_sync_status = "Signed in with Google via Firebase (%s)" % who
		auth_changed.emit(get_status())
		await sync_now()
	else:
		var code := _extract_firebase_error_code(parsed)
		last_sync_status = format_firebase_auth_error(code) if not code.is_empty() else ("Firebase Google Sign-In failed (HTTP %d)." % status)
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())


# Executes an isolated HTTPRequest so concurrent or rapid clicks never fail with ERR_BUSY
# or inherit stale sockets from previous requests.
func _do_http_request(
	url: String,
	headers: PackedStringArray,
	method: int,
	body: String = ""
) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	var err := req.request(url, headers, method, body)
	if err != OK:
		req.queue_free()
		return {"result": HTTPRequest.RESULT_CANT_CONNECT, "status": 0, "body": PackedByteArray(), "err": err}
	var resp: Array = await req.request_completed
	req.queue_free()
	return {
		"result": int(resp[0]),
		"status": int(resp[1]),
		"body": resp[3] as PackedByteArray,
		"err": OK,
	}


func _ensure_fresh_token(force_refresh: bool = false) -> bool:
	if not is_configured or not is_signed_in:
		return false
	if not force_refresh and not _id_token.is_empty() and int(Time.get_unix_time_from_system()) < _token_expiry_unix:
		return true
	if _refresh_token.is_empty():
		return not force_refresh and not _id_token.is_empty()
	var api_key := str(config.get("api_key", "")).strip_edges()
	var url := "%s?key=%s" % [FIREBASE_TOKEN_URL, api_key.uri_encode()]
	var body := "grant_type=refresh_token&refresh_token=" + _refresh_token.uri_encode()
	var resp: Dictionary = await _do_http_request(
		url,
		PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]),
		HTTPClient.METHOD_POST,
		body
	)
	var parsed = JSON.parse_string((resp["body"] as PackedByteArray).get_string_from_utf8())
	if int(resp["status"]) == 200 and typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("id_token"):
		var pd: Dictionary = parsed as Dictionary
		_id_token = str(pd["id_token"])
		_refresh_token = str(pd.get("refresh_token", _refresh_token))
		_token_expiry_unix = int(Time.get_unix_time_from_system()) + int(pd.get("expires_in", 3500)) - 60
		_save_cached_auth()
		return true
	return false


# Builds the Firestore REST v1 document body using Mulingo's Modular v2 schema.
# Stores zero hardcoded instrument columns: registered_instruments and instrument_summaries
# expand dynamically for any registered or saved instrument ID alongside lossless payload_json.
static func build_firestore_document(save_data: Dictionary) -> Dictionary:
	var inst_ids: Array[String] = []
	for reg_id in InstrumentRegistry.get_all_ids():
		var clean_reg: String = str(reg_id).strip_edges()
		if not clean_reg.is_empty() and not inst_ids.has(clean_reg):
			inst_ids.append(clean_reg)

	var summaries: Dictionary = {} # inst_id -> { "xp": int, "sessions": int, "lessons": int }
	var profiles_var: Variant = save_data.get("profiles", [])
	if typeof(profiles_var) == TYPE_ARRAY:
		for raw_p in (profiles_var as Array):
			if typeof(raw_p) != TYPE_DICTIONARY:
				continue
			var p: Dictionary = raw_p as Dictionary
			var active_inst: String = str(p.get("instrument", "")).strip_edges()
			if not active_inst.is_empty() and not inst_ids.has(active_inst):
				inst_ids.append(active_inst)

			var played_var: Variant = p.get("instruments_played", [])
			if typeof(played_var) == TYPE_ARRAY:
				for raw_pi in (played_var as Array):
					var pi: String = str(raw_pi).strip_edges()
					if not pi.is_empty() and not inst_ids.has(pi):
						inst_ids.append(pi)

			var ip_var: Variant = p.get("instrument_progress", {})
			var has_ip_data: bool = typeof(ip_var) == TYPE_DICTIONARY and not (ip_var as Dictionary).is_empty()
			if has_ip_data:
				var ip: Dictionary = ip_var as Dictionary
				for raw_iid in ip.keys():
					var iid: String = str(raw_iid).strip_edges()
					if iid.is_empty():
						continue
					if not inst_ids.has(iid):
						inst_ids.append(iid)
					var entry_var: Variant = ip[raw_iid]
					if typeof(entry_var) != TYPE_DICTIONARY:
						continue
					var entry: Dictionary = entry_var as Dictionary
					var agg: Dictionary = summaries.get(iid, {"xp": 0, "sessions": 0, "lessons": 0})
					agg["xp"] = int(agg["xp"]) + maxi(0, int(entry.get("xp", 0)))
					agg["sessions"] = int(agg["sessions"]) + maxi(0, int(entry.get("sessions", 0)))
					var cl_var: Variant = entry.get("completed_lessons", {})
					if typeof(cl_var) == TYPE_DICTIONARY:
						agg["lessons"] = int(agg["lessons"]) + (cl_var as Dictionary).size()
					summaries[iid] = agg
			else:
				# Graceful fallback when summarizing a raw unmigrated v1 save
				var fallback_inst: String = active_inst
				if fallback_inst.is_empty() and typeof(played_var) == TYPE_ARRAY and not (played_var as Array).is_empty():
					fallback_inst = str((played_var as Array)[0]).strip_edges()
				if fallback_inst.is_empty():
					fallback_inst = MusicTheory.INSTRUMENT_PIANO
				var flat_xp: int = maxi(0, int(p.get("xp", 0)))
				var flat_cl_var: Variant = p.get("completed_lessons", {})
				var flat_lessons: int = (flat_cl_var as Dictionary).size() if typeof(flat_cl_var) == TYPE_DICTIONARY else 0
				if typeof(played_var) == TYPE_ARRAY:
					for raw_pi in (played_var as Array):
						var pi: String = str(raw_pi).strip_edges()
						if not pi.is_empty() and not summaries.has(pi):
							summaries[pi] = {"xp": 0, "sessions": 0, "lessons": 0}
				if flat_xp > 0 or flat_lessons > 0:
					if not inst_ids.has(fallback_inst):
						inst_ids.append(fallback_inst)
					var agg: Dictionary = summaries.get(fallback_inst, {"xp": 0, "sessions": 0, "lessons": 0})
					agg["xp"] = int(agg["xp"]) + flat_xp
					agg["lessons"] = int(agg["lessons"]) + flat_lessons
					agg["sessions"] = int(agg["sessions"]) + maxi(flat_lessons, 1 if flat_xp > 0 else 0)
					summaries[fallback_inst] = agg

	var reg_values: Array = []
	for iid in inst_ids:
		reg_values.append({"stringValue": iid})

	var summary_fields: Dictionary = {}
	for raw_iid in summaries.keys():
		var iid: String = str(raw_iid)
		var agg: Dictionary = summaries[raw_iid] as Dictionary
		summary_fields[iid] = {
			"mapValue": {
				"fields": {
					"xp": {"integerValue": str(int(agg.get("xp", 0)))},
					"sessions": {"integerValue": str(int(agg.get("sessions", 0)))},
					"lessons": {"integerValue": str(int(agg.get("lessons", 0)))},
				}
			}
		}

	return {
		"fields": {
			"schema_version": {"integerValue": str(AppState.SAVE_VERSION)},
			"updated_at": {"integerValue": str(int(Time.get_unix_time_from_system()))},
			"registered_instruments": {"arrayValue": {"values": reg_values}},
			"instrument_summaries": {"mapValue": {"fields": summary_fields}},
			"payload_json": {"stringValue": JSON.stringify(save_data)},
		}
	}


# Cleanly extracts the AppState save dictionary from either a v1 or v2 Firestore REST document.
static func parse_firestore_document(doc: Dictionary) -> Dictionary:
	if doc.is_empty() or not doc.has("fields"):
		return {}
	var fields_var: Variant = doc.get("fields", {})
	if typeof(fields_var) != TYPE_DICTIONARY:
		return {}
	var fields: Dictionary = fields_var as Dictionary
	var json_field_var: Variant = fields.get("payload_json", {})
	if typeof(json_field_var) != TYPE_DICTIONARY:
		return {}
	var payload_str: String = str((json_field_var as Dictionary).get("stringValue", ""))
	if payload_str.is_empty():
		return {}
	var json := JSON.new()
	if json.parse(payload_str) == OK and typeof(json.data) == TYPE_DICTIONARY:
		return json.data as Dictionary
	return {}


# Two-way offline-first merge with Firestore document users/{uid}/mulingo/save_v1
func sync_now() -> void:
	if _sync_in_progress:
		return
	if not is_configured or not is_signed_in:
		last_sync_status = "Offline only — local save is up to date."
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())
		return

	_sync_in_progress = true
	last_sync_status = "Syncing with Google via Firebase..."
	auth_changed.emit(get_status())

	var ok_tok := await _ensure_fresh_token(false)
	if not ok_tok:
		_sync_in_progress = false
		last_sync_status = "Could not refresh Firebase session — please sign in with Google again."
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())
		return

	var project_id := str(config.get("project_id", "")).strip_edges()
	var doc_url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/users/%s/mulingo/save_v1" % [project_id, user_uid]
	var headers := PackedStringArray(["Authorization: Bearer " + _id_token, "Content-Type: application/json"])

	# Step 1: Pull remote save if it exists (handles both v1 and v2 Firestore docs)
	var get_resp: Dictionary = await _do_http_request(doc_url, headers, HTTPClient.METHOD_GET)
	var get_status: int = int(get_resp["status"])
	if (get_status == 401 or get_status == 403) and not _refresh_token.is_empty():
		# Force-refresh token once in case the session token expired or rules just propagated
		if await _ensure_fresh_token(true):
			headers = PackedStringArray(["Authorization: Bearer " + _id_token, "Content-Type: application/json"])
			get_resp = await _do_http_request(doc_url, headers, HTTPClient.METHOD_GET)
			get_status = int(get_resp["status"])

	var remote_data: Dictionary = {}
	if get_status == 200:
		var parsed: Variant = JSON.parse_string((get_resp["body"] as PackedByteArray).get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY:
			remote_data = parse_firestore_document(parsed as Dictionary)

	# Step 2: Conflict-free merge (never loses offline progress from any tablet!)
	var merged := merge_save_data(AppState.data, remote_data)
	AppState.data = merged
	AppState._migrate_profiles()
	AppState.save_state()
	AppState.state_changed.emit()

	# Step 3: Push merged v2 modular document back to Firestore (on save_v1 path for zero-loss upgrade)
	var doc_body: Dictionary = build_firestore_document(AppState.data)
	var put_resp: Dictionary = await _do_http_request(doc_url, headers, HTTPClient.METHOD_PATCH, JSON.stringify(doc_body))
	var put_status: int = int(put_resp["status"])
	if (put_status == 401 or put_status == 403) and not _refresh_token.is_empty():
		if await _ensure_fresh_token(true):
			headers = PackedStringArray(["Authorization: Bearer " + _id_token, "Content-Type: application/json"])
			put_resp = await _do_http_request(doc_url, headers, HTTPClient.METHOD_PATCH, JSON.stringify(doc_body))
			put_status = int(put_resp["status"])

	_sync_in_progress = false
	if put_status == 200:
		var who := user_email if not user_email.is_empty() else (user_name if not user_name.is_empty() else user_uid)
		var now_t := Time.get_time_string_from_system().substr(0, 5)
		last_sync_status = "Synced with Google via Firebase (%s · %s)" % [who, now_t]
		sync_finished.emit(true, last_sync_status)
	elif put_status == 403:
		last_sync_status = "Firestore permission denied (HTTP 403) — publish Security Rules in Firebase Console and tap Sync Now."
		sync_finished.emit(false, last_sync_status)
	else:
		last_sync_status = "Offline — saved locally (Cloud HTTP %d)" % put_status
		sync_finished.emit(false, last_sync_status)
	auth_changed.emit(get_status())


# Pure deterministic conflict-free merge of two AppState save dictionaries!
static func merge_save_data(local_data: Dictionary, remote_data: Dictionary) -> Dictionary:
	if remote_data.is_empty():
		return local_data.duplicate(true)
	if local_data.is_empty():
		return remote_data.duplicate(true)

	var by_id: Dictionary = {}
	for p in remote_data.get("profiles", []):
		by_id[str(p.get("id", ""))] = p.duplicate(true)

	for lp in local_data.get("profiles", []):
		var pid := str(lp.get("id", ""))
		if not by_id.has(pid):
			by_id[pid] = lp.duplicate(true)
		else:
			by_id[pid] = _merge_profile(lp, by_id[pid])

	var merged_profiles: Array = []
	for k in by_id.keys():
		merged_profiles.append(by_id[k])

	var active_id := str(local_data.get("active_profile_id", ""))
	if not by_id.has(active_id) and not merged_profiles.is_empty():
		active_id = str(merged_profiles[0]["id"])

	return {
		"version": AppState.SAVE_VERSION,
		"active_profile_id": active_id,
		"profiles": merged_profiles,
	}


static func _merge_profile(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	out["xp"] = maxi(int(a.get("xp", 0)), int(b.get("xp", 0)))
	out["gems"] = maxi(int(a.get("gems", 0)), int(b.get("gems", 0)))
	out["streak"] = maxi(int(a.get("streak", 0)), int(b.get("streak", 0)))
	out["best_streak"] = maxi(int(a.get("best_streak", 0)), int(b.get("best_streak", 0)))
	if str(b.get("last_active_date", "")) > str(a.get("last_active_date", "")):
		out["last_active_date"] = str(b["last_active_date"])

	# Union arrays (badges, daily_pitch_dates, instruments_played)
	for arr_key in ["badges", "daily_pitch_dates", "instruments_played"]:
		var union_arr: Array = []
		for item in a.get(arr_key, []):
			if not union_arr.has(item):
				union_arr.append(item)
		for item in b.get(arr_key, []):
			if not union_arr.has(item):
				union_arr.append(item)
		out[arr_key] = union_arr

	# Merge completed_lessons taking best stars & accuracy
	var lessons: Dictionary = (a.get("completed_lessons", {}) as Dictionary).duplicate(true)
	var b_lessons: Dictionary = b.get("completed_lessons", {})
	for lid in b_lessons.keys():
		var bl: Dictionary = b_lessons[lid]
		if not lessons.has(lid):
			lessons[lid] = bl.duplicate(true)
		else:
			var al: Dictionary = lessons[lid]
			al["stars"] = maxi(int(al.get("stars", 0)), int(bl.get("stars", 0)))
			al["best_accuracy"] = maxf(float(al.get("best_accuracy", 0.0)), float(bl.get("best_accuracy", 0.0)))
			al["completions"] = maxi(int(al.get("completions", 0)), int(bl.get("completions", 0)))
			lessons[lid] = al
	out["completed_lessons"] = lessons

	# Merge daily_xp_by_date taking max XP per date key
	var daily_xp: Dictionary = {}
	var a_daily = a.get("daily_xp_by_date", {})
	if typeof(a_daily) == TYPE_DICTIONARY:
		for dk in (a_daily as Dictionary).keys():
			var dkey := str(dk)
			daily_xp[dkey] = maxi(0, int((a_daily as Dictionary)[dk]))
	var b_daily = b.get("daily_xp_by_date", {})
	if typeof(b_daily) == TYPE_DICTIONARY:
		for dk in (b_daily as Dictionary).keys():
			var dkey := str(dk)
			var b_val := maxi(0, int((b_daily as Dictionary)[dk]))
			daily_xp[dkey] = maxi(int(daily_xp.get(dkey, 0)), b_val)
	out["daily_xp_by_date"] = daily_xp

	# Merge daily_xp_goal preserving non-default / remote preference
	var default_goal: int = AppState.DEFAULT_DAILY_XP_GOAL
	var a_has_goal := a.has("daily_xp_goal") and int(a.get("daily_xp_goal", 0)) > 0
	var b_has_goal := b.has("daily_xp_goal") and int(b.get("daily_xp_goal", 0)) > 0
	var a_date := str(a.get("last_active_date", ""))
	var b_date := str(b.get("last_active_date", ""))
	if a_has_goal and b_has_goal:
		var a_goal := int(a["daily_xp_goal"])
		var b_goal := int(b["daily_xp_goal"])
		if a_goal == default_goal and b_goal != default_goal:
			out["daily_xp_goal"] = b_goal
		elif b_goal == default_goal and a_goal != default_goal:
			out["daily_xp_goal"] = a_goal
		elif b_date >= a_date:
			out["daily_xp_goal"] = b_goal
		else:
			out["daily_xp_goal"] = a_goal
	elif b_has_goal:
		out["daily_xp_goal"] = int(b["daily_xp_goal"])
	elif a_has_goal:
		out["daily_xp_goal"] = int(a["daily_xp_goal"])
	else:
		out["daily_xp_goal"] = default_goal

	# Merge onboarding_completed via logical OR (never re-prompt an onboarded user)
	out["onboarding_completed"] = bool(a.get("onboarding_completed", false)) or bool(b.get("onboarding_completed", false))

	# Merge free_explore_mode safely (newer active date wins if both present and differing)
	var a_has_fe := a.has("free_explore_mode")
	var b_has_fe := b.has("free_explore_mode")
	if a_has_fe and b_has_fe:
		var a_fe := bool(a["free_explore_mode"])
		var b_fe := bool(b["free_explore_mode"])
		if a_fe == b_fe:
			out["free_explore_mode"] = a_fe
		elif b_date > a_date:
			out["free_explore_mode"] = b_fe
		elif a_date > b_date:
			out["free_explore_mode"] = a_fe
		else:
			out["free_explore_mode"] = a_fe or b_fe
	elif b_has_fe:
		out["free_explore_mode"] = bool(b["free_explore_mode"])
	elif a_has_fe:
		out["free_explore_mode"] = bool(a["free_explore_mode"])
	else:
		out["free_explore_mode"] = false

	# Merge companion preference safely across all supported storybook companions
	var a_comp := str(a.get("companion", ""))
	var b_comp := str(b.get("companion", ""))
	var a_valid_comp := AppState.COMPANION_IDS.has(a_comp)
	var b_valid_comp := AppState.COMPANION_IDS.has(b_comp)
	if a_valid_comp and b_valid_comp:
		if a_comp == "pip" and b_comp != "pip" and b_date >= a_date:
			out["companion"] = b_comp
		elif b_date > a_date:
			out["companion"] = b_comp
		else:
			out["companion"] = a_comp
	elif b_valid_comp:
		out["companion"] = b_comp
	elif a_valid_comp:
		out["companion"] = a_comp
	else:
		var fallback_av := str(out.get("avatar", "pip"))
		out["companion"] = fallback_av if AppState.COMPANION_IDS.has(fallback_av) else "pip"

	# Merge note_mastery per MIDI key taking max hits and max misses
	var mastery: Dictionary = {}
	var a_mastery = a.get("note_mastery", {})
	if typeof(a_mastery) == TYPE_DICTIONARY:
		for raw_mk in (a_mastery as Dictionary).keys():
			var mkey: String = str(raw_mk)
			var ae = (a_mastery as Dictionary)[raw_mk]
			if typeof(ae) == TYPE_DICTIONARY:
				mastery[mkey] = {
					"hits": maxi(0, int((ae as Dictionary).get("hits", 0))),
					"misses": maxi(0, int((ae as Dictionary).get("misses", 0))),
				}
	var b_mastery = b.get("note_mastery", {})
	if typeof(b_mastery) == TYPE_DICTIONARY:
		for raw_mk in (b_mastery as Dictionary).keys():
			var mkey: String = str(raw_mk)
			var be = (b_mastery as Dictionary)[raw_mk]
			if typeof(be) == TYPE_DICTIONARY:
				var bh: int = maxi(0, int((be as Dictionary).get("hits", 0)))
				var bm: int = maxi(0, int((be as Dictionary).get("misses", 0)))
				if mastery.has(mkey):
					var cur: Dictionary = mastery[mkey]
					cur["hits"] = maxi(int(cur.get("hits", 0)), bh)
					cur["misses"] = maxi(int(cur.get("misses", 0)), bm)
					mastery[mkey] = cur
				else:
					mastery[mkey] = {"hits": bh, "misses": bm}
	out["note_mastery"] = mastery

	# Merge cue_stage (0=Guided, 1=Bridge, 2=Sight-Read) & keep hide_visual_cues synced
	var a_has_cs := a.has("cue_stage")
	var b_has_cs := b.has("cue_stage")
	var a_cs: int = clampi(int(a.get("cue_stage", 2 if bool(a.get("hide_visual_cues", false)) else 0)), 0, 2)
	var b_cs: int = clampi(int(b.get("cue_stage", 2 if bool(b.get("hide_visual_cues", false)) else 0)), 0, 2)
	var merged_cs: int = 0
	if a_has_cs and b_has_cs:
		if a_cs == b_cs:
			merged_cs = a_cs
		elif b_date > a_date:
			merged_cs = b_cs
		elif a_date > b_date:
			merged_cs = a_cs
		else:
			merged_cs = maxi(a_cs, b_cs)
	elif b_has_cs:
		merged_cs = b_cs if b_date >= a_date else maxi(a_cs, b_cs)
	elif a_has_cs:
		merged_cs = a_cs if a_date >= b_date else maxi(a_cs, b_cs)
	else:
		merged_cs = maxi(a_cs, b_cs)
	out["cue_stage"] = merged_cs
	out["hide_visual_cues"] = (merged_cs == 2)

	# Conflict-free merge of modular per-instrument progress across the UNION of all local and
	# remote instrument IDs — including unknown/future instruments not installed on this device!
	var a_ip_var: Variant = a.get("instrument_progress", {})
	var b_ip_var: Variant = b.get("instrument_progress", {})
	var a_ip: Dictionary = a_ip_var as Dictionary if typeof(a_ip_var) == TYPE_DICTIONARY else {}
	var b_ip: Dictionary = b_ip_var as Dictionary if typeof(b_ip_var) == TYPE_DICTIONARY else {}
	var merged_ip: Dictionary = {}
	var all_inst_ids: Array[String] = []
	for raw_k in a_ip.keys():
		var k: String = str(raw_k).strip_edges()
		if not k.is_empty() and not all_inst_ids.has(k):
			all_inst_ids.append(k)
	for raw_k in b_ip.keys():
		var k: String = str(raw_k).strip_edges()
		if not k.is_empty() and not all_inst_ids.has(k):
			all_inst_ids.append(k)

	for iid in all_inst_ids:
		var has_a: bool = a_ip.has(iid) and typeof(a_ip[iid]) == TYPE_DICTIONARY
		var has_b: bool = b_ip.has(iid) and typeof(b_ip[iid]) == TYPE_DICTIONARY
		if has_a and has_b:
			merged_ip[iid] = _merge_instrument_progress_entry(
				a_ip[iid] as Dictionary,
				b_ip[iid] as Dictionary,
				a_date,
				b_date
			)
		elif has_a:
			merged_ip[iid] = _normalize_instrument_progress_for_merge(a_ip[iid] as Dictionary)
		elif has_b:
			merged_ip[iid] = _normalize_instrument_progress_for_merge(b_ip[iid] as Dictionary)
	out["instrument_progress"] = merged_ip

	return out


static func _clone_variant(v: Variant) -> Variant:
	if typeof(v) == TYPE_DICTIONARY:
		return (v as Dictionary).duplicate(true)
	if typeof(v) == TYPE_ARRAY:
		return (v as Array).duplicate(true)
	return v


static func _normalize_instrument_progress_for_merge(src: Dictionary) -> Dictionary:
	var out: Dictionary = src.duplicate(true)
	out["xp"] = maxi(0, int(src.get("xp", 0)))
	out["sessions"] = maxi(0, int(src.get("sessions", 0)))
	out["last_played_date"] = str(src.get("last_played_date", ""))

	var cl_out: Dictionary = {}
	var raw_cl: Variant = src.get("completed_lessons", {})
	if typeof(raw_cl) == TYPE_DICTIONARY:
		for raw_lid in (raw_cl as Dictionary).keys():
			var lid: String = str(raw_lid)
			var raw_l: Variant = (raw_cl as Dictionary)[raw_lid]
			if typeof(raw_l) == TYPE_DICTIONARY:
				var ld: Dictionary = raw_l as Dictionary
				cl_out[lid] = {
					"stars": maxi(0, int(ld.get("stars", 0))),
					"best_accuracy": maxf(0.0, float(ld.get("best_accuracy", 0.0))),
					"completions": maxi(0, int(ld.get("completions", 0))),
				}
	out["completed_lessons"] = cl_out

	var nm_out: Dictionary = {}
	var raw_nm: Variant = src.get("note_mastery", {})
	if typeof(raw_nm) == TYPE_DICTIONARY:
		for raw_mk in (raw_nm as Dictionary).keys():
			var mkey: String = str(raw_mk)
			var raw_me: Variant = (raw_nm as Dictionary)[raw_mk]
			if typeof(raw_me) == TYPE_DICTIONARY:
				var me: Dictionary = raw_me as Dictionary
				nm_out[mkey] = {
					"hits": maxi(0, int(me.get("hits", 0))),
					"misses": maxi(0, int(me.get("misses", 0))),
				}
	out["note_mastery"] = nm_out

	var sm_out: Dictionary = {}
	var raw_sm: Variant = src.get("skill_memory", {})
	if typeof(raw_sm) == TYPE_DICTIONARY:
		for raw_ck in (raw_sm as Dictionary).keys():
			var ckey: String = str(raw_ck).strip_edges()
			var raw_ce: Variant = (raw_sm as Dictionary)[raw_ck]
			if not ckey.is_empty() and typeof(raw_ce) == TYPE_DICTIONARY:
				sm_out[ckey] = (raw_ce as Dictionary).duplicate(true)
	out["skill_memory"] = sm_out

	var raw_cs: Variant = src.get("custom_settings", {})
	if typeof(raw_cs) == TYPE_DICTIONARY:
		out["custom_settings"] = (raw_cs as Dictionary).duplicate(true)
	else:
		out["custom_settings"] = {}
	return out


static func _merge_instrument_progress_entry(
	a_entry: Dictionary,
	b_entry: Dictionary,
	a_profile_date: String,
	b_profile_date: String
) -> Dictionary:
	var a_lpd: String = str(a_entry.get("last_played_date", ""))
	var b_lpd: String = str(b_entry.get("last_played_date", ""))
	var b_is_newer: bool = false
	if b_lpd != a_lpd:
		b_is_newer = b_lpd > a_lpd
	else:
		b_is_newer = b_profile_date > a_profile_date

	# Start with normalized copy of a_entry and preserve any extra forward-compatible fields from b_entry
	var out: Dictionary = _normalize_instrument_progress_for_merge(a_entry)
	var std_keys := ["xp", "sessions", "last_played_date", "completed_lessons", "note_mastery", "skill_memory", "custom_settings"]
	for raw_bk in b_entry.keys():
		var bk: String = str(raw_bk)
		if std_keys.has(bk):
			continue
		if not out.has(bk) or b_is_newer:
			out[bk] = _clone_variant(b_entry[raw_bk])

	out["xp"] = maxi(maxi(0, int(a_entry.get("xp", 0))), maxi(0, int(b_entry.get("xp", 0))))
	out["sessions"] = maxi(maxi(0, int(a_entry.get("sessions", 0))), maxi(0, int(b_entry.get("sessions", 0))))
	out["last_played_date"] = b_lpd if b_lpd > a_lpd else a_lpd

	# Merge completed_lessons taking best stars, best_accuracy & completions
	var lessons: Dictionary = out["completed_lessons"] as Dictionary
	var b_cl_var: Variant = b_entry.get("completed_lessons", {})
	if typeof(b_cl_var) == TYPE_DICTIONARY:
		var b_cl: Dictionary = b_cl_var as Dictionary
		for raw_lid in b_cl.keys():
			var lid: String = str(raw_lid)
			var raw_bl: Variant = b_cl[raw_lid]
			if typeof(raw_bl) != TYPE_DICTIONARY:
				continue
			var bl: Dictionary = raw_bl as Dictionary
			if not lessons.has(lid):
				lessons[lid] = {
					"stars": maxi(0, int(bl.get("stars", 0))),
					"best_accuracy": maxf(0.0, float(bl.get("best_accuracy", 0.0))),
					"completions": maxi(0, int(bl.get("completions", 0))),
				}
			else:
				var al: Dictionary = lessons[lid] as Dictionary
				al["stars"] = maxi(int(al.get("stars", 0)), int(bl.get("stars", 0)))
				al["best_accuracy"] = maxf(float(al.get("best_accuracy", 0.0)), float(bl.get("best_accuracy", 0.0)))
				al["completions"] = maxi(int(al.get("completions", 0)), int(bl.get("completions", 0)))
				lessons[lid] = al
	out["completed_lessons"] = lessons

	# Merge note_mastery per MIDI key taking max hits and max misses
	var mastery: Dictionary = out["note_mastery"] as Dictionary
	var b_nm_var: Variant = b_entry.get("note_mastery", {})
	if typeof(b_nm_var) == TYPE_DICTIONARY:
		var b_nm: Dictionary = b_nm_var as Dictionary
		for raw_mk in b_nm.keys():
			var mkey: String = str(raw_mk)
			var raw_be: Variant = b_nm[raw_mk]
			if typeof(raw_be) != TYPE_DICTIONARY:
				continue
			var be: Dictionary = raw_be as Dictionary
			var bh: int = maxi(0, int(be.get("hits", 0)))
			var bm: int = maxi(0, int(be.get("misses", 0)))
			if mastery.has(mkey):
				var cur: Dictionary = mastery[mkey] as Dictionary
				cur["hits"] = maxi(int(cur.get("hits", 0)), bh)
				cur["misses"] = maxi(int(cur.get("misses", 0)), bm)
				mastery[mkey] = cur
			else:
				mastery[mkey] = {"hits": bh, "misses": bm}
	out["note_mastery"] = mastery

	# Merge skill_memory (SRS): union all concepts, newer last_ts wins schedule + max hits/misses
	var merged_sm: Dictionary = (out.get("skill_memory", {}) as Dictionary).duplicate(true)
	var b_sm_var: Variant = b_entry.get("skill_memory", {})
	if typeof(b_sm_var) == TYPE_DICTIONARY:
		var b_sm: Dictionary = b_sm_var as Dictionary
		for raw_ck in b_sm.keys():
			var ckey: String = str(raw_ck).strip_edges()
			var raw_bce: Variant = b_sm[raw_ck]
			if ckey.is_empty() or typeof(raw_bce) != TYPE_DICTIONARY:
				continue
			var bce: Dictionary = raw_bce as Dictionary
			if not merged_sm.has(ckey) or typeof(merged_sm[ckey]) != TYPE_DICTIONARY:
				merged_sm[ckey] = bce.duplicate(true)
			else:
				var ace: Dictionary = merged_sm[ckey] as Dictionary
				var base_e: Dictionary = bce.duplicate(true) if int(bce.get("last_ts", 0)) >= int(ace.get("last_ts", 0)) else ace.duplicate(true)
				base_e["hits"] = maxi(int(ace.get("hits", 0)), int(bce.get("hits", 0)))
				base_e["misses"] = maxi(int(ace.get("misses", 0)), int(bce.get("misses", 0)))
				merged_sm[ckey] = base_e
	out["skill_memory"] = merged_sm

	# Merge custom_settings: union all keys, newest-date-wins on conflicting keys
	var merged_cs: Dictionary = (out["custom_settings"] as Dictionary).duplicate(true)
	var b_cs_var: Variant = b_entry.get("custom_settings", {})
	if typeof(b_cs_var) == TYPE_DICTIONARY:
		var b_cs: Dictionary = b_cs_var as Dictionary
		for raw_sk in b_cs.keys():
			var skey: String = str(raw_sk)
			if not merged_cs.has(skey) or b_is_newer:
				merged_cs[skey] = _clone_variant(b_cs[raw_sk])
	out["custom_settings"] = merged_cs

	return out

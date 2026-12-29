extends Node

# Offline-first Firebase Auth (Google Sign-In) + Cloud Firestore Sync autoload.
# - Always works 100% offline with local user://mulingo_save.json.
# - Talks to Firebase Auth & Firestore over pure Godot HTTPRequest (no native C++ plugins!).
# - Desktop Google Sign-In uses OAuth 2.0 PKCE + localhost TCPServer callback.
# - Web / Android can also pass a Google ID token directly to sign_in_with_google_id_token().

signal auth_changed(status: Dictionary)
signal sync_finished(ok: bool, message: String)

const CONFIG_RES_PATH := "res://firebase_config.json"
const CONFIG_USER_PATH := "user://firebase_config.json"
const AUTH_CACHE_PATH := "user://mulingo_auth.json"

var config: Dictionary = {}
var is_configured: bool = false
var is_signed_in: bool = false
var user_uid: String = ""
var user_email: String = ""
var user_name: String = ""
var _id_token: String = ""
var _refresh_token: String = ""
var _token_expiry_unix: int = 0
var last_sync_status: String = "Offline (Local Save)"

# Desktop PKCE localhost OAuth state
var _oauth_server: TCPServer
var _oauth_port: int = 0
var _pkce_verifier: String = ""
var _oauth_pending: bool = false
var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	load_config()
	_load_cached_auth()


func load_config() -> void:
	config = {}
	for path in [CONFIG_USER_PATH, CONFIG_RES_PATH]:
		if FileAccess.file_exists(path):
			var f := FileAccess.open(path, FileAccess.READ)
			if f != null:
				var parsed = JSON.parse_string(f.get_as_text())
				f.close()
				if typeof(parsed) == TYPE_DICTIONARY:
					config = parsed
					break
	is_configured = (
		not str(config.get("api_key", "")).strip_edges().is_empty()
		and not str(config.get("project_id", "")).strip_edges().is_empty()
	)
	if not is_configured:
		last_sync_status = "Offline Only (Add firebase_config.json to enable Google Sync)"


func get_status() -> Dictionary:
	return {
		"configured": is_configured,
		"signed_in": is_signed_in,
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
	if typeof(parsed) == TYPE_DICTIONARY and not str(parsed.get("refresh_token", "")).is_empty():
		user_uid = str(parsed.get("uid", ""))
		user_email = str(parsed.get("email", ""))
		user_name = str(parsed.get("name", ""))
		_refresh_token = str(parsed.get("refresh_token", ""))
		is_signed_in = not user_uid.is_empty()
		if is_signed_in:
			last_sync_status = "Signed in as %s (Ready to sync)" % (user_email if not user_email.is_empty() else user_uid)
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


func sign_out() -> void:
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


# Starts Desktop Google OAuth 2.0 PKCE sign-in flow using the system browser + localhost callback!
func start_google_sign_in() -> void:
	if not is_configured:
		last_sync_status = "Configure firebase_config.json first (see docs/FIREBASE_SETUP.md)."
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())
		return

	var client_id := str(config.get("google_client_id", "")).strip_edges()
	if client_id.is_empty():
		last_sync_status = "Missing google_client_id in firebase_config.json."
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())
		return

	if OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios"):
		last_sync_status = "On Web/Android, pass the Google ID token via CloudSync.sign_in_with_google_id_token()."
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())
		return

	# Spin up temporary localhost TCPServer to receive OAuth redirect
	if _oauth_server != null:
		_oauth_server.stop()
	_oauth_server = TCPServer.new()
	var err := _oauth_server.listen(0, "127.0.0.1")
	if err != OK:
		last_sync_status = "Could not open local OAuth callback port."
		sync_finished.emit(false, last_sync_status)
		return

	_oauth_port = _oauth_server.get_local_port()
	_pkce_verifier = _generate_pkce_verifier()
	var challenge := _pkce_challenge_s256(_pkce_verifier)
	var redirect_uri := "http://127.0.0.1:%d/callback" % _oauth_port
	var auth_url := (
		"https://accounts.google.com/o/oauth2/v2/auth?"
		+ "client_id=" + client_id.uri_encode()
		+ "&redirect_uri=" + redirect_uri.uri_encode()
		+ "&response_type=code"
		+ "&scope=" + "openid email profile".uri_encode()
		+ "&code_challenge=" + challenge
		+ "&code_challenge_method=S256"
		+ "&access_type=offline"
		+ "&prompt=select_account"
	)
	_oauth_pending = true
	last_sync_status = "Waiting for Google Sign-In in your browser..."
	auth_changed.emit(get_status())
	OS.shell_open(auth_url)


func _process(_delta: float) -> void:
	if not _oauth_pending or _oauth_server == null:
		return
	if _oauth_server.is_connection_available():
		var peer := _oauth_server.take_connection()
		if peer != null:
			_handle_oauth_callback(peer)


func _handle_oauth_callback(peer: StreamPeerTCP) -> void:
	peer.poll()
	var req := ""
	var tries := 0
	while tries < 20 and req.is_empty():
		var avail := peer.get_available_bytes()
		if avail > 0:
			req = peer.get_utf8_string(avail)
			break
		OS.delay_msec(15)
		peer.poll()
		tries += 1

	var html := "<html><body style='font-family:sans-serif;background:#F7F1E3;color:#3A2D28;text-align:center;padding:48px'><h2>Signed in to Mulingo!</h2><p>You can close this browser tab and return to Mulingo.</p></body></html>"
	var resp := "HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [html.to_utf8_buffer().size(), html]
	peer.put_data(resp.to_utf8_buffer())
	peer.disconnect_from_host()
	_oauth_server.stop()
	_oauth_pending = false

	var re := RegEx.new()
	re.compile("GET /callback\\?[^ ]*code=([^& ]+)")
	var m := re.search(req)
	if m == null:
		last_sync_status = "Google Sign-In was cancelled."
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())
		return

	var code := m.get_string(1).uri_decode()
	_exchange_google_code(code)


func _exchange_google_code(code: String) -> void:
	var client_id := str(config.get("google_client_id", ""))
	var client_secret := str(config.get("google_client_secret", ""))
	var redirect_uri := "http://127.0.0.1:%d/callback" % _oauth_port
	var body := (
		"code=" + code.uri_encode()
		+ "&client_id=" + client_id.uri_encode()
		+ "&redirect_uri=" + redirect_uri.uri_encode()
		+ "&grant_type=authorization_code"
		+ "&code_verifier=" + _pkce_verifier
	)
	if not client_secret.is_empty():
		body += "&client_secret=" + client_secret.uri_encode()

	var headers := ["Content-Type: application/x-www-form-urlencoded"]
	_http.request("https://oauth2.googleapis.com/token", headers, HTTPClient.METHOD_POST, body)
	var resp: Array = await _http.request_completed
	var code_status: int = int(resp[1])
	var json_text: String = (resp[3] as PackedByteArray).get_string_from_utf8()
	var parsed = JSON.parse_string(json_text)
	if code_status == 200 and typeof(parsed) == TYPE_DICTIONARY and parsed.has("id_token"):
		await sign_in_with_google_id_token(str(parsed["id_token"]))
	else:
		last_sync_status = "Google token exchange failed (HTTP %d)." % code_status
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())


# Signs into Firebase Auth using a Google OIDC ID Token (works on Desktop, Android, and Web!)
func sign_in_with_google_id_token(google_id_token: String) -> void:
	if not is_configured:
		return
	var api_key := str(config.get("api_key", ""))
	var url := "https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=" + api_key.uri_encode()
	var payload := {
		"postBody": "id_token=%s&providerId=google.com" % google_id_token.uri_encode(),
		"requestUri": "http://localhost",
		"returnIdpCredential": true,
		"returnSecureToken": true,
	}
	var headers := ["Content-Type: application/json"]
	_http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	var resp: Array = await _http.request_completed
	var status: int = int(resp[1])
	var parsed = JSON.parse_string((resp[3] as PackedByteArray).get_string_from_utf8())
	if status == 200 and typeof(parsed) == TYPE_DICTIONARY and parsed.has("idToken"):
		_id_token = str(parsed["idToken"])
		_refresh_token = str(parsed.get("refreshToken", ""))
		user_uid = str(parsed.get("localId", ""))
		user_email = str(parsed.get("email", ""))
		user_name = str(parsed.get("displayName", ""))
		_token_expiry_unix = int(Time.get_unix_time_from_system()) + int(parsed.get("expiresIn", 3500)) - 60
		is_signed_in = true
		_save_cached_auth()
		last_sync_status = "Signed in as %s" % user_email
		auth_changed.emit(get_status())
		await sync_now()
	else:
		last_sync_status = "Firebase sign-in failed (HTTP %d)." % status
		sync_finished.emit(false, last_sync_status)
		auth_changed.emit(get_status())


func _ensure_fresh_token() -> bool:
	if not is_configured or not is_signed_in:
		return false
	if not _id_token.is_empty() and int(Time.get_unix_time_from_system()) < _token_expiry_unix:
		return true
	if _refresh_token.is_empty():
		return false
	var api_key := str(config.get("api_key", ""))
	var url := "https://securetoken.googleapis.com/v1/token?key=" + api_key.uri_encode()
	var body := "grant_type=refresh_token&refresh_token=" + _refresh_token.uri_encode()
	_http.request(url, ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, body)
	var resp: Array = await _http.request_completed
	var parsed = JSON.parse_string((resp[3] as PackedByteArray).get_string_from_utf8())
	if int(resp[1]) == 200 and typeof(parsed) == TYPE_DICTIONARY and parsed.has("id_token"):
		_id_token = str(parsed["id_token"])
		_refresh_token = str(parsed.get("refresh_token", _refresh_token))
		_token_expiry_unix = int(Time.get_unix_time_from_system()) + int(parsed.get("expires_in", 3500)) - 60
		_save_cached_auth()
		return true
	return false


# Two-way offline-first merge with Firestore document users/{uid}/mulingo/save_v1
func sync_now() -> void:
	if not is_configured or not is_signed_in:
		last_sync_status = "Offline only — local save is up to date."
		sync_finished.emit(false, last_sync_status)
		return
	var ok_tok := await _ensure_fresh_token()
	if not ok_tok:
		last_sync_status = "Could not refresh Google session (staying offline)."
		sync_finished.emit(false, last_sync_status)
		return

	var project_id := str(config.get("project_id", ""))
	var doc_url := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/users/%s/mulingo/save_v1" % [project_id, user_uid]
	var headers := ["Authorization: Bearer " + _id_token, "Content-Type: application/json"]

	# Step 1: Pull remote save if it exists
	_http.request(doc_url, headers, HTTPClient.METHOD_GET)
	var get_resp: Array = await _http.request_completed
	var remote_data: Dictionary = {}
	if int(get_resp[1]) == 200:
		var parsed = JSON.parse_string((get_resp[3] as PackedByteArray).get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("fields"):
			var json_field: Dictionary = parsed["fields"].get("payload_json", {})
			var payload_str := str(json_field.get("stringValue", ""))
			var dec = JSON.parse_string(payload_str)
			if typeof(dec) == TYPE_DICTIONARY:
				remote_data = dec

	# Step 2: Conflict-free merge (never loses offline progress from any tablet!)
	var merged := merge_save_data(AppState.data, remote_data)
	AppState.data = merged
	AppState._migrate_profiles()
	AppState.save_state()
	AppState.state_changed.emit()

	# Step 3: Push merged state back to Firestore
	var doc_body := {
		"fields": {
			"payload_json": {"stringValue": JSON.stringify(merged)},
			"updated_at": {"integerValue": str(Time.get_unix_time_from_system())},
		}
	}
	_http.request(doc_url, headers, HTTPClient.METHOD_PATCH, JSON.stringify(doc_body))
	var put_resp: Array = await _http.request_completed
	if int(put_resp[1]) == 200:
		last_sync_status = "Synced with Google (%s)" % user_email
		sync_finished.emit(true, last_sync_status)
	else:
		last_sync_status = "Offline — saved locally (Cloud HTTP %d)" % int(put_resp[1])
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

	return out


static func _generate_pkce_verifier() -> String:
	var chars := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var s := ""
	for _i in range(64):
		s += chars[rng.randi() % chars.length()]
	return s


static func _pkce_challenge_s256(verifier: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(verifier.to_utf8_buffer())
	var digest := ctx.finish()
	var b64 := Marshalls.raw_to_base64(digest)
	return b64.replace("+", "-").replace("/", "_").replace("=", "")

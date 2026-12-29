class_name LocalSecrets
extends RefCounted

# Centralized, gitignored `.env`-based secret & configuration loader for Mulingo.
# Keeps ALL optional API keys (Gemini API key + Per-Platform Pure Firebase Cloud Sync) in `.env`:
#
#   make initenv                           # creates gitignored .env from .env.example
#   make apk / make win64 / make linux     # automatically bundles .env + optional .env.<platform>!
#
# Resolution precedence (highest -> lowest):
#   1. OS Environment variables (GEMINI_*, FIREBASE_*, FIREBASE_<PLATFORM>_*)
#   2. On-device user overrides (user://.env.<platform> -> user://.env -> legacy user://secrets.json)
#   3. Build-time bundled files (res://.env.<platform> -> res://.env -> legacy res://secrets.json)
#
# Within Firebase config, platform-specific keys (`FIREBASE_ANDROID_*`, `FIREBASE_WINDOWS_*`,
# `FIREBASE_LINUX_*`, `FIREBASE_MACOS_*`, `FIREBASE_WEB_*`, `FIREBASE_IOS_*`) override shared
# defaults (`FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_APP_ID`) on that platform.

# Current GA / Stable Gemini API model (avoid deprecated 1.x / 2.0 / 2.5 model IDs!)
const DEFAULT_GEMINI_MODEL := "gemini-3.8-flash"
const SUPPORTED_GEMINI_MODELS := [
	"gemini-3.8-flash",
	"gemini-3.5-flash-lite",
]
# Automatic safety upgrade map if an older local config still specifies a deprecated model ID.
const DEPRECATED_GEMINI_MODEL_UPGRADES := {
	"gemini-pro": "gemini-3.8-flash",
	"gemini-1.0-pro": "gemini-3.8-flash",
	"gemini-1.5-flash": "gemini-3.5-flash-lite",
	"gemini-1.5-flash-8b": "gemini-3.5-flash-lite",
	"gemini-1.5-pro": "gemini-3.8-flash",
	"gemini-2.0-flash": "gemini-3.5-flash-lite",
	"gemini-2.0-flash-lite": "gemini-3.5-flash-lite",
	"gemini-2.0-pro": "gemini-3.8-flash",
	"gemini-2.5-flash": "gemini-3.5-flash-lite",
	"gemini-2.5-flash-lite": "gemini-3.5-flash-lite",
	"gemini-2.5-pro": "gemini-3.8-flash",
}

const FIREBASE_PLATFORMS := ["android", "windows", "linux", "macos", "web", "ios"]
const FIREBASE_FIELDS := ["api_key", "project_id", "app_id", "auth_domain", "google_web_client_id"]

const ENV_RES_PATH := "res://.env"
const ENV_USER_PATH := "user://.env"
const CONFIG_RES_PATH := "res://secrets.json"
const CONFIG_USER_PATH := "user://secrets.json"

static var _cached_loaded: bool = false
static var _cached_platform: String = ""
static var _cached_data: Dictionary = {}


static func clear_cache() -> void:
	_cached_loaded = false
	_cached_platform = ""
	_cached_data = {}


static func normalize_platform_key(raw: String) -> String:
	var low: String = raw.strip_edges().to_lower()
	match low:
		"android":
			return "android"
		"windows", "win", "win64", "win32":
			return "windows"
		"linux", "linuxbsd", "x11":
			return "linux"
		"macos", "osx", "darwin", "mac":
			return "macos"
		"web", "html5", "javascript":
			return "web"
		"ios":
			return "ios"
		_:
			return ""


static func detect_platform_key() -> String:
	if OS.has_feature("android"):
		return "android"
	if OS.has_feature("ios"):
		return "ios"
	if OS.has_feature("web"):
		return "web"
	if OS.has_feature("windows"):
		return "windows"
	if OS.has_feature("macos"):
		return "macos"
	if OS.has_feature("linux") or OS.has_feature("linuxbsd"):
		return "linux"
	var by_name: String = normalize_platform_key(OS.get_name())
	return by_name if not by_name.is_empty() else "linux"


static func is_deprecated_gemini_model(model_id: String) -> bool:
	var clean: String = model_id.strip_edges().to_lower()
	if clean.is_empty():
		return false
	if DEPRECATED_GEMINI_MODEL_UPGRADES.has(clean):
		return true
	return (
		clean.begins_with("gemini-1.")
		or clean.begins_with("gemini-2.0")
		or clean.begins_with("gemini-2.5")
	)


static func normalize_gemini_model(model_id: String) -> String:
	var clean: String = model_id.strip_edges()
	if clean.is_empty():
		return DEFAULT_GEMINI_MODEL
	var low: String = clean.to_lower()
	if DEPRECATED_GEMINI_MODEL_UPGRADES.has(low):
		return str(DEPRECATED_GEMINI_MODEL_UPGRADES[low])
	if low.begins_with("gemini-1.") or low.begins_with("gemini-2.0") or low.begins_with("gemini-2.5"):
		if low.contains("lite") or low.contains("flash"):
			return "gemini-3.5-flash-lite"
		return DEFAULT_GEMINI_MODEL
	return clean


# Pure `.env` file parser supporting comments, `export KEY=VAL`, single/double quotes,
# inline comments on unquoted values, and CRLF line endings.
static func parse_dotenv(text: String) -> Dictionary:
	var out: Dictionary = {}
	if text.is_empty():
		return out
	var normalized: String = text.replace("\r\n", "\n").replace("\r", "\n")
	for raw_line in normalized.split("\n"):
		var line: String = raw_line.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		if line.begins_with("export "):
			line = line.substr(7).strip_edges()
		var eq_idx: int = line.find("=")
		if eq_idx <= 0:
			continue
		var key: String = line.substr(0, eq_idx).strip_edges()
		if key.is_empty():
			continue
		var val: String = line.substr(eq_idx + 1).strip_edges()
		if val.length() >= 2 and val.begins_with("\""):
			var end_q: int = val.find("\"", 1)
			if end_q >= 1:
				val = val.substr(1, end_q - 1)
			else:
				val = val.substr(1)
		elif val.length() >= 2 and val.begins_with("'"):
			var end_sq: int = val.find("'", 1)
			if end_sq >= 1:
				val = val.substr(1, end_sq - 1)
			else:
				val = val.substr(1)
		else:
			if val.begins_with("#"):
				val = ""
			else:
				var hash_idx: int = val.find(" #")
				if hash_idx >= 0:
					val = val.substr(0, hash_idx).strip_edges()
		if not val.is_empty():
			out[key] = val
	return out


static func load_all(force_reload: bool = false, platform_override: String = "") -> Dictionary:
	var plat: String = normalize_platform_key(platform_override)
	if plat.is_empty():
		plat = detect_platform_key()

	if _cached_loaded and not force_reload and _cached_platform == plat:
		return _cached_data.duplicate(true)

	var merged: Dictionary = _empty_schema()

	# 1. Build-time bundled gitignored files (legacy res://secrets.json -> res://.env -> res://.env.<platform>)
	var res_json: Dictionary = _read_json_dict(CONFIG_RES_PATH)
	if not res_json.is_empty():
		_apply_secrets_dict(merged, res_json)
	var res_env: Dictionary = _read_dotenv_dict(ENV_RES_PATH)
	if not res_env.is_empty():
		_apply_env_dict(merged, res_env)
	var res_plat_env: Dictionary = _read_dotenv_dict("res://.env." + plat)
	if not res_plat_env.is_empty():
		_apply_platform_scoped_env(merged, res_plat_env, plat)

	# 2. On-device user overrides (legacy user://secrets.json -> user://.env -> user://.env.<platform>)
	var user_json: Dictionary = _read_json_dict(CONFIG_USER_PATH)
	if not user_json.is_empty():
		_apply_secrets_dict(merged, user_json)
	var user_env: Dictionary = _read_dotenv_dict(ENV_USER_PATH)
	if not user_env.is_empty():
		_apply_env_dict(merged, user_env)
	var user_plat_env: Dictionary = _read_dotenv_dict("user://.env." + plat)
	if not user_plat_env.is_empty():
		_apply_platform_scoped_env(merged, user_plat_env, plat)

	# 3. OS Environment variable overrides (CI / local desktop shell — highest priority)
	var os_env: Dictionary = {
		"GEMINI_API_KEY": OS.get_environment("GEMINI_API_KEY"),
		"GOOGLE_API_KEY": OS.get_environment("GOOGLE_API_KEY"),
		"GEMINI_MODEL": OS.get_environment("GEMINI_MODEL"),
		"FIREBASE_API_KEY": OS.get_environment("FIREBASE_API_KEY"),
		"FIREBASE_PROJECT_ID": OS.get_environment("FIREBASE_PROJECT_ID"),
		"FIREBASE_APP_ID": OS.get_environment("FIREBASE_APP_ID"),
		"FIREBASE_AUTH_DOMAIN": OS.get_environment("FIREBASE_AUTH_DOMAIN"),
	}
	for p in FIREBASE_PLATFORMS:
		var up: String = str(p).to_upper()
		os_env["FIREBASE_%s_API_KEY" % up] = OS.get_environment("FIREBASE_%s_API_KEY" % up)
		os_env["FIREBASE_%s_PROJECT_ID" % up] = OS.get_environment("FIREBASE_%s_PROJECT_ID" % up)
		os_env["FIREBASE_%s_APP_ID" % up] = OS.get_environment("FIREBASE_%s_APP_ID" % up)
		os_env["FIREBASE_%s_AUTH_DOMAIN" % up] = OS.get_environment("FIREBASE_%s_AUTH_DOMAIN" % up)
	_apply_env_dict(merged, os_env)

	merged["gemini_model"] = normalize_gemini_model(str(merged.get("gemini_model", DEFAULT_GEMINI_MODEL)))

	_cached_data = merged
	_cached_platform = plat
	_cached_loaded = true
	return _cached_data.duplicate(true)


static func get_gemini_api_key(force_reload: bool = false) -> String:
	return str(load_all(force_reload).get("gemini_api_key", "")).strip_edges()


static func get_gemini_model(force_reload: bool = false) -> String:
	var m: String = str(load_all(force_reload).get("gemini_model", DEFAULT_GEMINI_MODEL)).strip_edges()
	return normalize_gemini_model(m)


static func has_gemini_api_key(force_reload: bool = false) -> bool:
	return not get_gemini_api_key(force_reload).is_empty()


# Pure resolver: overlays platform-specific Firebase settings on top of shared defaults.
static func resolve_firebase_for_platform(secrets_dict: Dictionary, platform_override: String = "") -> Dictionary:
	var plat: String = normalize_platform_key(platform_override)
	if plat.is_empty():
		plat = detect_platform_key()

	var fb_raw: Variant = secrets_dict.get("firebase", {})
	var fb: Dictionary = fb_raw as Dictionary if typeof(fb_raw) == TYPE_DICTIONARY else {}

	var resolved: Dictionary = {
		"platform": plat,
		"api_key": str(fb.get("api_key", "")).strip_edges(),
		"project_id": str(fb.get("project_id", "")).strip_edges(),
		"app_id": str(fb.get("app_id", "")).strip_edges(),
		"auth_domain": str(fb.get("auth_domain", "")).strip_edges(),
		"google_web_client_id": str(fb.get("google_web_client_id", "")).strip_edges(),
		"has_platform_override": false,
	}

	var plats_raw: Variant = fb.get("platforms", {})
	if typeof(plats_raw) == TYPE_DICTIONARY:
		var plat_entry_raw: Variant = (plats_raw as Dictionary).get(plat, {})
		if typeof(plat_entry_raw) == TYPE_DICTIONARY:
			var plat_entry: Dictionary = plat_entry_raw as Dictionary
			for field in FIREBASE_FIELDS:
				var pv: String = str(plat_entry.get(field, "")).strip_edges()
				if not pv.is_empty():
					resolved[field] = pv
					resolved["has_platform_override"] = true

	if str(resolved["auth_domain"]).is_empty() and not str(resolved["project_id"]).is_empty():
		resolved["auth_domain"] = "%s.firebaseapp.com" % str(resolved["project_id"])

	return resolved


static func get_firebase_config(force_reload: bool = false, platform_override: String = "") -> Dictionary:
	return resolve_firebase_for_platform(load_all(force_reload, platform_override), platform_override)


static func has_firebase_config(force_reload: bool = false, platform_override: String = "") -> bool:
	var fb: Dictionary = get_firebase_config(force_reload, platform_override)
	return (
		not str(fb.get("api_key", "")).strip_edges().is_empty()
		and not str(fb.get("project_id", "")).strip_edges().is_empty()
	)


# Pure helper for tests & custom merging: merges a parsed secrets dict (JSON or flat .env map) into a base config.
static func merge_secrets_dict(base: Dictionary, incoming: Dictionary) -> Dictionary:
	var out: Dictionary = _empty_schema() if base.is_empty() else base.duplicate(true)
	_ensure_firebase_schema(out)
	_apply_secrets_dict(out, incoming)
	_apply_env_dict(out, incoming)
	out["gemini_model"] = normalize_gemini_model(str(out.get("gemini_model", DEFAULT_GEMINI_MODEL)))
	return out


# Pure helper: parses raw `.env` text and merges it into a base config dictionary.
static func merge_dotenv_text(base: Dictionary, dotenv_text: String, platform_scope: String = "") -> Dictionary:
	var out: Dictionary = _empty_schema() if base.is_empty() else base.duplicate(true)
	_ensure_firebase_schema(out)
	var parsed: Dictionary = parse_dotenv(dotenv_text)
	var plat: String = normalize_platform_key(platform_scope)
	if plat.is_empty():
		_apply_env_dict(out, parsed)
	else:
		_apply_platform_scoped_env(out, parsed, plat)
	out["gemini_model"] = normalize_gemini_model(str(out.get("gemini_model", DEFAULT_GEMINI_MODEL)))
	return out


static func _empty_platform_entry() -> Dictionary:
	return {
		"api_key": "",
		"project_id": "",
		"app_id": "",
		"auth_domain": "",
		"google_web_client_id": "",
	}


static func _empty_schema() -> Dictionary:
	var plats: Dictionary = {}
	for p in FIREBASE_PLATFORMS:
		plats[p] = _empty_platform_entry()
	return {
		"gemini_api_key": "",
		"gemini_model": DEFAULT_GEMINI_MODEL,
		"firebase": {
			"api_key": "",
			"project_id": "",
			"app_id": "",
			"auth_domain": "",
			"google_web_client_id": "",
			"platforms": plats,
		},
	}


static func _ensure_firebase_schema(target: Dictionary) -> void:
	if not target.has("firebase") or typeof(target["firebase"]) != TYPE_DICTIONARY:
		target["firebase"] = _empty_schema()["firebase"]
	var fb: Dictionary = target["firebase"] as Dictionary
	for field in FIREBASE_FIELDS:
		if not fb.has(field):
			fb[field] = ""
	if not fb.has("platforms") or typeof(fb["platforms"]) != TYPE_DICTIONARY:
		fb["platforms"] = {}
	var plats: Dictionary = fb["platforms"] as Dictionary
	for p in FIREBASE_PLATFORMS:
		if not plats.has(p) or typeof(plats[p]) != TYPE_DICTIONARY:
			plats[p] = _empty_platform_entry()
		else:
			var pe: Dictionary = plats[p] as Dictionary
			for field in FIREBASE_FIELDS:
				if not pe.has(field):
					pe[field] = ""
			plats[p] = pe
	fb["platforms"] = plats
	target["firebase"] = fb


static func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed as Dictionary
	return {}


static func _read_dotenv_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt: String = f.get_as_text()
	f.close()
	return parse_dotenv(txt)


static func _apply_secrets_dict(target: Dictionary, src: Dictionary) -> void:
	_ensure_firebase_schema(target)
	for gkey in ["gemini_api_key", "GEMINI_API_KEY", "google_api_key"]:
		var val: String = str(src.get(gkey, "")).strip_edges()
		if not val.is_empty():
			target["gemini_api_key"] = val
			break

	var model_val: String = str(src.get("gemini_model", src.get("GEMINI_MODEL", ""))).strip_edges()
	if not model_val.is_empty():
		target["gemini_model"] = normalize_gemini_model(model_val)

	if src.has("firebase") and typeof(src["firebase"]) == TYPE_DICTIONARY:
		var fb_src: Dictionary = src["firebase"] as Dictionary
		var fb_dst: Dictionary = target["firebase"] as Dictionary
		for field in FIREBASE_FIELDS:
			var fv: String = str(fb_src.get(field, "")).strip_edges()
			if not fv.is_empty():
				fb_dst[field] = fv

		if fb_src.has("platforms") and typeof(fb_src["platforms"]) == TYPE_DICTIONARY:
			var src_plats: Dictionary = fb_src["platforms"] as Dictionary
			var dst_plats: Dictionary = fb_dst["platforms"] as Dictionary
			for raw_pk in src_plats.keys():
				var pk: String = normalize_platform_key(str(raw_pk))
				if pk.is_empty() or typeof(src_plats[raw_pk]) != TYPE_DICTIONARY:
					continue
				var sp: Dictionary = src_plats[raw_pk] as Dictionary
				var dp: Dictionary = dst_plats.get(pk, _empty_platform_entry()) as Dictionary
				for field in FIREBASE_FIELDS:
					var pv: String = str(sp.get(field, "")).strip_edges()
					if not pv.is_empty():
						dp[field] = pv
				dst_plats[pk] = dp
			fb_dst["platforms"] = dst_plats

		target["firebase"] = fb_dst


static func _apply_env_dict(target: Dictionary, env_map: Dictionary) -> void:
	_ensure_firebase_schema(target)
	var gkey: String = str(env_map.get("GEMINI_API_KEY", "")).strip_edges()
	if gkey.is_empty():
		gkey = str(env_map.get("GOOGLE_API_KEY", "")).strip_edges()
	if not gkey.is_empty():
		target["gemini_api_key"] = gkey

	var gmod: String = str(env_map.get("GEMINI_MODEL", "")).strip_edges()
	if not gmod.is_empty():
		target["gemini_model"] = normalize_gemini_model(gmod)

	var fb: Dictionary = target["firebase"] as Dictionary
	var env_fb := {
		"api_key": "FIREBASE_API_KEY",
		"project_id": "FIREBASE_PROJECT_ID",
		"app_id": "FIREBASE_APP_ID",
		"auth_domain": "FIREBASE_AUTH_DOMAIN",
		"google_web_client_id": "FIREBASE_GOOGLE_WEB_CLIENT_ID",
	}
	for dst_k in env_fb.keys():
		var v: String = str(env_map.get(str(env_fb[dst_k]), "")).strip_edges()
		if not v.is_empty():
			fb[dst_k] = v

	var plats: Dictionary = fb["platforms"] as Dictionary
	for p in FIREBASE_PLATFORMS:
		var up: String = str(p).to_upper()
		var dp: Dictionary = plats.get(p, _empty_platform_entry()) as Dictionary
		var k_map := {
			"api_key": "FIREBASE_%s_API_KEY" % up,
			"project_id": "FIREBASE_%s_PROJECT_ID" % up,
			"app_id": "FIREBASE_%s_APP_ID" % up,
			"auth_domain": "FIREBASE_%s_AUTH_DOMAIN" % up,
			"google_web_client_id": "FIREBASE_%s_GOOGLE_WEB_CLIENT_ID" % up,
		}
		for dst_k in k_map.keys():
			var pv: String = str(env_map.get(str(k_map[dst_k]), "")).strip_edges()
			if not pv.is_empty():
				dp[dst_k] = pv
		plats[p] = dp
	fb["platforms"] = plats
	target["firebase"] = fb


# Applies a platform-specific `.env.<platform>` file: unprefixed FIREBASE_API_KEY/PROJECT_ID/APP_ID
# inside `.env.<platform>` target ONLY that platform's override slot (never clobbering shared defaults)!
static func _apply_platform_scoped_env(target: Dictionary, env_map: Dictionary, plat: String) -> void:
	_ensure_firebase_schema(target)
	# Apply non-shared keys (Gemini + any explicit FIREBASE_<PLAT>_* overrides) without touching shared FIREBASE_* defaults
	var filtered: Dictionary = env_map.duplicate()
	filtered.erase("FIREBASE_API_KEY")
	filtered.erase("FIREBASE_PROJECT_ID")
	filtered.erase("FIREBASE_APP_ID")
	filtered.erase("FIREBASE_AUTH_DOMAIN")
	filtered.erase("FIREBASE_GOOGLE_WEB_CLIENT_ID")
	_apply_env_dict(target, filtered)

	var fb: Dictionary = target["firebase"] as Dictionary
	var plats: Dictionary = fb["platforms"] as Dictionary
	var dp: Dictionary = plats.get(plat, _empty_platform_entry()) as Dictionary
	var scoped_map := {
		"api_key": "FIREBASE_API_KEY",
		"project_id": "FIREBASE_PROJECT_ID",
		"app_id": "FIREBASE_APP_ID",
		"auth_domain": "FIREBASE_AUTH_DOMAIN",
		"google_web_client_id": "FIREBASE_GOOGLE_WEB_CLIENT_ID",
	}
	for dst_k in scoped_map.keys():
		var v: String = str(env_map.get(str(scoped_map[dst_k]), "")).strip_edges()
		if not v.is_empty():
			dp[dst_k] = v
	plats[plat] = dp
	fb["platforms"] = plats
	target["firebase"] = fb

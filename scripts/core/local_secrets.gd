class_name LocalSecrets
extends RefCounted

# Centralized, gitignored single-file configuration & API key loader for Mulingo.
# Keeps ALL optional API keys (Gemini API key + Pure Firebase Cloud Sync config) in ONE file:
#
#   cp secrets.example.json secrets.json   # edit secrets.json (gitignored — NEVER committed!)
#   make apk                               # automatically bundles secrets.json if present on disk!
#
# Resolution precedence (highest -> lowest):
#   1. OS Environment variables (GEMINI_API_KEY / GOOGLE_API_KEY, GEMINI_MODEL, FIREBASE_API_KEY, FIREBASE_PROJECT_ID)
#   2. On-device user override (user://secrets.json)
#   3. Build-time bundled gitignored file (res://secrets.json)

# Current GA / Stable Gemini API model (avoid deprecated 1.x / 2.0 / 2.5 model IDs!)
const DEFAULT_GEMINI_MODEL := "gemini-3.8-flash"
const SUPPORTED_GEMINI_MODELS := [
	"gemini-3.8-flash",
	"gemini-3.5-flash-lite",
]
# Automatic safety upgrade map if an older local secrets.json still specifies a deprecated model ID.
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

const CONFIG_RES_PATH := "res://secrets.json"
const CONFIG_USER_PATH := "user://secrets.json"

static var _cached_loaded: bool = false
static var _cached_data: Dictionary = {}


static func clear_cache() -> void:
	_cached_loaded = false
	_cached_data = {}


static func is_deprecated_gemini_model(model_id: String) -> bool:
	var clean: String = model_id.strip_edges().to_lower()
	if clean.is_empty():
		return false
	if DEPRECATED_GEMINI_MODEL_UPGRADES.has(clean):
		return true
	# Also catch dated/preview variants of deprecated 1.x / 2.0 / 2.5 series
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


static func load_all(force_reload: bool = false) -> Dictionary:
	if _cached_loaded and not force_reload:
		return _cached_data.duplicate(true)

	var merged: Dictionary = _empty_schema()

	# 1. Build-time bundled gitignored secrets.json (res://secrets.json)
	var res_dict: Dictionary = _read_json_dict(CONFIG_RES_PATH)
	if not res_dict.is_empty():
		_apply_secrets_dict(merged, res_dict)

	# 2. On-device user override (user://secrets.json)
	var user_dict: Dictionary = _read_json_dict(CONFIG_USER_PATH)
	if not user_dict.is_empty():
		_apply_secrets_dict(merged, user_dict)

	# 3. OS Environment variable overrides (CI / local desktop shell)
	var os_env: Dictionary = {
		"GEMINI_API_KEY": OS.get_environment("GEMINI_API_KEY"),
		"GOOGLE_API_KEY": OS.get_environment("GOOGLE_API_KEY"),
		"GEMINI_MODEL": OS.get_environment("GEMINI_MODEL"),
		"FIREBASE_API_KEY": OS.get_environment("FIREBASE_API_KEY"),
		"FIREBASE_PROJECT_ID": OS.get_environment("FIREBASE_PROJECT_ID"),
	}
	_apply_env_dict(merged, os_env)

	merged["gemini_model"] = normalize_gemini_model(str(merged.get("gemini_model", DEFAULT_GEMINI_MODEL)))

	_cached_data = merged
	_cached_loaded = true
	return _cached_data.duplicate(true)


static func get_gemini_api_key(force_reload: bool = false) -> String:
	return str(load_all(force_reload).get("gemini_api_key", "")).strip_edges()


static func get_gemini_model(force_reload: bool = false) -> String:
	var m: String = str(load_all(force_reload).get("gemini_model", DEFAULT_GEMINI_MODEL)).strip_edges()
	return normalize_gemini_model(m)


static func has_gemini_api_key(force_reload: bool = false) -> bool:
	return not get_gemini_api_key(force_reload).is_empty()


static func get_firebase_config(force_reload: bool = false) -> Dictionary:
	var fb_raw: Variant = load_all(force_reload).get("firebase", {})
	if fb_raw is Dictionary:
		return (fb_raw as Dictionary).duplicate(true)
	return {}


static func has_firebase_config(force_reload: bool = false) -> bool:
	var fb: Dictionary = get_firebase_config(force_reload)
	return (
		not str(fb.get("api_key", "")).strip_edges().is_empty()
		and not str(fb.get("project_id", "")).strip_edges().is_empty()
	)


# Pure helper for tests & custom merging: merges a parsed secrets.json dict into a base config.
static func merge_secrets_dict(base: Dictionary, incoming: Dictionary) -> Dictionary:
	var out: Dictionary = _empty_schema() if base.is_empty() else base.duplicate(true)
	if not out.has("firebase") or typeof(out["firebase"]) != TYPE_DICTIONARY:
		out["firebase"] = _empty_schema()["firebase"]
	_apply_secrets_dict(out, incoming)
	out["gemini_model"] = normalize_gemini_model(str(out.get("gemini_model", DEFAULT_GEMINI_MODEL)))
	return out


static func _empty_schema() -> Dictionary:
	return {
		"gemini_api_key": "",
		"gemini_model": DEFAULT_GEMINI_MODEL,
		"firebase": {
			"api_key": "",
			"project_id": "",
		},
	}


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


static func _apply_secrets_dict(target: Dictionary, src: Dictionary) -> void:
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
		var fb_dst: Dictionary = target.get("firebase", {}) as Dictionary
		for field in ["api_key", "project_id"]:
			var fv: String = str(fb_src.get(field, "")).strip_edges()
			if not fv.is_empty():
				fb_dst[field] = fv
		target["firebase"] = fb_dst


static func _apply_env_dict(target: Dictionary, env_map: Dictionary) -> void:
	var gkey: String = str(env_map.get("GEMINI_API_KEY", "")).strip_edges()
	if gkey.is_empty():
		gkey = str(env_map.get("GOOGLE_API_KEY", "")).strip_edges()
	if not gkey.is_empty():
		target["gemini_api_key"] = gkey

	var gmod: String = str(env_map.get("GEMINI_MODEL", "")).strip_edges()
	if not gmod.is_empty():
		target["gemini_model"] = normalize_gemini_model(gmod)

	var fb: Dictionary = target.get("firebase", {}) as Dictionary
	var env_fb := {
		"api_key": "FIREBASE_API_KEY",
		"project_id": "FIREBASE_PROJECT_ID",
	}
	for dst_k in env_fb.keys():
		var v: String = str(env_map.get(str(env_fb[dst_k]), "")).strip_edges()
		if not v.is_empty():
			fb[dst_k] = v
	target["firebase"] = fb

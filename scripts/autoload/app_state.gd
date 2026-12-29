extends Node

# Offline-first multi-profile local persistence & gamification state manager.
# Saves to user://mulingo_save.json (works identically on Windows, macOS, Linux, and Android).

signal state_changed
signal profile_changed(profile: Dictionary)
signal badge_unlocked(badge_id: String)

const SAVE_VERSION := 2
const CUE_STAGE_GUIDED := 0
const CUE_STAGE_BRIDGE := 1
const CUE_STAGE_SIGHT_READ := 2
const CUE_STAGE_LABELS := ["Guided", "Bridge", "Sight-Read"]
const UI_SCALE_MODES := {
	"auto": 1.0,
	"large": 1.12,
	"xlarge": 1.22,
}
const PRACTICE_MODE_TOUCH := "touch"
const PRACTICE_MODE_MIC := "mic"
const PRACTICE_MODE_MIDI := "midi"
const PRACTICE_INPUT_MODES := ["touch", "mic", "midi"]
const PRACTICE_INPUT_MODE_LABELS := {
	"touch": "On-Screen Touch",
	"mic": "Real Instrument (Mic)",
	"midi": "MIDI Keyboard",
}
const SRS_INTERVALS_DAYS := [0.5, 1.0, 3.0, 7.0, 14.0, 30.0]
const DEFAULT_DAILY_XP_GOAL := 50
const DAILY_XP_GOAL_PRESETS := [
	{"xp": 30, "label": "Casual", "minutes": "5 min"},
	{"xp": 50, "label": "Regular", "minutes": "10 min"},
	{"xp": 100, "label": "Serious", "minutes": "15 min"},
]
const DAY_SHORTS := ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const COMPANION_IDS := ["pip", "bramble", "sootie", "ember", "mochi", "koda"]
const AVATARS := [
	{"id": "pip", "label": "Pip the Music Cat", "color": Color("#C84B4B"), "glyph": "PIP"},
	{"id": "bramble", "label": "Bramble Spirit", "color": Color("#5A9367"), "glyph": "BRM"},
	{"id": "sootie", "label": "Sootie Star-Dust", "color": Color("#6D5B8F"), "glyph": "SOT"},
	{"id": "ember", "label": "Ember Hearth Flame", "color": Color("#D97E4A"), "glyph": "EMB"},
	{"id": "mochi", "label": "Mochi Leaf Guardian", "color": Color("#4A9894"), "glyph": "MCH"},
	{"id": "koda", "label": "Koda Echo Spirit", "color": Color("#4E89AE"), "glyph": "KOD"},
	{"id": "coro", "label": "Coro Bakery Owl", "color": Color("#D97E4A"), "glyph": "COR"},
	{"id": "lulu", "label": "Lulu Sea Gull", "color": Color("#4E89AE"), "glyph": "LUL"},
	{"id": "momo", "label": "Momo Twilight", "color": Color("#6D5B8F"), "glyph": "MOM"},
]

const BADGE_CATALOG := {
	"first_lesson": {
		"title": "First Note!",
		"desc": "Complete your very first music lesson.",
		"color": Color("#5A9367"),
		"icon": "1ST",
	},
	"daily_pitch_hero": {
		"title": "Daily Pitch Hero",
		"desc": "Finish a Daily Pitch Training session.",
		"color": Color("#4E89AE"),
		"icon": "EAR",
	},
	"streak_3": {
		"title": "3-Day Groove",
		"desc": "Keep your practice streak alive for 3 days.",
		"color": Color("#D97E4A"),
		"icon": "3D",
	},
	"streak_7": {
		"title": "Weekly Virtuoso",
		"desc": "Practice 7 days in a row!",
		"color": Color("#C84B4B"),
		"icon": "7D",
	},
	"piano_pro": {
		"title": "Piano Explorer",
		"desc": "Complete a Piano track lesson.",
		"color": Color("#4E89AE"),
		"icon": "PNO",
	},
	"guitar_hero": {
		"title": "Guitar Strummer",
		"desc": "Complete a Guitar track lesson.",
		"color": Color("#D97E4A"),
		"icon": "GTR",
	},
	"ukulele_star": {
		"title": "Island Strummer",
		"desc": "Complete a Ukulele track lesson.",
		"color": Color("#4A9894"),
		"icon": "UKE",
	},
	"violin_virtuoso": {
		"title": "Violin Virtuoso",
		"desc": "Complete a Violin intonation or play-along lesson.",
		"color": Color("#C84B4B"),
		"icon": "VLN",
	},
	"cello_champ": {
		"title": "Cello Champion",
		"desc": "Complete a Cello intonation or play-along lesson.",
		"color": Color("#6D5B8F"),
		"icon": "CLO",
	},
	"songbird": {
		"title": "Super Songbird",
		"desc": "Complete a Singing lesson with pitch tracking.",
		"color": Color("#B85D7A"),
		"icon": "VOX",
	},
	"karaoke_star": {
		"title": "Karaoke Star",
		"desc": "Finish a song in Singing Karaoke Mode!",
		"color": Color("#B85D7A"),
		"icon": "KAR",
	},
	"chord_combo_pro": {
		"title": "Chord Combo Pro",
		"desc": "Master a Chord Combinations transition drill.",
		"color": Color("#4A9894"),
		"icon": "CMB",
	},
	"scale_master": {
		"title": "Scale Climber",
		"desc": "Complete a Major or Minor Scale exercise.",
		"color": Color("#5A9367"),
		"icon": "SCL",
	},
	"young_composer": {
		"title": "Young Composer",
		"desc": "Compose your own original melody in Theory & Compose!",
		"color": Color("#6D5B8F"),
		"icon": "CMP",
	},
	"pitch_perfect": {
		"title": "Pitch Perfect",
		"desc": "Finish any lesson with 100% accuracy!",
		"color": Color("#E3A845"),
		"icon": "100",
	},
	"xp_300": {
		"title": "Rising Star",
		"desc": "Earn 300 total XP.",
		"color": Color("#E3A845"),
		"icon": "XP",
	},
	"multi_instrument": {
		"title": "One-Learner Band",
		"desc": "Complete lessons on at least 2 different instruments.",
		"color": Color("#4A9894"),
		"icon": "BND",
	},
	"duet_partner": {
		"title": "Duet Harmony",
		"desc": "Perform a 2-instrument song together in Duet Mode!",
		"color": Color("#C84B4B"),
		"icon": "DUE",
	},
	"multi_octave_pro": {
		"title": "Multi-Octave Explorer",
		"desc": "Complete a 2-Octave or Extended Range mastery lesson!",
		"color": Color("#6D5B8F"),
		"icon": "2X8",
	},
	"pop_star": {
		"title": "Pop Band Star",
		"desc": "Perform a Pop Song Workshop track or Pop Bootcamp lesson!",
		"color": Color("#E3A845"),
		"icon": "POP",
	},
	"wind_virtuoso": {
		"title": "Flute & Dizi Wind Star",
		"desc": "Complete a Concert Flute or Chinese Bamboo Dizi lesson!",
		"color": Color("#5B8FA8"),
		"icon": "WND",
	},
	"brass_hero": {
		"title": "Trumpet Brass Hero",
		"desc": "Complete a Trumpet valve & brass lesson!",
		"color": Color("#D4952A"),
		"icon": "TPT",
	},
	"world_traveler": {
		"title": "World Music Traveler",
		"desc": "Complete a Cultural Scales & World Music lesson!",
		"color": Color("#B85D7A"),
		"icon": "WLD",
	},
	"songbook_star": {
		"title": "Global Songbook Star",
		"desc": "Perform a full song in the Global Songbook!",
		"color": Color("#E3A845"),
		"icon": "SNG",
	},
}

var save_path := "user://mulingo_save.json"
var today_override := "" # Used by automated tests for deterministic streak checks

var data: Dictionary = {
	"version": SAVE_VERSION,
	"active_profile_id": "",
	"profiles": [],
}


func _ready() -> void:
	load_state()


func get_today_str() -> String:
	if not today_override.is_empty():
		return today_override
	return Time.get_date_string_from_system()


func load_state() -> void:
	if FileAccess.file_exists(save_path):
		var f := FileAccess.open(save_path, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY and parsed.has("profiles"):
				data = parsed
				_migrate_profiles()

	if (data.get("profiles", []) as Array).is_empty():
		var default_id := create_profile("Music Explorer", "pip", MusicTheory.INSTRUMENT_PIANO, "soprano", false)
		data["active_profile_id"] = default_id
		save_state()
	elif get_active_profile().is_empty():
		data["active_profile_id"] = data["profiles"][0]["id"]
		save_state()

	state_changed.emit()


func save_state() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


static func get_badge_catalog() -> Dictionary:
	var catalog: Dictionary = BADGE_CATALOG.duplicate(true)
	var mod_defs: Dictionary = InstrumentRegistry.get_all_badge_definitions()
	for raw_bid in mod_defs.keys():
		var bid: String = str(raw_bid).strip_edges()
		if bid.is_empty():
			continue
		var raw_def: Variant = mod_defs[raw_bid]
		if typeof(raw_def) == TYPE_DICTIONARY:
			catalog[bid] = (raw_def as Dictionary).duplicate(true)
	return catalog


static func _make_empty_instrument_progress() -> Dictionary:
	return {
		"xp": 0,
		"sessions": 0,
		"last_played_date": "",
		"completed_lessons": {},
		"note_mastery": {},
		"skill_memory": {},
		"custom_settings": {},
	}


static func _normalize_lesson_record(raw_entry: Variant) -> Dictionary:
	if typeof(raw_entry) != TYPE_DICTIONARY:
		return {"stars": 0, "best_accuracy": 0.0, "completions": 0}
	var d: Dictionary = raw_entry as Dictionary
	var stars: int = clampi(int(d.get("stars", 0)), 0, 3)
	var best_acc: float = maxf(0.0, float(d.get("best_accuracy", 0.0)))
	var completions: int = maxi(int(d.get("completions", 0)), 1 if stars > 0 else 0)
	return {
		"stars": stars,
		"best_accuracy": best_acc,
		"completions": completions,
	}


static func _normalize_note_mastery_map(raw_map: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw_map) != TYPE_DICTIONARY:
		return out
	var src: Dictionary = raw_map as Dictionary
	for raw_k in src.keys():
		var key: String = str(raw_k).strip_edges()
		if key.is_empty():
			continue
		var raw_e: Variant = src[raw_k]
		if typeof(raw_e) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = raw_e as Dictionary
		out[key] = {
			"hits": maxi(0, int(e.get("hits", 0))),
			"misses": maxi(0, int(e.get("misses", 0))),
		}
	return out


static func _normalize_instrument_progress_entry(raw_entry: Variant) -> Dictionary:
	var out: Dictionary = _make_empty_instrument_progress()
	if typeof(raw_entry) != TYPE_DICTIONARY:
		return out
	var src: Dictionary = raw_entry as Dictionary
	# Preserve any extra forward-compatible fields attached to future instrument entries
	for raw_k in src.keys():
		var k: String = str(raw_k)
		if not out.has(k):
			var v: Variant = src[raw_k]
			if typeof(v) == TYPE_DICTIONARY:
				out[k] = (v as Dictionary).duplicate(true)
			elif typeof(v) == TYPE_ARRAY:
				out[k] = (v as Array).duplicate(true)
			else:
				out[k] = v

	out["xp"] = maxi(0, int(src.get("xp", 0)))
	out["sessions"] = maxi(0, int(src.get("sessions", 0)))
	out["last_played_date"] = str(src.get("last_played_date", ""))

	var cl_out: Dictionary = {}
	var raw_cl: Variant = src.get("completed_lessons", {})
	if typeof(raw_cl) == TYPE_DICTIONARY:
		for raw_lid in (raw_cl as Dictionary).keys():
			var lid: String = str(raw_lid).strip_edges()
			if lid.is_empty():
				continue
			cl_out[lid] = _normalize_lesson_record((raw_cl as Dictionary)[raw_lid])
	out["completed_lessons"] = cl_out

	out["note_mastery"] = _normalize_note_mastery_map(src.get("note_mastery", {}))
	out["skill_memory"] = _normalize_skill_memory_map(src.get("skill_memory", {}))

	var raw_cs: Variant = src.get("custom_settings", {})
	if typeof(raw_cs) == TYPE_DICTIONARY:
		out["custom_settings"] = (raw_cs as Dictionary).duplicate(true)
	else:
		out["custom_settings"] = {}
	return out


static func _infer_instrument_for_lesson(lesson_id: String, fallback_instrument: String) -> String:
	if lesson_id.begins_with("sight_read_sprint_"):
		var suffix: String = lesson_id.trim_prefix("sight_read_sprint_").strip_edges()
		if not suffix.is_empty():
			return suffix
	for reg_id in InstrumentRegistry.get_all_ids():
		if lesson_id.begins_with(reg_id + "_"):
			return reg_id
	if lesson_id.begins_with("piano_"):
		return MusicTheory.INSTRUMENT_PIANO
	if lesson_id.begins_with("guitar_"):
		return MusicTheory.INSTRUMENT_GUITAR
	if lesson_id.begins_with("ukulele_"):
		return MusicTheory.INSTRUMENT_UKULELE
	if lesson_id.begins_with("violin_"):
		return MusicTheory.INSTRUMENT_VIOLIN
	if lesson_id.begins_with("cello_"):
		return MusicTheory.INSTRUMENT_CELLO
	if lesson_id.begins_with("flute_"):
		return MusicTheory.INSTRUMENT_FLUTE
	if lesson_id.begins_with("dizi_"):
		return MusicTheory.INSTRUMENT_DIZI
	if lesson_id.begins_with("trumpet_"):
		return MusicTheory.INSTRUMENT_TRUMPET
	if lesson_id.begins_with("sing_") or lesson_id.begins_with("voice_") or lesson_id.begins_with("karaoke_"):
		return MusicTheory.INSTRUMENT_VOICE
	return fallback_instrument if not fallback_instrument.is_empty() else MusicTheory.INSTRUMENT_PIANO


static func _normalize_skill_memory_map(raw_map: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw_map) != TYPE_DICTIONARY:
		return out
	var src: Dictionary = raw_map as Dictionary
	for raw_k in src.keys():
		var key: String = str(raw_k).strip_edges()
		if key.is_empty():
			continue
		var raw_e: Variant = src[raw_k]
		if typeof(raw_e) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = raw_e as Dictionary
		var meta_out: Dictionary = {}
		if typeof(e.get("meta")) == TYPE_DICTIONARY:
			meta_out = (e["meta"] as Dictionary).duplicate(true)
		out[key] = {
			"kind": str(e.get("kind", "note")),
			"label": str(e.get("label", key)),
			"strength": clampf(float(e.get("strength", 0.5)), 0.0, 1.0),
			"interval_days": maxf(0.25, float(e.get("interval_days", 1.0))),
			"last_ts": maxi(0, int(e.get("last_ts", 0))),
			"due_ts": maxi(0, int(e.get("due_ts", 0))),
			"hits": maxi(0, int(e.get("hits", 0))),
			"misses": maxi(0, int(e.get("misses", 0))),
			"meta": meta_out,
		}
	return out


func _ensure_instrument_progress(p: Dictionary, instrument_id: String) -> Dictionary:
	var ip: Dictionary = {}
	if typeof(p.get("instrument_progress")) == TYPE_DICTIONARY:
		ip = p["instrument_progress"]
	else:
		p["instrument_progress"] = ip
	if not ip.has(instrument_id) or typeof(ip[instrument_id]) != TYPE_DICTIONARY:
		ip[instrument_id] = _make_empty_instrument_progress()
	else:
		var cur: Dictionary = ip[instrument_id]
		if not cur.has("xp"):
			cur["xp"] = 0
		if not cur.has("sessions"):
			cur["sessions"] = 0
		if not cur.has("last_played_date"):
			cur["last_played_date"] = ""
		if not cur.has("completed_lessons") or typeof(cur.get("completed_lessons")) != TYPE_DICTIONARY:
			cur["completed_lessons"] = {}
		if not cur.has("note_mastery") or typeof(cur.get("note_mastery")) != TYPE_DICTIONARY:
			cur["note_mastery"] = {}
		if not cur.has("skill_memory") or typeof(cur.get("skill_memory")) != TYPE_DICTIONARY:
			cur["skill_memory"] = {}
		if not cur.has("custom_settings") or typeof(cur.get("custom_settings")) != TYPE_DICTIONARY:
			cur["custom_settings"] = {}
	return ip[instrument_id] as Dictionary


func get_instrument_progress(instrument_id: String) -> Dictionary:
	var iid: String = instrument_id.strip_edges()
	var p := get_active_profile()
	if p.is_empty() or iid.is_empty():
		return _make_empty_instrument_progress()
	var raw_ip: Variant = p.get("instrument_progress", {})
	if typeof(raw_ip) != TYPE_DICTIONARY:
		return _make_empty_instrument_progress()
	var ip: Dictionary = raw_ip as Dictionary
	if not ip.has(iid):
		return _make_empty_instrument_progress()
	return _normalize_instrument_progress_entry(ip[iid])


func get_instrument_setting(instrument_id: String, key: String, default_val: Variant = null) -> Variant:
	var iid: String = instrument_id.strip_edges()
	var k: String = key.strip_edges()
	var p := get_active_profile()
	if p.is_empty() or iid.is_empty() or k.is_empty():
		return default_val
	var raw_ip: Variant = p.get("instrument_progress", {})
	if typeof(raw_ip) != TYPE_DICTIONARY:
		return default_val
	var ip: Dictionary = raw_ip as Dictionary
	if not ip.has(iid) or typeof(ip[iid]) != TYPE_DICTIONARY:
		return default_val
	var entry: Dictionary = ip[iid] as Dictionary
	var raw_cs: Variant = entry.get("custom_settings", {})
	if typeof(raw_cs) != TYPE_DICTIONARY:
		return default_val
	var cs: Dictionary = raw_cs as Dictionary
	if cs.has(k):
		return cs[k]
	return default_val


func set_instrument_setting(instrument_id: String, key: String, value: Variant) -> void:
	var iid: String = instrument_id.strip_edges()
	var k: String = key.strip_edges()
	var p := get_active_profile()
	if p.is_empty() or iid.is_empty() or k.is_empty():
		return
	var entry: Dictionary = _ensure_instrument_progress(p, iid)
	var cs: Dictionary = entry["custom_settings"]
	cs[k] = value
	entry["custom_settings"] = cs
	save_state()
	state_changed.emit()


func _migrate_profiles() -> void:
	data["version"] = SAVE_VERSION
	var profiles: Array = data.get("profiles", [])
	for raw_p in profiles:
		if typeof(raw_p) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = raw_p
		if not p.has("instrument"):
			p["instrument"] = MusicTheory.INSTRUMENT_PIANO
		if not p.has("vocal_range") or not MusicTheory.VOCAL_RANGES.has(str(p.get("vocal_range", ""))):
			p["vocal_range"] = "soprano"
		if not p.has("color_keys"):
			p["color_keys"] = true
		if not p.has("hide_visual_cues"):
			p["hide_visual_cues"] = false
		if not p.has("cue_stage"):
			p["cue_stage"] = CUE_STAGE_SIGHT_READ if bool(p.get("hide_visual_cues", false)) else CUE_STAGE_GUIDED
		else:
			p["cue_stage"] = clampi(int(p.get("cue_stage", CUE_STAGE_GUIDED)), CUE_STAGE_GUIDED, CUE_STAGE_SIGHT_READ)
		if int(p["cue_stage"]) == CUE_STAGE_SIGHT_READ:
			p["hide_visual_cues"] = true
		elif bool(p.get("hide_visual_cues", false)):
			p["cue_stage"] = CUE_STAGE_SIGHT_READ
		if not p.has("note_mastery") or typeof(p.get("note_mastery")) != TYPE_DICTIONARY:
			p["note_mastery"] = {}
		if not p.has("xp"):
			p["xp"] = 0
		if not p.has("gems"):
			p["gems"] = 25
		if not p.has("streak"):
			p["streak"] = 0
		if not p.has("best_streak"):
			p["best_streak"] = 0
		if not p.has("last_active_date"):
			p["last_active_date"] = ""
		if not p.has("daily_pitch_dates"):
			p["daily_pitch_dates"] = []
		if not p.has("completed_lessons") or typeof(p.get("completed_lessons")) != TYPE_DICTIONARY:
			p["completed_lessons"] = {}
		if not p.has("badges"):
			p["badges"] = []
		if not p.has("instruments_played") or typeof(p.get("instruments_played")) != TYPE_ARRAY:
			p["instruments_played"] = []
		if not p.has("daily_xp_goal") or int(p.get("daily_xp_goal", 0)) <= 0:
			p["daily_xp_goal"] = DEFAULT_DAILY_XP_GOAL
		if not p.has("daily_xp_by_date") or typeof(p.get("daily_xp_by_date")) != TYPE_DICTIONARY:
			p["daily_xp_by_date"] = {}
		if not p.has("free_explore_mode"):
			p["free_explore_mode"] = false
		var scale_mode := str(p.get("ui_scale_mode", "auto")).strip_edges().to_lower()
		if not UI_SCALE_MODES.has(scale_mode):
			scale_mode = "auto"
		p["ui_scale_mode"] = scale_mode
		var pm := str(p.get("practice_input_mode", PRACTICE_MODE_TOUCH)).strip_edges().to_lower()
		if not PRACTICE_INPUT_MODES.has(pm):
			pm = PRACTICE_MODE_TOUCH
		p["practice_input_mode"] = pm
		if not p.has("vocal_range_low_midi"):
			p["vocal_range_low_midi"] = -1
		if not p.has("vocal_range_high_midi"):
			p["vocal_range_high_midi"] = -1
		if not p.has("onboarding_completed"):
			var completed_dict: Dictionary = p.get("completed_lessons", {}) as Dictionary
			p["onboarding_completed"] = int(p.get("xp", 0)) > 0 or completed_dict.size() > 0
		var comp_str := str(p.get("companion", ""))
		if not COMPANION_IDS.has(comp_str):
			var av_s := str(p.get("avatar", "pip"))
			p["companion"] = av_s if COMPANION_IDS.has(av_s) else "pip"

		# v1 -> v2 modular instrument_progress migration & lossless backfill (idempotent)
		var ip: Dictionary = {}
		var raw_ip: Variant = p.get("instrument_progress", {})
		if typeof(raw_ip) == TYPE_DICTIONARY:
			for raw_iid in (raw_ip as Dictionary).keys():
				var iid: String = str(raw_iid).strip_edges()
				if iid.is_empty():
					continue
				ip[iid] = _normalize_instrument_progress_entry((raw_ip as Dictionary)[raw_iid])

		var active_inst: String = str(p.get("instrument", MusicTheory.INSTRUMENT_PIANO)).strip_edges()
		if active_inst.is_empty():
			active_inst = MusicTheory.INSTRUMENT_PIANO
		var played: Array = p.get("instruments_played", []) as Array
		var primary_inst: String = active_inst
		if not played.is_empty() and not played.has(active_inst):
			var first_played: String = str(played[0]).strip_edges()
			if not first_played.is_empty():
				primary_inst = first_played
		var last_active: String = str(p.get("last_active_date", ""))

		# 1. Ensure every instrument in legacy instruments_played has a progress entry
		for raw_inst in played:
			var iid: String = str(raw_inst).strip_edges()
			if iid.is_empty():
				continue
			if not ip.has(iid):
				ip[iid] = _make_empty_instrument_progress()
			var entry: Dictionary = ip[iid] as Dictionary
			if str(entry.get("last_played_date", "")).is_empty() and not last_active.is_empty():
				if iid == primary_inst or played.size() == 1:
					entry["last_played_date"] = last_active

		# 2. Collect lessons already tracked in v2 instrument_progress to keep backfill idempotent
		var tracked_lessons: Dictionary = {}
		var total_ip_xp: int = 0
		var has_any_ip_note_mastery: bool = false
		for raw_iid in ip.keys():
			var entry: Dictionary = ip[raw_iid] as Dictionary
			total_ip_xp += maxi(0, int(entry.get("xp", 0)))
			var ecl: Dictionary = entry.get("completed_lessons", {}) as Dictionary
			for raw_lid in ecl.keys():
				tracked_lessons[str(raw_lid)] = true
			var enm: Dictionary = entry.get("note_mastery", {}) as Dictionary
			if not enm.is_empty():
				has_any_ip_note_mastery = true

		# 3. Backfill any legacy flat completed_lessons not yet tracked in instrument_progress
		var flat_completed: Dictionary = p.get("completed_lessons", {}) as Dictionary
		for raw_lid in flat_completed.keys():
			var lid: String = str(raw_lid).strip_edges()
			if lid.is_empty() or tracked_lessons.has(lid):
				continue
			var owner_inst: String = _infer_instrument_for_lesson(lid, primary_inst)
			if not ip.has(owner_inst):
				ip[owner_inst] = _make_empty_instrument_progress()
			var owner_entry: Dictionary = ip[owner_inst] as Dictionary
			var owner_cl: Dictionary = owner_entry["completed_lessons"] as Dictionary
			var norm_l: Dictionary = _normalize_lesson_record(flat_completed[raw_lid])
			owner_cl[lid] = norm_l
			owner_entry["completed_lessons"] = owner_cl
			var l_comps: int = int(norm_l.get("completions", 0))
			owner_entry["sessions"] = maxi(int(owner_entry.get("sessions", 0)), l_comps)
			if str(owner_entry.get("last_played_date", "")).is_empty() and not last_active.is_empty() and owner_inst == primary_inst:
				owner_entry["last_played_date"] = last_active
			tracked_lessons[lid] = true

		# 4. Recompute minimum session count from backfilled lesson completions when sessions == 0
		for raw_iid in ip.keys():
			var entry: Dictionary = ip[raw_iid] as Dictionary
			if int(entry.get("sessions", 0)) <= 0:
				var ecl: Dictionary = entry.get("completed_lessons", {}) as Dictionary
				var comp_sum: int = 0
				for raw_lid in ecl.keys():
					var le: Dictionary = ecl[raw_lid] as Dictionary
					comp_sum += maxi(0, int(le.get("completions", 0)))
				if comp_sum > 0:
					entry["sessions"] = comp_sum

		# 5. Backfill legacy flat XP onto primary instrument if no per-instrument XP exists yet
		var flat_xp: int = maxi(0, int(p.get("xp", 0)))
		if total_ip_xp == 0 and flat_xp > 0:
			if not ip.has(primary_inst):
				ip[primary_inst] = _make_empty_instrument_progress()
			var prim_entry: Dictionary = ip[primary_inst] as Dictionary
			prim_entry["xp"] = flat_xp
			if int(prim_entry.get("sessions", 0)) <= 0:
				prim_entry["sessions"] = 1
			if str(prim_entry.get("last_played_date", "")).is_empty() and not last_active.is_empty():
				prim_entry["last_played_date"] = last_active

		# 6. Backfill legacy flat note_mastery onto primary instrument if no per-instrument mastery exists yet
		var flat_nm: Dictionary = _normalize_note_mastery_map(p.get("note_mastery", {}))
		p["note_mastery"] = flat_nm
		if not has_any_ip_note_mastery and not flat_nm.is_empty():
			if not ip.has(primary_inst):
				ip[primary_inst] = _make_empty_instrument_progress()
			var prim_entry: Dictionary = ip[primary_inst] as Dictionary
			prim_entry["note_mastery"] = flat_nm.duplicate(true)

		p["instrument_progress"] = ip


func get_profiles() -> Array:
	return data.get("profiles", [])


func get_active_profile() -> Dictionary:
	var active_id: String = str(data.get("active_profile_id", ""))
	for p in get_profiles():
		if str(p.get("id", "")) == active_id:
			return p
	return {}


func create_profile(
	profile_name: String,
	avatar_id: String = "pip",
	instrument_id: String = MusicTheory.INSTRUMENT_PIANO,
	vocal_range_id: String = "soprano",
	mark_onboarded: bool = true
) -> String:
	var clean_name := profile_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Learner Musician"
	var new_id := "prof_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999]
	var companion_id := avatar_id if COMPANION_IDS.has(avatar_id) else "pip"
	var profile := {
		"id": new_id,
		"name": clean_name,
		"avatar": avatar_id,
		"companion": companion_id,
		"instrument": instrument_id,
		"vocal_range": vocal_range_id,
		"color_keys": true,
		"hide_visual_cues": false,
		"cue_stage": CUE_STAGE_GUIDED,
		"note_mastery": {},
		"daily_xp_goal": DEFAULT_DAILY_XP_GOAL,
		"daily_xp_by_date": {},
		"free_explore_mode": false,
		"ui_scale_mode": "auto",
		"practice_input_mode": PRACTICE_MODE_TOUCH,
		"vocal_range_low_midi": -1,
		"vocal_range_high_midi": -1,
		"onboarding_completed": mark_onboarded,
		"xp": 0,
		"gems": 25,
		"streak": 0,
		"best_streak": 0,
		"last_active_date": "",
		"daily_pitch_dates": [],
		"completed_lessons": {},
		"badges": [],
		"instruments_played": [],
		"instrument_progress": {},
	}
	var profiles: Array = data.get("profiles", [])
	profiles.append(profile)
	data["profiles"] = profiles
	data["active_profile_id"] = new_id
	save_state()
	profile_changed.emit(profile)
	state_changed.emit()
	return new_id


func select_profile(profile_id: String) -> void:
	for p in get_profiles():
		if str(p.get("id", "")) == profile_id:
			data["active_profile_id"] = profile_id
			save_state()
			profile_changed.emit(p)
			state_changed.emit()
			return


func delete_profile(profile_id: String) -> bool:
	var profiles: Array = data.get("profiles", [])
	if profiles.size() <= 1:
		return false
	for i in range(profiles.size()):
		if str(profiles[i].get("id", "")) == profile_id:
			profiles.remove_at(i)
			if str(data.get("active_profile_id", "")) == profile_id:
				data["active_profile_id"] = profiles[0]["id"]
			save_state()
			profile_changed.emit(get_active_profile())
			state_changed.emit()
			return true
	return false


func get_active_instrument() -> String:
	var p := get_active_profile()
	return str(p.get("instrument", MusicTheory.INSTRUMENT_PIANO))


func set_active_instrument(instrument_id: String) -> void:
	if not MusicTheory.INSTRUMENTS.has(instrument_id) and not InstrumentRegistry.has_module(instrument_id):
		return
	var p := get_active_profile()
	if p.is_empty():
		return
	p["instrument"] = instrument_id
	save_state()
	profile_changed.emit(p)
	state_changed.emit()


func get_vocal_range_id() -> String:
	var p := get_active_profile()
	var rid := str(p.get("vocal_range", "soprano"))
	return rid if MusicTheory.VOCAL_RANGES.has(rid) else "soprano"


func set_vocal_range_id(range_id: String) -> void:
	if not MusicTheory.VOCAL_RANGES.has(range_id):
		return
	var p := get_active_profile()
	if p.is_empty():
		return
	p["vocal_range"] = range_id
	save_state()
	state_changed.emit()


func get_color_keys_enabled() -> bool:
	var p := get_active_profile()
	return bool(p.get("color_keys", true))


func set_color_keys_enabled(enabled: bool) -> void:
	var p := get_active_profile()
	if p.is_empty():
		return
	p["color_keys"] = enabled
	save_state()
	state_changed.emit()


func get_hide_visual_cues() -> bool:
	var p := get_active_profile()
	return bool(p.get("hide_visual_cues", false))


func set_hide_visual_cues(enabled: bool) -> void:
	var p := get_active_profile()
	if p.is_empty():
		return
	p["hide_visual_cues"] = enabled
	if enabled:
		p["cue_stage"] = CUE_STAGE_SIGHT_READ
	elif int(p.get("cue_stage", CUE_STAGE_GUIDED)) == CUE_STAGE_SIGHT_READ:
		p["cue_stage"] = CUE_STAGE_GUIDED
	save_state()
	state_changed.emit()


func get_cue_stage() -> int:
	var p := get_active_profile()
	if p.is_empty():
		return CUE_STAGE_GUIDED
	if bool(p.get("hide_visual_cues", false)):
		return CUE_STAGE_SIGHT_READ
	return clampi(int(p.get("cue_stage", CUE_STAGE_GUIDED)), CUE_STAGE_GUIDED, CUE_STAGE_SIGHT_READ)


func set_cue_stage(stage: int) -> void:
	var p := get_active_profile()
	if p.is_empty():
		return
	var clamped: int = clampi(stage, CUE_STAGE_GUIDED, CUE_STAGE_SIGHT_READ)
	p["cue_stage"] = clamped
	p["hide_visual_cues"] = (clamped == CUE_STAGE_SIGHT_READ)
	save_state()
	state_changed.emit()


func get_cue_stage_label(stage: int = -1) -> String:
	var s: int = get_cue_stage() if stage < 0 else stage
	var idx: int = clampi(s, CUE_STAGE_GUIDED, CUE_STAGE_SIGHT_READ)
	return str(CUE_STAGE_LABELS[idx])


func should_use_color_notes() -> bool:
	return get_color_keys_enabled() and get_cue_stage() == CUE_STAGE_GUIDED


func get_ui_scale_mode() -> String:
	var p := get_active_profile()
	var mode := str(p.get("ui_scale_mode", "auto")).strip_edges().to_lower()
	return mode if UI_SCALE_MODES.has(mode) else "auto"


func set_ui_scale_mode(mode: String) -> void:
	var clean := mode.strip_edges().to_lower()
	if not UI_SCALE_MODES.has(clean):
		return
	var p := get_active_profile()
	if p.is_empty():
		return
	p["ui_scale_mode"] = clean
	save_state()
	state_changed.emit()


func get_ui_scale_multiplier() -> float:
	return float(UI_SCALE_MODES.get(get_ui_scale_mode(), 1.0))


func get_practice_input_mode() -> String:
	var p := get_active_profile()
	var mode := str(p.get("practice_input_mode", PRACTICE_MODE_TOUCH)).strip_edges().to_lower()
	return mode if PRACTICE_INPUT_MODES.has(mode) else PRACTICE_MODE_TOUCH


func set_practice_input_mode(mode: String) -> void:
	var clean := mode.strip_edges().to_lower()
	if not PRACTICE_INPUT_MODES.has(clean):
		return
	var p := get_active_profile()
	if p.is_empty():
		return
	p["practice_input_mode"] = clean
	save_state()
	state_changed.emit()


func get_practice_input_mode_label(mode: String = "") -> String:
	var m: String = get_practice_input_mode() if mode.is_empty() else mode
	return str(PRACTICE_INPUT_MODE_LABELS.get(m, "On-Screen Touch"))


func get_personal_vocal_range() -> Dictionary:
	var p := get_active_profile()
	var lo: int = int(p.get("vocal_range_low_midi", -1))
	var hi: int = int(p.get("vocal_range_high_midi", -1))
	var calibrated: bool = lo >= 36 and hi <= 96 and hi >= lo + 5
	if calibrated:
		return {
			"low": lo,
			"high": hi,
			"center": int(round(0.5 * float(lo + hi))),
			"calibrated": true,
		}
	var bucket: String = get_vocal_range_id()
	var vr: Dictionary = MusicTheory.VOCAL_RANGES.get(bucket, MusicTheory.VOCAL_RANGES["soprano"])
	var b_lo: int = int(vr.get("min_midi", vr.get("low", 60)))
	var b_hi: int = int(vr.get("max_midi", vr.get("high", 72)))
	return {
		"low": b_lo,
		"high": b_hi,
		"center": int(round(0.5 * float(b_lo + b_hi))),
		"calibrated": false,
	}


func set_personal_vocal_range(low_midi: int, high_midi: int) -> void:
	var p := get_active_profile()
	if p.is_empty():
		return
	var lo: int = clampi(mini(low_midi, high_midi), 36, 84)
	var hi: int = clampi(maxi(low_midi, high_midi), lo + 5, 96)
	p["vocal_range_low_midi"] = lo
	p["vocal_range_high_midi"] = hi
	var center_m: float = 0.5 * float(lo + hi)
	p["vocal_range"] = MusicTheory.detect_vocal_range_for_midi(center_m)
	save_state()
	state_changed.emit()


func clear_personal_vocal_range() -> void:
	var p := get_active_profile()
	if p.is_empty():
		return
	p["vocal_range_low_midi"] = -1
	p["vocal_range_high_midi"] = -1
	save_state()
	state_changed.emit()


# --- Per-Instrument Spaced Repetition (SRS) Skill Memory ---

func _get_effective_skill_memory(p: Dictionary, instrument_id: String = "") -> Dictionary:
	if p.is_empty():
		return {}
	var iid: String = instrument_id.strip_edges()
	if iid.is_empty():
		iid = get_active_instrument()
	var raw_ip: Variant = p.get("instrument_progress", {})
	var ip: Dictionary = raw_ip as Dictionary if typeof(raw_ip) == TYPE_DICTIONARY else {}
	if ip.has(iid) and typeof(ip[iid]) == TYPE_DICTIONARY:
		return _normalize_skill_memory_map((ip[iid] as Dictionary).get("skill_memory", {}))
	return {}


func record_skill_attempt(
	concept_id: String,
	kind: String,
	label: String,
	correct: bool,
	meta: Dictionary = {},
	instrument_id: String = "",
	now_unix: int = -1
) -> void:
	var cid: String = concept_id.strip_edges()
	if cid.is_empty():
		return
	var p := get_active_profile()
	if p.is_empty():
		return
	var iid: String = instrument_id.strip_edges()
	if iid.is_empty():
		iid = get_active_instrument()
	var ts: int = int(Time.get_unix_time_from_system()) if now_unix < 0 else now_unix
	var inst_prog: Dictionary = _ensure_instrument_progress(p, iid)
	var sm: Dictionary = inst_prog["skill_memory"]
	var cur: Dictionary = {}
	if sm.has(cid) and typeof(sm[cid]) == TYPE_DICTIONARY:
		cur = sm[cid] as Dictionary

	var prev_strength: float = float(cur.get("strength", 0.45))
	var prev_interval: float = maxf(0.25, float(cur.get("interval_days", 0.5)))
	var hits: int = maxi(0, int(cur.get("hits", 0)))
	var misses: int = maxi(0, int(cur.get("misses", 0)))
	var new_strength: float = prev_strength
	var new_interval: float = prev_interval

	if correct:
		hits += 1
		new_strength = clampf(prev_strength + (1.0 - prev_strength) * 0.38, 0.25, 1.0)
		var next_step: float = 30.0
		for iv in SRS_INTERVALS_DAYS:
			if float(iv) > prev_interval + 0.05:
				next_step = float(iv)
				break
		new_interval = next_step
	else:
		misses += 1
		new_strength = clampf(prev_strength * 0.52, 0.08, 0.65)
		new_interval = 0.5

	var merged_meta: Dictionary = {}
	if typeof(cur.get("meta")) == TYPE_DICTIONARY:
		merged_meta = (cur["meta"] as Dictionary).duplicate(true)
	for mk in meta.keys():
		merged_meta[mk] = meta[mk]

	var due_ts: int = ts + int(round(new_interval * 86400.0))
	if not correct:
		due_ts = ts # Missed concepts are immediately eligible for Smart Review!

	sm[cid] = {
		"kind": kind if not kind.is_empty() else str(cur.get("kind", "note")),
		"label": label if not label.is_empty() else str(cur.get("label", cid)),
		"strength": new_strength,
		"interval_days": new_interval,
		"last_ts": ts,
		"due_ts": due_ts,
		"hits": hits,
		"misses": misses,
		"meta": merged_meta,
	}
	inst_prog["skill_memory"] = sm
	save_state()
	state_changed.emit()


static func compute_decayed_strength(entry: Dictionary, now_unix: int) -> float:
	var base: float = clampf(float(entry.get("strength", 0.5)), 0.0, 1.0)
	var last_ts: int = maxi(0, int(entry.get("last_ts", 0)))
	if last_ts <= 0 or now_unix <= last_ts:
		return base
	var elapsed_days: float = float(now_unix - last_ts) / 86400.0
	var iv: float = maxf(0.5, float(entry.get("interval_days", 1.0)))
	# Exponential forgetting curve: decays smoothly past the target interval
	var ratio: float = elapsed_days / maxf(1.0, iv * 1.45)
	return clampf(base * exp(-0.42 * ratio), 0.05, 1.0)


func get_due_review_skills(limit: int = 8, instrument_id: String = "", now_unix: int = -1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if limit <= 0:
		return out
	var p := get_active_profile()
	if p.is_empty():
		return out
	var iid: String = instrument_id.strip_edges()
	if iid.is_empty():
		iid = get_active_instrument()
	var ts: int = int(Time.get_unix_time_from_system()) if now_unix < 0 else now_unix
	var sm: Dictionary = _get_effective_skill_memory(p, iid)

	var candidates: Array[Dictionary] = []
	for raw_cid in sm.keys():
		var cid: String = str(raw_cid)
		var entry: Dictionary = sm[raw_cid] as Dictionary
		var decayed: float = compute_decayed_strength(entry, ts)
		var due_ts: int = int(entry.get("due_ts", 0))
		var is_due: bool = (ts >= due_ts) or (decayed < 0.68) or (int(entry.get("misses", 0)) > int(entry.get("hits", 0)))
		if not is_due:
			continue
		var overdue_days: float = maxf(0.0, float(ts - due_ts) / 86400.0)
		var urgency: float = (1.0 - decayed) * 2.0 + minf(2.0, overdue_days * 0.25)
		if int(entry.get("misses", 0)) > 0:
			urgency += 0.35
		candidates.append({
			"concept_id": cid,
			"kind": str(entry.get("kind", "note")),
			"label": str(entry.get("label", cid)),
			"strength": decayed,
			"overdue_days": overdue_days,
			"urgency": urgency,
			"hits": int(entry.get("hits", 0)),
			"misses": int(entry.get("misses", 0)),
			"meta": (entry.get("meta", {}) as Dictionary).duplicate(true),
		})

	# Fold in struggling notes from note_mastery that aren't yet in skill_memory
	var nm: Dictionary = _get_effective_note_mastery(p, iid)
	for raw_mk in nm.keys():
		var mkey: String = str(raw_mk)
		if not mkey.is_valid_int():
			continue
		var cid_note: String = "note_%s" % mkey
		if sm.has(cid_note):
			continue
		var ne: Dictionary = nm[raw_mk] as Dictionary
		var nh: int = maxi(0, int(ne.get("hits", 0)))
		var nmis: int = maxi(0, int(ne.get("misses", 0)))
		if nmis <= 0:
			continue
		var acc: float = float(nh) / float(maxi(1, nh + nmis))
		if acc < 0.78:
			var m_val: int = int(mkey)
			candidates.append({
				"concept_id": cid_note,
				"kind": "note",
				"label": MusicTheory.midi_to_full_name(m_val),
				"strength": clampf(acc, 0.1, 0.75),
				"overdue_days": 1.0,
				"urgency": (1.0 - acc) * 2.0 + 0.3,
				"hits": nh,
				"misses": nmis,
				"meta": {"midi": m_val},
			})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ua: float = float(a.get("urgency", 0.0))
		var ub: float = float(b.get("urgency", 0.0))
		if absf(ua - ub) > 0.0001:
			return ua > ub
		return str(a.get("concept_id", "")) < str(b.get("concept_id", ""))
	)

	for i in range(mini(limit, candidates.size())):
		out.append(candidates[i])
	return out


func get_due_review_count(instrument_id: String = "", now_unix: int = -1) -> int:
	return get_due_review_skills(24, instrument_id, now_unix).size()


static func _reading_profile_for_instrument(instrument_id: String) -> Dictionary:
	match instrument_id:
		MusicTheory.INSTRUMENT_CELLO:
			return {"min": 36, "max": 62, "anchors": [48, 50, 52, 53, 55, 43, 45, 47, 57]}
		MusicTheory.INSTRUMENT_VIOLIN:
			return {"min": 55, "max": 81, "anchors": [62, 64, 65, 67, 69, 71, 72, 74, 76]}
		MusicTheory.INSTRUMENT_GUITAR:
			return {"min": 48, "max": 72, "anchors": [60, 62, 64, 65, 67, 69, 55, 57, 59, 71]}
		MusicTheory.INSTRUMENT_UKULELE:
			return {"min": 60, "max": 76, "anchors": [60, 62, 64, 65, 67, 69, 71, 72]}
		MusicTheory.INSTRUMENT_FLUTE:
			return {"min": 62, "max": 84, "anchors": [71, 69, 67, 72, 74, 65, 64, 76]}
		MusicTheory.INSTRUMENT_DIZI:
			return {"min": 69, "max": 86, "anchors": [74, 76, 78, 79, 81, 83, 69, 71]}
		MusicTheory.INSTRUMENT_TRUMPET:
			return {"min": 58, "max": 74, "anchors": [60, 62, 64, 65, 67, 58, 63, 69, 70]}
		MusicTheory.INSTRUMENT_VOICE:
			return {"min": 55, "max": 74, "anchors": [60, 62, 64, 65, 67, 69, 71, 72]}
		MusicTheory.INSTRUMENT_PIANO:
			# Piano: covers Middle Treble & Bass anchor notes
			return {"min": 48, "max": 79, "anchors": [60, 62, 64, 65, 67, 69, 71, 72, 55, 57, 59]}
		_:
			if InstrumentRegistry.has_module(instrument_id):
				var mod: InstrumentModule = InstrumentRegistry.get_module(instrument_id)
				var rng: Vector2i = mod.get_sprint_range()
				var demo: Array[int] = mod.get_studio_demo_notes()
				var anchors: Array = []
				for mv in demo:
					anchors.append(mv)
				if anchors.is_empty():
					anchors = [60, 62, 64, 65, 67, 69, 71, 72]
				return {"min": rng.x, "max": rng.y, "anchors": anchors}
			# Default fallback: Middle Treble & Bass anchor notes
			return {"min": 48, "max": 79, "anchors": [60, 62, 64, 65, 67, 69, 71, 72, 55, 57, 59]}


static func _merge_note_mastery_into(target: Dictionary, raw_src: Variant) -> void:
	if typeof(raw_src) != TYPE_DICTIONARY:
		return
	var src: Dictionary = raw_src as Dictionary
	for raw_k in src.keys():
		var key: String = str(raw_k).strip_edges()
		if key.is_empty():
			continue
		var raw_e: Variant = src[raw_k]
		if typeof(raw_e) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = raw_e as Dictionary
		var h: int = maxi(0, int(e.get("hits", 0)))
		var m: int = maxi(0, int(e.get("misses", 0)))
		if target.has(key):
			var cur: Dictionary = target[key] as Dictionary
			cur["hits"] = maxi(int(cur.get("hits", 0)), h)
			cur["misses"] = maxi(int(cur.get("misses", 0)), m)
			target[key] = cur
		else:
			target[key] = {"hits": h, "misses": m}


static func _get_effective_note_mastery(p: Dictionary, instrument_id: String = "") -> Dictionary:
	var active_inst: String = str(p.get("instrument", MusicTheory.INSTRUMENT_PIANO)).strip_edges()
	var iid: String = instrument_id.strip_edges()
	if iid.is_empty():
		iid = active_inst
	var raw_ip: Variant = p.get("instrument_progress", {})
	var ip: Dictionary = raw_ip as Dictionary if typeof(raw_ip) == TYPE_DICTIONARY else {}
	if ip.has(iid) and typeof(ip[iid]) == TYPE_DICTIONARY:
		return _normalize_note_mastery_map((ip[iid] as Dictionary).get("note_mastery", {}))
	# Only fall back to unmigrated legacy flat note_mastery for the active instrument itself
	if ip.is_empty() and iid == active_inst:
		return _normalize_note_mastery_map(p.get("note_mastery", {}))
	return {}


func record_note_attempt(midi: int, correct: bool, instrument_id: String = "") -> void:
	if midi < 0 or midi > 127:
		return
	var p := get_active_profile()
	if p.is_empty():
		return
	var inst_key: String = instrument_id.strip_edges()
	if inst_key.is_empty():
		inst_key = get_active_instrument()
	var key := str(midi)

	# 1. Legacy flat note_mastery
	var nm: Dictionary = {}
	if typeof(p.get("note_mastery")) == TYPE_DICTIONARY:
		nm = p["note_mastery"]
	var entry: Dictionary = {}
	if nm.has(key) and typeof(nm[key]) == TYPE_DICTIONARY:
		entry = nm[key]
	var hits: int = maxi(0, int(entry.get("hits", 0)))
	var misses: int = maxi(0, int(entry.get("misses", 0)))
	if correct:
		hits += 1
	else:
		misses += 1
	nm[key] = {"hits": hits, "misses": misses}
	p["note_mastery"] = nm

	# 2. Modular v2 per-instrument note_mastery
	if not inst_key.is_empty():
		var inst_prog: Dictionary = _ensure_instrument_progress(p, inst_key)
		var inst_nm: Dictionary = inst_prog["note_mastery"]
		var inst_entry: Dictionary = {}
		if inst_nm.has(key) and typeof(inst_nm[key]) == TYPE_DICTIONARY:
			inst_entry = inst_nm[key]
		var inst_hits: int = maxi(0, int(inst_entry.get("hits", 0)))
		var inst_misses: int = maxi(0, int(inst_entry.get("misses", 0)))
		if correct:
			inst_hits += 1
		else:
			inst_misses += 1
		inst_nm[key] = {"hits": inst_hits, "misses": inst_misses}
		inst_prog["note_mastery"] = inst_nm

	save_state()
	state_changed.emit()


func get_note_accuracy(midi: int, instrument_id: String = "") -> float:
	var p := get_active_profile()
	if p.is_empty():
		return -1.0
	var nm: Dictionary = _get_effective_note_mastery(p, instrument_id)
	var key := str(midi)
	if not nm.has(key):
		return -1.0
	var entry: Variant = nm[key]
	if typeof(entry) != TYPE_DICTIONARY:
		return -1.0
	var hits: int = maxi(0, int((entry as Dictionary).get("hits", 0)))
	var misses: int = maxi(0, int((entry as Dictionary).get("misses", 0)))
	var total: int = hits + misses
	if total <= 0:
		return -1.0
	return float(hits) / float(total)


func get_weak_notes(instrument_id: String, limit: int = 6) -> Array[int]:
	var result: Array[int] = []
	if limit <= 0:
		return result
	var rprof := _reading_profile_for_instrument(instrument_id)
	var min_m: int = int(rprof["min"])
	var max_m: int = int(rprof["max"])
	var anchors: Array = rprof["anchors"]

	var candidates: Array[Dictionary] = []
	var p := get_active_profile()
	var nm: Dictionary = _get_effective_note_mastery(p, instrument_id)
	for raw_k in nm.keys():
		var k_str: String = str(raw_k)
		if not k_str.is_valid_int():
			continue
		var m: int = int(k_str)
		if m < min_m or m > max_m:
			continue
		var entry: Variant = nm[raw_k]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var hits: int = maxi(0, int((entry as Dictionary).get("hits", 0)))
		var misses: int = maxi(0, int((entry as Dictionary).get("misses", 0)))
		var total: int = hits + misses
		if total <= 0:
			continue
		candidates.append({
			"midi": m,
			"hits": hits,
			"misses": misses,
			"acc": float(hits) / float(total),
		})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_has_miss: bool = int(a["misses"]) > 0
		var b_has_miss: bool = int(b["misses"]) > 0
		if a_has_miss != b_has_miss:
			return a_has_miss
		var a_acc: float = float(a["acc"])
		var b_acc: float = float(b["acc"])
		if absf(a_acc - b_acc) > 0.0001:
			return a_acc < b_acc
		if int(a["misses"]) != int(b["misses"]):
			return int(a["misses"]) > int(b["misses"])
		if int(a["hits"]) != int(b["hits"]):
			return int(a["hits"]) < int(b["hits"])
		return int(a["midi"]) < int(b["midi"])
	)

	for cand in candidates:
		if result.size() >= limit:
			break
		result.append(int(cand["midi"]))

	for raw_a in anchors:
		if result.size() >= limit:
			break
		var am: int = int(raw_a)
		if not result.has(am):
			result.append(am)

	return result


func get_mastered_note_count(instrument_id: String = "") -> int:
	var p := get_active_profile()
	if p.is_empty():
		return 0
	var nm: Dictionary = _get_effective_note_mastery(p, instrument_id)
	var count: int = 0
	for raw_k in nm.keys():
		var entry: Variant = nm[raw_k]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var hits: int = maxi(0, int((entry as Dictionary).get("hits", 0)))
		var misses: int = maxi(0, int((entry as Dictionary).get("misses", 0)))
		var total: int = hits + misses
		if hits >= 3 and total > 0 and hits * 5 >= total * 4:
			count += 1
	return count


func set_profile_name(new_name: String) -> void:
	var clean_name := new_name.strip_edges()
	if clean_name.is_empty():
		return
	var p := get_active_profile()
	if p.is_empty():
		return
	p["name"] = clean_name
	save_state()
	profile_changed.emit(p)
	state_changed.emit()


func get_daily_xp_goal() -> int:
	var p := get_active_profile()
	var g := int(p.get("daily_xp_goal", DEFAULT_DAILY_XP_GOAL))
	return g if g > 0 else DEFAULT_DAILY_XP_GOAL


func set_daily_xp_goal(goal: int) -> void:
	var p := get_active_profile()
	if p.is_empty():
		return
	p["daily_xp_goal"] = clampi(goal, 10, 500)
	save_state()
	state_changed.emit()


func get_today_xp() -> int:
	var p := get_active_profile()
	if p.is_empty():
		return 0
	var daily_map = p.get("daily_xp_by_date", {})
	if typeof(daily_map) != TYPE_DICTIONARY:
		return 0
	return maxi(0, int((daily_map as Dictionary).get(get_today_str(), 0)))


func get_daily_goal_ratio() -> float:
	var goal := float(maxi(1, get_daily_xp_goal()))
	return clampf(float(get_today_xp()) / goal, 0.0, 1.0)


func is_daily_goal_complete() -> bool:
	return get_today_xp() >= get_daily_xp_goal()


func get_recent_7_days() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p := get_active_profile()
	var today := get_today_str()
	var today_unix := _date_str_to_unix(today)
	if today_unix <= 0:
		today_unix = int(Time.get_unix_time_from_system())

	var daily_map: Dictionary = {}
	if typeof(p.get("daily_xp_by_date")) == TYPE_DICTIONARY:
		daily_map = p["daily_xp_by_date"]
	var pitch_dates: Array = p.get("daily_pitch_dates", [])
	var last_active := str(p.get("last_active_date", ""))
	var has_streak := int(p.get("streak", 0)) > 0
	var goal := get_daily_xp_goal()

	for days_ago in range(6, -1, -1):
		var day_unix := today_unix - days_ago * 86400
		var dt := Time.get_datetime_dict_from_unix_time(day_unix)
		var date_str := "%04d-%02d-%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1))]
		var weekday_idx := clampi(int(dt.get("weekday", 0)), 0, 6)
		var day_xp := maxi(0, int(daily_map.get(date_str, 0)))
		var practiced := day_xp > 0 or pitch_dates.has(date_str) or (has_streak and last_active == date_str)
		out.append({
			"date": date_str,
			"day_short": DAY_SHORTS[weekday_idx],
			"xp": day_xp,
			"met_goal": day_xp >= goal,
			"practiced": practiced,
			"is_today": days_ago == 0,
		})
	return out


func get_free_explore_mode() -> bool:
	var p := get_active_profile()
	return bool(p.get("free_explore_mode", false))


func set_free_explore_mode(enabled: bool) -> void:
	var p := get_active_profile()
	if p.is_empty():
		return
	p["free_explore_mode"] = enabled
	save_state()
	state_changed.emit()


func is_onboarding_completed() -> bool:
	var p := get_active_profile()
	if p.is_empty():
		return true
	return bool(p.get("onboarding_completed", false))


func set_onboarding_completed(done: bool) -> void:
	var p := get_active_profile()
	if p.is_empty():
		return
	p["onboarding_completed"] = done
	save_state()
	state_changed.emit()


func get_companion_id() -> String:
	var p := get_active_profile()
	var cid := str(p.get("companion", ""))
	if COMPANION_IDS.has(cid):
		return cid
	var av := str(p.get("avatar", "pip"))
	if COMPANION_IDS.has(av):
		return av
	return "pip"


func set_companion_id(cid: String) -> void:
	var p := get_active_profile()
	if p.is_empty():
		return
	var clean_cid := cid if COMPANION_IDS.has(cid) else "pip"
	p["companion"] = clean_cid
	var cur_av := str(p.get("avatar", "pip"))
	if COMPANION_IDS.has(cur_av) or cur_av.is_empty():
		p["avatar"] = clean_cid
	save_state()
	profile_changed.emit(p)
	state_changed.emit()


func get_unit_progress(unit: Dictionary, instrument_id: String = "") -> Dictionary:
	var inst_key: String = instrument_id.strip_edges()
	if inst_key.is_empty():
		inst_key = get_active_instrument()
	var lessons: Array = unit.get("lessons", [])
	var total := lessons.size()
	var completed := 0
	var stars := 0
	for raw_l in lessons:
		var lesson: Dictionary = raw_l
		var s := clampi(get_lesson_stars(str(lesson.get("id", "")), inst_key), 0, 3)
		if s > 0:
			completed += 1
		stars += s
	var max_stars := total * 3
	var percent := (float(completed) / float(total)) * 100.0 if total > 0 else 0.0
	return {
		"completed": completed,
		"total": total,
		"stars": stars,
		"max_stars": max_stars,
		"percent": percent,
		"mastered": total > 0 and completed >= total,
	}


static func _rank_from_percent(percent: float) -> Dictionary:
	if percent >= 92.0:
		return {"title": "Maestro", "level": 5}
	if percent >= 70.0:
		return {"title": "Virtuoso", "level": 4}
	if percent >= 45.0:
		return {"title": "Performer", "level": 3}
	if percent >= 20.0:
		return {"title": "Apprentice", "level": 2}
	if percent > 0.0:
		return {"title": "Explorer", "level": 1}
	return {"title": "Starter", "level": 0}


func get_instrument_mastery(instrument_id: String) -> Dictionary:
	var units: Array[Dictionary] = Curriculum.get_units_for_instrument(instrument_id)
	var completed := 0
	var total := 0
	var stars := 0
	var max_stars := 0
	var next_lesson: Dictionary = {}
	var next_unit_title := ""
	var next_unit_index := 0
	var first_lesson_fallback: Dictionary = {}
	var first_unit_title := ""

	for u_idx in range(units.size()):
		var unit: Dictionary = units[u_idx]
		var u_title := str(unit.get("title", ""))
		var u_color: Color = unit.get("color", UITheme.GREEN)
		var lessons: Array = unit.get("lessons", [])
		for raw_l in lessons:
			var lesson: Dictionary = raw_l
			total += 1
			max_stars += 3
			var lid := str(lesson.get("id", ""))
			var s := clampi(get_lesson_stars(lid, instrument_id), 0, 3)
			stars += s
			if first_lesson_fallback.is_empty():
				first_lesson_fallback = lesson.duplicate(true)
				first_lesson_fallback["unit_title"] = u_title
				first_lesson_fallback["unit_color"] = u_color
				first_unit_title = u_title
			if s > 0:
				completed += 1
			elif next_lesson.is_empty():
				next_lesson = lesson.duplicate(true)
				next_lesson["unit_title"] = u_title
				next_lesson["unit_color"] = u_color
				next_unit_title = u_title
				next_unit_index = u_idx

	if next_lesson.is_empty() and not first_lesson_fallback.is_empty():
		next_lesson = first_lesson_fallback
		next_unit_title = first_unit_title
		next_unit_index = 0

	var percent := (float(completed) / float(total)) * 100.0 if total > 0 else 0.0
	var rank := _rank_from_percent(percent)
	var inst_prog: Dictionary = get_instrument_progress(instrument_id)
	return {
		"instrument_id": instrument_id,
		"completed": completed,
		"total": total,
		"stars": stars,
		"max_stars": max_stars,
		"percent": percent,
		"xp": int(inst_prog.get("xp", 0)),
		"rank_title": str(rank["title"]),
		"rank_level": int(rank["level"]),
		"next_lesson": next_lesson,
		"next_unit_title": next_unit_title,
		"next_unit_index": next_unit_index,
	}


func get_lesson_progression_state(lesson_id: String, instrument_id: String) -> String:
	if get_lesson_stars(lesson_id, instrument_id) > 0:
		return "completed"

	var units: Array[Dictionary] = Curriculum.get_units_for_instrument(instrument_id)
	var first_uncompleted_id := ""
	var current_unit_idx := -1
	var target_unit_idx := -1
	var prev_lesson_id := ""
	var running_prev_id := ""

	for u_idx in range(units.size()):
		var unit: Dictionary = units[u_idx]
		var lessons: Array = unit.get("lessons", [])
		for raw_l in lessons:
			var lesson: Dictionary = raw_l
			var lid := str(lesson.get("id", ""))
			if first_uncompleted_id.is_empty() and get_lesson_stars(lid, instrument_id) <= 0:
				first_uncompleted_id = lid
				current_unit_idx = u_idx
			if lid == lesson_id and target_unit_idx == -1:
				target_unit_idx = u_idx
				prev_lesson_id = running_prev_id
			running_prev_id = lid

	if lesson_id == first_uncompleted_id:
		return "current"
	if get_free_explore_mode():
		return "unlocked"
	if target_unit_idx == -1:
		return "unlocked"
	if target_unit_idx == 0 or (current_unit_idx >= 0 and target_unit_idx == current_unit_idx):
		return "unlocked"
	if not prev_lesson_id.is_empty() and is_lesson_completed(prev_lesson_id, instrument_id):
		return "unlocked"
	return "locked"


func get_next_recommended_lesson(instrument_id: String) -> Dictionary:
	var units: Array[Dictionary] = Curriculum.get_units_for_instrument(instrument_id)
	var fallback_lesson: Dictionary = {}

	for u_idx in range(units.size()):
		var unit: Dictionary = units[u_idx]
		var u_title := str(unit.get("title", ""))
		var u_color: Color = unit.get("color", UITheme.GREEN)
		var lessons: Array = unit.get("lessons", [])
		for raw_l in lessons:
			var lesson: Dictionary = raw_l
			if fallback_lesson.is_empty():
				fallback_lesson = lesson.duplicate(true)
				fallback_lesson["unit_title"] = u_title
				fallback_lesson["unit_color"] = u_color
			if get_lesson_stars(str(lesson.get("id", "")), instrument_id) <= 0:
				var out: Dictionary = lesson.duplicate(true)
				out["unit_title"] = u_title
				out["unit_color"] = u_color
				return out

	return fallback_lesson


func get_following_lesson(current_lesson_id: String, instrument_id: String) -> Dictionary:
	if current_lesson_id.is_empty() or current_lesson_id == "daily_pitch" or current_lesson_id.begins_with("daily_pitch"):
		return {}

	var res := _find_following_in_units(current_lesson_id, Curriculum.get_units_for_instrument(instrument_id))
	if not res.is_empty():
		return res
	return _find_following_in_units(current_lesson_id, Curriculum.get_theory_and_composition_units())


func _find_following_in_units(current_lesson_id: String, units: Array[Dictionary]) -> Dictionary:
	var found := false
	for u_idx in range(units.size()):
		var unit: Dictionary = units[u_idx]
		var u_title := str(unit.get("title", ""))
		var u_color: Color = unit.get("color", UITheme.GREEN)
		var lessons: Array = unit.get("lessons", [])
		for raw_l in lessons:
			var lesson: Dictionary = raw_l
			if found:
				var out: Dictionary = lesson.duplicate(true)
				out["unit_title"] = u_title
				out["unit_color"] = u_color
				return out
			if str(lesson.get("id", "")) == current_lesson_id:
				found = true
	return {}


func is_daily_pitch_done_today() -> bool:
	var p := get_active_profile()
	var dates: Array = p.get("daily_pitch_dates", [])
	return dates.has(get_today_str())


# Returns earned stars (0..3) for a lesson strictly on the specified instrument
# (defaults to the active instrument). Progress is never shared across instruments.
func get_lesson_stars(lesson_id: String, instrument_id: String = "") -> int:
	var p := get_active_profile()
	if p.is_empty():
		return 0
	var inst_key: String = instrument_id.strip_edges()
	if inst_key.is_empty():
		inst_key = get_active_instrument()
	if inst_key.is_empty():
		return 0
	var raw_ip: Variant = p.get("instrument_progress", {})
	if typeof(raw_ip) == TYPE_DICTIONARY:
		var ip: Dictionary = raw_ip as Dictionary
		if ip.has(inst_key) and typeof(ip[inst_key]) == TYPE_DICTIONARY:
			var inst_cl: Variant = (ip[inst_key] as Dictionary).get("completed_lessons", {})
			if typeof(inst_cl) == TYPE_DICTIONARY and (inst_cl as Dictionary).has(lesson_id):
				var entry: Variant = (inst_cl as Dictionary)[lesson_id]
				if typeof(entry) == TYPE_DICTIONARY:
					return clampi(int((entry as Dictionary).get("stars", 0)), 0, 3)
	return 0


func is_lesson_completed(lesson_id: String, instrument_id: String = "") -> bool:
	return get_lesson_stars(lesson_id, instrument_id) > 0


func get_level_info() -> Dictionary:
	var p := get_active_profile()
	var xp := int(p.get("xp", 0))
	var level := 1 + int(xp / 100)
	var xp_in_level := xp % 100
	return {
		"level": level,
		"xp": xp,
		"xp_in_level": xp_in_level,
		"xp_for_next": 100,
	}


func record_session_complete(
	session_id: String,
	is_daily_pitch: bool,
	accuracy: float,
	xp_earned: int,
	gems_earned: int,
	instrument_used: String
) -> Dictionary:
	var p := get_active_profile()
	if p.is_empty():
		return {
			"stars": 0,
			"new_badges": [],
			"streak": 0,
			"total_xp": 0,
			"xp_earned": 0,
			"today_xp": 0,
			"daily_xp_goal": DEFAULT_DAILY_XP_GOAL,
			"daily_goal_reached": false,
			"daily_goal_just_completed": false,
			"level_before": 1,
			"level_after": 1,
			"leveled_up": false,
		}

	var stars := 1
	if accuracy >= 0.95:
		stars = 3
	elif accuracy >= 0.75:
		stars = 2

	var xp_before := int(p.get("xp", 0))
	var level_before := 1 + int(xp_before / 100)
	var today := get_today_str()
	var daily_goal := maxi(1, int(p.get("daily_xp_goal", DEFAULT_DAILY_XP_GOAL)))
	var daily_map: Dictionary = {}
	if typeof(p.get("daily_xp_by_date")) == TYPE_DICTIONARY:
		daily_map = p["daily_xp_by_date"]
	var today_xp_before := maxi(0, int(daily_map.get(today, 0)))

	p["xp"] = xp_before + xp_earned
	p["gems"] = int(p.get("gems", 0)) + gems_earned

	var today_xp_after := today_xp_before + maxi(0, xp_earned)
	daily_map[today] = today_xp_after
	p["daily_xp_by_date"] = daily_map

	var level_after := 1 + int(int(p["xp"]) / 100)
	var leveled_up := level_after > level_before
	var daily_goal_reached := today_xp_after >= daily_goal
	var daily_goal_just_completed := (today_xp_before < daily_goal) and daily_goal_reached

	_update_daily_streak(p)

	var inst_key: String = instrument_used.strip_edges()
	if inst_key.is_empty():
		inst_key = get_active_instrument()

	var played: Array = p.get("instruments_played", [])
	if not inst_key.is_empty() and not played.has(inst_key):
		played.append(inst_key)
	p["instruments_played"] = played

	if is_daily_pitch:
		var dates: Array = p.get("daily_pitch_dates", [])
		if not dates.has(today):
			dates.append(today)
		p["daily_pitch_dates"] = dates
	else:
		var completed: Dictionary = p.get("completed_lessons", {})
		var prev: Dictionary = completed.get(session_id, {"stars": 0, "best_accuracy": 0.0, "completions": 0})
		prev["stars"] = maxi(int(prev.get("stars", 0)), stars)
		prev["best_accuracy"] = maxf(float(prev.get("best_accuracy", 0.0)), accuracy)
		prev["completions"] = int(prev.get("completions", 0)) + 1
		completed[session_id] = prev
		p["completed_lessons"] = completed

	# Modular v2 per-instrument progress update (keyed dynamically by arbitrary instrument_id)
	if not inst_key.is_empty():
		var inst_prog: Dictionary = _ensure_instrument_progress(p, inst_key)
		inst_prog["xp"] = maxi(0, int(inst_prog.get("xp", 0))) + maxi(0, xp_earned)
		inst_prog["sessions"] = maxi(0, int(inst_prog.get("sessions", 0))) + 1
		inst_prog["last_played_date"] = today
		if not is_daily_pitch and not session_id.is_empty():
			var inst_completed: Dictionary = inst_prog["completed_lessons"]
			var inst_prev: Dictionary = inst_completed.get(session_id, {"stars": 0, "best_accuracy": 0.0, "completions": 0})
			inst_prev["stars"] = maxi(int(inst_prev.get("stars", 0)), stars)
			inst_prev["best_accuracy"] = maxf(float(inst_prev.get("best_accuracy", 0.0)), accuracy)
			inst_prev["completions"] = int(inst_prev.get("completions", 0)) + 1
			inst_completed[session_id] = inst_prev
			inst_prog["completed_lessons"] = inst_completed

	var new_badges := _check_and_award_badges(p, session_id, is_daily_pitch, accuracy, inst_key)
	save_state()
	state_changed.emit()

	return {
		"stars": stars,
		"new_badges": new_badges,
		"streak": int(p.get("streak", 0)),
		"total_xp": int(p.get("xp", 0)),
		"xp_earned": xp_earned,
		"today_xp": today_xp_after,
		"daily_xp_goal": daily_goal,
		"daily_goal_reached": daily_goal_reached,
		"daily_goal_just_completed": daily_goal_just_completed,
		"level_before": level_before,
		"level_after": level_after,
		"leveled_up": leveled_up,
	}


func _update_daily_streak(p: Dictionary) -> void:
	var today := get_today_str()
	var last_date := str(p.get("last_active_date", ""))
	if last_date == today:
		return

	if last_date.is_empty():
		p["streak"] = 1
	else:
		var days_diff := _days_between(last_date, today)
		if days_diff == 1:
			p["streak"] = int(p.get("streak", 0)) + 1
		elif days_diff > 1:
			p["streak"] = 1
		elif int(p.get("streak", 0)) == 0:
			p["streak"] = 1

	p["best_streak"] = maxi(int(p.get("best_streak", 0)), int(p.get("streak", 0)))
	p["last_active_date"] = today


func _days_between(date_a: String, date_b: String) -> int:
	var a_unix := _date_str_to_unix(date_a)
	var b_unix := _date_str_to_unix(date_b)
	if a_unix <= 0 or b_unix <= 0:
		return 999
	return int(round(float(b_unix - a_unix) / 86400.0))


func _date_str_to_unix(date_str: String) -> int:
	var parts := date_str.split("-")
	if parts.size() != 3:
		return -1
	var dt := {
		"year": int(parts[0]),
		"month": int(parts[1]),
		"day": int(parts[2]),
		"hour": 12,
		"minute": 0,
		"second": 0,
	}
	return Time.get_unix_time_from_datetime_dict(dt)


func _check_and_award_badges(
	p: Dictionary,
	session_id: String,
	is_daily_pitch: bool,
	accuracy: float,
	instrument_used: String = ""
) -> Array[String]:
	var unlocked: Array[String] = []
	var badges: Array = p.get("badges", [])

	var candidates: Array[String] = []
	# Core shared badges
	if not is_daily_pitch:
		candidates.append("first_lesson")
	if is_daily_pitch:
		candidates.append("daily_pitch_hero")
	if int(p.get("streak", 0)) >= 3:
		candidates.append("streak_3")
	if int(p.get("streak", 0)) >= 7:
		candidates.append("streak_7")
	if accuracy >= 0.999:
		candidates.append("pitch_perfect")
	if int(p.get("xp", 0)) >= 300:
		candidates.append("xp_300")
	if session_id.begins_with("karaoke_"):
		candidates.append("karaoke_star")
	if session_id.contains("combo") or session_id.contains("progression"):
		candidates.append("chord_combo_pro")
	if session_id.contains("scale"):
		candidates.append("scale_master")
	if session_id.begins_with("compose_"):
		candidates.append("young_composer")
	if session_id.begins_with("duet_"):
		candidates.append("duet_partner")
	if session_id.begins_with("multi_oct_") or session_id == "staff_ledger_lines":
		candidates.append("multi_octave_pro")
	if session_id.begins_with("pop_"):
		candidates.append("pop_star")
	if session_id.begins_with("world_"):
		candidates.append("world_traveler")
	if session_id.begins_with("songbook_"):
		candidates.append("songbook_star")
	if (p.get("instruments_played", []) as Array).size() >= 2:
		candidates.append("multi_instrument")

	# Modular instrument-specific badges from registered InstrumentModules
	for mod in InstrumentRegistry.get_all_modules():
		var mod_badges: Array[String] = mod.get_unlocked_badges_for_session(session_id, instrument_used)
		for mb in mod_badges:
			var mb_id: String = str(mb).strip_edges()
			if not mb_id.is_empty() and not candidates.has(mb_id):
				candidates.append(mb_id)

	# Backward-compatible built-in badge unlocks when individual modules are not yet registered
	if not InstrumentRegistry.has_module(MusicTheory.INSTRUMENT_PIANO) and session_id.begins_with("piano_"):
		candidates.append("piano_pro")
	if not InstrumentRegistry.has_module(MusicTheory.INSTRUMENT_GUITAR) and session_id.begins_with("guitar_"):
		candidates.append("guitar_hero")
	if not InstrumentRegistry.has_module(MusicTheory.INSTRUMENT_UKULELE) and session_id.begins_with("ukulele_"):
		candidates.append("ukulele_star")
	if not InstrumentRegistry.has_module(MusicTheory.INSTRUMENT_VIOLIN) and session_id.begins_with("violin_"):
		candidates.append("violin_virtuoso")
	if not InstrumentRegistry.has_module(MusicTheory.INSTRUMENT_CELLO) and session_id.begins_with("cello_"):
		candidates.append("cello_champ")
	if not InstrumentRegistry.has_module(MusicTheory.INSTRUMENT_VOICE) and session_id.begins_with("sing_"):
		candidates.append("songbird")
	if (not InstrumentRegistry.has_module(MusicTheory.INSTRUMENT_FLUTE) and session_id.begins_with("flute_")) or (not InstrumentRegistry.has_module(MusicTheory.INSTRUMENT_DIZI) and session_id.begins_with("dizi_")):
		candidates.append("wind_virtuoso")
	if not InstrumentRegistry.has_module(MusicTheory.INSTRUMENT_TRUMPET) and session_id.begins_with("trumpet_"):
		candidates.append("brass_hero")

	for b in candidates:
		if not badges.has(b):
			badges.append(b)
			unlocked.append(b)
			badge_unlocked.emit(b)

	p["badges"] = badges
	return unlocked


static func get_avatar_info(avatar_id: String) -> Dictionary:
	for a in AVATARS:
		if a["id"] == avatar_id:
			return a
	return AVATARS[0]

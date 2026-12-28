extends Node

# Offline-first multi-profile local persistence & gamification state manager.
# Saves to user://mulingo_save.json (works identically on Windows, macOS, Linux, and Android).

signal state_changed
signal profile_changed(profile: Dictionary)
signal badge_unlocked(badge_id: String)

const SAVE_VERSION := 1
const AVATARS := [
	{"id": "pip", "label": "Pip the Music Cat", "color": Color("#C84B4B"), "glyph": "PIP"},
	{"id": "bramble", "label": "Bramble Spirit", "color": Color("#5A9367"), "glyph": "BRM"},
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
		"title": "One-Kid Band",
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
		var default_id := create_profile("Music Explorer", "pip", MusicTheory.INSTRUMENT_PIANO, "kids")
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


func _migrate_profiles() -> void:
	var profiles: Array = data.get("profiles", [])
	for p in profiles:
		if not p.has("instrument"):
			p["instrument"] = MusicTheory.INSTRUMENT_PIANO
		if not p.has("vocal_range"):
			p["vocal_range"] = "kids"
		if not p.has("color_keys"):
			p["color_keys"] = true
		if not p.has("hide_visual_cues"):
			p["hide_visual_cues"] = false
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
		if not p.has("completed_lessons"):
			p["completed_lessons"] = {}
		if not p.has("badges"):
			p["badges"] = []
		if not p.has("instruments_played"):
			p["instruments_played"] = []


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
	vocal_range_id: String = "kids"
) -> String:
	var clean_name := profile_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Kid Musician"
	var new_id := "prof_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999]
	var profile := {
		"id": new_id,
		"name": clean_name,
		"avatar": avatar_id,
		"instrument": instrument_id,
		"vocal_range": vocal_range_id,
		"color_keys": true,
		"hide_visual_cues": false,
		"xp": 0,
		"gems": 25,
		"streak": 0,
		"best_streak": 0,
		"last_active_date": "",
		"daily_pitch_dates": [],
		"completed_lessons": {},
		"badges": [],
		"instruments_played": [],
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
	if not MusicTheory.INSTRUMENTS.has(instrument_id):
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
	return str(p.get("vocal_range", "kids"))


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
	save_state()
	state_changed.emit()


func is_daily_pitch_done_today() -> bool:
	var p := get_active_profile()
	var dates: Array = p.get("daily_pitch_dates", [])
	return dates.has(get_today_str())


func get_lesson_stars(lesson_id: String) -> int:
	var p := get_active_profile()
	var completed: Dictionary = p.get("completed_lessons", {})
	if completed.has(lesson_id):
		return int(completed[lesson_id].get("stars", 0))
	return 0


func is_lesson_completed(lesson_id: String) -> bool:
	return get_lesson_stars(lesson_id) > 0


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
		return {"new_badges": [], "streak": 0}

	var stars := 1
	if accuracy >= 0.95:
		stars = 3
	elif accuracy >= 0.75:
		stars = 2

	p["xp"] = int(p.get("xp", 0)) + xp_earned
	p["gems"] = int(p.get("gems", 0)) + gems_earned

	_update_daily_streak(p)

	var played: Array = p.get("instruments_played", [])
	if not played.has(instrument_used):
		played.append(instrument_used)
	p["instruments_played"] = played

	if is_daily_pitch:
		var dates: Array = p.get("daily_pitch_dates", [])
		var today := get_today_str()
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

	var new_badges := _check_and_award_badges(p, session_id, is_daily_pitch, accuracy)
	save_state()
	state_changed.emit()

	return {
		"stars": stars,
		"new_badges": new_badges,
		"streak": int(p.get("streak", 0)),
		"total_xp": int(p.get("xp", 0)),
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


func _check_and_award_badges(p: Dictionary, session_id: String, is_daily_pitch: bool, accuracy: float) -> Array[String]:
	var unlocked: Array[String] = []
	var badges: Array = p.get("badges", [])

	var candidates: Array[String] = []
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
	if session_id.begins_with("piano_"):
		candidates.append("piano_pro")
	if session_id.begins_with("guitar_"):
		candidates.append("guitar_hero")
	if session_id.begins_with("ukulele_"):
		candidates.append("ukulele_star")
	if session_id.begins_with("violin_"):
		candidates.append("violin_virtuoso")
	if session_id.begins_with("cello_"):
		candidates.append("cello_champ")
	if session_id.begins_with("sing_"):
		candidates.append("songbird")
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
	if session_id.begins_with("flute_") or session_id.begins_with("dizi_"):
		candidates.append("wind_virtuoso")
	if session_id.begins_with("trumpet_"):
		candidates.append("brass_hero")
	if session_id.begins_with("world_"):
		candidates.append("world_traveler")
	if session_id.begins_with("songbook_"):
		candidates.append("songbook_star")
	if (p.get("instruments_played", []) as Array).size() >= 2:
		candidates.append("multi_instrument")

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

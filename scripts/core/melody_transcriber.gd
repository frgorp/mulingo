class_name MelodyTranscriber
extends RefCounted

# 100% Offline Pure-GDScript Melody Transcriber for Mulingo!
# Turns raw microphone pitch frames (or MIDI keyboard frames) into authentic,
# Songbook-ready sheet music with:
#  1. Pitch-change hysteresis (>= 0.72 semitones sustained >= 2 frames)
#  2. RMS re-articulation onset detection (splits repeated same-pitch notes like C4 -> C4)
#  3. Glitch & vocal glide filtering (drops ultra-short blips < 0.10s)
#  4. Trimmed-median pitch snap inside each segment -> MIDI integer clamped to [36, 86]
#  5. Musical rhythm quantization (0.5 / 1.0 / 1.5 / 2.0 / 3.0 / 4.0 beats) + rests (>= 0.5b)
#  6. Key signature detection across C, G, D, A, F, Bb, Eb, Am, Em, Dm
#  7. Diatonic per-bar chord harmonization (auto-powers Two-Hand Piano LH Bass Clef!)

const MIN_MIDI := 36
const MAX_MIDI := 86

const PITCH_SHIFT_SEMITONES := 0.72
const PITCH_SHIFT_CONFIRM_FRAMES := 2
const MIN_NOTE_SEC := 0.10

const RMS_DIP_RATIO := 0.58
const RMS_RISE_RATIO := 1.45
const RMS_MIN_PEAK := 0.04
const RMS_MIN_RISE_DELTA := 0.025
const RMS_REATTACK_PEAK_FLOOR := 0.48
const MIN_REARTIC_SEG_SEC := 0.12

const MIN_REST_BEATS := 0.5
const NOTE_VALUES_EIGHTH := [0.5, 1.0, 1.5, 2.0, 3.0, 4.0]
const NOTE_VALUES_QUARTER := [1.0, 2.0, 3.0, 4.0]
const REST_VALUES := [4.0, 3.0, 2.0, 1.5, 1.0, 0.5]

const MAJOR_SCALE_PCS := [0, 2, 4, 5, 7, 9, 11]
const MINOR_SCALE_PCS := [0, 2, 3, 5, 7, 8, 10]

# Supported key signature candidates: C, G, D, A, F, Bb, Eb, Am, Em, Dm
const KEY_CANDIDATES := [
	{"key_signature": "C", "root_pc": 0, "is_minor": false, "prefer_flats": false, "acc_count": 0, "label": "C Major"},
	{"key_signature": "G", "root_pc": 7, "is_minor": false, "prefer_flats": false, "acc_count": 1, "label": "G Major"},
	{"key_signature": "D", "root_pc": 2, "is_minor": false, "prefer_flats": false, "acc_count": 2, "label": "D Major"},
	{"key_signature": "A", "root_pc": 9, "is_minor": false, "prefer_flats": false, "acc_count": 3, "label": "A Major"},
	{"key_signature": "F", "root_pc": 5, "is_minor": false, "prefer_flats": true, "acc_count": 1, "label": "F Major"},
	{"key_signature": "Bb", "root_pc": 10, "is_minor": false, "prefer_flats": true, "acc_count": 2, "label": "Bb Major"},
	{"key_signature": "Eb", "root_pc": 3, "is_minor": false, "prefer_flats": true, "acc_count": 3, "label": "Eb Major"},
	{"key_signature": "Am", "root_pc": 9, "is_minor": true, "prefer_flats": false, "acc_count": 0, "label": "A Minor"},
	{"key_signature": "Em", "root_pc": 4, "is_minor": true, "prefer_flats": false, "acc_count": 1, "label": "E Minor"},
	{"key_signature": "Dm", "root_pc": 2, "is_minor": true, "prefer_flats": true, "acc_count": 1, "label": "D Minor"},
]

const SHARP_ROOT_NAMES := ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
const FLAT_ROOT_NAMES := ["C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B"]


# ==============================================================================
# 1. FULL PIPELINE: FRAMES -> QUANTIZED, KEY-DETECTED, HARMONIZED SONGBOOK SONG
# ==============================================================================

static func transcribe_frames(
	frames: Array,
	bpm: float = 96.0,
	time_signature: String = "4/4",
	title: String = "My Recorded Melody",
	quantize_step: float = 0.5
) -> Dictionary:
	if frames.is_empty():
		return {
			"ok": false,
			"message": "No audio frames captured yet. Tap Record and hum, sing, or play a melody!",
			"song": {},
			"note_count": 0,
			"key_signature": "C",
		}

	var clean_frames: Array[Dictionary] = _normalize_and_sort_frames(frames)
	var frame_dt: float = _estimate_frame_dt(clean_frames)
	var segments: Array[Dictionary] = _segment_frames(clean_frames, frame_dt)

	if segments.is_empty():
		return {
			"ok": false,
			"message": "No steady melody notes heard yet — try singing or playing a bit louder and clearer!",
			"song": {},
			"note_count": 0,
			"key_signature": "C",
		}

	var safe_bpm: float = clampf(bpm, 40.0, 220.0)
	var norm_ts: String = _normalize_time_signature(time_signature)
	var bpb: int = _beats_per_bar_from_ts(norm_ts)
	var step: float = 1.0 if quantize_step >= 0.75 else 0.5

	var pitched_midis: Array[int] = []
	for seg in segments:
		pitched_midis.append(int(seg["midi"]))

	var key_info: Dictionary = detect_key_signature(pitched_midis)
	var key_sig: String = str(key_info["key_signature"])
	var prefer_flats: bool = bool(key_info["prefer_flats"])

	var quantized: Array[Dictionary] = _quantize_segments(segments, safe_bpm, step)
	var harmonized: Array[Dictionary] = harmonize_notes(quantized, key_info, bpb)

	var note_count: int = 0
	var min_m: int = 999
	var max_m: int = -1
	var has_eighths: bool = false
	for ev in harmonized:
		if not bool(ev.get("is_rest", false)) and int(ev.get("midi", -1)) >= 0:
			note_count += 1
			var m_val: int = int(ev["midi"])
			min_m = mini(min_m, m_val)
			max_m = maxi(max_m, m_val)
			if float(ev.get("beats", 1.0)) <= 0.55:
				has_eighths = true

	if note_count <= 0:
		return {
			"ok": false,
			"message": "Could not extract musical notes from recording — try holding each note a little longer.",
			"song": {},
			"note_count": 0,
			"key_signature": "C",
		}

	var span_semi: int = maxi(0, max_m - min_m) if max_m >= min_m else 0
	var level: int = 1
	if span_semi >= 13 or (has_eighths and span_semi >= 9):
		level = 3
	elif has_eighths or span_semi >= 8:
		level = 2

	var clean_title: String = title.strip_edges()
	if clean_title.is_empty():
		clean_title = "My Recorded Melody"

	var key_label: String = get_key_display_name(key_sig)
	var sid: String = "recorded_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999]
	var bpm_int: int = clampi(int(round(safe_bpm)), 40, 220)

	var song: Dictionary = {
		"id": sid,
		"title": clean_title,
		"culture": "My Recorded Melody",
		"region": "imported",
		"level": level,
		"bpm": bpm_int,
		"beats_per_bar": bpb,
		"key_signature": key_sig,
		"time_signature": norm_ts,
		"prefer_flats": prefer_flats,
		"groove": "ballad_pulse" if bpb == 3 else "pop_four",
		"scale_tag": "Recorded Melody (%s · %s)" % [key_label, norm_ts],
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"story": "Recorded directly in Mulingo and auto-transcribed into playable sheet music with harmonies!",
		"notes": harmonized,
		"source_type": "recorded",
	}

	var summary: String = "%d notes · Key %s · %s" % [note_count, key_label, norm_ts]
	return {
		"ok": true,
		"message": summary,
		"song": song,
		"note_count": note_count,
		"key_signature": key_sig,
	}


# ==============================================================================
# 2. KEY SIGNATURE DETECTION (C, G, D, A, F, Bb, Eb, Am, Em, Dm)
# ==============================================================================

static func detect_key_signature(midis: Array[int]) -> Dictionary:
	var valid: Array[int] = []
	for m in midis:
		if m >= 0:
			valid.append(m)

	if valid.is_empty():
		return {
			"key_signature": "C",
			"prefer_flats": false,
			"root_pc": 0,
			"is_minor": false,
		}

	var first_pc: int = posmod(valid[0], 12)
	var last_pc: int = posmod(valid[valid.size() - 1], 12)

	var best_score: float = -1.0e9
	var best_cand: Dictionary = KEY_CANDIDATES[0]

	for raw_cand in KEY_CANDIDATES:
		var cand: Dictionary = raw_cand
		var root_pc: int = int(cand["root_pc"])
		var is_minor: bool = bool(cand["is_minor"])
		var acc_count: int = int(cand["acc_count"])
		var scale_pcs: Array = MINOR_SCALE_PCS if is_minor else MAJOR_SCALE_PCS
		var third_iv: int = 3 if is_minor else 4

		var score: float = 0.0
		for m in valid:
			var rel: int = posmod(m - root_pc, 12)
			if scale_pcs.has(rel):
				score += 2.0
				if rel == 0:
					score += 0.55
				elif rel == 7:
					score += 0.30
				elif rel == third_iv:
					score += 0.25
			elif is_minor and rel == 11:
				# Harmonic minor raised leading tone is common in minor melodies
				score += 0.45
			else:
				score -= 2.6

		# Strong tonal cadence weight on final note & opening note
		var last_rel: int = posmod(last_pc - root_pc, 12)
		if last_rel == 0:
			score += 3.8
		elif last_rel == 7:
			score += 1.0
		elif last_rel == third_iv:
			score += 0.6

		var first_rel: int = posmod(first_pc - root_pc, 12)
		if first_rel == 0:
			score += 2.0
		elif first_rel == 7:
			score += 0.9
		elif first_rel == third_iv:
			score += 0.7

		# Gentle preference for simpler key signatures on exact ties
		score -= 0.12 * float(acc_count)
		if not is_minor:
			score += 0.04

		if score > best_score:
			best_score = score
			best_cand = cand

	return {
		"key_signature": str(best_cand["key_signature"]),
		"prefer_flats": bool(best_cand["prefer_flats"]),
		"root_pc": int(best_cand["root_pc"]),
		"is_minor": bool(best_cand["is_minor"]),
	}


static func get_key_display_name(key_sig: String) -> String:
	for raw_cand in KEY_CANDIDATES:
		var cand: Dictionary = raw_cand
		if str(cand["key_signature"]) == key_sig:
			return str(cand["label"])
	var ks: Dictionary = MusicTheory.get_key_signature_info(key_sig)
	var lbl: String = str(ks.get("label", key_sig))
	var paren_idx: int = lbl.find(" (")
	if paren_idx > 0:
		return lbl.substr(0, paren_idx)
	return key_sig


# ==============================================================================
# 3. DIATONIC PER-BAR CHORD HARMONIZER (POWERS AUTO TWO-HAND PIANO LH!)
# ==============================================================================

static func harmonize_notes(
	notes: Array[Dictionary],
	key_info: Dictionary,
	beats_per_bar: int = 4
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if notes.is_empty():
		return out

	var safe_bpb: int = maxi(2, beats_per_bar)
	var root_pc: int = posmod(int(key_info.get("root_pc", 0)), 12)
	var is_minor: bool = bool(key_info.get("is_minor", false))
	var prefer_flats: bool = bool(key_info.get("prefer_flats", false))

	var palette: Array[Dictionary] = _build_diatonic_chord_palette(root_pc, is_minor, prefer_flats)
	var tonic_symbol: String = str(palette[0]["symbol"])

	# Copy notes and collect pitched notes grouped per bar
	var bar_notes: Dictionary = {} # bar_idx (int) -> Array[Dictionary]
	var max_bar: int = 0
	var beat_cursor: float = 0.0

	for raw_n in notes:
		var item: Dictionary = raw_n.duplicate(true)
		var eb: float = float(item["beat"]) if item.has("beat") else beat_cursor
		var dur: float = maxf(0.25, float(item.get("beats", item.get("dur", 1.0))))
		var is_rest: bool = bool(item.get("is_rest", false)) or int(item.get("midi", -1)) < 0
		item["beat"] = eb
		item["beats"] = dur
		item["is_rest"] = is_rest
		if is_rest:
			item["midi"] = -1

		var bar_idx: int = int(floor(maxf(0.0, eb + 0.001) / float(safe_bpb)))
		max_bar = maxi(max_bar, bar_idx)
		if not is_rest:
			if not bar_notes.has(bar_idx):
				bar_notes[bar_idx] = []
			var bar_arr: Array = bar_notes[bar_idx]
			bar_arr.append({
				"pc": posmod(int(item["midi"]), 12),
				"local_beat": eb - float(bar_idx * safe_bpb),
				"beats": dur,
			})
		out.append(item)
		beat_cursor = eb + dur

	# Pick the warmest diatonic chord for each bar
	var bar_chords: Dictionary = {}
	var prev_chord: String = ""
	for b in range(max_bar + 1):
		if not bar_notes.has(b):
			var fallback_ch: String = tonic_symbol if prev_chord.is_empty() else prev_chord
			bar_chords[b] = fallback_ch
			prev_chord = fallback_ch
			continue

		var b_items: Array = bar_notes[b]
		var best_ch: String = tonic_symbol
		var best_sc: float = -1.0e9
		var is_edge_bar: bool = (b == 0 or b == max_bar)

		for ch_def in palette:
			var sym: String = str(ch_def["symbol"])
			var pcs: Array = ch_def["pcs"]
			var is_primary: bool = bool(ch_def["primary"])
			var is_tonic: bool = bool(ch_def["tonic"])

			var sc: float = 0.45 if is_primary else 0.0
			var matches_any: bool = false

			for raw_bn in b_items:
				var bn: Dictionary = raw_bn
				var pc: int = int(bn["pc"])
				var lb: float = float(bn["local_beat"])
				var d: float = float(bn["beats"])
				var pos_w: float = 1.6 if lb < 0.25 else (1.2 if absf(lb - round(lb)) < 0.1 else 0.85)
				var w: float = pos_w * maxf(0.5, d)

				if pc == int(pcs[0]):
					sc += 2.4 * w
					matches_any = true
				elif pc == int(pcs[1]):
					sc += 2.1 * w
					matches_any = true
				elif pc == int(pcs[2]):
					sc += 1.9 * w
					matches_any = true
				else:
					sc -= 0.45 * w

			if is_edge_bar and is_tonic and matches_any:
				sc += 1.25
			if (not is_edge_bar) and sym == prev_chord:
				sc -= 0.25

			if sc > best_sc:
				best_sc = sc
				best_ch = sym

		bar_chords[b] = best_ch
		prev_chord = best_ch

	# Attach resolved chord symbol to every note & rest in each bar
	for i in range(out.size()):
		var ev: Dictionary = out[i]
		var eb2: float = float(ev.get("beat", 0.0))
		var b_idx: int = int(floor(maxf(0.0, eb2 + 0.001) / float(safe_bpb)))
		ev["chord"] = str(bar_chords.get(b_idx, tonic_symbol))

	return out


static func _build_diatonic_chord_palette(root_pc: int, is_minor: bool, prefer_flats: bool) -> Array[Dictionary]:
	var names: Array = FLAT_ROOT_NAMES if prefer_flats else SHARP_ROOT_NAMES
	var specs: Array = []
	if is_minor:
		# Warm natural/harmonic minor chords: i, III, iv, v, V, VI, VII
		specs = [
			{"iv": 0, "minor": true, "primary": true, "tonic": true},
			{"iv": 3, "minor": false, "primary": true, "tonic": false},
			{"iv": 5, "minor": true, "primary": true, "tonic": false},
			{"iv": 7, "minor": true, "primary": false, "tonic": false},
			{"iv": 7, "minor": false, "primary": true, "tonic": false},
			{"iv": 8, "minor": false, "primary": true, "tonic": false},
			{"iv": 10, "minor": false, "primary": true, "tonic": false},
		]
	else:
		# Warm major key chords: I, ii, iii, IV, V, vi
		specs = [
			{"iv": 0, "minor": false, "primary": true, "tonic": true},
			{"iv": 2, "minor": true, "primary": false, "tonic": false},
			{"iv": 4, "minor": true, "primary": false, "tonic": false},
			{"iv": 5, "minor": false, "primary": true, "tonic": false},
			{"iv": 7, "minor": false, "primary": true, "tonic": false},
			{"iv": 9, "minor": true, "primary": true, "tonic": false},
		]

	var out: Array[Dictionary] = []
	for raw_sp in specs:
		var sp: Dictionary = raw_sp
		var cr: int = posmod(root_pc + int(sp["iv"]), 12)
		var is_m: bool = bool(sp["minor"])
		var sym: String = str(names[cr]) + ("m" if is_m else "")
		var third: int = posmod(cr + (3 if is_m else 4), 12)
		var fifth: int = posmod(cr + 7, 12)
		out.append({
			"symbol": sym,
			"pcs": [cr, third, fifth],
			"primary": bool(sp["primary"]),
			"tonic": bool(sp["tonic"]),
		})
	return out


# ==============================================================================
# 4. OCTAVE TRANSPOSER (PRESERVES RESTS, CLAMPS TO [36, 86])
# ==============================================================================

static func transpose_song_octaves(song: Dictionary, octaves: int) -> Dictionary:
	var out: Dictionary = song.duplicate(true)
	if octaves == 0:
		return out
	var shift: int = octaves * 12

	if out.has("notes") and typeof(out["notes"]) == TYPE_ARRAY:
		var shifted_notes: Array = []
		var raw_notes: Array = out["notes"]
		for raw_n in raw_notes:
			var n: Dictionary = (raw_n as Dictionary).duplicate(true)
			var is_rest: bool = bool(n.get("is_rest", false)) or int(n.get("midi", -1)) < 0
			if is_rest:
				n["midi"] = -1
				n["is_rest"] = true
			else:
				n["midi"] = clampi(int(n["midi"]) + shift, MIN_MIDI, MAX_MIDI)
				if n.has("midis") and typeof(n["midis"]) == TYPE_ARRAY:
					var shifted_m: Array[int] = []
					for raw_m in n["midis"]:
						shifted_m.append(clampi(int(raw_m) + shift, MIN_MIDI, MAX_MIDI))
					n["midis"] = shifted_m
			shifted_notes.append(n)
		out["notes"] = shifted_notes

	if out.has("lh_notes") and typeof(out["lh_notes"]) == TYPE_ARRAY:
		var shifted_lh: Array = []
		var raw_lh: Array = out["lh_notes"]
		for raw_ln in raw_lh:
			var ln: Dictionary = (raw_ln as Dictionary).duplicate(true)
			var is_rest_lh: bool = bool(ln.get("is_rest", false)) or int(ln.get("midi", -1)) < 0
			if is_rest_lh:
				ln["midi"] = -1
				ln["is_rest"] = true
			else:
				ln["midi"] = clampi(int(ln["midi"]) + shift, MIN_MIDI, MAX_MIDI)
				if ln.has("midis") and typeof(ln["midis"]) == TYPE_ARRAY:
					var shifted_lm: Array[int] = []
					for raw_lm in ln["midis"]:
						shifted_lm.append(clampi(int(raw_lm) + shift, MIN_MIDI, MAX_MIDI))
					ln["midis"] = shifted_lm
			shifted_lh.append(ln)
		out["lh_notes"] = shifted_lh

	return out


# ==============================================================================
# 5. PERSISTENCE HELPER (SAVES RECORDED SONG TO user://imported_songs.json)
# ==============================================================================

static func save_recorded_song(
	song: Dictionary,
	save_path: String = SheetMusicScanner.IMPORTED_PATH
) -> Dictionary:
	var clean_title: String = str(song.get("title", "My Recorded Melody")).strip_edges()
	if clean_title.is_empty():
		clean_title = "My Recorded Melody"

	var sid: String = str(song.get("id", "")).strip_edges()
	if sid.is_empty():
		sid = "recorded_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999]

	var clean_notes: Array = []
	var raw_notes: Array = song.get("notes", [])
	var beat_cursor: float = 0.0
	for raw_n in raw_notes:
		var n: Dictionary = raw_n
		var eb: float = float(n["beat"]) if n.has("beat") else beat_cursor
		var dur: float = maxf(0.25, float(n.get("beats", 1.0)))
		var is_rest: bool = bool(n.get("is_rest", false)) or int(n.get("midi", -1)) < 0
		var entry: Dictionary = {
			"beat": eb,
			"midi": -1 if is_rest else clampi(int(n.get("midi", 60)), MIN_MIDI, MAX_MIDI),
			"beats": dur,
			"chord": str(n.get("chord", "C")),
			"is_rest": is_rest,
		}
		if not is_rest and bool(n.get("tied_to_next", false)):
			entry["tied_to_next"] = true
		clean_notes.append(entry)
		beat_cursor = eb + dur

	var key_sig: String = str(song.get("key_signature", "C"))
	var time_sig: String = _normalize_time_signature(str(song.get("time_signature", "4/4")))
	var bpb: int = maxi(2, int(song.get("beats_per_bar", _beats_per_bar_from_ts(time_sig))))
	var bpm_val: int = clampi(int(song.get("bpm", 96)), 40, 220)
	var ks_info: Dictionary = MusicTheory.get_key_signature_info(key_sig)
	var pref_flats: bool = bool(song.get("prefer_flats", bool(ks_info.get("prefer_flats", false))))

	var record: Dictionary = {
		"id": sid,
		"title": clean_title,
		"culture": str(song.get("culture", "My Recorded Melody")),
		"region": "imported",
		"level": clampi(int(song.get("level", 2)), 1, 4),
		"bpm": bpm_val,
		"beats_per_bar": bpb,
		"key_signature": key_sig,
		"time_signature": time_sig,
		"prefer_flats": pref_flats,
		"groove": str(song.get("groove", "ballad_pulse" if bpb == 3 else "pop_four")),
		"scale_tag": str(song.get("scale_tag", "Recorded Melody (%s · %s)" % [get_key_display_name(key_sig), time_sig])),
		"recommended_inst": str(song.get("recommended_inst", MusicTheory.INSTRUMENT_PIANO)),
		"story": str(song.get("story", "Recorded directly in Mulingo and auto-transcribed into sheet music!")),
		"notes": clean_notes,
		"source_type": "recorded",
		"imported": true,
	}

	var existing: Array[Dictionary] = SheetMusicScanner.load_imported_songs(save_path)
	var updated: Array[Dictionary] = [record]
	for item in existing:
		if str(item.get("id", "")) != sid:
			updated.append(item)

	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(updated, "\t"))
		f.close()

	return record


# ==============================================================================
# 6. BUILT-IN 20Hz REALISTIC SAMPLE HUM (FOR QUIET-ROOM DEMO & TESTS!)
# ==============================================================================

# Generates a deterministic 20Hz simulated hummed 4-bar melody in G Major (4/4):
#   Bar 1 (G): G4 (1b), G4 (1b, split via RMS dip!), B4 (0.5b), D5 (0.5b), B4 (1b)
#   Bar 2 (C): C5 (1b), E5 (1b), C5 (2b)
#   Bar 3 (D): D5 (1b), A4 (0.5b), F#4 (0.5b), A4 (1b), [1-beat breath REST]
#   Bar 4 (G): B4 (1b), A4 (1b), G4 (2b half note)
# Includes gentle natural vocal vibrato (±0.08 semitones), a 1-frame vocal transition
# glide blip (filtered by hysteresis), repeated same-pitch G4 -> G4 (split via RMS
# dip & rise), and a 1-beat breath rest containing a tiny 1-frame breath pop (< 0.10s)!
static func build_sample_recording_frames(bpm: float = 96.0) -> Array[Dictionary]:
	var safe_bpm: float = clampf(bpm, 40.0, 220.0)
	var sec_per_beat: float = 60.0 / safe_bpm
	var dt: float = 0.05 # 20Hz mic analysis rate

	# 4-bar phrase blueprint: {b0, b1, midi, reartic_tail}
	var phrase: Array[Dictionary] = [
		# Bar 1 (G)
		{"b0": 0.0, "b1": 1.0, "midi": 67, "reartic_tail": true},   # G4 (1b, dips RMS at tail into repeated G4!)
		{"b0": 1.0, "b1": 2.0, "midi": 67, "reartic_tail": false},  # G4 (1b, repeated same-pitch!)
		{"b0": 2.0, "b1": 2.5, "midi": 71, "reartic_tail": false},  # B4 (eighth)
		{"b0": 2.5, "b1": 3.0, "midi": 74, "reartic_tail": false},  # D5 (eighth)
		{"b0": 3.0, "b1": 4.0, "midi": 71, "reartic_tail": false},  # B4 (quarter)
		# Bar 2 (C)
		{"b0": 4.0, "b1": 5.0, "midi": 72, "reartic_tail": false},  # C5 (quarter)
		{"b0": 5.0, "b1": 6.0, "midi": 76, "reartic_tail": false},  # E5 (quarter)
		{"b0": 6.0, "b1": 8.0, "midi": 72, "reartic_tail": false},  # C5 (half)
		# Bar 3 (D) — followed by 1-beat breath rest at beats 11.0..12.0!
		{"b0": 8.0, "b1": 9.0, "midi": 74, "reartic_tail": false},  # D5 (quarter)
		{"b0": 9.0, "b1": 9.5, "midi": 69, "reartic_tail": false},  # A4 (eighth)
		{"b0": 9.5, "b1": 10.0, "midi": 66, "reartic_tail": false}, # F#4 (eighth)
		{"b0": 10.0, "b1": 11.0, "midi": 69, "reartic_tail": false},# A4 (quarter)
		# Beat 11.0 .. 12.0 is an unvoiced breath gap (becomes 1-beat quarter rest!)
		# Bar 4 (G)
		{"b0": 12.0, "b1": 13.0, "midi": 71, "reartic_tail": false},# B4 (quarter)
		{"b0": 13.0, "b1": 14.0, "midi": 69, "reartic_tail": false},# A4 (quarter)
		{"b0": 14.0, "b1": 16.0, "midi": 67, "reartic_tail": false},# G4 (half)
	]

	var total_sec: float = 16.0 * sec_per_beat
	var num_frames: int = int(round(total_sec / dt))
	var frames: Array[Dictionary] = []

	# Pick one frame right in the middle of the breath rest for an ultra-short (< 0.10s) breath pop
	var rest_mid_frame: int = int(round((11.5 * sec_per_beat) / dt))
	# Pick one transition frame right before beat 2.0 for a 1-frame vocal scoop blip
	var glide_frame: int = maxi(2, int(round((2.0 * sec_per_beat) / dt)) - 1)

	for i in range(num_frames):
		var t: float = float(i) * dt
		var beat_pos: float = t / sec_per_beat

		# Find active blueprint note
		var active: Dictionary = {}
		for raw_item in phrase:
			var item: Dictionary = raw_item
			if beat_pos >= float(item["b0"]) - 0.001 and beat_pos < float(item["b1"]) - 0.001:
				active = item
				break

		if active.is_empty():
			# Unvoiced breath rest (with one tiny 0.05s breath pop that glitch filtering drops!)
			if i == rest_mid_frame:
				frames.append({
					"t": t,
					"detected": true,
					"midi_float": 62.3,
					"rms": 0.05,
				})
			else:
				frames.append({
					"t": t,
					"detected": false,
					"midi_float": -1.0,
					"rms": 0.004,
				})
			continue

		var base_midi: float = float(active["midi"])
		var b0: float = float(active["b0"])
		var b1: float = float(active["b1"])
		var local_b: float = beat_pos - b0
		var note_len_b: float = maxf(0.1, b1 - b0)

		# Gentle natural vocal vibrato + tiny pitch drift (stays comfortably within ±0.10 semitones)
		var vibrato: float = 0.08 * sin(t * TAU * 5.2) + 0.03 * cos(t * TAU * 2.1)
		var midi_f: float = base_midi + vibrato
		var rms_val: float = 0.21 + 0.015 * sin(t * TAU * 3.0)

		# Smooth 2-frame RMS re-articulation dip at end of first G4 so repeated G4 -> G4 splits cleanly!
		if bool(active["reartic_tail"]) and local_b >= note_len_b - (2.0 * dt / sec_per_beat) - 0.01:
			rms_val = 0.042

		# Natural 1-frame pitch slide right before G4 -> B4 jump (filtered by hysteresis!)
		if i == glide_frame:
			midi_f = 69.1

		frames.append({
			"t": t,
			"detected": true,
			"midi_float": midi_f,
			"rms": rms_val,
		})

	return frames


# ==============================================================================
# INTERNAL SEGMENTATION, QUANTIZATION & MATH HELPERS
# ==============================================================================

static func _normalize_and_sort_frames(frames: Array) -> Array[Dictionary]:
	var clean: Array[Dictionary] = []
	for i in range(frames.size()):
		var raw_f: Variant = frames[i]
		if typeof(raw_f) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = raw_f
		var t_val: float = float(d.get("t", float(i) * 0.05))
		var det: bool = bool(d.get("detected", false))
		var mf: float = float(d.get("midi_float", -1.0))
		if mf < 0.0:
			det = false
		var rms_val: float = maxf(0.0, float(d.get("rms", 0.16 if det else 0.0)))
		clean.append({
			"t": t_val,
			"detected": det,
			"midi_float": mf,
			"rms": rms_val,
			"ord": i,
		})

	clean.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta: float = float(a["t"])
		var tb: float = float(b["t"])
		if absf(ta - tb) > 0.00001:
			return ta < tb
		return int(a["ord"]) < int(b["ord"])
	)
	return clean


static func _estimate_frame_dt(clean_frames: Array[Dictionary]) -> float:
	if clean_frames.size() < 2:
		return 0.05
	var dts: Array[float] = []
	for i in range(1, clean_frames.size()):
		var d: float = float(clean_frames[i]["t"]) - float(clean_frames[i - 1]["t"])
		if d > 0.005 and d <= 0.20:
			dts.append(d)
	if dts.is_empty():
		return 0.05
	dts.sort()
	return clampf(dts[int(dts.size() / 2)], 0.02, 0.10)


static func _segment_frames(clean_frames: Array[Dictionary], frame_dt: float) -> Array[Dictionary]:
	var segments: Array[Dictionary] = []

	var cur_frames: Array[Dictionary] = []
	var cur_pitches: Array[float] = []
	var pending: Array[Dictionary] = []

	var seg_peak_rms: float = 0.0
	var dip_armed: bool = false
	var dip_min_rms: float = 999.0
	var last_voiced_t: float = -1.0
	var max_contiguous_gap: float = maxf(frame_dt * 3.2, 0.22)

	for i in range(clean_frames.size()):
		var f: Dictionary = clean_frames[i]
		var f_t: float = float(f["t"])
		var det: bool = bool(f["detected"])
		var mf: float = float(f["midi_float"])
		var rms_val: float = float(f["rms"])

		if not det:
			if not cur_frames.is_empty():
				_flush_active_segment(segments, cur_frames, cur_pitches, pending, frame_dt)
				cur_frames.clear()
				cur_pitches.clear()
				pending.clear()
				seg_peak_rms = 0.0
				dip_armed = false
				dip_min_rms = 999.0
			continue

		# Guard against large sparse timestamp jumps with no explicit unvoiced frame between
		if not cur_frames.is_empty() and last_voiced_t >= 0.0 and (f_t - last_voiced_t) > max_contiguous_gap:
			_flush_active_segment(segments, cur_frames, cur_pitches, pending, frame_dt)
			cur_frames.clear()
			cur_pitches.clear()
			pending.clear()
			seg_peak_rms = 0.0
			dip_armed = false
			dip_min_rms = 999.0

		last_voiced_t = f_t

		if cur_frames.is_empty():
			cur_frames.append(f)
			cur_pitches.append(mf)
			seg_peak_rms = rms_val
			dip_armed = false
			dip_min_rms = rms_val
			continue

		var cur_center: float = _trimmed_median(cur_pitches)
		var pitch_diff: float = absf(mf - cur_center)

		# A. Pitch-change hysteresis (>= 0.72 semitones sustained for >= 2 frames)
		if pitch_diff >= PITCH_SHIFT_SEMITONES:
			if pending.is_empty():
				pending.append(f)
			else:
				var p_ref: float = float(pending[0]["midi_float"])
				if absf(mf - p_ref) < PITCH_SHIFT_SEMITONES:
					pending.append(f)
					if pending.size() >= PITCH_SHIFT_CONFIRM_FRAMES:
						var split_t: float = float(pending[0]["t"])
						_commit_segment(segments, cur_frames, cur_pitches, split_t)
						cur_frames.clear()
						cur_pitches.clear()
						seg_peak_rms = 0.0
						for pf in pending:
							cur_frames.append(pf)
							cur_pitches.append(float(pf["midi_float"]))
							seg_peak_rms = maxf(seg_peak_rms, float(pf["rms"]))
						pending.clear()
						dip_armed = false
						dip_min_rms = seg_peak_rms
				else:
					# Intermediate glide frame didn't sustain — track the new pitch target
					pending.clear()
					pending.append(f)
			continue

		# Pitch returned within hysteresis band: discard any 1-frame glitch in pending
		if not pending.is_empty():
			pending.clear()

		# B. RMS re-articulation onset detection (splits repeated same-pitch notes!)
		var seg_dur_so_far: float = f_t - float(cur_frames[0]["t"])
		if dip_armed and seg_dur_so_far >= MIN_REARTIC_SEG_SEC and cur_frames.size() >= 2:
			var rose_enough: bool = (
				rms_val >= dip_min_rms * RMS_RISE_RATIO
				and (rms_val - dip_min_rms) >= RMS_MIN_RISE_DELTA
				and rms_val >= seg_peak_rms * RMS_REATTACK_PEAK_FLOOR
			)
			if rose_enough:
				_commit_segment(segments, cur_frames, cur_pitches, f_t)
				cur_frames.clear()
				cur_pitches.clear()
				cur_frames.append(f)
				cur_pitches.append(mf)
				seg_peak_rms = rms_val
				dip_armed = false
				dip_min_rms = rms_val
				continue

		# Same note continues — append frame and update RMS envelope tracker
		cur_frames.append(f)
		cur_pitches.append(mf)
		if rms_val > seg_peak_rms:
			seg_peak_rms = rms_val
			dip_armed = false
			dip_min_rms = rms_val
		elif seg_peak_rms >= RMS_MIN_PEAK and rms_val <= seg_peak_rms * RMS_DIP_RATIO:
			if not dip_armed:
				dip_armed = true
				dip_min_rms = rms_val
			else:
				dip_min_rms = minf(dip_min_rms, rms_val)
		elif dip_armed:
			dip_min_rms = minf(dip_min_rms, rms_val)

	if not cur_frames.is_empty():
		_flush_active_segment(segments, cur_frames, cur_pitches, pending, frame_dt)

	return segments


static func _flush_active_segment(
	segments: Array[Dictionary],
	cur_frames: Array[Dictionary],
	cur_pitches: Array[float],
	pending: Array[Dictionary],
	frame_dt: float
) -> void:
	if pending.size() >= PITCH_SHIFT_CONFIRM_FRAMES:
		var split_t: float = float(pending[0]["t"])
		_commit_segment(segments, cur_frames, cur_pitches, split_t)
		var p_pitches: Array[float] = []
		for pf in pending:
			p_pitches.append(float(pf["midi_float"]))
		var p_end: float = float(pending[pending.size() - 1]["t"]) + frame_dt
		_commit_segment(segments, pending, p_pitches, p_end)
	else:
		var end_t: float = float(cur_frames[cur_frames.size() - 1]["t"]) + frame_dt
		_commit_segment(segments, cur_frames, cur_pitches, end_t)


static func _commit_segment(
	segments: Array[Dictionary],
	seg_frames: Array[Dictionary],
	seg_pitches: Array[float],
	end_t: float
) -> void:
	if seg_frames.is_empty() or seg_pitches.is_empty():
		return
	var start_t: float = float(seg_frames[0]["t"])
	var dur_sec: float = end_t - start_t
	# Glitch/glide filter: drop ultra-short transition blips < 0.10s
	if dur_sec + 0.001 < MIN_NOTE_SEC:
		return
	var med_pitch: float = _trimmed_median(seg_pitches)
	var midi_int: int = clampi(int(round(med_pitch)), MIN_MIDI, MAX_MIDI)
	segments.append({
		"start_t": start_t,
		"end_t": end_t,
		"dur_sec": dur_sec,
		"midi": midi_int,
	})


static func _trimmed_median(values: Array[float]) -> float:
	if values.is_empty():
		return 60.0
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var n: int = sorted.size()
	if n >= 5:
		var trim: int = int(floor(float(n) * 0.15))
		if trim > 0 and (n - 2 * trim) >= 1:
			sorted = sorted.slice(trim, n - trim)
			n = sorted.size()
	var mid: int = int(n / 2)
	if (n % 2) == 1:
		return sorted[mid]
	return 0.5 * (sorted[mid - 1] + sorted[mid])


static func _quantize_segments(
	segments: Array[Dictionary],
	bpm: float,
	step: float
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if segments.is_empty():
		return out

	var sec_per_beat: float = 60.0 / maxf(40.0, bpm)
	var t0: float = float(segments[0]["start_t"])
	var allowed: Array = NOTE_VALUES_QUARTER if step >= 0.75 else NOTE_VALUES_EIGHTH

	# Precompute quantized start beat & raw sounding duration for each segment
	var q_starts: Array[float] = []
	var raw_durs: Array[float] = []
	var raw_gaps: Array[float] = []

	for i in range(segments.size()):
		var seg: Dictionary = segments[i]
		var s_beat: float = (float(seg["start_t"]) - t0) / sec_per_beat
		var e_beat: float = (float(seg["end_t"]) - t0) / sec_per_beat
		var qs: float = maxf(0.0, round(s_beat / step) * step)
		q_starts.append(qs)
		raw_durs.append(maxf(step * 0.5, e_beat - s_beat))
		if i + 1 < segments.size():
			var next_seg: Dictionary = segments[i + 1]
			var gap_b: float = maxf(0.0, (float(next_seg["start_t"]) - float(seg["end_t"])) / sec_per_beat)
			raw_gaps.append(gap_b)
		else:
			raw_gaps.append(0.0)

	var cursor: float = 0.0
	for i in range(segments.size()):
		var seg: Dictionary = segments[i]
		var midi_val: int = int(seg["midi"])
		var start_b: float = maxf(cursor, q_starts[i])

		# Insert rests if cursor is behind start_b by >= 0.5 beats
		var pre_gap: float = start_b - cursor
		if pre_gap >= MIN_REST_BEATS - 0.001:
			cursor = _append_rests(out, cursor, pre_gap, step)
		elif pre_gap > 0.001:
			start_b = cursor

		if i + 1 < segments.size():
			var next_qs: float = maxf(start_b + step, q_starts[i + 1])
			var raw_gap: float = raw_gaps[i]
			var slot: float = next_qs - start_b

			if raw_gap >= MIN_REST_BEATS - 0.02 and slot >= step + MIN_REST_BEATS:
				# Real breath/pause between notes: quantize sounding note duration, leave room for rest!
				var max_note_dur: float = maxf(step, slot - MIN_REST_BEATS)
				var chosen_dur: float = _snap_duration(minf(raw_durs[i], max_note_dur), allowed)
				if chosen_dur > max_note_dur + 0.001:
					chosen_dur = _snap_duration_le(max_note_dur, allowed, step)
				cursor = _append_pitched_note(out, start_b, chosen_dur, midi_val, allowed)
				var rest_len: float = next_qs - cursor
				if rest_len >= MIN_REST_BEATS - 0.001:
					cursor = _append_rests(out, cursor, rest_len, step)
			else:
				# Legato / normal articulation (gap < 0.5 beats): fill cleanly up to next note onset!
				cursor = _append_pitched_note(out, start_b, slot, midi_val, allowed)
		else:
			# Final note: snap its own sounding duration cleanly onto standard musical values
			var final_dur: float = _snap_duration(raw_durs[i], allowed)
			cursor = _append_pitched_note(out, start_b, final_dur, midi_val, allowed)

	return out


static func _append_pitched_note(
	out: Array[Dictionary],
	start_beat: float,
	total_beats: float,
	midi_val: int,
	allowed: Array
) -> float:
	var rem: float = maxf(float(allowed[0]), round(total_beats * 2.0) * 0.5)
	# Single clean note when total_beats matches an exact allowed musical value
	for raw_v in allowed:
		var v: float = float(raw_v)
		if absf(rem - v) < 0.01:
			out.append({
				"beat": start_beat,
				"midi": midi_val,
				"beats": v,
				"is_rest": false,
				"chord": "C",
			})
			return start_beat + v

	# If duration is an unusual composite (e.g. 2.5 beats or > 4.0 beats), split with ties!
	var cur: float = start_beat
	var parts: Array[float] = []
	while rem > 0.01:
		var chunk: float = _snap_duration_le(rem, allowed, float(allowed[0]))
		parts.append(chunk)
		rem -= chunk
		if rem < float(allowed[0]) - 0.01:
			break

	for idx in range(parts.size()):
		var d: float = parts[idx]
		var entry: Dictionary = {
			"beat": cur,
			"midi": midi_val,
			"beats": d,
			"is_rest": false,
			"chord": "C",
		}
		if idx < parts.size() - 1:
			entry["tied_to_next"] = true
		out.append(entry)
		cur += d
	return cur


static func _append_rests(
	out: Array[Dictionary],
	start_beat: float,
	gap_beats: float,
	step: float
) -> float:
	var min_unit: float = 1.0 if step >= 0.75 else 0.5
	var rem: float = floor((gap_beats + 0.01) / min_unit) * min_unit
	var cur: float = start_beat
	while rem >= min_unit - 0.01:
		var picked: float = min_unit
		for raw_rv in REST_VALUES:
			var rv: float = float(raw_rv)
			if rv >= min_unit - 0.01 and rv <= rem + 0.01:
				picked = rv
				break
		out.append({
			"beat": cur,
			"midi": -1,
			"beats": picked,
			"is_rest": true,
			"chord": "C",
		})
		cur += picked
		rem -= picked
	return cur


static func _snap_duration(raw_beats: float, allowed: Array) -> float:
	var best: float = float(allowed[0])
	var best_err: float = 1.0e9
	for raw_v in allowed:
		var v: float = float(raw_v)
		var err: float = absf(raw_beats - v)
		if err < best_err:
			best_err = err
			best = v
	return best


static func _snap_duration_le(max_beats: float, allowed: Array, fallback_min: float) -> float:
	var chosen: float = fallback_min
	for raw_v in allowed:
		var v: float = float(raw_v)
		if v <= max_beats + 0.01:
			chosen = v
	return chosen


static func _normalize_time_signature(ts: String) -> String:
	var clean: String = ts.strip_edges()
	if clean == "3/4" or clean == "2/4" or clean == "6/8" or clean == "4/4":
		return clean
	return "4/4"


static func _beats_per_bar_from_ts(ts: String) -> int:
	if ts == "3/4":
		return 3
	if ts == "2/4":
		return 2
	if ts == "6/8":
		return 3
	return 4

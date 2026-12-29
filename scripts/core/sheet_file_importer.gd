class_name SheetFileImporter
extends RefCounted

# Pure-GDScript 100% offline sheet-music file importer for Mulingo.
# Supports:
#   - MusicXML (.musicxml, .xml) via Godot's built-in XMLParser
#   - Compressed MusicXML (.mxl) via Godot's built-in ZIPReader + XMLParser
#   - Standard MIDI Files (.mid, .midi) Format 0 & Format 1 via pure-GDScript binary SMF parser
# Converts imported scores into Songbook-compatible songs (RH melody `notes` + LH bass `lh_notes`,
# key signature, time signature, BPM, rests, ties, chord symbols) and saves to user://imported_songs.json!

const MAX_EVENTS_PER_HAND := 2000

const STEP_TO_SEMITONE := {
	"C": 0,
	"D": 2,
	"E": 4,
	"F": 5,
	"G": 7,
	"A": 9,
	"B": 11,
}

const QUANTIZE_DURATIONS := [0.5, 1.0, 1.5, 2.0, 3.0, 4.0]


# ==============================================================================
# PUBLIC UNIFIED API
# ==============================================================================

static func import_file(file_path: String) -> Dictionary:
	var clean_path: String = file_path.strip_edges()
	if clean_path.is_empty():
		return {"ok": false, "error": "No file path provided.", "song": {}}
	if not FileAccess.file_exists(clean_path):
		return {"ok": false, "error": "File not found: %s" % clean_path, "song": {}}

	var ext: String = clean_path.get_extension().to_lower()
	var base_name: String = clean_path.get_file().get_basename().replace("_", " ").replace("-", " ").strip_edges()
	var fallback_title: String = base_name if not base_name.is_empty() else "Imported Sheet Music"

	match ext:
		"musicxml", "xml":
			var f := FileAccess.open(clean_path, FileAccess.READ)
			if f == null:
				return {"ok": false, "error": "Could not open MusicXML file.", "song": {}}
			var xml_text: String = f.get_as_text()
			f.close()
			return parse_musicxml_string(xml_text, fallback_title)
		"mxl":
			return parse_mxl_file(clean_path, fallback_title)
		"mid", "midi":
			var fm := FileAccess.open(clean_path, FileAccess.READ)
			if fm == null:
				return {"ok": false, "error": "Could not open MIDI file.", "song": {}}
			var raw_bytes: PackedByteArray = fm.get_buffer(fm.get_length())
			fm.close()
			return parse_midi_bytes(raw_bytes, fallback_title)
		_:
			return {
				"ok": false,
				"error": "Unsupported sheet file '.%s'. Use .musicxml, .xml, .mxl, .mid, or .midi." % ext,
				"song": {},
			}


static func parse_mxl_file(file_path: String, fallback_title: String = "Imported MusicXML") -> Dictionary:
	var zip := ZIPReader.new()
	var err: Error = zip.open(file_path)
	if err != OK:
		return {"ok": false, "error": "Could not open compressed .mxl archive.", "song": {}}

	var target_entry: String = ""

	# Standard MXL spec: read META-INF/container.xml -> <rootfile full-path="..."/>
	if zip.file_exists("META-INF/container.xml", false):
		var container_bytes: PackedByteArray = zip.read_file("META-INF/container.xml", false)
		target_entry = _extract_mxl_rootfile(container_bytes)

	# Fallback: first non-META-INF .musicxml or .xml entry inside the archive
	if target_entry.is_empty() or not zip.file_exists(target_entry, false):
		var entries: PackedStringArray = zip.get_files()
		for i in range(entries.size()):
			var entry: String = entries[i]
			var low: String = entry.to_lower()
			if low.begins_with("meta-inf/") or low.begins_with("__macosx/"):
				continue
			if low.ends_with(".musicxml") or low.ends_with(".xml"):
				target_entry = entry
				break

	if target_entry.is_empty():
		zip.close()
		return {"ok": false, "error": "No MusicXML score found inside .mxl archive.", "song": {}}

	var xml_bytes: PackedByteArray = zip.read_file(target_entry, false)
	zip.close()
	if xml_bytes.is_empty():
		return {"ok": false, "error": "MusicXML entry inside .mxl archive was empty.", "song": {}}

	var xml_text: String = xml_bytes.get_string_from_utf8()
	var res: Dictionary = parse_musicxml_string(xml_text, fallback_title)
	if bool(res.get("ok", false)):
		var song: Dictionary = res["song"]
		song["source_format"] = "mxl"
		song["culture"] = "Imported MusicXML"
	return res


static func _extract_mxl_rootfile(container_bytes: PackedByteArray) -> String:
	if container_bytes.is_empty():
		return ""
	var parser := XMLParser.new()
	if parser.open_buffer(container_bytes) != OK:
		return ""
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			if parser.get_node_name().to_lower() == "rootfile":
				if parser.has_attribute("full-path"):
					var fp: String = parser.get_named_attribute_value("full-path").strip_edges()
					if not fp.is_empty():
						return fp
	return ""


# ==============================================================================
# A. MUSICXML (.musicxml / .xml) PARSER
# ==============================================================================

static func parse_musicxml_string(xml_text: String, fallback_title: String = "Imported MusicXML") -> Dictionary:
	var trimmed: String = xml_text.strip_edges()
	if trimmed.is_empty():
		return {"ok": false, "error": "MusicXML text is empty.", "song": {}}

	var parser := XMLParser.new()
	var open_err: Error = parser.open_buffer(trimmed.to_utf8_buffer())
	if open_err != OK:
		return {"ok": false, "error": "Could not parse XML buffer.", "song": {}}

	var work_title: String = ""
	var movement_title: String = ""

	var key_sig: String = "C"
	var key_found: bool = false
	var time_sig: String = "4/4"
	var time_found: bool = false
	var beats_per_bar: int = 4
	var bpm: int = 96
	var tempo_found: bool = false

	# Part & measure timeline tracking
	var part_idx: int = -1
	var divisions: int = 1
	var measure_start_beat: float = 0.0
	var measure_max_beat: float = 0.0
	var cursor_beats: float = 0.0
	var last_note_start_beat: float = 0.0

	# Collected raw events per part & staff
	# Each raw event: {part, staff, voice, beat, dur, midi, is_rest, tie_start, tie_stop}
	var raw_events: Array[Dictionary] = []
	var harmonies: Array[Dictionary] = []

	# Element parse state
	var tag_stack: Array[String] = []
	var text_buf: String = ""

	var in_key: bool = false
	var key_fifths: int = 0
	var key_mode: String = "major"

	var in_time: bool = false
	var time_beats: int = 4
	var time_beat_type: int = 4

	var in_metronome: bool = false
	var metro_unit: String = "quarter"
	var metro_dotted: bool = false
	var metro_per_min: float = 0.0

	var in_harmony: bool = false
	var harm_root_step: String = ""
	var harm_root_alter: int = 0
	var harm_kind: String = "major"
	var harm_kind_text: String = ""

	var in_note: bool = false
	var cur_note: Dictionary = {}
	var in_backup: bool = false
	var in_forward: bool = false
	var bf_duration: int = 0

	var saw_score_element: bool = false

	while parser.read() == OK:
		var nt: int = parser.get_node_type()
		if nt == XMLParser.NODE_ELEMENT:
			var tag: String = parser.get_node_name().to_lower()
			var is_empty: bool = parser.is_empty()
			text_buf = ""

			if tag == "score-partwise" or tag == "score-timewise" or tag == "part" or tag == "measure":
				saw_score_element = true

			if tag == "part":
				part_idx += 1
				divisions = 1
				measure_start_beat = 0.0
				measure_max_beat = 0.0
				cursor_beats = 0.0
				last_note_start_beat = 0.0
			elif tag == "measure":
				cursor_beats = measure_start_beat
				measure_max_beat = measure_start_beat
				last_note_start_beat = measure_start_beat
			elif tag == "key":
				in_key = true
				key_fifths = 0
				key_mode = "major"
			elif tag == "time":
				in_time = true
				time_beats = 4
				time_beat_type = 4
			elif tag == "sound":
				if not tempo_found and parser.has_attribute("tempo"):
					var t_val: float = float(parser.get_named_attribute_value("tempo"))
					if t_val >= 20.0 and t_val <= 320.0:
						bpm = clampi(int(round(t_val)), 40, 220)
						tempo_found = true
			elif tag == "metronome":
				in_metronome = true
				metro_unit = "quarter"
				metro_dotted = false
				metro_per_min = 0.0
			elif tag == "beat-unit-dot" and in_metronome:
				metro_dotted = true
			elif tag == "harmony":
				in_harmony = true
				harm_root_step = ""
				harm_root_alter = 0
				harm_kind = "major"
				harm_kind_text = ""
			elif tag == "kind" and in_harmony:
				if parser.has_attribute("text"):
					harm_kind_text = parser.get_named_attribute_value("text").strip_edges()
			elif tag == "backup":
				in_backup = true
				bf_duration = 0
			elif tag == "forward":
				in_forward = true
				bf_duration = 0
			elif tag == "note":
				in_note = true
				cur_note = {
					"has_pitch": false,
					"step": "C",
					"alter": 0,
					"octave": 4,
					"is_rest": false,
					"measure_rest": false,
					"is_unpitched": false,
					"is_chord": false,
					"is_grace": false,
					"duration": 0,
					"staff": 1,
					"voice": 1,
					"tie_start": false,
					"tie_stop": false,
				}
			elif in_note:
				if tag == "chord":
					cur_note["is_chord"] = true
				elif tag == "rest":
					cur_note["is_rest"] = true
					if parser.has_attribute("measure") and parser.get_named_attribute_value("measure").to_lower() == "yes":
						cur_note["measure_rest"] = true
				elif tag == "unpitched":
					cur_note["is_unpitched"] = true
				elif tag == "grace":
					cur_note["is_grace"] = true
				elif tag == "pitch":
					cur_note["has_pitch"] = true
				elif tag == "tie" or tag == "tied":
					if parser.has_attribute("type"):
						var t_type: String = parser.get_named_attribute_value("type").to_lower()
						if t_type == "start":
							cur_note["tie_start"] = true
						elif t_type == "stop":
							cur_note["tie_stop"] = true

			if not is_empty:
				tag_stack.append(tag)
			else:
				# Self-closing container elements still need cleanup if encountered
				if tag == "note":
					in_note = false
				elif tag == "key":
					in_key = false
				elif tag == "time":
					in_time = false
				elif tag == "harmony":
					in_harmony = false
				elif tag == "backup":
					in_backup = false
				elif tag == "forward":
					in_forward = false
				elif tag == "metronome":
					in_metronome = false

		elif nt == XMLParser.NODE_TEXT:
			text_buf += parser.get_node_data()

		elif nt == XMLParser.NODE_ELEMENT_END:
			var end_tag: String = parser.get_node_name().to_lower()
			var txt: String = text_buf.strip_edges()

			if end_tag == "work-title" and not txt.is_empty():
				work_title = txt
			elif end_tag == "movement-title" and not txt.is_empty():
				movement_title = txt
			elif end_tag == "divisions" and not txt.is_empty():
				divisions = maxi(1, int(txt))
			elif in_key:
				if end_tag == "fifths" and not txt.is_empty():
					key_fifths = int(txt)
				elif end_tag == "mode" and not txt.is_empty():
					key_mode = txt.to_lower()
				elif end_tag == "key":
					in_key = false
					if not key_found:
						key_sig = _fifths_to_key_signature(key_fifths, key_mode == "minor")
						key_found = true
			elif in_time:
				if end_tag == "beats" and not txt.is_empty():
					time_beats = maxi(1, int(txt))
				elif end_tag == "beat-type" and not txt.is_empty():
					time_beat_type = maxi(1, int(txt))
				elif end_tag == "time":
					in_time = false
					if not time_found:
						time_sig = "%d/%d" % [time_beats, time_beat_type]
						beats_per_bar = _compute_beats_per_bar(time_beats, time_beat_type)
						time_found = true
			elif in_metronome:
				if end_tag == "beat-unit" and not txt.is_empty():
					metro_unit = txt.to_lower()
				elif end_tag == "per-minute" and not txt.is_empty():
					metro_per_min = float(txt)
				elif end_tag == "metronome":
					in_metronome = false
					if not tempo_found and metro_per_min >= 20.0:
						var mult: float = 1.0
						if metro_unit == "half":
							mult = 2.0
						elif metro_unit == "eighth":
							mult = 0.5
						elif metro_unit == "whole":
							mult = 4.0
						if metro_dotted:
							mult *= 1.5
						bpm = clampi(int(round(metro_per_min * mult)), 40, 220)
						tempo_found = true
			elif in_harmony:
				if end_tag == "root-step" and not txt.is_empty():
					harm_root_step = txt.to_upper()
				elif end_tag == "root-alter" and not txt.is_empty():
					harm_root_alter = int(round(float(txt)))
				elif end_tag == "kind" and not txt.is_empty():
					harm_kind = txt.to_lower()
				elif end_tag == "harmony":
					in_harmony = false
					var sym: String = _build_chord_symbol(harm_root_step, harm_root_alter, harm_kind, harm_kind_text)
					if not sym.is_empty():
						harmonies.append({"beat": cursor_beats, "chord": sym})
			elif in_backup:
				if end_tag == "duration" and not txt.is_empty():
					bf_duration = maxi(0, int(txt))
				elif end_tag == "backup":
					in_backup = false
					var back_beats: float = float(bf_duration) / float(maxi(1, divisions))
					cursor_beats = maxf(measure_start_beat, cursor_beats - back_beats)
					last_note_start_beat = cursor_beats
			elif in_forward:
				if end_tag == "duration" and not txt.is_empty():
					bf_duration = maxi(0, int(txt))
				elif end_tag == "forward":
					in_forward = false
					var fwd_beats: float = float(bf_duration) / float(maxi(1, divisions))
					cursor_beats += fwd_beats
					measure_max_beat = maxf(measure_max_beat, cursor_beats)
					last_note_start_beat = cursor_beats
			elif in_note:
				if end_tag == "step" and not txt.is_empty():
					cur_note["step"] = txt.to_upper()
				elif end_tag == "alter" and not txt.is_empty():
					cur_note["alter"] = int(round(float(txt)))
				elif end_tag == "octave" and not txt.is_empty():
					cur_note["octave"] = int(txt)
				elif end_tag == "duration" and not txt.is_empty():
					cur_note["duration"] = maxi(0, int(txt))
				elif end_tag == "staff" and not txt.is_empty():
					cur_note["staff"] = maxi(1, int(txt))
				elif end_tag == "voice" and not txt.is_empty():
					cur_note["voice"] = maxi(1, int(txt))
				elif end_tag == "note":
					in_note = false
					if not bool(cur_note["is_grace"]):
						var raw_dur_ticks: int = int(cur_note["duration"])
						var dur_beats: float = float(raw_dur_ticks) / float(maxi(1, divisions))
						if dur_beats <= 0.0 and bool(cur_note["is_rest"]) and bool(cur_note["measure_rest"]):
							dur_beats = float(beats_per_bar)
						if dur_beats > 0.0:
							var is_chord: bool = bool(cur_note["is_chord"])
							var start_b: float = last_note_start_beat if is_chord else cursor_beats
							if not is_chord:
								last_note_start_beat = start_b
								cursor_beats += dur_beats
							measure_max_beat = maxf(measure_max_beat, start_b + dur_beats)

							var is_rest: bool = bool(cur_note["is_rest"])
							var midi_val: int = -1
							if not is_rest and bool(cur_note["has_pitch"]):
								var step_str: String = str(cur_note["step"])
								var base_pc: int = int(STEP_TO_SEMITONE.get(step_str, 0))
								var oct_v: int = int(cur_note["octave"])
								var alt_v: int = int(cur_note["alter"])
								midi_val = clampi((oct_v + 1) * 12 + base_pc + alt_v, 21, 108)
							elif not is_rest and bool(cur_note["is_unpitched"]):
								# Skip unpitched percussion elements
								midi_val = -2

							if midi_val != -2 and (is_rest or midi_val >= 0):
								raw_events.append({
									"part": maxi(0, part_idx),
									"staff": int(cur_note["staff"]),
									"voice": int(cur_note["voice"]),
									"beat": start_b,
									"dur": dur_beats,
									"midi": -1 if is_rest else midi_val,
									"is_rest": is_rest,
									"tie_start": bool(cur_note["tie_start"]),
									"tie_stop": bool(cur_note["tie_stop"]),
								})

			if end_tag == "measure":
				if measure_max_beat > measure_start_beat + 0.001:
					measure_start_beat = measure_max_beat
				else:
					measure_start_beat += float(beats_per_bar)

			if not tag_stack.is_empty() and tag_stack[tag_stack.size() - 1] == end_tag:
				tag_stack.pop_back()
			text_buf = ""

	if not saw_score_element and raw_events.is_empty():
		return {"ok": false, "error": "Input does not appear to be valid MusicXML.", "song": {}}

	# Partition events into RH (staff 1 of part 0) and LH (staff 2 of part 0, or part 1 if no staff 2!)
	var rh_raw: Array[Dictionary] = []
	var lh_raw: Array[Dictionary] = []
	var has_part0_staff2: bool = false
	var has_part1_staff2: bool = false
	for ev in raw_events:
		if int(ev["part"]) == 0 and int(ev["staff"]) >= 2 and not bool(ev["is_rest"]):
			has_part0_staff2 = true
		elif int(ev["part"]) == 1 and int(ev["staff"]) >= 2 and not bool(ev["is_rest"]):
			has_part1_staff2 = true

	for ev in raw_events:
		var p_i: int = int(ev["part"])
		var s_i: int = int(ev["staff"])
		if p_i == 0:
			if s_i <= 1:
				rh_raw.append(ev)
			else:
				lh_raw.append(ev)
		elif p_i == 1 and not has_part0_staff2:
			if not has_part1_staff2 or s_i >= 2:
				lh_raw.append(ev)

	# If RH has zero pitched notes but LH has pitched notes (e.g. solo bass-clef piece), promote LH to RH
	if not _has_pitched_notes(rh_raw) and _has_pitched_notes(lh_raw):
		rh_raw = lh_raw
		lh_raw = []

	if not _has_pitched_notes(rh_raw):
		return {"ok": false, "error": "No playable notes found in MusicXML score.", "song": {}}

	harmonies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["beat"]) < float(b["beat"])
	)

	var lh_notes: Array[Dictionary] = []
	if _has_pitched_notes(lh_raw):
		lh_notes = _assemble_hand_timeline(lh_raw, true, harmonies, [], true)

	var rh_notes: Array[Dictionary] = _assemble_hand_timeline(rh_raw, false, harmonies, lh_notes, true)

	var title: String = work_title if not work_title.is_empty() else (
		movement_title if not movement_title.is_empty() else fallback_title
	)
	var song: Dictionary = _build_song_dict(
		title,
		"musicxml",
		key_sig,
		time_sig,
		beats_per_bar,
		bpm,
		rh_notes,
		lh_notes
	)
	return {"ok": true, "error": "", "song": song}


# ==============================================================================
# B. STANDARD MIDI FILE (.mid / .midi) FORMAT 0 & FORMAT 1 PARSER
# ==============================================================================

static func parse_midi_bytes(bytes: PackedByteArray, fallback_title: String = "Imported MIDI") -> Dictionary:
	if bytes.size() < 14:
		return {"ok": false, "error": "MIDI file is too short or empty.", "song": {}}

	# Verify 'MThd' magic header
	if bytes[0] != 0x4D or bytes[1] != 0x54 or bytes[2] != 0x68 or bytes[3] != 0x64:
		return {"ok": false, "error": "Invalid MIDI header (expected 'MThd').", "song": {}}

	var header_len: int = _read_u32_be(bytes, 4)
	if header_len < 6 or 8 + header_len > bytes.size():
		return {"ok": false, "error": "Corrupt MIDI header length.", "song": {}}

	var _smf_format: int = _read_u16_be(bytes, 8)
	var _num_tracks: int = _read_u16_be(bytes, 10)
	var division: int = _read_u16_be(bytes, 12)
	var ticks_per_quarter: int = 480
	if (division & 0x8000) == 0:
		ticks_per_quarter = maxi(1, division)
	else:
		# SMPTE timecode division fallback (approximate quarter note at 120 BPM)
		var fps_raw: int = (division >> 8) & 0xFF
		var fps: int = absi(fps_raw - 256)
		var tpf: int = division & 0xFF
		ticks_per_quarter = maxi(1, int(round(float(fps * tpf) * 0.5)))

	var bpm: int = 96
	var tempo_found: bool = false
	var time_sig: String = "4/4"
	var time_found: bool = false
	var beats_per_bar: int = 4
	var key_sig: String = "C"
	var key_found: bool = false
	var song_title: String = ""
	var track_names: Array[String] = []

	# Per-track parsed notes: Array of {track, ch, midi, start_tick, end_tick, vel}
	var all_notes_by_track: Array = []
	var track_idx: int = 0
	var pos: int = 8 + header_len

	while pos + 8 <= bytes.size():
		var c0: int = int(bytes[pos])
		var c1: int = int(bytes[pos + 1])
		var c2: int = int(bytes[pos + 2])
		var c3: int = int(bytes[pos + 3])
		var chunk_len: int = _read_u32_be(bytes, pos + 4)
		var chunk_start: int = pos + 8
		var chunk_end: int = mini(bytes.size(), chunk_start + chunk_len)
		pos = chunk_end

		# Skip non-MTrk chunks
		if c0 != 0x4D or c1 != 0x54 or c2 != 0x72 or c3 != 0x6B:
			continue

		var p: int = chunk_start
		var abs_tick: int = 0
		var running_status: int = 0
		var active_map: Dictionary = {} # "ch:note" -> Array[{start_tick, vel}]
		var track_notes: Array[Dictionary] = []
		var this_track_name: String = ""

		while p < chunk_end:
			var vlq_res: Array = _read_vlq(bytes, p, chunk_end)
			var delta: int = int(vlq_res[0])
			p = int(vlq_res[1])
			abs_tick += delta
			if p >= chunk_end:
				break

			var status: int = int(bytes[p])
			if (status & 0x80) != 0:
				p += 1
				if status < 0xF0:
					running_status = status
			else:
				if running_status == 0:
					break
				status = running_status

			if status == 0xFF:
				# Meta event
				if p >= chunk_end:
					break
				var meta_type: int = int(bytes[p])
				p += 1
				var mlen_res: Array = _read_vlq(bytes, p, chunk_end)
				var mlen: int = int(mlen_res[0])
				p = int(mlen_res[1])
				var m_end: int = mini(chunk_end, p + mlen)

				if meta_type == 0x2F:
					# End of Track
					p = m_end
					break
				elif meta_type == 0x03 and m_end > p:
					var tname: String = bytes.slice(p, m_end).get_string_from_utf8().strip_edges()
					if not tname.is_empty():
						this_track_name = tname
						if track_idx == 0 and song_title.is_empty():
							song_title = tname
				elif meta_type == 0x51 and not tempo_found and (m_end - p) >= 3:
					var usec: int = (int(bytes[p]) << 16) | (int(bytes[p + 1]) << 8) | int(bytes[p + 2])
					if usec > 0:
						bpm = clampi(int(round(60000000.0 / float(usec))), 40, 220)
						tempo_found = true
				elif meta_type == 0x58 and not time_found and (m_end - p) >= 2:
					var num: int = maxi(1, int(bytes[p]))
					var den_pow: int = clampi(int(bytes[p + 1]), 0, 5)
					var den: int = 1 << den_pow
					time_sig = "%d/%d" % [num, den]
					beats_per_bar = _compute_beats_per_bar(num, den)
					time_found = true
				elif meta_type == 0x59 and not key_found and (m_end - p) >= 2:
					var sf_raw: int = int(bytes[p])
					var sf_signed: int = sf_raw - 256 if sf_raw >= 128 else sf_raw
					var is_minor: bool = int(bytes[p + 1]) == 1
					key_sig = _fifths_to_key_signature(sf_signed, is_minor)
					key_found = true

				p = m_end
				continue

			if status == 0xF0 or status == 0xF7:
				# SysEx event
				var slen_res: Array = _read_vlq(bytes, p, chunk_end)
				var slen: int = int(slen_res[0])
				p = mini(chunk_end, int(slen_res[1]) + slen)
				continue

			var cmd: int = status & 0xF0
			var ch: int = status & 0x0F

			if cmd == 0x90 or cmd == 0x80:
				if p + 2 > chunk_end:
					break
				var note_num: int = clampi(int(bytes[p]), 0, 127)
				var vel: int = int(bytes[p + 1])
				p += 2

				# Ignore General MIDI percussion channel (channel 10 -> zero-based 9)
				if ch == 9:
					continue

				var key_id: String = "%d:%d" % [ch, note_num]
				if cmd == 0x90 and vel > 0:
					if not active_map.has(key_id):
						active_map[key_id] = []
					var stack: Array = active_map[key_id]
					stack.append({"start_tick": abs_tick, "vel": vel})
				else:
					if active_map.has(key_id):
						var stack_off: Array = active_map[key_id]
						if not stack_off.is_empty():
							var on_ev: Dictionary = stack_off.pop_front()
							var st_tick: int = int(on_ev["start_tick"])
							track_notes.append({
								"track": track_idx,
								"ch": ch,
								"midi": note_num,
								"start_tick": st_tick,
								"end_tick": maxi(st_tick + 1, abs_tick),
								"vel": int(on_ev["vel"]),
							})
			elif cmd == 0xA0 or cmd == 0xB0 or cmd == 0xE0:
				p = mini(chunk_end, p + 2)
			elif cmd == 0xC0 or cmd == 0xD0:
				p = mini(chunk_end, p + 1)
			else:
				break

		# Flush any still-open notes at end of track
		for raw_k in active_map.keys():
			var k_str: String = str(raw_k)
			var parts: PackedStringArray = k_str.split(":")
			var f_ch: int = int(parts[0])
			var f_note: int = int(parts[1])
			var leftover: Array = active_map[k_str]
			for raw_on in leftover:
				var on_d: Dictionary = raw_on
				var st_t: int = int(on_d["start_tick"])
				track_notes.append({
					"track": track_idx,
					"ch": f_ch,
					"midi": f_note,
					"start_tick": st_t,
					"end_tick": st_t + ticks_per_quarter,
					"vel": int(on_d["vel"]),
				})

		track_names.append(this_track_name)
		if not track_notes.is_empty():
			all_notes_by_track.append(track_notes)
		track_idx += 1

	if all_notes_by_track.is_empty():
		return {"ok": false, "error": "No melodic notes found in MIDI file.", "song": {}}

	# Choose title: Track 0 name, else first non-generic track name, else fallback_title
	if song_title.is_empty():
		for raw_tn in track_names:
			var tn: String = str(raw_tn).strip_edges()
			var tlow: String = tn.to_lower()
			if not tn.is_empty() and tlow != "right hand" and tlow != "left hand" and tlow != "rh" and tlow != "lh" and tlow != "piano":
				song_title = tn
				break
	if song_title.is_empty():
		song_title = fallback_title

	# Intelligent RH / LH Split:
	# - Multi-track (2+ melodic tracks): assign treble track -> RH, bass track -> LH
	# - Single-track wide-range piano MIDI: split at Middle C (midi >= 60 -> RH, < 60 -> LH)
	var rh_raw: Array[Dictionary] = []
	var lh_raw: Array[Dictionary] = []

	if all_notes_by_track.size() >= 2:
		var track_a: Array = all_notes_by_track[0]
		var track_b: Array = all_notes_by_track[1]
		var avg_a: float = _avg_midi(track_a)
		var avg_b: float = _avg_midi(track_b)
		if avg_b > avg_a + 4.0:
			rh_raw = _midi_track_to_raw_events(track_b, ticks_per_quarter)
			lh_raw = _midi_track_to_raw_events(track_a, ticks_per_quarter)
		else:
			rh_raw = _midi_track_to_raw_events(track_a, ticks_per_quarter)
			lh_raw = _midi_track_to_raw_events(track_b, ticks_per_quarter)
	else:
		var single: Array = all_notes_by_track[0]
		var single_events: Array[Dictionary] = _midi_track_to_raw_events(single, ticks_per_quarter)
		if _should_split_single_track_piano(single_events):
			for ev in single_events:
				if int(ev["midi"]) >= 60:
					rh_raw.append(ev)
				else:
					lh_raw.append(ev)
		else:
			rh_raw = single_events

	var lh_notes: Array[Dictionary] = []
	if not lh_raw.is_empty():
		lh_notes = _assemble_hand_timeline(lh_raw, true, [], [])

	var rh_notes: Array[Dictionary] = _assemble_hand_timeline(rh_raw, false, [], lh_notes)
	if rh_notes.is_empty():
		return {"ok": false, "error": "Could not build playable melody from MIDI file.", "song": {}}

	var song: Dictionary = _build_song_dict(
		song_title,
		"midi",
		key_sig,
		time_sig,
		beats_per_bar,
		bpm,
		rh_notes,
		lh_notes
	)
	return {"ok": true, "error": "", "song": song}


static func _midi_track_to_raw_events(track_notes: Array, tpq: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tpq_f: float = float(maxi(1, tpq))
	for raw_n in track_notes:
		var n: Dictionary = raw_n
		var start_b: float = _quantize_start_beat(float(int(n["start_tick"])) / tpq_f)
		var raw_dur: float = float(int(n["end_tick"]) - int(n["start_tick"])) / tpq_f
		var q_dur: float = _quantize_duration(raw_dur)
		out.append({
			"beat": start_b,
			"dur": q_dur,
			"midi": clampi(int(n["midi"]), 21, 108),
			"is_rest": false,
			"tie_start": false,
			"tie_stop": false,
		})
	return out


static func _should_split_single_track_piano(events: Array[Dictionary]) -> bool:
	var min_m: int = 999
	var max_m: int = -1
	var low_count: int = 0
	var high_count: int = 0
	var buckets: Dictionary = {}

	for ev in events:
		var m: int = int(ev["midi"])
		min_m = mini(min_m, m)
		max_m = maxi(max_m, m)
		if m < 60:
			low_count += 1
		else:
			high_count += 1
		var b_key: int = int(round(float(ev["beat"]) * 2.0))
		if not buckets.has(b_key):
			buckets[b_key] = {"lo": false, "hi": false}
		var b_info: Dictionary = buckets[b_key]
		if m < 60:
			b_info["lo"] = true
		else:
			b_info["hi"] = true

	if low_count == 0 or high_count == 0:
		return false

	# Simultaneous bass (< 60) + treble (>= 60) is definitive two-hand piano!
	for raw_k in buckets.keys():
		var info: Dictionary = buckets[raw_k]
		if bool(info["lo"]) and bool(info["hi"]):
			return true

	# Wide-range piano passage (>= 14 semitones) with multiple bass and treble notes
	return (max_m - min_m) >= 14 and low_count >= 2 and high_count >= 2


static func _avg_midi(track_notes: Array) -> float:
	if track_notes.is_empty():
		return 60.0
	var total: float = 0.0
	for raw_n in track_notes:
		var n: Dictionary = raw_n
		total += float(int(n["midi"]))
	return total / float(track_notes.size())


# ==============================================================================
# TIMELINE ASSEMBLY (CHORD GROUPING, REST INSERTION, HARMONY RESOLUTION)
# ==============================================================================

static func _assemble_hand_timeline(
	raw_events: Array[Dictionary],
	is_left_hand: bool,
	harmonies: Array[Dictionary],
	lh_reference: Array[Dictionary],
	preserve_subdivisions: bool = false
) -> Array[Dictionary]:
	# 1. Group simultaneous pitched notes at matching beats (within 0.02 beat grid)
	var pitch_groups: Dictionary = {} # grid_key: int -> Dictionary
	var explicit_rests: Array[Dictionary] = []

	for ev in raw_events:
		var beat_f: float = float(ev["beat"])
		var dur_f: float = maxf(0.25, float(ev["dur"]))
		if bool(ev.get("is_rest", false)) or int(ev.get("midi", -1)) < 0:
			explicit_rests.append({"beat": beat_f, "dur": dur_f})
			continue

		var grid_k: int = int(round(beat_f * 16.0))
		var m: int = int(ev["midi"])
		if not pitch_groups.has(grid_k):
			pitch_groups[grid_k] = {
				"beat": beat_f,
				"dur": dur_f,
				"midis": [m] as Array[int],
				"tied_to_next": bool(ev.get("tie_start", false)),
			}
		else:
			var grp: Dictionary = pitch_groups[grid_k]
			var arr: Array[int] = grp["midis"]
			if not arr.has(m):
				arr.append(m)
			grp["dur"] = maxf(float(grp["dur"]), dur_f)
			if bool(ev.get("tie_start", false)):
				grp["tied_to_next"] = true

	var pitched_list: Array[Dictionary] = []
	for raw_gk in pitch_groups.keys():
		var grp_d: Dictionary = pitch_groups[raw_gk]
		var arr_m: Array[int] = grp_d["midis"]
		arr_m.sort()
		pitched_list.append(grp_d)

	pitched_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["beat"]) < float(b["beat"])
	)

	# 2. Keep explicit rests that do NOT overlap any pitched note on this staff
	var combined: Array[Dictionary] = []
	for p_ev in pitched_list:
		var p_copy: Dictionary = p_ev.duplicate()
		p_copy["is_rest"] = false
		combined.append(p_copy)

	for r_ev in explicit_rests:
		var rb: float = float(r_ev["beat"])
		var overlaps: bool = false
		for p_ev in pitched_list:
			var pb: float = float(p_ev["beat"])
			var pe: float = pb + float(p_ev["dur"])
			if rb >= pb - 0.02 and rb < pe - 0.02:
				overlaps = true
				break
		if not overlaps:
			combined.append({
				"beat": rb,
				"dur": float(r_ev["dur"]),
				"midis": [] as Array[int],
				"is_rest": true,
				"tied_to_next": false,
			})

	combined.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["beat"]) < float(b["beat"])
	)

	# 3. Walk chronologically, clamping overlapping durations and inserting rests for gaps >= 0.5 beats
	var out: Array[Dictionary] = []
	var cursor: float = 0.0

	for i in range(combined.size()):
		if out.size() >= MAX_EVENTS_PER_HAND:
			break
		var ev: Dictionary = combined[i]
		var start_b: float = float(ev["beat"])
		var dur_b: float = float(ev["dur"])

		# Insert clean rest(s) when a gap >= 0.5 beats separates consecutive events
		while start_b - cursor >= 0.48:
			var remaining_gap: float = start_b - cursor
			var gap_beats: float = 4.0 if remaining_gap >= 4.0 else _clean_rest_duration(remaining_gap)
			if gap_beats < 0.5:
				break
			_append_rest_event(out, cursor, gap_beats, is_left_hand, harmonies, lh_reference)
			cursor += gap_beats

		# Prevent duration from running past the next event's start time
		if i + 1 < combined.size():
			var next_start: float = float(combined[i + 1]["beat"])
			var avail: float = next_start - start_b
			if avail >= 0.24 and dur_b > avail + 0.02:
				dur_b = _clean_note_duration(avail, preserve_subdivisions)

		dur_b = _clean_note_duration(dur_b, preserve_subdivisions)

		if bool(ev["is_rest"]):
			_append_rest_event(out, start_b, dur_b, is_left_hand, harmonies, lh_reference)
			cursor = maxf(cursor, start_b + dur_b)
			continue

		var midis: Array[int] = ev["midis"]
		var primary_midi: int = midis[0] if is_left_hand else midis[midis.size() - 1]
		var item: Dictionary = {
			"beat": snappedf(start_b, 0.01),
			"midi": primary_midi,
			"beats": dur_b,
			"is_rest": false,
		}
		if is_left_hand:
			item["midis"] = midis.duplicate()
		else:
			if midis.size() > 1:
				item["midis"] = midis.duplicate()
			item["chord"] = _resolve_chord_at(start_b, primary_midi, harmonies, lh_reference)

		if bool(ev.get("tied_to_next", false)):
			item["tied_to_next"] = true

		out.append(item)
		cursor = maxf(cursor, start_b + dur_b)

	# Trim trailing rests after the final pitched note so songs end cleanly
	while not out.is_empty() and bool(out[out.size() - 1].get("is_rest", false)):
		out.pop_back()

	return out


static func _append_rest_event(
	out: Array[Dictionary],
	beat: float,
	dur: float,
	is_left_hand: bool,
	harmonies: Array[Dictionary],
	lh_reference: Array[Dictionary]
) -> void:
	var clean_dur: float = _clean_rest_duration(dur)
	if clean_dur < 0.25:
		return
	# Merge with immediately preceding rest if small and within 4 beats total
	if not out.is_empty() and bool(out[out.size() - 1].get("is_rest", false)):
		var prev: Dictionary = out[out.size() - 1]
		var merged: float = float(prev["beats"]) + clean_dur
		if merged <= 4.0:
			prev["beats"] = _clean_rest_duration(merged)
			return
	var rest_ev: Dictionary = {
		"beat": snappedf(beat, 0.01),
		"midi": -1,
		"is_rest": true,
		"beats": clean_dur,
	}
	if is_left_hand:
		rest_ev["midis"] = [] as Array[int]
	else:
		rest_ev["chord"] = _resolve_chord_at(beat, 60, harmonies, lh_reference)
	out.append(rest_ev)


static func _resolve_chord_at(
	beat: float,
	melody_midi: int,
	harmonies: Array[Dictionary],
	lh_reference: Array[Dictionary]
) -> String:
	# 1. Explicit <harmony> chord symbol from MusicXML (most recent at or before beat)
	if not harmonies.is_empty():
		var best_chord: String = ""
		for h in harmonies:
			if float(h["beat"]) <= beat + 0.05:
				best_chord = str(h["chord"])
			else:
				break
		if not best_chord.is_empty():
			return best_chord

	# 2. Infer from Left Hand bass root active at this beat
	if not lh_reference.is_empty():
		var bass_midi: int = -1
		for lh in lh_reference:
			if bool(lh.get("is_rest", false)):
				continue
			var lb: float = float(lh.get("beat", 0.0))
			if lb <= beat + 0.05:
				bass_midi = int(lh.get("midi", -1))
			else:
				break
		if bass_midi >= 0:
			return _guess_chord_from_bass(bass_midi)

	# 3. Fallback melody pitch-class chord guess
	return _guess_chord_for_midi(melody_midi)


static func _guess_chord_from_bass(bass_midi: int) -> String:
	match posmod(bass_midi, 12):
		0: return "C"
		1: return "Db"
		2: return "D"
		3: return "Eb"
		4: return "Em"
		5: return "F"
		6: return "F#"
		7: return "G"
		8: return "Ab"
		9: return "Am"
		10: return "Bb"
		11: return "G"
		_: return "C"


static func _guess_chord_for_midi(midi: int) -> String:
	match posmod(midi, 12):
		0, 4: return "C"
		2, 7, 11: return "G"
		5: return "F"
		9: return "Am"
		10: return "Bb"
		3: return "Eb"
		6: return "D"
		_: return "C"


static func _has_pitched_notes(events: Array[Dictionary]) -> bool:
	for ev in events:
		if not bool(ev.get("is_rest", false)) and int(ev.get("midi", -1)) >= 0:
			return true
	return false


# ==============================================================================
# SONG DICTIONARY CONSTRUCTION & SONGBOOK PERSISTENCE
# ==============================================================================

static func _build_song_dict(
	title: String,
	source_format: String,
	key_sig: String,
	time_sig: String,
	beats_per_bar: int,
	bpm: int,
	notes: Array[Dictionary],
	lh_notes: Array[Dictionary]
) -> Dictionary:
	var clean_title: String = title.strip_edges()
	if clean_title.is_empty():
		clean_title = "Imported Sheet Music"

	var fmt_label: String = "MusicXML" if source_format != "midi" else "MIDI"
	var culture_label: String = "Imported %s" % fmt_label
	var level: int = _estimate_level(notes, lh_notes)
	var groove: String = "ballad_pulse" if (beats_per_bar == 3 or bpm < 92) else "pop_four"
	var pitched_count: int = 0
	for n in notes:
		if not bool(n.get("is_rest", false)) and int(n.get("midi", -1)) >= 0:
			pitched_count += 1

	var lh_desc: String = " + Left Hand" if not lh_notes.is_empty() else ""
	var sid: String = "imported_%s_%d_%d" % [source_format, Time.get_unix_time_from_system(), randi() % 99999]

	return {
		"id": sid,
		"title": clean_title,
		"culture": culture_label,
		"region": "imported",
		"level": level,
		"bpm": clampi(bpm, 40, 220),
		"beats_per_bar": maxi(2, beats_per_bar),
		"key_signature": key_sig,
		"time_signature": time_sig,
		"groove": groove,
		"recommended_inst": MusicTheory.INSTRUMENT_PIANO,
		"scale_tag": "%s · Key of %s (%s%s)" % [fmt_label, key_sig, time_sig, lh_desc],
		"story": "Imported %s sheet music (%d melody notes%s, Key of %s, %s at %d BPM)." % [
			fmt_label, pitched_count, lh_desc, key_sig, time_sig, clampi(bpm, 40, 220)
		],
		"notes": notes,
		"lh_notes": lh_notes,
		"imported": true,
		"source_format": source_format,
	}


static func _estimate_level(notes: Array[Dictionary], lh_notes: Array[Dictionary]) -> int:
	var has_eighths: bool = false
	var min_m: int = 999
	var max_m: int = -1
	for n in notes:
		if bool(n.get("is_rest", false)):
			continue
		var m: int = int(n.get("midi", 60))
		min_m = mini(min_m, m)
		max_m = maxi(max_m, m)
		if float(n.get("beats", 1.0)) <= 0.55:
			has_eighths = true
	if not lh_notes.is_empty() and (has_eighths or (max_m - min_m) >= 12):
		return 3
	if not lh_notes.is_empty() or has_eighths or (max_m - min_m) >= 12:
		return 2
	return 1


static func save_to_songbook(
	song: Dictionary,
	save_path: String = SheetMusicScanner.IMPORTED_PATH
) -> Dictionary:
	var clean_title: String = str(song.get("title", "Imported Sheet Music")).strip_edges()
	if clean_title.is_empty():
		clean_title = "Imported Sheet Music"

	var sid: String = str(song.get("id", "")).strip_edges()
	if sid.is_empty():
		sid = "imported_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999]

	var clean_notes: Array = []
	var raw_notes: Array = song.get("notes", [])
	for raw_n in raw_notes:
		var n: Dictionary = raw_n
		var is_rest: bool = bool(n.get("is_rest", false)) or int(n.get("midi", -1)) < 0
		var entry: Dictionary = {
			"beat": float(n.get("beat", 0.0)),
			"midi": -1 if is_rest else int(n.get("midi", 60)),
			"beats": maxf(0.25, float(n.get("beats", 1.0))),
			"chord": str(n.get("chord", "C")),
			"is_rest": is_rest,
		}
		if bool(n.get("tied_to_next", false)):
			entry["tied_to_next"] = true
		if n.has("midis") and typeof(n["midis"]) == TYPE_ARRAY:
			var m_list: Array[int] = []
			for raw_m in n["midis"]:
				m_list.append(int(raw_m))
			if not m_list.is_empty():
				entry["midis"] = m_list
		clean_notes.append(entry)

	var clean_lh: Array = []
	var raw_lh: Array = song.get("lh_notes", [])
	for raw_ln in raw_lh:
		var ln: Dictionary = raw_ln
		var is_rest_lh: bool = bool(ln.get("is_rest", false)) or int(ln.get("midi", -1)) < 0
		var m_lh: int = -1 if is_rest_lh else int(ln.get("midi", 48))
		var midis_lh: Array[int] = []
		if ln.has("midis") and typeof(ln["midis"]) == TYPE_ARRAY:
			for raw_lm in ln["midis"]:
				midis_lh.append(int(raw_lm))
		elif not is_rest_lh:
			midis_lh.append(m_lh)
		var lh_entry: Dictionary = {
			"beat": float(ln.get("beat", 0.0)),
			"midi": m_lh,
			"midis": midis_lh,
			"beats": maxf(0.25, float(ln.get("beats", 1.0))),
			"is_rest": is_rest_lh,
		}
		if bool(ln.get("tied_to_next", false)):
			lh_entry["tied_to_next"] = true
		clean_lh.append(lh_entry)

	var key_sig: String = str(song.get("key_signature", "C"))
	var time_sig: String = str(song.get("time_signature", "4/4"))
	var bpb: int = maxi(2, int(song.get("beats_per_bar", 4)))
	var bpm_val: int = clampi(int(song.get("bpm", 96)), 40, 220)

	var record: Dictionary = {
		"id": sid,
		"title": clean_title,
		"culture": str(song.get("culture", "Imported Sheet Music")),
		"region": "imported",
		"level": clampi(int(song.get("level", 2)), 1, 4),
		"bpm": bpm_val,
		"beats_per_bar": bpb,
		"key_signature": key_sig,
		"time_signature": time_sig,
		"groove": str(song.get("groove", "ballad_pulse" if bpb == 3 else "pop_four")),
		"recommended_inst": str(song.get("recommended_inst", MusicTheory.INSTRUMENT_PIANO)),
		"scale_tag": str(song.get("scale_tag", "Imported Sheet (%s, %s)" % [key_sig, time_sig])),
		"story": str(song.get("story", "Imported sheet music file ready to play across all 9 instruments!")),
		"notes": clean_notes,
		"lh_notes": clean_lh,
		"imported": true,
	}
	if song.has("source_format"):
		record["source_format"] = str(song["source_format"])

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
# BUILT-IN DEMO SAMPLES (MUSICXML & STANDARD MIDI)
# ==============================================================================

# Clean 4-bar storybook waltz in G Major (1#), 3/4 time, 104 BPM with RH melody,
# eighth notes, a tie, an explicit quarter rest, chord symbols, AND LH bass chords!
static func build_sample_musicxml() -> String:
	return """<?xml version="1.0" encoding="UTF-8"?>
<score-partwise version="4.0">
  <work>
    <work-title>Koriko Morning Waltz</work-title>
  </work>
  <part-list>
    <score-part id="P1">
      <part-name>Piano</part-name>
    </score-part>
  </part-list>
  <part id="P1">
    <measure number="1">
      <attributes>
        <divisions>2</divisions>
        <key>
          <fifths>1</fifths>
          <mode>major</mode>
        </key>
        <time>
          <beats>3</beats>
          <beat-type>4</beat-type>
        </time>
        <staves>2</staves>
      </attributes>
      <direction placement="above">
        <direction-type>
          <metronome>
            <beat-unit>quarter</beat-unit>
            <per-minute>104</per-minute>
          </metronome>
        </direction-type>
        <sound tempo="104"/>
      </direction>
      <harmony>
        <root><root-step>G</root-step></root>
        <kind>major</kind>
      </harmony>
      <note>
        <pitch><step>G</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>B</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>D</step><octave>5</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <backup><duration>6</duration></backup>
      <note>
        <pitch><step>G</step><octave>2</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>D</step><octave>3</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
    </measure>
    <measure number="2">
      <harmony>
        <root><root-step>D</root-step></root>
        <kind>major</kind>
      </harmony>
      <note>
        <pitch><step>F</step><alter>1</alter><octave>5</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>E</step><octave>5</octave></pitch>
        <duration>1</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>D</step><octave>5</octave></pitch>
        <duration>1</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>C</step><octave>5</octave></pitch>
        <duration>2</duration>
        <tie type="start"/>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <backup><duration>6</duration></backup>
      <note>
        <pitch><step>D</step><octave>2</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>A</step><octave>2</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>F</step><alter>1</alter><octave>3</octave></pitch>
        <duration>6</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
    </measure>
    <measure number="3">
      <harmony>
        <root><root-step>C</root-step></root>
        <kind>major</kind>
      </harmony>
      <note>
        <pitch><step>C</step><octave>5</octave></pitch>
        <duration>2</duration>
        <tie type="stop"/>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>B</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <rest/>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <backup><duration>6</duration></backup>
      <note>
        <pitch><step>C</step><octave>3</octave></pitch>
        <duration>4</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>E</step><octave>3</octave></pitch>
        <duration>4</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <pitch><step>G</step><octave>2</octave></pitch>
        <duration>2</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
    </measure>
    <measure number="4">
      <harmony>
        <root><root-step>G</root-step></root>
        <kind>major</kind>
      </harmony>
      <note>
        <pitch><step>A</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>B</step><octave>4</octave></pitch>
        <duration>1</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>A</step><octave>4</octave></pitch>
        <duration>1</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <note>
        <pitch><step>G</step><octave>4</octave></pitch>
        <duration>2</duration>
        <voice>1</voice>
        <staff>1</staff>
      </note>
      <backup><duration>6</duration></backup>
      <note>
        <pitch><step>D</step><octave>3</octave></pitch>
        <duration>4</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <pitch><step>G</step><octave>2</octave></pitch>
        <duration>2</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
      <note>
        <chord/>
        <pitch><step>G</step><octave>3</octave></pitch>
        <duration>2</duration>
        <voice>5</voice>
        <staff>2</staff>
      </note>
    </measure>
  </part>
</score-partwise>"""


# Clean 4-bar SMF Format 1 piano piece in F Major (1b), 4/4 time, 112 BPM with
# conductor track (title/tempo/time/key), RH melody track (with eighth notes & a 1-beat rest),
# and LH bass accompaniment track!
static func build_sample_midi_bytes() -> PackedByteArray:
	var tpq: int = 480

	# Track 0: Conductor metadata (Title, Tempo 112 BPM, Time 4/4, Key F Major)
	var t0 := PackedByteArray()
	_midi_append_meta_text(t0, 0, 0x03, "Meadow Breeze Etude")
	var usec_per_q: int = int(round(60000000.0 / 112.0)) # 535714
	_midi_append_vlq(t0, 0)
	t0.append_array(PackedByteArray([0xFF, 0x51, 0x03, (usec_per_q >> 16) & 0xFF, (usec_per_q >> 8) & 0xFF, usec_per_q & 0xFF]))
	# Time Signature 4/4 (num=4, den_pow=2 -> 2^2=4)
	_midi_append_vlq(t0, 0)
	t0.append_array(PackedByteArray([0xFF, 0x58, 0x04, 4, 2, 24, 8]))
	# Key Signature F Major (fifths=-1 -> 0xFF, major=0x00)
	_midi_append_vlq(t0, 0)
	t0.append_array(PackedByteArray([0xFF, 0x59, 0x02, 0xFF, 0x00]))
	_midi_append_eot(t0, 0)

	# Track 1: Right Hand Melody in F Major (includes Bb4=70, eighths, and a 1-beat rest at beat 6!)
	var t1 := PackedByteArray()
	_midi_append_meta_text(t1, 0, 0x03, "Right Hand")
	# Bar 1: F4(1), A4(1), C5(1), Bb4(1)
	_midi_append_note(t1, 0, 0, 65, 96, 480, false)
	_midi_append_note(t1, 0, 0, 69, 96, 480, true) # tests vel=0 note-off
	_midi_append_note(t1, 0, 0, 72, 100, 480, false)
	_midi_append_note(t1, 0, 0, 70, 94, 480, true)
	# Bar 2: A4(0.5), G4(0.5), F4(1), [1-beat REST = 480 ticks!], C5(1)
	_midi_append_note(t1, 0, 0, 69, 92, 240, false)
	_midi_append_note(t1, 0, 0, 67, 90, 240, false)
	_midi_append_note(t1, 0, 0, 65, 96, 480, false)
	_midi_append_note(t1, 480, 0, 72, 100, 480, false) # 1-beat gap before C5!
	# Bar 3: D5(1), C5(1), Bb4(1), A4(1)
	_midi_append_note(t1, 0, 0, 74, 100, 480, false)
	_midi_append_note(t1, 0, 0, 72, 96, 480, false)
	_midi_append_note(t1, 0, 0, 70, 94, 480, false)
	_midi_append_note(t1, 0, 0, 69, 92, 480, false)
	# Bar 4: G4(1), A4(1), F4(2)
	_midi_append_note(t1, 0, 0, 67, 90, 480, false)
	_midi_append_note(t1, 0, 0, 69, 94, 480, false)
	_midi_append_note(t1, 0, 0, 65, 104, 960, false)
	_midi_append_eot(t1, 0)

	# Track 2: Left Hand Bass Chords in F Major (midi < 60)
	var t2 := PackedByteArray()
	_midi_append_meta_text(t2, 0, 0x03, "Left Hand")
	# Bar 1: [F2, C3] half (2b), [F2, A2] half (2b)
	_midi_append_chord(t2, 0, 1, [41, 48], 80, 960)
	_midi_append_chord(t2, 0, 1, [41, 45], 78, 960)
	# Bar 2: [F2, C3] whole (4b)
	_midi_append_chord(t2, 0, 1, [41, 48], 82, 1920)
	# Bar 3: [Bb2, F3] half (2b), [F2, C3] half (2b)
	_midi_append_chord(t2, 0, 1, [46, 53], 82, 960)
	_midi_append_chord(t2, 0, 1, [41, 48], 80, 960)
	# Bar 4: [C2, G2] half (2b), [F2, C3] half (2b)
	_midi_append_chord(t2, 0, 1, [36, 43], 80, 960)
	_midi_append_chord(t2, 0, 1, [41, 48], 86, 960)
	_midi_append_eot(t2, 0)

	# Assemble SMF Format 1 binary container
	var out := PackedByteArray()
	# MThd header: format=1, num_tracks=3, division=480
	out.append_array(PackedByteArray([0x4D, 0x54, 0x68, 0x64]))
	_append_u32_be(out, 6)
	_append_u16_be(out, 1)
	_append_u16_be(out, 3)
	_append_u16_be(out, tpq)

	_midi_append_track_chunk(out, t0)
	_midi_append_track_chunk(out, t1)
	_midi_append_track_chunk(out, t2)
	return out


# ==============================================================================
# LOW-LEVEL HELPERS (KEY/TIME, QUANTIZATION, BINARY SMF READ/WRITE)
# ==============================================================================

static func _fifths_to_key_signature(fifths: int, is_minor: bool = false) -> String:
	if is_minor:
		match fifths:
			-3: return "Cm"
			-2: return "Gm"
			-1: return "Dm"
			0: return "Am"
			1: return "Em"
			2: return "D"
			3: return "A"
			_: return _fifths_to_key_signature(fifths, false)
	match fifths:
		-6: return "Gb"
		-5: return "Db"
		-4: return "Ab"
		-3: return "Eb"
		-2: return "Bb"
		-1: return "F"
		0: return "C"
		1: return "G"
		2: return "D"
		3: return "A"
		4: return "E"
		5: return "B"
		6: return "F#"
		_: return "C"


static func _compute_beats_per_bar(num: int, den: int) -> int:
	if den <= 0:
		return maxi(2, num)
	var quarter_beats: float = float(num) * 4.0 / float(den)
	return maxi(2, int(round(quarter_beats)))


static func _build_chord_symbol(root_step: String, root_alter: int, kind: String, kind_text: String) -> String:
	if root_step.is_empty():
		return ""
	var root: String = root_step
	if root_alter > 0:
		root += "#"
	elif root_alter < 0:
		root += "b"

	if not kind_text.is_empty():
		return root + kind_text

	match kind:
		"", "major", "major-triad":
			return root
		"minor", "minor-triad":
			return root + "m"
		"dominant", "dominant-seventh":
			return root + "7"
		"major-seventh":
			return root + "maj7"
		"minor-seventh":
			return root + "m7"
		"suspended-fourth":
			return root + "sus4"
		"suspended-second":
			return root + "sus2"
		"diminished", "diminished-seventh":
			return root + "dim"
		"augmented":
			return root + "aug"
		_:
			return root


static func _quantize_start_beat(raw_beat: float) -> float:
	return maxf(0.0, round(raw_beat * 2.0) * 0.5)


static func _quantize_duration(raw_dur: float) -> float:
	if raw_dur <= 0.72:
		return 0.5
	var best: float = 1.0
	var best_err: float = 999.0
	for raw_q in QUANTIZE_DURATIONS:
		var q: float = float(raw_q)
		var err: float = absf(raw_dur - q)
		if err < best_err:
			best_err = err
			best = q
	return best


static func _clean_note_duration(raw_dur: float, preserve_subdivisions: bool = false) -> float:
	if preserve_subdivisions:
		if raw_dur <= 0.375:
			return 0.25
		if absf(raw_dur - 0.75) <= 0.08:
			return 0.75
	return _quantize_duration(raw_dur)


static func _clean_rest_duration(raw_dur: float) -> float:
	if raw_dur < 0.25:
		return 0.0
	if raw_dur < 0.72:
		return 0.5
	return _quantize_duration(raw_dur)


static func _read_u16_be(bytes: PackedByteArray, offset: int) -> int:
	return (int(bytes[offset]) << 8) | int(bytes[offset + 1])


static func _read_u32_be(bytes: PackedByteArray, offset: int) -> int:
	return (
		(int(bytes[offset]) << 24)
		| (int(bytes[offset + 1]) << 16)
		| (int(bytes[offset + 2]) << 8)
		| int(bytes[offset + 3])
	)


static func _read_vlq(bytes: PackedByteArray, start_pos: int, limit: int) -> Array:
	var val: int = 0
	var p: int = start_pos
	var count: int = 0
	while p < limit and count < 4:
		var b: int = int(bytes[p])
		p += 1
		count += 1
		val = (val << 7) | (b & 0x7F)
		if (b & 0x80) == 0:
			break
	return [val, p]


static func _append_u16_be(buf: PackedByteArray, val: int) -> void:
	buf.append((val >> 8) & 0xFF)
	buf.append(val & 0xFF)


static func _append_u32_be(buf: PackedByteArray, val: int) -> void:
	buf.append((val >> 24) & 0xFF)
	buf.append((val >> 16) & 0xFF)
	buf.append((val >> 8) & 0xFF)
	buf.append(val & 0xFF)


static func _midi_append_vlq(buf: PackedByteArray, val: int) -> void:
	var v: int = maxi(0, val)
	var parts: Array[int] = [v & 0x7F]
	v >>= 7
	while v > 0:
		parts.append((v & 0x7F) | 0x80)
		v >>= 7
	for i in range(parts.size() - 1, -1, -1):
		buf.append(parts[i])


static func _midi_append_meta_text(buf: PackedByteArray, delta: int, meta_type: int, text: String) -> void:
	var utf8: PackedByteArray = text.to_utf8_buffer()
	_midi_append_vlq(buf, delta)
	buf.append(0xFF)
	buf.append(meta_type & 0xFF)
	_midi_append_vlq(buf, utf8.size())
	buf.append_array(utf8)


static func _midi_append_note(
	buf: PackedByteArray,
	delta_before: int,
	ch: int,
	midi: int,
	vel: int,
	dur_ticks: int,
	use_vel0_off: bool
) -> void:
	_midi_append_vlq(buf, delta_before)
	buf.append(0x90 | (ch & 0x0F))
	buf.append(midi & 0x7F)
	buf.append(vel & 0x7F)
	_midi_append_vlq(buf, dur_ticks)
	if use_vel0_off:
		# Note On with velocity 0 (uses running status if desired — explicit status here is also valid SMF)
		buf.append(midi & 0x7F)
		buf.append(0)
	else:
		buf.append(0x80 | (ch & 0x0F))
		buf.append(midi & 0x7F)
		buf.append(0)


static func _midi_append_chord(
	buf: PackedByteArray,
	delta_before: int,
	ch: int,
	midis: Array,
	vel: int,
	dur_ticks: int
) -> void:
	for i in range(midis.size()):
		var m: int = int(midis[i])
		_midi_append_vlq(buf, delta_before if i == 0 else 0)
		buf.append(0x90 | (ch & 0x0F))
		buf.append(m & 0x7F)
		buf.append(vel & 0x7F)
	for i in range(midis.size()):
		var m2: int = int(midis[i])
		_midi_append_vlq(buf, dur_ticks if i == 0 else 0)
		buf.append(0x80 | (ch & 0x0F))
		buf.append(m2 & 0x7F)
		buf.append(0)


static func _midi_append_eot(buf: PackedByteArray, delta: int) -> void:
	_midi_append_vlq(buf, delta)
	buf.append_array(PackedByteArray([0xFF, 0x2F, 0x00]))


static func _midi_append_track_chunk(out: PackedByteArray, track_data: PackedByteArray) -> void:
	out.append_array(PackedByteArray([0x4D, 0x54, 0x72, 0x6B])) # 'MTrk'
	_append_u32_be(out, track_data.size())
	out.append_array(track_data)

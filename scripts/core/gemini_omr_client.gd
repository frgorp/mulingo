class_name GeminiOmrClient
extends RefCounted

# Optional Gemini Multimodal Sheet Music Photo OMR Client for Mulingo.
# Reads optional GEMINI_API_KEY & GEMINI_MODEL (defaulting to gemini-3.8-flash)
# from LocalSecrets (.env), sends a downscaled PNG photo to Google's Generative
# Language API, and parses the structured JSON score into Songbook-ready notes!
#
# Offline-first rule:
#   - Never required; if GEMINI_API_KEY is absent, is_available() returns false
#     and Mulingo's built-in offline SheetMusicScanner continues working cleanly.
#   - NEVER logs, prints, or returns the raw API key in any message.

const API_BASE := "https://generativelanguage.googleapis.com/v1beta/models"
const MIN_MIDI := 36
const MAX_MIDI := 86
const MAX_UPLOAD_EDGE := 1400
const REQUEST_TIMEOUT_SEC := 45.0
const DEFAULT_BPM := 96
const DEFAULT_TITLE := "AI Scanned Melody"

const VALID_DURATIONS: Array[float] = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0]
const VALID_TIME_SIGNATURES: Array[String] = ["4/4", "3/4", "2/4", "6/8"]

const MISSING_KEY_TIP := "Add GEMINI_API_KEY in .env (run make initenv) to unlock AI Sheet Scan — Offline Scanner is always ready!"

const KEY_SIGNATURE_ALIASES := {
	"C": "C",
	"C MAJOR": "C",
	"CMAJ": "C",
	"G": "G",
	"G MAJOR": "G",
	"GMAJ": "G",
	"D": "D",
	"D MAJOR": "D",
	"DMAJ": "D",
	"A": "A",
	"A MAJOR": "A",
	"AMAJ": "A",
	"E": "E",
	"E MAJOR": "E",
	"EMAJ": "E",
	"B": "B",
	"B MAJOR": "B",
	"BMAJ": "B",
	"F": "F",
	"F MAJOR": "F",
	"FMAJ": "F",
	"BB": "Bb",
	"BB MAJOR": "Bb",
	"BBMAJ": "Bb",
	"EB": "Eb",
	"EB MAJOR": "Eb",
	"EBMAJ": "Eb",
	"AB": "Ab",
	"AB MAJOR": "Ab",
	"ABMAJ": "Ab",
	"DB": "Db",
	"DB MAJOR": "Db",
	"DBMAJ": "Db",
	"AM": "Am",
	"A MINOR": "Am",
	"AMIN": "Am",
	"EM": "Em",
	"E MINOR": "Em",
	"EMIN": "Em",
	"BM": "Bm",
	"B MINOR": "Bm",
	"BMIN": "Bm",
	"F#M": "F#m",
	"F# MINOR": "F#m",
	"C#M": "C#m",
	"C# MINOR": "C#m",
	"DM": "Dm",
	"D MINOR": "Dm",
	"DMIN": "Dm",
	"GM": "Gm",
	"G MINOR": "Gm",
	"GMIN": "Gm",
	"CM": "Cm",
	"C MINOR": "Cm",
	"CMIN": "Cm",
	"FM": "Fm",
	"F MINOR": "Fm",
	"FMIN": "Fm",
}


static func is_available() -> bool:
	return LocalSecrets.has_gemini_api_key()


static func build_endpoint_url(model: String, api_key: String) -> String:
	var resolved_model: String = LocalSecrets.normalize_gemini_model(model)
	var clean_key: String = api_key.strip_edges()
	return "%s/%s:generateContent?key=%s" % [
		API_BASE,
		resolved_model.uri_encode(),
		clean_key.uri_encode(),
	]


static func build_request_payload(
	image_bytes: PackedByteArray,
	mime_type: String = "image/png"
) -> Dictionary:
	var clean_mime: String = mime_type.strip_edges()
	if clean_mime.is_empty():
		clean_mime = "image/png"
	var encoded: String = Marshalls.raw_to_base64(image_bytes)
	return {
		"contents": [
			{
				"parts": [
					{
						"text": _build_omr_prompt(),
					},
					{
						"inline_data": {
							"mime_type": clean_mime,
							"data": encoded,
						},
					},
				],
			},
		],
		"generationConfig": {
			"temperature": 0.1,
			"responseMimeType": "application/json",
		},
	}


static func _build_omr_prompt() -> String:
	return (
		"You are an expert Optical Music Recognition (OMR) music engraver. "
		+ "Transcribe the printed sheet music in this image strictly into JSON matching this exact schema (no markdown, no explanation, JSON only):\n"
		+ "{\"title\": String, \"key_signature\": String, \"time_signature\": String, \"bpm\": int, "
		+ "\"notes\": [{\"midi\": int, \"beats\": float, \"is_rest\": bool, \"chord\": String}], "
		+ "\"lh_notes\": [{\"midi\": int, \"midis\": [int], \"beats\": float, \"is_rest\": bool}]}\n"
		+ "Rules:\n"
		+ "- Read measures left-to-right, top system to bottom system.\n"
		+ "- Use standard MIDI note numbers (Middle C = C4 = 60, range 36..86), applying the key signature and any printed accidentals.\n"
		+ "- For rests, set \"is_rest\": true and \"midi\": -1.\n"
		+ "- Express \"beats\" in quarter-note beats using clean values from [0.5, 1.0, 1.5, 2.0, 3.0, 4.0].\n"
		+ "- Set \"key_signature\" to a standard symbol such as C, G, D, A, E, F, Bb, Eb, Am, Em, Dm, or Gm.\n"
		+ "- Set \"time_signature\" to one of \"4/4\", \"3/4\", \"2/4\", or \"6/8\".\n"
		+ "- Include chord symbols (e.g. \"C\", \"G\", \"Am\", \"F\") in \"chord\" when printed or clearly implied, else \"\".\n"
		+ "- If there is a bass/left-hand piano staff, transcribe it into \"lh_notes\" (using \"midis\" for chords); otherwise return \"lh_notes\": []."
	)


static func time_signature_to_beats_per_bar(time_sig: String) -> int:
	match _normalize_time_signature(time_sig):
		"3/4":
			return 3
		"2/4":
			return 2
		"6/8":
			return 3
		_:
			return 4


static func downscale_for_upload(src_img: Image, max_long_edge: int = MAX_UPLOAD_EDGE) -> Image:
	if src_img == null or src_img.is_empty():
		return Image.new()
	var img: Image = src_img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var limit: int = maxi(128, max_long_edge)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var long_edge: int = maxi(w, h)
	if long_edge > limit:
		var scale: float = float(limit) / float(long_edge)
		var new_w: int = maxi(1, int(round(float(w) * scale)))
		var new_h: int = maxi(1, int(round(float(h) * scale)))
		img.resize(new_w, new_h, Image.INTERPOLATE_LANCZOS)
	return img


static func parse_gemini_response(raw_body: String) -> Dictionary:
	var trimmed: String = raw_body.strip_edges()
	if trimmed.is_empty():
		return _make_error("Gemini returned an empty response.")

	var outer_parsed: Variant = _parse_json_quiet(_strip_code_fences(trimmed))
	var score_dict: Dictionary = {}

	if typeof(outer_parsed) == TYPE_DICTIONARY:
		var outer: Dictionary = outer_parsed as Dictionary
		if outer.has("error") and typeof(outer["error"]) == TYPE_DICTIONARY:
			var err_msg: String = str((outer["error"] as Dictionary).get("message", "Unknown Gemini API error.")).strip_edges()
			return _make_error("Gemini API error: %s" % err_msg)

		if outer.has("candidates"):
			var extracted: Dictionary = _extract_score_from_envelope(outer)
			if not bool(extracted.get("ok", false)):
				return _make_error(str(extracted.get("message", "Could not read Gemini candidates.")))
			score_dict = extracted["score"] as Dictionary
		else:
			score_dict = outer
	else:
		# Fallback: strip prose around a raw JSON object (with or without code fences)
		var extracted_json: String = _extract_json_object_text(trimmed)
		if extracted_json.is_empty():
			return _make_error("Could not parse JSON from Gemini response.")
		var retry_parsed: Variant = _parse_json_quiet(extracted_json)
		if typeof(retry_parsed) != TYPE_DICTIONARY:
			return _make_error("Gemini response did not contain a valid JSON score object.")
		var retry_dict: Dictionary = retry_parsed as Dictionary
		if retry_dict.has("candidates"):
			var extracted2: Dictionary = _extract_score_from_envelope(retry_dict)
			if not bool(extracted2.get("ok", false)):
				return _make_error(str(extracted2.get("message", "Could not read Gemini candidates.")))
			score_dict = extracted2["score"] as Dictionary
		else:
			score_dict = retry_dict

	return _normalize_score_dict(score_dict)


static func scan_image_async(host: Node, img: Image) -> Dictionary:
	if not is_available():
		return _make_error(MISSING_KEY_TIP)
	if host == null or not is_instance_valid(host):
		return _make_error("Internal error: scan host node is unavailable.")
	if img == null or img.is_empty():
		return _make_error("Choose a sheet music photo first before scanning with Gemini AI.")

	var scaled: Image = downscale_for_upload(img, MAX_UPLOAD_EDGE)
	if scaled == null or scaled.is_empty():
		return _make_error("Could not prepare sheet image for upload.")

	var png_bytes: PackedByteArray = scaled.save_png_to_buffer()
	if png_bytes.is_empty():
		return _make_error("Could not encode sheet image as PNG.")

	var api_key: String = LocalSecrets.get_gemini_api_key()
	var model: String = LocalSecrets.get_gemini_model()
	var url: String = build_endpoint_url(model, api_key)
	var payload: Dictionary = build_request_payload(png_bytes, "image/png")

	var req := HTTPRequest.new()
	req.timeout = REQUEST_TIMEOUT_SEC
	host.add_child(req)

	var req_err: Error = req.request(
		url,
		PackedStringArray(["Content-Type: application/json"]),
		HTTPClient.METHOD_POST,
		JSON.stringify(payload)
	)
	if req_err != OK:
		if is_instance_valid(req):
			req.queue_free()
		return _make_error("Could not start Gemini network request (error %d). Offline Scanner is always ready!" % int(req_err))

	var resp: Array = await req.request_completed
	if is_instance_valid(req):
		req.queue_free()

	if resp.size() < 4:
		return _make_error("Gemini request returned an incomplete response.")

	var result_code: int = int(resp[0])
	var http_status: int = int(resp[1])
	var body_bytes: PackedByteArray = resp[3] as PackedByteArray
	var raw_body: String = body_bytes.get_string_from_utf8()

	if result_code == HTTPRequest.RESULT_TIMEOUT:
		return _make_error("Gemini AI scan timed out — check your connection or use Offline Scanner.")
	if result_code != HTTPRequest.RESULT_SUCCESS:
		return _make_error("Could not reach Gemini AI (network code %d). Offline Scanner is always ready!" % result_code)

	if http_status != 200:
		var api_detail: String = _extract_api_error_detail(raw_body, api_key)
		if http_status == 401 or http_status == 403:
			return _make_error("Gemini API key was rejected (HTTP %d). Check GEMINI_API_KEY in .env." % http_status)
		if http_status == 404:
			return _make_error("Gemini model '%s' was not found (HTTP 404). Check GEMINI_MODEL in .env." % model)
		if http_status == 429:
			return _make_error("Gemini rate limit reached (HTTP 429) — please wait a moment or use Offline Scanner.")
		if not api_detail.is_empty():
			return _make_error("Gemini scan failed (HTTP %d): %s" % [http_status, api_detail])
		return _make_error("Gemini scan failed (HTTP %d) — try again or use Offline Scanner." % http_status)

	var parsed: Dictionary = parse_gemini_response(raw_body)
	parsed["message"] = _sanitize_message(str(parsed.get("message", "")), api_key)
	return parsed


# ==============================================================================
# INTERNAL PARSING & NORMALIZATION HELPERS
# ==============================================================================

static func _make_error(msg: String) -> Dictionary:
	var empty_notes: Array[Dictionary] = []
	var empty_lh: Array[Dictionary] = []
	return {
		"ok": false,
		"message": msg,
		"notes": empty_notes,
		"lh_notes": empty_lh,
		"title": DEFAULT_TITLE,
		"key_signature": "C",
		"time_signature": "4/4",
		"bpm": DEFAULT_BPM,
	}


static func _sanitize_message(msg: String, api_key: String) -> String:
	var out: String = msg
	var clean_key: String = api_key.strip_edges()
	if not clean_key.is_empty():
		out = out.replace(clean_key, "[REDACTED]")
		out = out.replace(clean_key.uri_encode(), "[REDACTED]")
	return out


static func _parse_json_quiet(text: String) -> Variant:
	var clean: String = text.strip_edges()
	if clean.is_empty():
		return null
	var parser := JSON.new()
	if parser.parse(clean) == OK:
		return parser.data
	return null


static func _extract_api_error_detail(raw_body: String, api_key: String) -> String:
	var parsed: Variant = _parse_json_quiet(raw_body)
	if typeof(parsed) == TYPE_DICTIONARY:
		var err_var: Variant = (parsed as Dictionary).get("error", {})
		if typeof(err_var) == TYPE_DICTIONARY:
			var detail: String = str((err_var as Dictionary).get("message", "")).strip_edges()
			return _sanitize_message(detail, api_key)
	return ""


static func _extract_score_from_envelope(envelope: Dictionary) -> Dictionary:
	var cands_var: Variant = envelope.get("candidates", [])
	if typeof(cands_var) != TYPE_ARRAY or (cands_var as Array).is_empty():
		return {"ok": false, "message": "Gemini returned no transcription candidates."}

	var first_cand_var: Variant = (cands_var as Array)[0]
	if typeof(first_cand_var) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Gemini candidate payload was malformed."}
	var first_cand: Dictionary = first_cand_var as Dictionary

	var content_var: Variant = first_cand.get("content", {})
	if typeof(content_var) != TYPE_DICTIONARY:
		var reason: String = str(first_cand.get("finishReason", "")).strip_edges()
		return {"ok": false, "message": "Gemini did not return score content (%s)." % (reason if not reason.is_empty() else "empty")}

	var parts_var: Variant = (content_var as Dictionary).get("parts", [])
	if typeof(parts_var) != TYPE_ARRAY or (parts_var as Array).is_empty():
		return {"ok": false, "message": "Gemini candidate contained no text parts."}

	var text_chunks: Array[String] = []
	for raw_part in (parts_var as Array):
		if typeof(raw_part) != TYPE_DICTIONARY:
			continue
		var part: Dictionary = raw_part as Dictionary
		if bool(part.get("thought", false)):
			continue
		var t: String = str(part.get("text", "")).strip_edges()
		if not t.is_empty():
			text_chunks.append(t)

	if text_chunks.is_empty():
		return {"ok": false, "message": "Gemini response had no readable JSON text."}

	# Try each chunk individually (newest/last non-thought chunk first if multiple), then joined
	for i in range(text_chunks.size() - 1, -1, -1):
		var parsed_chunk: Variant = _parse_json_object_lenient(text_chunks[i])
		if typeof(parsed_chunk) == TYPE_DICTIONARY:
			return {"ok": true, "score": parsed_chunk as Dictionary}

	var combined: String = "\n".join(text_chunks)
	var parsed_combined: Variant = _parse_json_object_lenient(combined)
	if typeof(parsed_combined) == TYPE_DICTIONARY:
		return {"ok": true, "score": parsed_combined as Dictionary}

	return {"ok": false, "message": "Could not parse JSON score inside Gemini response."}


static func _parse_json_object_lenient(raw_text: String) -> Variant:
	var cleaned: String = _strip_code_fences(raw_text)
	var direct: Variant = _parse_json_quiet(cleaned)
	if typeof(direct) == TYPE_DICTIONARY:
		return direct
	var sliced: String = _extract_json_object_text(cleaned)
	if not sliced.is_empty():
		var fallback: Variant = _parse_json_quiet(sliced)
		if typeof(fallback) == TYPE_DICTIONARY:
			return fallback
	return null


static func _strip_code_fences(text: String) -> String:
	var s: String = text.strip_edges()
	if s.begins_with("```"):
		var first_nl: int = s.find("\n")
		if first_nl >= 0:
			s = s.substr(first_nl + 1)
		else:
			s = s.trim_prefix("```json").trim_prefix("```JSON").trim_prefix("```")
		s = s.strip_edges()
		if s.ends_with("```"):
			s = s.substr(0, s.length() - 3).strip_edges()
	return s


static func _extract_json_object_text(text: String) -> String:
	var s: String = _strip_code_fences(text)
	var start_idx: int = s.find("{")
	var end_idx: int = s.rfind("}")
	if start_idx >= 0 and end_idx > start_idx:
		return s.substr(start_idx, end_idx - start_idx + 1)
	return ""


static func _normalize_score_dict(score: Dictionary) -> Dictionary:
	var title: String = str(score.get("title", "")).strip_edges()
	if title.is_empty():
		title = DEFAULT_TITLE

	var key_sig: String = _normalize_key_signature(str(score.get("key_signature", "C")))
	var time_sig: String = _normalize_time_signature(str(score.get("time_signature", "4/4")))
	var bpm: int = _normalize_bpm(score.get("bpm", DEFAULT_BPM))

	var raw_notes_var: Variant = score.get("notes", [])
	var notes: Array[Dictionary] = []
	var pitched_rh: int = 0
	if typeof(raw_notes_var) == TYPE_ARRAY:
		for raw_item in (raw_notes_var as Array):
			if typeof(raw_item) != TYPE_DICTIONARY:
				continue
			var norm_note: Dictionary = _normalize_rh_note(raw_item as Dictionary)
			notes.append(norm_note)
			if not bool(norm_note["is_rest"]) and int(norm_note["midi"]) >= 0:
				pitched_rh += 1

	var raw_lh_var: Variant = score.get("lh_notes", [])
	var lh_notes: Array[Dictionary] = []
	var pitched_lh: int = 0
	if typeof(raw_lh_var) == TYPE_ARRAY:
		for raw_lh in (raw_lh_var as Array):
			if typeof(raw_lh) != TYPE_DICTIONARY:
				continue
			var norm_lh: Dictionary = _normalize_lh_note(raw_lh as Dictionary)
			lh_notes.append(norm_lh)
			if not bool(norm_lh["is_rest"]) and int(norm_lh["midi"]) >= 0:
				pitched_lh += 1

	if pitched_rh <= 0:
		return {
			"ok": false,
			"message": "Gemini did not detect any playable melody notes in this sheet image.",
			"notes": notes,
			"lh_notes": lh_notes,
			"title": title,
			"key_signature": key_sig,
			"time_signature": time_sig,
			"bpm": bpm,
		}

	var lh_suffix: String = " + %d LH" % pitched_lh if pitched_lh > 0 else ""
	var msg: String = "Detected %d notes%s in %s (%s, %d BPM)" % [
		pitched_rh, lh_suffix, key_sig, time_sig, bpm
	]
	return {
		"ok": true,
		"message": msg,
		"notes": notes,
		"lh_notes": lh_notes,
		"title": title,
		"key_signature": key_sig,
		"time_signature": time_sig,
		"bpm": bpm,
	}


static func _normalize_rh_note(item: Dictionary) -> Dictionary:
	var beats: float = _snap_duration(item.get("beats", item.get("dur", 1.0)))
	var chord_str: String = str(item.get("chord", "")).strip_edges()
	var explicit_rest: bool = bool(item.get("is_rest", false))

	var extracted_midis: Array[int] = _extract_clamped_midis(item.get("midis", []))
	var has_midi: bool = item.has("midi") and item["midi"] != null and typeof(item["midi"]) != TYPE_BOOL
	var raw_midi: int = int(round(float(item["midi"]))) if has_midi else -1

	var is_rest: bool = explicit_rest or (raw_midi < 0 and extracted_midis.is_empty())
	if is_rest:
		return {
			"midi": -1,
			"beats": beats,
			"is_rest": true,
			"chord": chord_str,
		}

	var final_midi: int = clampi(raw_midi, MIN_MIDI, MAX_MIDI) if raw_midi >= 0 else extracted_midis[extracted_midis.size() - 1]
	var out: Dictionary = {
		"midi": final_midi,
		"beats": beats,
		"is_rest": false,
		"chord": chord_str,
	}
	if extracted_midis.size() > 1:
		out["midis"] = extracted_midis
	return out


static func _normalize_lh_note(item: Dictionary) -> Dictionary:
	var beats: float = _snap_duration(item.get("beats", item.get("dur", 1.0)))
	var explicit_rest: bool = bool(item.get("is_rest", false))

	var midis: Array[int] = _extract_clamped_midis(item.get("midis", []))
	var has_midi: bool = item.has("midi") and item["midi"] != null and typeof(item["midi"]) != TYPE_BOOL
	var raw_midi: int = int(round(float(item["midi"]))) if has_midi else -1

	if explicit_rest or (midis.is_empty() and raw_midi < 0):
		var empty_arr: Array[int] = []
		return {
			"midi": -1,
			"midis": empty_arr,
			"beats": beats,
			"is_rest": true,
		}

	if midis.is_empty():
		midis.append(clampi(raw_midi, MIN_MIDI, MAX_MIDI))
	var primary_midi: int = midis[0]
	return {
		"midi": primary_midi,
		"midis": midis,
		"beats": beats,
		"is_rest": false,
	}


static func _extract_clamped_midis(raw_list: Variant) -> Array[int]:
	var out: Array[int] = []
	if typeof(raw_list) != TYPE_ARRAY:
		return out
	for raw_m in (raw_list as Array):
		if raw_m == null or typeof(raw_m) == TYPE_BOOL:
			continue
		var m_val: int = int(round(float(raw_m)))
		if m_val < 0:
			continue
		var clamped: int = clampi(m_val, MIN_MIDI, MAX_MIDI)
		if not out.has(clamped):
			out.append(clamped)
	out.sort()
	return out


static func _snap_duration(raw_val: Variant) -> float:
	if raw_val == null or typeof(raw_val) == TYPE_BOOL:
		return 1.0
	var d: float = float(raw_val)
	if is_nan(d) or is_inf(d) or d <= 0.0:
		return 1.0
	var best: float = 1.0
	var best_err: float = 9999.0
	for q in VALID_DURATIONS:
		var err: float = absf(d - q)
		if err < best_err:
			best_err = err
			best = q
	return best


static func _normalize_key_signature(raw_key: String) -> String:
	var clean: String = raw_key.strip_edges().replace("♯", "#").replace("♭", "b")
	if clean.is_empty():
		return "C"
	if MusicTheory.KEY_SIGNATURES.has(clean):
		return clean
	var upper: String = clean.to_upper()
	if KEY_SIGNATURE_ALIASES.has(upper):
		var mapped: String = str(KEY_SIGNATURE_ALIASES[upper])
		if MusicTheory.KEY_SIGNATURES.has(mapped):
			return mapped
	# Try first token (e.g. "G Major (1#)" -> "G")
	var parts: PackedStringArray = clean.split(" ", false)
	if not parts.is_empty():
		var head: String = parts[0].strip_edges()
		if MusicTheory.KEY_SIGNATURES.has(head):
			return head
		var head_up: String = head.to_upper()
		if KEY_SIGNATURE_ALIASES.has(head_up):
			return str(KEY_SIGNATURE_ALIASES[head_up])
	return "C"


static func _normalize_time_signature(raw_ts: String) -> String:
	var clean: String = raw_ts.strip_edges().replace(" ", "")
	if VALID_TIME_SIGNATURES.has(clean):
		return clean
	return "4/4"


static func _normalize_bpm(raw_bpm: Variant) -> int:
	if raw_bpm == null or typeof(raw_bpm) == TYPE_BOOL:
		return DEFAULT_BPM
	var val: int = int(round(float(raw_bpm)))
	if val <= 0:
		return DEFAULT_BPM
	return clampi(val, 40, 220)

class_name YouTubeImporter
extends RefCounted

# Imports Karaoke charts (lyrics + melody pitch contour) from:
#   1. YouTube URLs on Desktop via yt-dlp (+ optional ffmpeg WAV -> built-in YIN pitch scanner!)
#   2. Timestamped WebVTT (.vtt) or LRC (.lrc) lyrics pasted directly (works offline & on Android!)
#   3. Local 16-bit PCM WAV files -> melody pitch contour extraction via YinDetector
# Saved persistently under user://karaoke_songs/*.json so imported songs work offline forever.

const SONGS_DIR := "user://karaoke_songs"


static func extract_video_id(url: String) -> String:
	var clean := url.strip_edges()
	if clean.is_empty():
		return ""
	var re := RegEx.new()
	re.compile("(?:v=|youtu\\.be/|shorts/|embed/)([A-Za-z0-9_-]{11})")
	var m := re.search(clean)
	if m != null:
		return m.get_string(1)
	if clean.length() == 11:
		var re2 := RegEx.new()
		re2.compile("^[A-Za-z0-9_-]{11}$")
		if re2.search(clean) != null:
			return clean
	return ""


static func parse_vtt_lyrics(vtt_text: String) -> Array[Dictionary]:
	var lines := vtt_text.replace("\r\n", "\n").split("\n")
	var out: Array[Dictionary] = []
	var time_re := RegEx.new()
	time_re.compile("(\\d{1,2}:)?(\\d{2}):(\\d{2})[\\.,](\\d{3})\\s*-->\\s*(\\d{1,2}:)?(\\d{2}):(\\d{2})[\\.,](\\d{3})")
	var tag_re := RegEx.new()
	tag_re.compile("<[^>]+>")

	var i := 0
	var last_clean := ""
	while i < lines.size():
		var line := lines[i].strip_edges()
		var m := time_re.search(line)
		if m != null:
			var start_s := _vtt_match_to_sec(m, 1)
			var end_s := _vtt_match_to_sec(m, 5)
			i += 1
			var text_parts: Array[String] = []
			while i < lines.size() and not lines[i].strip_edges().is_empty():
				var raw := tag_re.sub(lines[i], "", true).strip_edges()
				raw = raw.replace("&amp;", "&").replace("&apos;", "'").replace("&#39;", "'").replace("&quot;", "\"")
				if not raw.is_empty():
					text_parts.append(raw)
				i += 1
			var lyric := " ".join(text_parts).strip_edges()
			if not lyric.is_empty() and lyric != last_clean:
				last_clean = lyric
				var dur := maxf(0.4, end_s - start_s)
				out.append({
					"start": start_s,
					"duration": minf(dur, 6.0),
					"lyric": lyric,
				})
		else:
			i += 1
	return out


static func _vtt_match_to_sec(m: RegExMatch, group_offset: int) -> float:
	var h_str := m.get_string(group_offset)
	var h := 0.0 if h_str.is_empty() else float(h_str.replace(":", ""))
	var mins := float(m.get_string(group_offset + 1))
	var secs := float(m.get_string(group_offset + 2))
	var ms := float(m.get_string(group_offset + 3))
	return h * 3600.0 + mins * 60.0 + secs + ms / 1000.0


static func parse_lrc_lyrics(lrc_text: String) -> Array[Dictionary]:
	var lines := lrc_text.replace("\r\n", "\n").split("\n")
	var re := RegEx.new()
	re.compile("\\[(\\d{1,2}):(\\d{2})(?:\\.(\\d{1,3}))?\\](.*)")
	var stamped: Array[Dictionary] = []

	for raw in lines:
		var m := re.search(raw.strip_edges())
		if m != null:
			var mins := float(m.get_string(1))
			var secs := float(m.get_string(2))
			var frac_str := m.get_string(3)
			var frac := 0.0
			if not frac_str.is_empty():
				frac = float(frac_str) / pow(10.0, float(frac_str.length()))
			var lyric := m.get_string(4).strip_edges()
			if not lyric.is_empty():
				stamped.append({
					"start": mins * 60.0 + secs + frac,
					"lyric": lyric,
				})

	stamped.sort_custom(func(a, b): return float(a["start"]) < float(b["start"]))
	var out: Array[Dictionary] = []
	for i in range(stamped.size()):
		var start_s := float(stamped[i]["start"])
		var dur := 2.4
		if i + 1 < stamped.size():
			dur = clampf(float(stamped[i + 1]["start"]) - start_s, 0.45, 5.0)
		out.append({
			"start": start_s,
			"duration": dur,
			"lyric": str(stamped[i]["lyric"]),
		})
	return out


# Pure-GDScript 16-bit PCM WAV reader -> extracts melody pitch contour using YinDetector!
static func extract_pitch_contour_from_wav(wav_path: String, step_sec: float = 0.22, max_sec: float = 90.0) -> Array[Dictionary]:
	var contour: Array[Dictionary] = []
	if not FileAccess.file_exists(wav_path):
		return contour
	var f := FileAccess.open(wav_path, FileAccess.READ)
	if f == null or f.get_length() < 44:
		return contour

	var riff := f.get_buffer(4).get_string_from_ascii()
	f.get_32() # file size
	var wave := f.get_buffer(4).get_string_from_ascii()
	if riff != "RIFF" or wave != "WAVE":
		f.close()
		return contour

	var sample_rate := 22050
	var channels := 1
	var bits_per_sample := 16
	var data_bytes := PackedByteArray()

	while f.get_position() + 8 <= f.get_length():
		var chunk_id := f.get_buffer(4).get_string_from_ascii()
		var chunk_size := int(f.get_32())
		if chunk_id == "fmt ":
			var fmt_start := f.get_position()
			var _audio_fmt := f.get_16()
			channels = maxi(1, int(f.get_16()))
			sample_rate = maxi(8000, int(f.get_32()))
			f.get_32() # byte rate
			f.get_16() # block align
			bits_per_sample = int(f.get_16())
			f.seek(fmt_start + chunk_size)
		elif chunk_id == "data":
			var max_bytes := mini(chunk_size, int(max_sec * float(sample_rate) * float(channels) * 2.0))
			data_bytes = f.get_buffer(max_bytes)
			break
		else:
			f.seek(f.get_position() + chunk_size)
	f.close()

	if bits_per_sample != 16 or data_bytes.is_empty():
		return contour

	var frame_stride := channels * 2
	var total_frames := int(data_bytes.size() / frame_stride)
	var win_size := 2048
	var hop := maxi(256, int(round(step_sec * float(sample_rate))))
	var window := PackedFloat32Array()
	window.resize(win_size)

	var pos := 0
	var prev_event: Dictionary = {}
	while pos + win_size <= total_frames:
		for i in range(win_size):
			var b_idx := (pos + i) * frame_stride
			var lo := int(data_bytes[b_idx])
			var hi := int(data_bytes[b_idx + 1])
			var s16 := lo | (hi << 8)
			if s16 >= 32768:
				s16 -= 65536
			window[i] = float(s16) / 32768.0

		var res := YinDetector.detect(window, float(sample_rate), 110.0, 900.0, 0.17, 0.015)
		var t_sec := float(pos) / float(sample_rate)
		if bool(res["detected"]):
			var midi_n := clampi(int(round(MusicTheory.freq_to_midi_float(float(res["frequency"])))), 45, 81)
			if not prev_event.is_empty() and int(prev_event["midi"]) == midi_n and (t_sec - (float(prev_event["start"]) + float(prev_event["duration"]))) <= step_sec * 1.4:
				prev_event["duration"] = (t_sec + step_sec) - float(prev_event["start"])
			else:
				var ev := {"start": t_sec, "duration": step_sec, "midi": midi_n}
				contour.append(ev)
				prev_event = ev
		pos += hop

	return contour


# Combines lyrics and pitch contour (supports lyrics+pitch, pitch-only, or lyrics-only charts!)
static func merge_lyrics_and_pitches(
	lyrics: Array[Dictionary],
	pitches: Array[Dictionary],
	home_midi: int = 60
) -> Array[Dictionary]:
	var events: Array[Dictionary] = []

	# Case 1: Pitch-only (no subtitles on video, e.g. instrumental / humming / vocal melody track!)
	if lyrics.is_empty() and not pitches.is_empty():
		for p in pitches:
			var m := int(p["midi"])
			events.append({
				"start": float(p["start"]),
				"duration": maxf(0.28, float(p["duration"])),
				"midi": m,
				"lyric": "%s (%s)" % [MusicTheory.midi_to_note_name(m), MusicTheory.midi_to_solfege(m)],
			})
		return events

	# Case 2: Lyrics + Pitch contour (snap each lyric phrase to median detected pitch in its window!)
	if not lyrics.is_empty() and not pitches.is_empty():
		for lyr in lyrics:
			var s := float(lyr["start"])
			var d := float(lyr["duration"])
			var e := s + d
			var bucket: Array[int] = []
			for p in pitches:
				var ps := float(p["start"])
				if ps >= s and ps < e:
					bucket.append(int(p["midi"]))
			if bucket.is_empty():
				for p in pitches:
					var ps := float(p["start"])
					if ps >= s - 0.12 and ps <= e + 0.12:
						bucket.append(int(p["midi"]))
			var chosen_midi := home_midi + 4
			if not bucket.is_empty():
				bucket.sort()
				chosen_midi = bucket[int(bucket.size() / 2)]
			events.append({
				"start": s,
				"duration": d,
				"midi": chosen_midi,
				"lyric": str(lyr["lyric"]),
			})
		return events

	# Case 3: Lyrics only (assign a gentle singable pentatonic guide line so learners can still practice pitch!)
	var guide_pattern := [0, 2, 4, 7, 4, 2]
	for i in range(lyrics.size()):
		var lyr := lyrics[i]
		events.append({
			"start": float(lyr["start"]),
			"duration": float(lyr["duration"]),
			"midi": home_midi + guide_pattern[i % guide_pattern.size()],
			"lyric": str(lyr["lyric"]),
		})
	return events


static func import_from_youtube(url: String, extract_audio_pitch: bool = true, home_midi: int = 60) -> Dictionary:
	var vid := extract_video_id(url)
	if vid.is_empty():
		return {"ok": false, "message": "Please paste a valid YouTube URL (e.g. https://www.youtube.com/watch?v=...)."}

	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web"):
		return {
			"ok": false,
			"needs_helper": true,
			"message": "Direct YouTube download needs desktop yt-dlp. On Android, paste LRC/VTT lyrics below or import a JSON chart created with tools/import_youtube_song.py!",
		}

	# Verify yt-dlp availability
	var check_out: Array = []
	var ytdlp_bin := "yt-dlp"
	var code := OS.execute(ytdlp_bin, ["--version"], check_out, true)
	if code != 0:
		return {
			"ok": false,
			"needs_helper": true,
			"message": "yt-dlp was not found on your PATH. Install yt-dlp (and ffmpeg for pitch extraction), or paste LRC/VTT lyrics right below!",
		}

	var tmp_dir := OS.get_user_data_dir().path_join("yt_tmp_" + vid)
	DirAccess.make_dir_recursive_absolute(tmp_dir)
	var out_tpl := tmp_dir.path_join("track.%(ext)s")

	# Fetch title + subtitles (auto or manual English)
	var title_out: Array = []
	OS.execute(ytdlp_bin, ["--no-playlist", "--print", "%(title)s", url], title_out, true)
	var song_title := "YouTube Song (%s)" % vid
	if not title_out.is_empty():
		var t_clean := str(title_out[0]).strip_edges().split("\n")[0].strip_edges()
		if not t_clean.is_empty():
			song_title = t_clean

	var sub_out: Array = []
	OS.execute(ytdlp_bin, [
		"--no-playlist", "--skip-download",
		"--write-auto-subs", "--write-subs",
		"--sub-langs", "en.*,en",
		"--sub-format", "vtt",
		"-o", out_tpl,
		url,
	], sub_out, true)

	var lyrics: Array[Dictionary] = []
	var d := DirAccess.open(tmp_dir)
	if d != null:
		d.list_dir_begin()
		var fname := d.get_next()
		while not fname.is_empty():
			if fname.ends_with(".vtt"):
				var f := FileAccess.open(tmp_dir.path_join(fname), FileAccess.READ)
				if f != null:
					lyrics = parse_vtt_lyrics(f.get_as_text())
					f.close()
					break
			fname = d.get_next()

	# Optional audio download -> WAV -> YinDetector pitch contour
	var pitches: Array[Dictionary] = []
	if extract_audio_pitch:
		var wav_path := tmp_dir.path_join("track.wav")
		var audio_out: Array = []
		var a_code := OS.execute(ytdlp_bin, [
			"--no-playlist", "-x",
			"--audio-format", "wav",
			"--postprocessor-args", "ffmpeg:-ac 1 -ar 22050 -t 90",
			"-o", out_tpl,
			url,
		], audio_out, true)
		if a_code == 0 and FileAccess.file_exists(wav_path):
			pitches = extract_pitch_contour_from_wav(wav_path, 0.22, 90.0)

	var events := merge_lyrics_and_pitches(lyrics, pitches, home_midi)
	if events.is_empty():
		return {
			"ok": false,
			"message": "Couldn't find English captions or extractable audio for that video. Try a video with captions or paste LRC/VTT lyrics below!",
		}

	var last_ev := events[events.size() - 1]
	var total_dur := float(last_ev["start"]) + float(last_ev["duration"]) + 1.0
	var chart := {
		"id": "yt_" + vid,
		"title": song_title,
		"artist": "YouTube Import (%s)" % ("Lyrics + Pitch" if (not lyrics.is_empty() and not pitches.is_empty()) else ("Pitch Only" if lyrics.is_empty() else "Lyrics + Guide")),
		"source_url": url,
		"bpm": 100.0,
		"total_duration": total_dur,
		"events": events,
	}
	save_custom_song(chart)
	return {"ok": true, "chart": chart, "message": "Imported '%s' (%d phrases)!" % [song_title, events.size()]}


static func create_chart_from_pasted_text(title: String, raw_text: String, home_midi: int = 60) -> Dictionary:
	var clean_title := title.strip_edges()
	if clean_title.is_empty():
		clean_title = "My Karaoke Song"

	var lyrics: Array[Dictionary] = []
	if raw_text.contains("-->"):
		lyrics = parse_vtt_lyrics(raw_text)
	elif raw_text.contains("[") and raw_text.contains(":"):
		lyrics = parse_lrc_lyrics(raw_text)
	else:
		# Plain lines -> auto-pace 2.2 seconds per line so learners can paste ANY song lyrics!
		var t := 1.0
		for raw_line in raw_text.replace("\r\n", "\n").split("\n"):
			var ln := raw_line.strip_edges()
			if not ln.is_empty():
				lyrics.append({"start": t, "duration": 2.2, "lyric": ln})
				t += 2.4

	if lyrics.is_empty():
		return {"ok": false, "message": "Paste some lyrics (plain text, LRC, or WebVTT) first!"}

	var events := merge_lyrics_and_pitches(lyrics, [], home_midi)
	var last_ev := events[events.size() - 1]
	var chart := {
		"id": "custom_%d" % Time.get_unix_time_from_system(),
		"title": clean_title,
		"artist": "Custom Lyrics",
		"bpm": 96.0,
		"total_duration": float(last_ev["start"]) + float(last_ev["duration"]) + 1.0,
		"events": events,
	}
	save_custom_song(chart)
	return {"ok": true, "chart": chart, "message": "Created '%s' with %d lyric lines!" % [clean_title, events.size()]}


static func save_custom_song(chart: Dictionary) -> void:
	var abs_dir := ProjectSettings.globalize_path(SONGS_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var path := SONGS_DIR.path_join("%s.json" % str(chart.get("id", "song")))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(chart, "\t"))
		f.close()


static func list_saved_songs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var abs_dir := ProjectSettings.globalize_path(SONGS_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return out
	var d := DirAccess.open(SONGS_DIR)
	if d == null:
		return out
	d.list_dir_begin()
	var fn := d.get_next()
	while not fn.is_empty():
		if fn.ends_with(".json"):
			var f := FileAccess.open(SONGS_DIR.path_join(fn), FileAccess.READ)
			if f != null:
				var parsed = JSON.parse_string(f.get_as_text())
				f.close()
				if typeof(parsed) == TYPE_DICTIONARY and parsed.has("events"):
					out.append(parsed)
		fn = d.get_next()
	return out

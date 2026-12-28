#!/usr/bin/env python3
"""
Mulingo Companion Helper: Import a YouTube URL into an offline Mulingo Karaoke JSON chart.
Useful on Desktop or to transfer imported songs to Android (place in user://karaoke_songs/).

Requirements:
  - yt-dlp (pip install yt-dlp)
  - ffmpeg (optional, for melody pitch contour extraction)

Usage:
  python3 tools/import_youtube_song.py "https://www.youtube.com/watch?v=VIDEO_ID" -o song.json
"""

import argparse
import json
import math
import os
import re
import subprocess
import tempfile
import wave
import struct


def parse_vtt(vtt_text: str):
    lines = vtt_text.replace("\r\n", "\n").split("\n")
    time_re = re.compile(r"(\d{1,2}:)?(\d{2}):(\d{2})[.,](\d{3})\s*-->\s*(\d{1,2}:)?(\d{2}):(\d{2})[.,](\d{3})")
    tag_re = re.compile(r"<[^>]+>")
    out = []
    last = ""
    i = 0
    while i < len(lines):
        m = time_re.search(lines[i].strip())
        if m:
            def to_sec(idx):
                h = float(m.group(idx).replace(":", "")) if m.group(idx) else 0.0
                return h * 3600 + float(m.group(idx + 1)) * 60 + float(m.group(idx + 2)) + float(m.group(idx + 3)) / 1000.0
            start_s = to_sec(1)
            end_s = to_sec(5)
            i += 1
            parts = []
            while i < len(lines) and lines[i].strip():
                clean = tag_re.sub("", lines[i]).strip()
                if clean:
                    parts.append(clean)
                i += 1
            lyric = " ".join(parts).strip()
            if lyric and lyric != last:
                last = lyric
                out.append({"start": round(start_s, 3), "duration": round(max(0.4, min(6.0, end_s - start_s)), 3), "lyric": lyric})
        else:
            i += 1
    return out


def yin_detect(samples, sr, min_f=110.0, max_f=900.0, thresh=0.17, rms_gate=0.015):
    n = len(samples)
    rms = math.sqrt(sum(s * s for s in samples) / max(1, n))
    if rms < rms_gate:
        return None
    half = n // 2
    min_lag = max(2, int(sr / max_f))
    max_lag = min(half - 1, int(sr / min_f))
    diff = [0.0] * (max_lag + 1)
    for tau in range(1, max_lag + 1):
        diff[tau] = sum((samples[j] - samples[j + tau]) ** 2 for j in range(half))
    cmnd = [1.0] * (max_lag + 1)
    run = 0.0
    for tau in range(1, max_lag + 1):
        run += diff[tau]
        cmnd[tau] = (diff[tau] * tau / run) if run > 0 else 1.0
    tau_est = -1
    tau = min_lag
    while tau <= max_lag:
        if cmnd[tau] < thresh:
            while tau + 1 <= max_lag and cmnd[tau + 1] < cmnd[tau]:
                tau += 1
            tau_est = tau
            break
        tau += 1
    if tau_est <= 0:
        return None
    freq = sr / float(tau_est)
    return int(round(69.0 + 12.0 * math.log2(freq / 440.0)))


def main():
    parser = argparse.ArgumentParser(description="Convert a YouTube video to a Mulingo Karaoke JSON chart.")
    parser.add_argument("url", help="YouTube URL")
    parser.add_argument("-o", "--output", default="youtube_karaoke.json", help="Output JSON file path")
    parser.add_argument("--no-audio", action="store_true", help="Skip audio pitch extraction (lyrics only)")
    args = parser.parse_args()

    with tempfile.TemporaryDirectory() as tmp:
        tpl = os.path.join(tmp, "track.%(ext)s")
        title = subprocess.check_output(["yt-dlp", "--no-playlist", "--print", "%(title)s", args.url], text=True).strip().splitlines()[0]
        subprocess.run(["yt-dlp", "--no-playlist", "--skip-download", "--write-auto-subs", "--write-subs", "--sub-langs", "en.*,en", "--sub-format", "vtt", "-o", tpl, args.url], check=False)

        lyrics = []
        for fn in os.listdir(tmp):
            if fn.endswith(".vtt"):
                with open(os.path.join(tmp, fn), "r", encoding="utf-8", errors="ignore") as f:
                    lyrics = parse_vtt(f.read())
                break

        pitches = []
        if not args.no_audio:
            res = subprocess.run(["yt-dlp", "--no-playlist", "-x", "--audio-format", "wav", "--postprocessor-args", "ffmpeg:-ac 1 -ar 22050 -t 90", "-o", tpl, args.url], check=False)
            wav_path = os.path.join(tmp, "track.wav")
            if res.returncode == 0 and os.path.exists(wav_path):
                with wave.open(wav_path, "rb") as w:
                    sr = w.getframerate()
                    raw = w.readframes(w.getnframes())
                    samples = [v / 32768.0 for v in struct.unpack(f"<{len(raw)//2}h", raw)]
                hop = int(sr * 0.25)
                for pos in range(0, len(samples) - 2048, hop):
                    m = yin_detect(samples[pos:pos + 2048], sr)
                    if m is not None:
                        pitches.append({"start": pos / sr, "duration": 0.25, "midi": max(45, min(81, m))})

        events = []
        if lyrics:
            for i, lyr in enumerate(lyrics):
                s, d = lyr["start"], lyr["duration"]
                bucket = [p["midi"] for p in pitches if s - 0.15 <= p["start"] <= s + d + 0.15]
                midi = sorted(bucket)[len(bucket) // 2] if bucket else (60 + [0, 2, 4, 7, 4, 2][i % 6])
                events.append({"start": s, "duration": d, "midi": midi, "lyric": lyr["lyric"]})
        else:
            for p in pitches:
                events.append({"start": p["start"], "duration": p["duration"], "midi": p["midi"], "lyric": f"MIDI {p['midi']}"})

        total = (events[-1]["start"] + events[-1]["duration"] + 1.0) if events else 10.0
        chart = {"id": "yt_cli", "title": title, "artist": "YouTube Import", "source_url": args.url, "bpm": 100.0, "total_duration": total, "events": events}
        with open(args.output, "w", encoding="utf-8") as f:
            json.dump(chart, f, indent=2)
        print(f"Saved {len(events)} karaoke phrases to {args.output}")


if __name__ == "__main__":
    main()

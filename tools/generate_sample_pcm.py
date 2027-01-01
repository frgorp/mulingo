#!/usr/bin/env python3
"""Generate 4-bit IMA ADPCM companion files (*.adpcm) for Mulingo's 36 OGG samples.

Reads `assets/audio/samples/manifest.json`, decodes each `.ogg` to 22,050 Hz mono
16-bit PCM via `ffmpeg`, encodes using standard 4-bit IMA ADPCM with a compact
20-byte `MADP` header, and writes `<basename>.adpcm` alongside each `.ogg`.

Does NOT modify `manifest.json`, `pubspec.yaml`, `pubspec.lock`, or any `.ogg`.
"""

from __future__ import annotations

import json
import math
import pathlib
import struct
import subprocess
import sys

SAMPLE_RATE = 22050
MAGIC = b"MADP"
VERSION = 1
CHANNELS = 1

IMA_INDEX_TABLE = (
    -1, -1, -1, -1, 2, 4, 6, 8,
    -1, -1, -1, -1, 2, 4, 6, 8,
)

IMA_STEP_TABLE = (
    7, 8, 9, 10, 11, 12, 13, 14, 16, 17,
    19, 21, 23, 25, 28, 31, 34, 37, 41, 45,
    50, 55, 60, 66, 73, 80, 88, 97, 107, 118,
    130, 143, 157, 173, 190, 209, 230, 253, 279, 307,
    337, 371, 408, 449, 494, 544, 598, 658, 724, 796,
    876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066,
    2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358,
    5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899,
    15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767,
)


def decode_ogg_to_pcm16(ogg_path: pathlib.Path, sample_rate: int = SAMPLE_RATE) -> list[int]:
    cmd = [
        "ffmpeg",
        "-v", "error",
        "-i", str(ogg_path),
        "-ac", "1",
        "-ar", str(sample_rate),
        "-f", "s16le",
        "-acodec", "pcm_s16le",
        "-",
    ]
    res = subprocess.run(cmd, check=True, capture_output=True)
    raw = res.stdout
    count = len(raw) // 2
    return list(struct.unpack(f"<{count}h", raw[: count * 2]))


def _decode_step(predictor: int, step_index: int, nibble: int) -> tuple[int, int]:
    step = IMA_STEP_TABLE[step_index]
    vpdiff = step >> 3
    if nibble & 4:
        vpdiff += step
    if nibble & 2:
        vpdiff += step >> 1
    if nibble & 1:
        vpdiff += step >> 2
    if nibble & 8:
        predictor -= vpdiff
    else:
        predictor += vpdiff
    if predictor > 32767:
        predictor = 32767
    elif predictor < -32768:
        predictor = -32768
    step_index += IMA_INDEX_TABLE[nibble]
    if step_index < 0:
        step_index = 0
    elif step_index > 88:
        step_index = 88
    return predictor, step_index


def _greedy_nibble(sample: int, predictor: int, step_index: int) -> int:
    step = IMA_STEP_TABLE[step_index]
    diff = sample - predictor
    sign = 8 if diff < 0 else 0
    if diff < 0:
        diff = -diff
    delta = (diff << 2) // step
    if delta > 7:
        delta = 7
    return sign | delta


def encode_ima_adpcm(samples: list[int], sample_rate: int = SAMPLE_RATE) -> tuple[bytes, float]:
    """Encode mono int16 samples into MADP v1 format using 1-step lookahead IMA ADPCM.

    Produces a 100% standard 4-bit IMA ADPCM bitstream (decoded with the canonical
    IMA decoder) while reducing slope-overload distortion on bright wind/brass tones.
    Returns (bytes, snr_db).
    """
    n = len(samples)
    if n == 0:
        header = struct.pack("<4sHHIIhBB", MAGIC, VERSION, CHANNELS, sample_rate, 0, 0, 0, 0)
        return header, 0.0

    predictor = samples[0]
    step_index = 0
    # Choose an initial step index close to the first delta for cleaner attack transient.
    if n > 1:
        first_diff = abs(samples[1] - samples[0])
        for idx, st in enumerate(IMA_STEP_TABLE):
            if st >= first_diff:
                step_index = idx
                break

    init_pred = predictor
    init_step = step_index

    nibbles = bytearray()
    sig_energy = float(samples[0] * samples[0])
    err_energy = 0.0

    low_nibble: int | None = None
    for i in range(1, n):
        s = samples[i]
        s_next = samples[i + 1] if i + 1 < n else s
        base = _greedy_nibble(s, predictor, step_index)
        sign_bit = base & 8
        mag = base & 7
        cands = (
            base,
            sign_bit | (mag + 1 if mag < 7 else 7),
            sign_bit | (mag - 1 if mag > 0 else 0),
            sign_bit | 7,
            base ^ 8,
        )
        best_cost = 1e30
        best_nibble = base
        best_pred = predictor
        best_si = step_index
        seen = 0
        for nb in cands:
            bit = 1 << nb
            if seen & bit:
                continue
            seen |= bit
            p1, si1 = _decode_step(predictor, step_index, nb)
            e1 = s - p1
            nb2 = _greedy_nibble(s_next, p1, si1)
            p2, _ = _decode_step(p1, si1, nb2)
            e2 = s_next - p2
            cost = e1 * e1 + 0.75 * e2 * e2
            if cost < best_cost:
                best_cost = cost
                best_nibble = nb
                best_pred = p1
                best_si = si1

        predictor = best_pred
        step_index = best_si

        if low_nibble is None:
            low_nibble = best_nibble
        else:
            nibbles.append(low_nibble | (best_nibble << 4))
            low_nibble = None

        sig_energy += float(s * s)
        e = s - predictor
        err_energy += float(e * e)

    if low_nibble is not None:
        nibbles.append(low_nibble)

    header = struct.pack(
        "<4sHHIIhBB",
        MAGIC,
        VERSION,
        CHANNELS,
        sample_rate,
        n,
        init_pred,
        init_step,
        0,
    )
    snr_db = 99.0 if err_energy <= 0.0 else 10.0 * math.log10(max(1.0, sig_energy) / err_energy)
    return header + bytes(nibbles), snr_db


def main() -> int:
    repo_root = pathlib.Path(__file__).resolve().parent.parent
    manifest_path = repo_root / "assets" / "audio" / "samples" / "manifest.json"
    if not manifest_path.exists():
        print(f"ERROR: manifest not found at {manifest_path}", file=sys.stderr)
        return 1

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    total_files = 0
    total_bytes = 0
    total_samples = 0
    min_snr = 999.0

    for timbre, entries in sorted(manifest.items()):
        for item in entries:
            rel_path = str(item["path"])
            if rel_path.startswith("res://"):
                rel_path = rel_path[6:]
            ogg_path = repo_root / rel_path
            if not ogg_path.exists():
                print(f"ERROR: missing OGG file {ogg_path}", file=sys.stderr)
                return 1
            adpcm_path = ogg_path.with_suffix(".adpcm")
            pcm = decode_ogg_to_pcm16(ogg_path, SAMPLE_RATE)
            encoded, snr_db = encode_ima_adpcm(pcm, SAMPLE_RATE)
            adpcm_path.write_bytes(encoded)

            total_files += 1
            total_bytes += len(encoded)
            total_samples += len(pcm)
            min_snr = min(min_snr, snr_db)
            print(
                f"  {adpcm_path.relative_to(repo_root)} "
                f"({len(pcm)} samples, {len(encoded):,} B, SNR {snr_db:.1f} dB)"
            )

    dur_sec = total_samples / SAMPLE_RATE
    print(
        f"\nGenerated {total_files} ADPCM files: "
        f"{total_bytes:,} bytes ({total_bytes / 1024.0:.1f} KB), "
        f"{dur_sec:.2f} s @ {SAMPLE_RATE} Hz, min SNR {min_snr:.1f} dB."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

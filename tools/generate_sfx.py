#!/usr/bin/env python3
"""Cyberpunk SFX for Endless Runner.

Retunes synth stubs (death/ramp/drop/exit/dropzone/level_up/ui/warn).
Trims + normalizes existing Imagine one-shots (jump/roll/lane/coin).
Does not overwrite music stems or unused near-miss.
"""
from __future__ import annotations
import math
import os
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")


def clamp(x: float) -> float:
    return max(-1.0, min(1.0, x))


def write_wav(name: str, samples: list[float], sr: int = SR) -> None:
    path = os.path.join(OUT, name)
    os.makedirs(OUT, exist_ok=True)
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        frames = b"".join(struct.pack("<h", int(clamp(s) * 32767)) for s in samples)
        w.writeframes(frames)
    print("wrote", name, f"({len(samples)/sr:.3f}s)")


def env(i: int, n: int, a: float = 0.008, r: float = 0.12) -> float:
    t = i / max(n - 1, 1)
    atk = min(1.0, t / max(a, 1e-4))
    rel = 1.0
    if t > 1.0 - r:
        rel = max(0.0, (1.0 - t) / max(r, 1e-4))
    return atk * rel


def tone(freq: float, dur: float, vol: float = 0.5, wave_fn: str = "sin") -> list[float]:
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        phase = 2 * math.pi * freq * t
        if wave_fn == "sq":
            s = 1.0 if math.sin(phase) >= 0 else -1.0
        elif wave_fn == "saw":
            s = 2.0 * ((freq * t) % 1.0) - 1.0
        else:
            s = math.sin(phase)
        out.append(s * vol * env(i, n))
    return out


def noise(dur: float, vol: float = 0.3, seed: int = 1, a: float = 0.002, r: float = 0.18) -> list[float]:
    n = int(SR * dur)
    out = []
    x = seed
    for i in range(n):
        x = (1103515245 * x + 12345) & 0x7FFFFFFF
        s = (x / 0x7FFFFFFF) * 2.0 - 1.0
        out.append(s * vol * env(i, n, a, r))
    return out


def mix(*tracks: list[float]) -> list[float]:
    length = max((len(t) for t in tracks), default=0)
    out = [0.0] * length
    for t in tracks:
        for i, s in enumerate(t):
            out[i] += s
    peak = max((abs(s) for s in out), default=1.0) or 1.0
    if peak > 0.88:
        out = [s * 0.88 / peak for s in out]
    return out


def offset(samples: list[float], t: float) -> list[float]:
    return [0.0] * int(SR * t) + samples


def click_transient(dur: float = 0.007, vol: float = 0.55, seed: int = 5) -> list[float]:
    n = max(int(SR * dur), 2)
    out = []
    x = seed
    for i in range(n):
        x = (1103515245 * x + 12345) & 0x7FFFFFFF
        s = (x / 0x7FFFFFFF) * 2.0 - 1.0
        t = i / (n - 1)
        out.append(s * vol * (1.0 - t) ** 2.4)
    return out


def exp_chirp(
    f0: float,
    f1: float,
    dur: float,
    vol: float = 0.4,
    grit: float = 0.12,
    a: float = 0.004,
    r: float = 0.22,
) -> list[float]:
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / max(n - 1, 1)
        if f0 > 1.0 and f1 > 1.0:
            f = f0 * ((f1 / f0) ** t)
        else:
            f = f0 + (f1 - f0) * t
        phase += 2 * math.pi * f / SR
        s = math.sin(phase)
        s = (1.0 - grit) * s + grit * (1.0 if s >= 0 else -1.0)
        out.append(s * vol * env(i, n, a, r))
    return out


def digital_blip(freq: float, dur: float, vol: float = 0.32) -> list[float]:
    """Short UI tick: sine + faint square, snappy envelope."""
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        s = 0.82 * math.sin(2 * math.pi * freq * t)
        s += 0.18 * (1.0 if math.sin(2 * math.pi * freq * 2.0 * t) >= 0 else -1.0)
        out.append(s * vol * env(i, n, 0.004, 0.28))
    return out


def load_wav(path: str) -> tuple[int, int, list[list[float]]]:
    with wave.open(path, "r") as w:
        nch, sw, sr, nf = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
        raw = w.readframes(nf)
    if sw != 2:
        raise ValueError(f"expected 16-bit wav: {path}")
    samples = struct.unpack("<" + "h" * (len(raw) // 2), raw)
    frames: list[list[float]] = []
    for i in range(nf):
        frames.append([samples[i * nch + c] / 32768.0 for c in range(nch)])
    return sr, nch, frames


def write_wav_ex(path: str, sr: int, nch: int, frames: list[list[float]]) -> None:
    packed = []
    for fr in frames:
        for c in range(nch):
            packed.append(struct.pack("<h", int(clamp(fr[c]) * 32767)))
    with wave.open(path, "w") as w:
        w.setnchannels(nch)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(b"".join(packed))
    print("polished", os.path.basename(path), f"({len(frames)/sr:.3f}s {sr}Hz ch={nch})")


def polish_file(
    src_name: str,
    dst_name: str,
    peak: float = 0.82,
    max_s: float = 0.32,
    fade_s: float = 0.012,
    thresh: float = 0.016,
) -> None:
    src = os.path.join(OUT, src_name)
    dst = os.path.join(OUT, dst_name)
    sr, nch, frames = load_wav(src)
    last = 0
    for i, fr in enumerate(frames):
        if max(abs(x) for x in fr) > thresh:
            last = i
    end = min(len(frames) - 1, last + int(fade_s * sr))
    end = min(end, int(max_s * sr))
    cut = [list(fr) for fr in frames[: end + 1]]
    nfade = min(int(fade_s * sr), max(len(cut) // 4, 2))
    for i in range(nfade):
        g = (nfade - i) / nfade
        idx = len(cut) - nfade + i
        cut[idx] = [x * g for x in cut[idx]]
    peak_now = max((max(abs(x) for x in fr) for fr in cut), default=1e-9) or 1e-9
    g = min(peak / peak_now, 8.0)
    cut = [[x * g for x in fr] for fr in cut]
    write_wav_ex(dst, sr, nch, cut)


def write_synth_stubs() -> None:
    # Death: metallic impact + digital down-glitch (not organic rumble)
    write_wav(
        "death.wav",
        mix(
            click_transient(0.009, 0.62, 3),
            exp_chirp(980, 72, 0.24, 0.40, 0.22, 0.002, 0.32),
            digital_blip(1480, 0.028, 0.22),
            offset(digital_blip(1720, 0.022, 0.18), 0.045),
            offset(digital_blip(2100, 0.018, 0.14), 0.085),
            offset(digital_blip(900, 0.020, 0.12), 0.125),
            noise(0.06, 0.16, 4, 0.001, 0.45),
        ),
    )
    # Ramp: neon whoosh, clear attack
    write_wav(
        "ramp.wav",
        mix(
            click_transient(0.006, 0.42, 8),
            exp_chirp(160, 1480, 0.15, 0.40, 0.14, 0.006, 0.28),
            digital_blip(1320, 0.06, 0.16),
            tone(440, 0.08, 0.10),
        ),
    )
    # Drop: digital descent
    write_wav(
        "drop_underground.wav",
        mix(
            click_transient(0.007, 0.38, 11),
            exp_chirp(760, 68, 0.20, 0.40, 0.16, 0.004, 0.30),
            digital_blip(520, 0.05, 0.14),
            noise(0.08, 0.10, 9, 0.002, 0.4),
        ),
    )
    # Exit: digital rise
    write_wav(
        "exit_underground.wav",
        mix(
            click_transient(0.005, 0.32, 13),
            exp_chirp(90, 980, 0.16, 0.38, 0.12, 0.006, 0.26),
            digital_blip(880, 0.05, 0.14),
            digital_blip(1320, 0.06, 0.10),
        ),
    )
    # Dropzone: UI ping
    write_wav(
        "dropzone.wav",
        mix(
            digital_blip(880, 0.045, 0.28),
            digital_blip(1320, 0.07, 0.20),
            click_transient(0.004, 0.22, 17),
        ),
    )
    # Level-up: hi-tech arpeggio, snappy
    write_wav(
        "level_up.wav",
        mix(
            digital_blip(523, 0.055, 0.22),
            offset(digital_blip(659, 0.055, 0.22), 0.04),
            offset(digital_blip(784, 0.065, 0.24), 0.08),
            offset(digital_blip(1046, 0.09, 0.20), 0.12),
            click_transient(0.005, 0.20, 19),
        ),
    )
    # UI click: tight digital tick
    write_wav(
        "ui_click.wav",
        mix(
            click_transient(0.004, 0.28, 21),
            digital_blip(2100, 0.028, 0.26),
            digital_blip(1400, 0.022, 0.12),
        ),
    )
    # Warn: quiet tick (playback stays disabled — file only)
    write_wav(
        "warn_pulse.wav",
        mix(
            digital_blip(880, 0.032, 0.16),
            digital_blip(440, 0.028, 0.10),
        ),
    )


def polish_existing_oneshots() -> None:
    # Keep Imagine sources; trim tails + lift quiet lane/coin transients.
    polish_file(
        "Short_cyberpunk_jump_#2-1786040240670.wav",
        "jump.wav",
        peak=0.84,
        max_s=0.28,
    )
    polish_file(
        "Fast_low_cyber_slide_#4-1786040505052.wav",
        "roll.wav",
        peak=0.82,
        max_s=0.40,
        fade_s=0.018,
    )
    polish_file(
        "Quick_left-right_swi_#4-1786040564795.wav",
        "lane.wav",
        peak=0.80,
        max_s=0.14,
        fade_s=0.010,
    )
    polish_file(
        "Bright_cyber_coin_pi_#1-1785875608980.wav",
        "coin.wav",
        peak=0.80,
        max_s=0.26,
        fade_s=0.012,
    )
    polish_file(
        "Bright_cyber_coin_pi_#2-1786040706149.wav",
        "coin_high.wav",
        peak=0.82,
        max_s=0.30,
        fade_s=0.012,
    )


def main() -> None:
    polish_existing_oneshots()
    write_synth_stubs()
    print("done →", os.path.abspath(OUT))


if __name__ == "__main__":
    main()

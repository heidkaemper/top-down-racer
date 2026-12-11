#!/usr/bin/env python3
"""Self-made sounds -> game/assets/audio/sfx/.
Usage: python3 tools/synth_sounds.py
"""
import math
import os
import random
import struct
import wave

RATE = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX = os.path.join(ROOT, "game", "assets", "audio", "sfx")


def write(path, samples, peak_db=-3.0):
    peak = max(abs(s) for s in samples) or 1.0
    gain = 10 ** (peak_db / 20.0) / peak
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * gain)) * 32767)) for s in samples))
    print("wrote", os.path.relpath(path, ROOT))


def fade(samples, attack=0.003, release=0.02):
    n = len(samples)
    a, r = int(attack * RATE), int(release * RATE)
    for i in range(min(a, n)):
        samples[i] *= i / a
    for i in range(min(r, n)):
        samples[n - 1 - i] *= i / r
    return samples


def one_pole_lp(samples, cutoff):
    k = 1 - math.exp(-2 * math.pi * cutoff / RATE)
    y, out = 0.0, []
    for s in samples:
        y += k * (s - y)
        out.append(y)
    return out


def one_pole_hp(samples, cutoff):
    low = one_pole_lp(samples, cutoff)
    return [s - l for s, l in zip(samples, low)]


# ------------------------------------------------------------------ engine


# ------------------------------------------------------------------ paint gun

def gun(crack=0.9, thump=1.0, chirp=0.5, tail=0.35, dur=0.16, seed=3):
    """Comic gun shot."""
    rnd = random.Random(seed)
    n = int(dur * RATE)
    noise = [rnd.uniform(-1, 1) for _ in range(n)]
    crack_n = one_pole_hp(noise, 1500)
    tail_n = one_pole_lp(noise, 1200)
    out, ph_t, ph_c = [], 0.0, 0.0
    for i in range(n):
        t = i / RATE
        ph_t += 2 * math.pi * (60 + 160 * math.exp(-t / 0.018)) / RATE
        ph_c += 2 * math.pi * (300 + 900 * math.exp(-t / 0.02)) / RATE
        s = crack * crack_n[i] * math.exp(-t / 0.006)
        s += thump * math.sin(ph_t) * math.exp(-t / 0.035)
        s += chirp * math.sin(ph_c) * math.exp(-t / 0.03)
        s += tail * tail_n[i] * math.exp(-t / 0.05)
        out.append(s)
    return fade([math.tanh(1.4 * s) for s in out], 0.0005, 0.02)


# ------------------------------------------------------------------ oil slip

def smoke_puff(dur=0.55, seed=12):
    """Smoke bomb: a soft thump and a hiss that closes like a "pfff"."""
    rnd = random.Random(seed)
    n = int(dur * RATE)
    out, y = [], 0.0
    for i in range(n):
        t = i / RATE
        cutoff = 4500 * math.exp(-t / 0.18) + 300
        k = 1 - math.exp(-2 * math.pi * cutoff / RATE)
        y += k * (rnd.uniform(-1, 1) - y)
        hiss = y * min(1.0, t / 0.01) * math.exp(-t / 0.22)
        thump = math.sin(2 * math.pi * (95 - 40 * t) * t) * math.exp(-t / 0.06) * 0.7
        out.append(hiss + thump)
    return fade(out, 0.002, 0.05)


def main():
    write(os.path.join(SFX, "paint_shot.wav"), gun())
    write(os.path.join(SFX, "smoke_puff.wav"), smoke_puff())


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Generate the retro sound effects for Omarchy Breakout.

Pure stdlib (wave + math) so it runs anywhere. Synthesizes short, punchy
square/saw waves with quick envelopes, the way an 8-bit era game would.

Usage: python3 generate-sounds.py [outdir]
"""

import math
import os
import struct
import sys
import wave

RATE = 44100


def write_wav(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples))


def silence(seconds):
    return [0.0] * int(RATE * seconds)


def tone(freq, seconds, volume=0.6, shape="square", attack=0.003, decay=0.01):
    n = int(RATE * seconds)
    out = []
    for i in range(n):
        t = i / RATE
        phase = (freq * t) % 1.0
        if shape == "square":
            v = 1.0 if phase < 0.5 else -1.0
        elif shape == "saw":
            v = 2.0 * phase - 1.0
        elif shape == "triangle":
            v = 4.0 * abs(phase - 0.5) - 1.0
        else:  # sine
            v = math.sin(2.0 * math.pi * freq * t)
        env = min(1.0, i / (RATE * attack)) if attack else 1.0
        env *= math.exp(-t * decay * 60)
        out.append(v * env * volume)
    return out


def sweep(f0, f1, seconds, volume=0.6, shape="square", attack=0.003):
    n = int(RATE * seconds)
    out = []
    for i in range(n):
        t = i / RATE
        frac = t / seconds
        freq = f0 + (f1 - f0) * frac
        phase = (freq * t) % 1.0
        if shape == "square":
            v = 1.0 if phase < 0.5 else -1.0
        elif shape == "saw":
            v = 2.0 * phase - 1.0
        else:
            v = math.sin(2.0 * math.pi * freq * t)
        env = min(1.0, i / (RATE * attack))
        env *= 1.0 - frac
        out.append(v * env * volume)
    return out


def main(outdir):
    os.makedirs(outdir, exist_ok=True)

    # Paddle bounce: short bright square blip.
    write_wav(os.path.join(outdir, "paddle.wav"), tone(620, 0.07, 0.55, "square", 0.002, 0.02))

    # Brick breaks: four pitches for variety, short and crunchy.
    for i, f in enumerate((280, 350, 420, 500)):
        write_wav(os.path.join(outdir, f"brick{i + 1}.wav"), tone(f, 0.09, 0.6, "square", 0.002, 0.015))

    # Hard brick (two-hitter): deeper, longer.
    write_wav(os.path.join(outdir, "hard.wav"), tone(180, 0.16, 0.65, "saw", 0.003, 0.01))

    # Wall bounce: tiny tick.
    write_wav(os.path.join(outdir, "wall.wav"), tone(180, 0.05, 0.45, "triangle", 0.002, 0.03))

    # Serve: rising zip.
    write_wav(os.path.join(outdir, "launch.wav"), sweep(440, 880, 0.12, 0.5, "square"))

    # Life lost: descending slide.
    write_wav(os.path.join(outdir, "death.wav"), sweep(380, 70, 0.55, 0.7, "saw"))

    # Level cleared: rising arpeggio.
    arp = []
    for f in (523.25, 659.25, 783.99, 1046.5):
        arp += tone(f, 0.11, 0.55, "square", 0.002, 0.02)
    write_wav(os.path.join(outdir, "level.wav"), arp + silence(0.06))

    # Victory: longer fanfare arpeggio.
    fan = []
    for f in (523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5, 1318.5):
        fan += tone(f, 0.16, 0.55, "square", 0.002, 0.02)
    write_wav(os.path.join(outdir, "win.wav"), fan + silence(0.1))

    # Menu / UI click: soft blip.
    write_wav(os.path.join(outdir, "ui.wav"), tone(1100, 0.035, 0.35, "sine", 0.001, 0.03))

    # Extra life: two-note chime.
    chime = tone(880, 0.09, 0.5, "triangle", 0.002, 0.02) + tone(1320, 0.14, 0.5, "triangle", 0.002, 0.02)
    write_wav(os.path.join(outdir, "life.wav"), chime)

    # Game over: three descending notes.
    go = tone(392, 0.18, 0.55, "saw", 0.003, 0.01) + tone(311, 0.2, 0.55, "saw", 0.003, 0.01) + tone(233, 0.4, 0.6, "saw", 0.003, 0.008)
    write_wav(os.path.join(outdir, "gameover.wav"), go)

    print(f"wrote {len(os.listdir(outdir))} sounds to {outdir}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "sounds")
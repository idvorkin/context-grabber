#!/usr/bin/env python3
"""Stories 1810-1813 (bead context-grabber-udt4): the call's two reconnect tones, rendered once into
assets/audio/call/ and bundled with the app (the app plays files, never synthesis, as the Gym Timer's cues).
Two soft notes each, a quick swell and a gentle fall: down for "reconnecting", up for "back".
Usage: scripts/make-call-cues.py"""
import math
import os
import struct
import wave

RATE = 48000
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "call")


def note(freq, seconds, peak=0.22):
    n = int(RATE * seconds)
    attack = int(RATE * 0.012)
    out = []
    for i in range(n):
        env = i / attack if i < attack else math.exp(-4.0 * (i - attack) / (n - attack))
        # A sine with a quiet octave above: soft, not a beep.
        s = math.sin(2 * math.pi * freq * i / RATE) + 0.18 * math.sin(4 * math.pi * freq * i / RATE)
        out.append(peak * env * s / 1.18)
    return out


def write(name, freqs):
    samples = []
    for k, f in enumerate(freqs):
        if k:
            samples += [0.0] * int(RATE * 0.04)
        samples += note(f, 0.16)
    samples += [0.0] * int(RATE * 0.05)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples))
    print(f"{path}: {len(samples) / RATE:.2f} s")


os.makedirs(OUT, exist_ok=True)
write("call-reconnecting.wav", [659.25, 523.25])  # E5 then C5: going away
write("call-back.wav", [523.25, 783.99])  # C5 then G5: here again

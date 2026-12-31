#!/usr/bin/env python3
"""The grand piano's part in every song, its single notes, and the tall clock's bell.
Writes assets/sounds/play/*_piano.ogg, note_piano_*.ogg and assets/sounds/clock_strike.wav.
The songs are the ones in make_play_sounds.py. Needs numpy and ffmpeg.

    tools/make_grand_sounds.py
"""
import wave
import numpy as np
from make_play_sounds import SONGS, CHORDS, SR, OUT, SOUNDS, span, soft, fade, band, hz, midi, melody, harmony, length, room, ogg

SINGLES = ("eb3", "bb3", "f4", "c5", "g5")
MIX = 0.29


def piano(m, held, r, hard=1.0):
    """Felt on strings: a round start, two strings a hair apart, and it rings on until the key comes up."""
    f = hz(m)
    ring = 2.6 * (220 / f) ** 0.55
    y = span(min(held + 0.35, ring * 3))
    out = np.zeros(len(y))
    for k in range(1, 15):
        g = f * k * np.sqrt(1 + 0.00035 * k * k)
        if g > SR * 0.42: break
        loud = np.exp(-0.36 * (k - 1) * (1.5 - 0.5 * hard)) * (0.45 + abs(np.sin(np.pi * k * 0.125)))
        fall = np.exp(-y / (ring / (1 + 0.35 * (k - 1)))) * 0.6 + 0.4 * np.exp(-y / (ring * 0.25 / k ** 0.5))
        for off in (-0.0004, 0.0004):
            out += 0.5 * loud * fall * np.sin(2 * np.pi * g * (1 + off) * y + r.uniform(0, 0.6))
    thump = band(r.uniform(-1, 1, len(y)), 90, 520) * soft(y, 0.002) * np.exp(-y / 0.022)
    up = np.where(y < held, 1.0, np.exp(-(y - held) / 0.09))
    return fade(hard * soft(y, 0.004) * up * (out + 0.16 * thump), 0.05)


def part(name):
    song = SONGS[name]
    r = np.random.default_rng([ord(c) for c in name + "piano"])
    mix = np.zeros(length(song))
    beat, bar = song["beat"], song["bar"]
    def put(at, sound, loud):
        np.add.at(mix, (int(round(at * beat * SR)) + np.arange(len(sound))) % len(mix), loud * sound)
    # Right paw: the tune, an octave under the flute's top so both have room.
    for at, m, held in melody(song):
        put(at, piano(m, held * beat * 0.98, r, 0.95), 0.80)
    # Left paw: the bass where the bar leans, the chord broken in between.
    chords = harmony(song)
    for b in range(len(chords)):
        low, *hand = [midi(n) for n in CHORDS[chords[b]].split()]
        if b % bar in song["strong"]:
            put(b, piano(low if low >= 43 else low + 12, beat * (bar / len(song["strong"])) * 0.95, r, 0.85), 0.62)
        else:
            put(b, piano(hand[(b % bar) % len(hand)] - (12 if hand[0] > 57 else 0), beat * 1.3, r, 0.6), 0.42)
        if beat > 0.44:
            put(b + 0.5, piano(hand[(b + 1) % len(hand)] - (12 if hand[0] > 57 else 0), beat * 0.9, r, 0.5), 0.34)
    return room(mix, r, 0.20)


def strike():
    """Four soft strokes on a long brass rod."""
    r = np.random.default_rng(12)
    y = span(5.2)
    out = np.zeros(len(y))
    for n, f in enumerate((392.0, 329.6, 293.7, 196.0)):
        at = int(n * 0.72 * SR)
        z = y[: len(y) - at]
        note = sum(a * np.sin(2 * np.pi * f * k * z + p) * np.exp(-z / t) for k, a, t, p in ((1, 1.0, 1.5, 0), (2.76, 0.36, 0.7, 1), (5.4, 0.13, 0.3, 2), (0.5, 0.25, 1.8, 0.4)))
        out[at:] += note * soft(z, 0.006)
    out = fade(room(out, r, 0.12), 0.5)
    out = out / np.max(np.abs(out)) * 0.5
    with wave.open(str(SOUNDS / "clock_strike.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((out * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    parts = {name: part(name) for name in SONGS}
    top = max(np.max(np.abs(x)) for x in parts.values())
    for name, x in parts.items():
        x = x / top * MIX * 2.0
        ogg(OUT / f"{name}_piano.ogg", x)
        print("%-8s %.2f s, loudness %.3f, top %.2f" % (name, len(x) / SR, np.sqrt(np.mean(x ** 2)), np.max(np.abs(x))))
    notes = [piano(midi(n), 1.1, np.random.default_rng(i)) for i, n in enumerate(SINGLES)]
    loud = max(np.max(np.abs(x)) for x in notes)
    for i, x in enumerate(notes): ogg(OUT / f"note_piano_{i}.ogg", x / loud * MIX * 2.0)
    strike()

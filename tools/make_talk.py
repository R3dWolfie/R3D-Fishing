#!/usr/bin/env python3
"""Make the animal speech banks from scratch. Needs numpy."""
from dataclasses import dataclass
from pathlib import Path
import wave

import numpy as np

RATE = 16000
OUT = Path(__file__).resolve().parents[1] / "assets" / "sounds" / "talk"
# One fixed-length slot per letter, digit, pop, breath and swallow.
SYLLABLES = "abcdefghijklmnopqrstuvwxyz0123456789.+<"
VOWELS = {
    "a": (730, 1230, 2520), "e": (490, 1860, 2630), "i": (320, 2250, 2970),
    "o": (510, 880, 2390), "u": (350, 740, 2190), "y": (420, 1580, 2540),
}
# Small mouth sounds before or after the vowel. Digits use their spoken onsets.
ARTICULATION = {
    "b": ("u", "lip"), "c": ("e", "hiss"), "d": ("e", "tap"), "f": ("i", "air"),
    "g": ("a", "tap"), "h": ("a", "air"), "j": ("o", "hiss"), "k": ("i", "tap"),
    "l": ("o", "liquid"), "m": ("u", "hum"), "n": ("e", "hum"), "p": ("o", "lip"),
    "q": ("u", "tap"), "r": ("a", "liquid"), "s": ("i", "hiss"), "t": ("a", "tap"),
    "v": ("e", "air"), "w": ("a", "liquid"), "x": ("e", "hiss"), "z": ("u", "hiss"),
    "0": ("o", "hiss"), "1": ("u", "liquid"), "2": ("u", "tap"), "3": ("e", "air"),
    "4": ("o", "air"), "5": ("a", "air"), "6": ("i", "hiss"), "7": ("a", "hiss"),
    "8": ("e", "open"), "9": ("a", "hum"),
}


@dataclass(frozen=True)
class Voice:
    pitch: float
    mouth: float
    milliseconds: int
    buzz: float
    breath: float
    nose: float
    rumble: float
    contour: str


VOICES = {
    "otter": Voice(351, 1.08, 77, .73, .11, .10, .00, "lilt"),
    "cat": Voice(283, 1.19, 91, .61, .09, .17, .16, "curl"),
    "dog": Voice(188, .79, 88, .79, .14, .10, .13, "woof"),
    "fox": Voice(413, 1.25, 73, .79, .08, .14, .00, "swoop"),
    "wolf": Voice(144, .93, 97, .67, .24, .04, .19, "howl"),
    "coyote": Voice(458, 1.06, 75, .79, .17, .22, .00, "yip"),
    "sheep": Voice(234, 1.12, 98, .88, .12, .20, .00, "bleat"),
    "rabbit": Voice(522, 1.43, 66, .59, .11, .02, .00, "chirp"),
    "lion": Voice(120, .72, 99, .87, .09, .08, .24, "purr"),
    "cheetah": Voice(318, 1.30, 72, .54, .29, .04, .08, "chirrup"),
    "rhino": Voice(102, .63, 105, .71, .10, .63, .08, "honk"),
    "dragon": Voice(84, .84, 102, .87, .14, .04, .32, "embers"),
    "human": Voice(212, 1.00, 82, .70, .16, .05, .00, "speech"),
}


def filtered_noise(rng, n, low, high):
    hz = np.fft.rfftfreq(n, 1 / RATE)
    band = (hz**4 / (low**4 + hz**4)) / (1 + (hz / high)**6)
    return np.fft.irfft(np.fft.rfft(rng.normal(size=n)) * band, n)


def shape(voice, x, t):
    """Pitch, amplitude and mouth movement over a single syllable."""
    smooth_bump = np.sin(np.pi * x)
    match voice.contour:
        case "lilt":
            return 1 + .11 * np.sin(2 * np.pi * (x - .18)), 1, 1 + .06 * smooth_bump
        case "curl":
            return .82 + .38 * smooth_bump, .91 + .09 * np.cos(2 * np.pi * 29 * t), .81 + .22 * smooth_bump
        case "woof":
            return 1.22 - .40 * x, .6 + .4 * smooth_bump, 1.12 - .27 * x
        case "swoop":
            return .94 + .26 * x - .17 * x**4, 1, .91 + .1 * x
        case "howl":
            return .88 + .25 * smooth_bump, .76 + .24 * x, .83 + .16 * x
        case "yip":
            return .83 + .32 * np.exp(-((x - .31) / .23)**2), 1 - .44 * x, 1.12 - .17 * x
        case "bleat":
            tremor = np.sin(2 * np.pi * 23 * t + .3)
            return 1 + .13 * tremor, .79 + .21 * tremor, 1 + .05 * tremor
        case "chirp":
            return 1.08 - .20 * x + .035 * smooth_bump, .85 + .15 * smooth_bump, 1
        case "purr":
            return 1.08 - .16 * x, .83 + .17 * np.sin(2 * np.pi * 30 * t), 1
        case "chirrup":
            return 1 + .14 * np.sin(2 * np.pi * 1.45 * x), .78 + .22 * smooth_bump, 1.03 - .1 * x
        case "honk":
            return .91 + .14 * smooth_bump, 1, .94 + .08 * smooth_bump
        case "embers":
            return 1.11 - .22 * x + .035 * np.sin(2 * np.pi * 24 * t), .88 + .12 * smooth_bump, 1 - .09 * x
        case _:
            return 1.05 - .12 * x + .025 * np.sin(2 * np.pi * 5 * t), 1, 1


def syllable(voice, letter, index, rng):
    n = RATE * voice.milliseconds // 1000
    x = np.linspace(0, 1, n)
    t = np.arange(n) / RATE
    pitch, pulse, mouth = shape(voice, x, t)
    attack = np.sin(np.pi / 2 * np.minimum(t / .012, 1))**2
    release = np.sin(np.pi / 2 * np.minimum(t[::-1] / .018, 1))**2
    envelope = attack * release * (.96 - .2 * x)
    f0 = voice.pitch * pitch * (1 + .04 * np.sin(index * 2.4))
    phase = np.cumsum(f0) * (2 * np.pi / RATE)
    air = filtered_noise(rng, n, 440 * voice.mouth, 3600 * voice.mouth)
    vowel, consonant = ARTICULATION.get(letter, (letter, "open"))
    if letter == ".":
        sound = np.sin(np.cumsum(f0 * (1.7 - .7 * x)) * (2 * np.pi / RATE)) * np.exp(-4 * x)
        sound += .11 * air * np.exp(-9 * x)
    elif letter == "+":
        sound = air * (.48 + .52 * np.sin(np.pi * x))
    elif letter == "<":
        sound = np.sin(np.cumsum(f0 * (.91 - .41 * x)) * (2 * np.pi / RATE)) * np.exp(-3 * x)
        sound += .26 * filtered_noise(rng, n, 150, 850) * (1 - x)
    else:
        # A harmonic glottal source through three broad vowel resonances.
        # The first few milliseconds close or narrow the mouth for consonants.
        onset = np.exp(-((t - .006) / .013)**2)
        tract = voice.mouth * mouth
        if consonant in ("lip", "hum", "liquid"):
            tract = tract * (1 - .33 * onset)
        sound = .53 * np.sin(phase)
        for harmonic in range(2, 38):
            hz = harmonic * f0
            transfer = .06
            for center, width, gain in zip(VOWELS[vowel], (130, 210, 330), (1.7, 1.25, .46)):
                transfer += gain / (1 + ((hz - center * tract) / width)**2)
            transfer += voice.nose * 1.8 / (1 + ((hz - (280 + 120 * voice.mouth)) / 90)**2)
            harmonic_gain = transfer * voice.buzz / harmonic**.60
            sound += np.sin(harmonic * phase) * harmonic_gain * np.clip((7400 - hz) / 500, 0, 1)
        sound += voice.rumble * (np.sin(.5 * phase) + .22 * np.sin(1.5 * phase))
        sound = sound * pulse + voice.breath * air
        if voice.contour == "embers":
            crackle = filtered_noise(rng, n, 1100, 3400)
            sparks = .8 * np.exp(-((x - .32) / .035)**2) + np.exp(-((x - .66) / .045)**2)
            sound += .24 * crackle * sparks
        if consonant in ("tap", "lip"):
            sound = sound * (1 - .65 * onset) + .36 * air * onset
        elif consonant in ("hiss", "air"):
            sound = sound * (1 - .59 * onset) + (.54 if consonant == "hiss" else .38) * air * onset
        elif consonant == "hum":
            sound = sound * (1 - .36 * onset) + .47 * np.sin(phase) * onset

    sound *= envelope
    sound -= np.sum(sound) / np.sum(envelope) * envelope
    rms = np.sqrt(np.mean(sound**2))
    # Match loudness first, then round peaks without hard clipping.
    sound = .72 * np.tanh(sound * (.24 / rms) / .72)
    return np.round(sound * 32767).astype("<i2")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(386)
    for name, voice in VOICES.items():
        with wave.open(str(OUT / f"{name}.wav"), "wb") as bank:
            bank.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            for index, letter in enumerate(SYLLABLES):
                bank.writeframesraw(syllable(voice, letter, index, rng).tobytes())
    size = sum(p.stat().st_size for p in OUT.glob("*.wav"))
    print(f"{len(VOICES)} voices, {len(SYLLABLES)} syllables each, {size:,} bytes")


if __name__ == "__main__":
    main()

"""Makes the background sounds of every map and packs them into one file.

    python tools/sounds/place_sounds.py <folder>

Writes place_sounds.wav and PlaceRegions.luau. A name that ends in Bed loops without
a seam. The others are played now and then from somewhere around the listener.
"""

import sys

import numpy as np

from toy_sounds import (
    RATE, band, bubble, chime, decay, glide, hump, mix, modes, noise, norm, pack, reed, rng, room,
    shimmer, sweep, t, tone, warm, whoosh,
)

BED = 12.0
FADE = 2.0


def loop(x):
    """Blends the end of a sound into its start."""
    fade = int(FADE * RATE)
    body = x[:-fade].copy()
    share = np.linspace(0, np.pi / 2, fade)
    body[:fade] = body[:fade] * np.sin(share) + x[-fade:] * np.cos(share)
    return body


def slow(seconds, low, high, rate):
    """A level that drifts between two values and never repeats exactly."""
    x = t(seconds)
    wave = sum(np.sin(2 * np.pi * rate * k * x + rng.uniform(0, 6)) / k for k in (1, 1.7, 2.6))
    wave = (wave - wave.min()) / (wave.max() - wave.min())
    return low + (high - low) * wave


def scatter(seconds, count, make, quiet=0.2, loud=1.0):
    out = np.zeros(int(seconds * RATE))
    for _ in range(count):
        bit = make() * rng.uniform(quiet, loud)
        at = int(rng.uniform(0, len(out) - len(bit)))
        out[at : at + len(bit)] += bit
    return out


SECONDS = BED + FADE


def leaves():
    return band(noise(SECONDS), 900, 5200, 0.8) * slow(SECONDS, 0.25, 1, 0.13)


def chirp():
    f = rng.uniform(2600, 4600)
    n = rng.integers(2, 6)
    return mix(*[(tone(glide(f * rng.uniform(0.9, 1.1), f * rng.uniform(0.8, 1.3), 0.07)) * hump(0.07), i * 0.11) for i in range(n)])


def forest_bed():
    return loop(mix(norm(leaves(), 0.5), norm(band(scatter(SECONDS, 16, chirp, 0.05, 0.35), 1500, 5200), 0.3)))


def sea_bed():
    x = np.zeros(int(SECONDS * RATE))
    for at, size in ((0.0, 1), (4.2, 0.8), (8.1, 1), (11.6, 0.7)):
        wave = mix(
            band(noise(4.4), 150, 900, 0.8) * hump(4.4, 0.42, 1.6),
            (band(noise(3.4), 1200, 5000, 0.9) * hump(3.4, 0.25, 1.4) * 0.8, 1.0),
        )
        start = int(at * RATE)
        wave = norm(wave, size)[: len(x) - start]
        x[start : start + len(wave)] += wave
    return loop(x + norm(band(noise(SECONDS), 120, 600, 0.8), 0.12))


def city_bed():
    """Wind off the bay, and the cable that always runs under the street."""
    cable = sum(tone(f, SECONDS) * g for f, g in ((92, 1), (184.6, 0.4), (277, 0.16)))
    rattle = scatter(SECONDS, 55, lambda: modes([1500 * rng.uniform(0.9, 1.1), 2600], [0.01, 0.005], [1, 0.5], 0.05))
    return loop(
        norm(band(noise(SECONDS), 180, 1300, 0.9) * slow(SECONDS, 0.3, 1, 0.11), 0.6)
        + norm(cable * slow(SECONDS, 0.7, 1, 0.2), 0.1) + norm(rattle, 0.05)
    )


def lava_bed():
    blubs = scatter(SECONDS, 26, lambda: tone(glide(rng.uniform(70, 130), rng.uniform(150, 260), 0.22, 1.5)) * hump(0.22, 0.3))
    crackle = scatter(SECONDS, 110, lambda: band(noise(0.02), 1200, 4500) * decay(0.02, 0.003, 0.0004))
    return loop(
        norm(band(noise(SECONDS), 40, 170, 0.7) * slow(SECONDS, 0.4, 1, 0.12), 0.9)
        + norm(blubs, 0.35) + norm(crackle, 0.14)
    )


def cricket_bed():
    x = t(SECONDS)
    out = np.zeros(len(x))
    for f, rate, phase, gain in ((4150, 1.9, 0, 1), (4480, 1.55, 0.4, 0.6), (3890, 2.3, 0.7, 0.45)):
        beat = (x * rate + phase) % 1
        pulse = np.clip(np.sin(beat / 0.42 * np.pi), 0, 1) * (beat < 0.42)
        out += np.sin(2 * np.pi * f * x) * pulse * (0.5 + 0.5 * np.sin(2 * np.pi * 27 * x)) ** 2 * gain
    shore = band(noise(SECONDS), 150, 700, 0.8) * slow(SECONDS, 0.2, 1, 0.14)
    return loop(norm(out, 0.28) + norm(shore, 0.45))


def candy_bed():
    """A warm held chord that glitters."""
    x = t(SECONDS)
    pad = np.zeros(len(x))
    for f in (261.6, 329.6, 392, 493.9):
        pad += np.sin(2 * np.pi * f * x) * slow(SECONDS, 0.3, 1, 0.09)
        pad += np.sin(2 * np.pi * f * 1.004 * x) * slow(SECONDS, 0.2, 0.8, 0.12)
    notes = (1047, 1319, 1568, 1976, 2093, 2637)
    glitter = scatter(SECONDS, 16, lambda: chime(rng.choice(notes), 0.8, 0.16), 0.1, 0.6)
    return loop(norm(pad, 0.4) + norm(glitter, 0.22) + norm(band(noise(SECONDS), 800, 3500, 0.9), 0.05))


def bird(notes):
    return room(norm(mix(*[(tone(glide(a, b, d)) * hump(d, 0.3, 1.2) * g, at) for a, b, d, at, g in notes])), 0.7, 0.2)


def gull():
    cries = []
    for i, d in enumerate((0.42, 0.26, 0.24, 0.3)):
        f = np.concatenate([glide(900, 1500, d * 0.3), glide(1500, 1020, d * 0.7)])
        body = tone(f) + 0.6 * tone(f * 2) + 0.35 * tone(f * 3)
        cries.append((norm(body)[: int(d * RATE) - 2] * hump(d, 0.25, 0.8)[: int(d * RATE) - 2] * (1 - i * 0.12), i * 0.36))
    return room(band(warm(mix(*cries), 1.4), 700, 4200), 0.6, 0.18)


def sea_lion():
    barks = []
    for i in range(4):
        d = 0.2
        body = reed(rng.uniform(250, 285), d, bright=0.93, attack=0.02, release=0.09) + 0.4 * band(noise(d), 400, 1800) * hump(d)
        barks.append((norm(body, 1 - i * 0.1), i * 0.3))
    return room(band(warm(mix(*barks), 2), 200, 2600), 0.7, 0.2)


def tune(notes, step, half=0.16):
    return room(mix(*[(chime(f, 0.9, half), i * step) for i, f in enumerate(notes) if f]), 0.6, 0.18)


SOUNDS = {
    "ForestBed": forest_bed,
    "SeaBed": sea_bed,
    "CityBed": city_bed,
    "LavaBed": lava_bed,
    "CricketBed": cricket_bed,
    "CandyBed": candy_bed,
    "Songbird": lambda: bird([(2900, 3500, 0.12, 0, 1), (3600, 3100, 0.1, 0.17, 0.9), (2700, 4000, 0.16, 0.33, 1), (3900, 3300, 0.08, 0.55, 0.7), (3900, 3300, 0.08, 0.66, 0.7), (3900, 3300, 0.08, 0.77, 0.6)]),
    "Cuckoo": lambda: bird([(690, 670, 0.2, 0, 1), (550, 535, 0.3, 0.34, 0.9)]),
    "Woodpecker": lambda: room(mix(*[(norm(modes([760, 1500, 2300], [0.012, 0.007, 0.004], [1, 0.5, 0.2], 0.06), 0.5 + 0.5 * np.sin(i / 13 * np.pi)), i * 0.052) for i in range(14)]), 0.8, 0.25),
    "Gull": gull,
    "BuoyBell": lambda: room(mix(*[(modes([587, 1180, 1760, 2490], [0.5, 0.25, 0.14, 0.07], [1, 0.4, 0.22, 0.1], 2.2) * g, at) for at, g in ((0, 1), (0.9, 0.6))]), 0.8, 0.2),
    "Carousel": lambda: room(mix(*[(reed(f, 0.24, bright=0.6, attack=0.02, release=0.08) * 0.8, i * 0.21) for i, f in enumerate((784, 988, 1175, 988, 1319, 1175, 988, 880, 988, 784)) if f]), 0.8, 0.25),
    "Foghorn": lambda: room(norm(band(reed(110, 2.4, bright=0.9, attack=0.25, release=0.7) + 0.8 * tone(82.5, 2.4) * hump(2.4, 0.3, 0.6), 60, 900)), 1.4, 0.35),
    "CableBell": lambda: room(mix(*[(modes([1240, 2510, 3890], [0.16, 0.08, 0.04], [1, 0.45, 0.2], 0.9) * g, at) for at, g in ((0, 1), (0.16, 0.85), (0.44, 1), (0.6, 0.85), (0.76, 0.7))]), 0.5, 0.15),
    "SeaLion": sea_lion,
    "Steam": lambda: norm(sweep(noise(2.2), 1600, 4200, 2.2) * hump(2.2, 0.2, 1.1)),
    "LavaBlub": lambda: room(mix(*[(norm(tone(glide(f, f * 2.3, 0.3, 1.7)) * hump(0.3, 0.35), g), at) for f, at, g in ((75, 0, 1), (105, 0.32, 0.7), (90, 0.75, 0.85))]), 0.6, 0.2),
    "MountainGroan": lambda: norm(band(tone(glide(58, 41, 2.8) * (1 + 0.03 * np.sin(2 * np.pi * 3 * t(2.8)))) * 0.6 + norm(band(noise(2.8), 45, 200)), 40, 320) * hump(2.8, 0.4, 1.2)),
    "GoatBells": lambda: room(mix(*[(modes([f, f * 1.51, f * 2.36], [0.09, 0.05, 0.03], [1, 0.6, 0.35], 0.5) * g, at) for f, at, g in ((830, 0, 0.8), (690, 0.21, 1), (830, 0.55, 0.6), (930, 0.72, 0.9), (690, 1.15, 0.7), (830, 1.3, 0.5))]), 0.8, 0.22),
    "Owl": lambda: bird([(1290, 1230, 0.26, 0, 1)]),
    "WindChimes": lambda: room(mix(*[(shimmer([f], 1.6, 0.32, g), at) for f, at, g in ((1175, 0, 0.8), (1568, 0.18, 0.6), (1319, 0.5, 0.9), (1976, 0.63, 0.5), (1760, 1.02, 0.6))]), 0.8, 0.2),
    "MusicBox": lambda: tune((1047, 1319, 1568, 1319, 1760, 1568, 0, 1319, 1175, 1047), 0.23),
    "SodaFizz": lambda: norm(mix(*[(norm(bubble(rng.uniform(500, 1100), 0.06), rng.uniform(0.3, 0.9)), float(at)) for at in np.sort(rng.uniform(0, 1.1, 16))]) + 0),
}

if __name__ == "__main__":
    pack(sys.argv[1], "place_sounds", "PlaceRegions", SOUNDS)

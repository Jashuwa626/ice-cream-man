"""Makes the game's cartoon sounds and packs them into one file.

    python tools/sounds/toy_sounds.py <folder>

Writes toy_sounds.wav, and ToyRegions.luau with where each sound starts and ends in it.
After a change, upload the file to the group as audio, put its id in SoundCatalog, and
copy ToyRegions.luau over the one beside it.
"""

import sys
import wave

import numpy as np

RATE = 44100
GAP = 0.12  # seconds of silence between two sounds
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds):
    return rng.standard_normal(int(seconds * RATE))


def band(x, low, high, soft=0.35):
    """Keeps a band of frequencies, with soft edges in octaves."""
    size = len(x) * 2
    f = np.maximum(np.fft.rfftfreq(size, 1 / RATE), 1)
    octaves = np.log2(f)
    gain = 1 / (1 + np.exp(-(octaves - np.log2(low)) / soft * 2))
    gain *= 1 / (1 + np.exp((octaves - np.log2(high)) / soft * 2))
    return np.fft.irfft(np.fft.rfft(x, size) * gain, size)[: len(x)]


def sweep(x, start, end, width=1.2, steps=12):
    """A band of noise whose middle glides from one frequency to another."""
    out = np.zeros(len(x))
    share = np.linspace(0, 1, len(x)) * (steps - 1)
    for i in range(steps):
        middle = start * (end / start) ** (i / (steps - 1))
        weight = np.clip(1 - np.abs(share - i), 0, 1)
        out += band(x, middle / 2 ** (width / 2), middle * 2 ** (width / 2)) * weight
    return out


def tone(freq, seconds=None):
    """A sine that follows a frequency, given as a number or one for each sample."""
    if np.isscalar(freq):
        freq = np.full(int(seconds * RATE), float(freq))
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE)


def glide(start, end, seconds, curve=1.0):
    share = np.linspace(0, 1, int(seconds * RATE)) ** curve
    return start * (end / start) ** share


def decay(seconds, half, attack=0.002):
    x = t(seconds)
    return np.minimum(x / attack, 1) * 0.5 ** (x / half)


def hump(seconds, peak=0.4, power=2.0):
    """Swells up to a peak and away again."""
    x = np.linspace(0, 1, int(seconds * RATE))
    rise = np.clip(x / peak, 0, 1)
    fall = np.clip((1 - x) / (1 - peak), 0, 1)
    return (np.sin(np.minimum(rise, fall) * np.pi / 2)) ** power


def modes(freqs, halves, gains, seconds, attack=0.001):
    out = np.zeros(int(seconds * RATE))
    for f, h, g in zip(freqs, halves, gains):
        out += tone(f, seconds) * decay(seconds, h, attack) * g
    return out


def mix(*layers):
    """Adds up layers, each a sound or a sound with the second it starts at."""
    placed = [layer if isinstance(layer, tuple) else (layer, 0) for layer in layers]
    size = max(int(at * RATE) + len(x) for x, at in placed)
    out = np.zeros(size)
    for x, at in placed:
        start = int(at * RATE)
        out[start : start + len(x)] += x
    return out


def norm(x, peak=1.0):
    return x / max(np.abs(x).max(), 1e-9) * peak


def warm(x, drive=1.5):
    return np.tanh(norm(x) * drive) / np.tanh(drive)


def room(x, seconds=0.25, amount=0.12):
    """A small soft room, so nothing sounds like it was made in a void."""
    tail = band(noise(seconds), 250, 5000) * decay(seconds, seconds / 5, 0.004)
    tail /= np.sqrt(np.sum(tail**2))
    size = len(x) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(x, size * 2) * np.fft.rfft(tail, size * 2), size * 2)[:size]
    return mix(x, wet * amount * 2)


def pluck_pop(start, end, seconds, half):
    body = tone(glide(start, end, seconds, 0.6)) * decay(seconds, half, 0.0015)
    lip = band(noise(0.02), 1500, 7000) * decay(0.02, 0.003, 0.0005)
    return mix(body, norm(lip, 0.18))


def boing(base, seconds, wobble, depth, half):
    x = t(seconds)
    rate = wobble * (1 + x * 0.8)
    freq = base * (1 + depth * np.sin(2 * np.pi * np.cumsum(rate) / RATE) * 0.5 ** (x / half))
    body = tone(freq) + 0.35 * tone(freq * 2.01) + 0.12 * tone(freq * 3.98)
    return body * decay(seconds, half, 0.003)


def grains(seconds, count, low, high, size=(0.004, 0.02), fade=True):
    """Lots of tiny crackles: leaves, wafers, crumbs."""
    out = np.zeros(int(seconds * RATE))
    for _ in range(count):
        length = rng.uniform(*size)
        at = rng.random() ** (1.6 if fade else 1) * (seconds - length - 0.01)
        middle = np.exp(rng.uniform(np.log(low), np.log(high)))
        bit = band(noise(length), middle / 1.4, middle * 1.4) * decay(length, length / 4, 0.0006)
        start = int(at * RATE)
        out[start : start + len(bit)] += norm(bit, rng.uniform(0.2, 1))
    return out


def reed(freq, seconds, bright=0.8, attack=0.012, release=0.05, vibrato=0.0):
    """A rubber bulb horn: a buzzy reed through a round bell."""
    x = t(seconds)
    f = freq * (1 - 0.06 * np.exp(-x / 0.02)) * (1 + vibrato * np.sin(2 * np.pi * 6 * x))
    out = np.zeros(len(x))
    for k in range(1, 14):
        if freq * k > 9000:
            break
        shape = bright ** (k - 1) * np.exp(-(((k * freq - 1100) / 1900) ** 2) * 0.5)
        out += tone(f * k) * (shape + 0.05 / k)
    env = np.minimum(x / attack, 1) * np.clip((seconds - x) / release, 0, 1) ** 0.7
    return norm(out) * env


def chord(freqs, seconds, **kw):
    return sum(reed(f, seconds, **kw) for f in freqs)


def thump(start, end, seconds, half, knock=0.3):
    body = tone(glide(start, end, seconds, 0.35)) * decay(seconds, half, 0.003)
    hit = band(noise(0.05), 200, 1400) * decay(0.05, 0.01, 0.001)
    return mix(body, norm(hit, knock))


def whoosh(seconds, start, end, peak=0.45, width=1.6, power=2.0):
    return norm(sweep(noise(seconds), start, end, width) * hump(seconds, peak, power))


def shimmer(freqs, seconds, half, gain=1.0):
    """Clean glassy metal, with two close partials that beat slowly."""
    out = np.zeros(int(seconds * RATE))
    for f in freqs:
        out += tone(f, seconds) * decay(seconds, half, 0.003)
        out += tone(f * 1.004, seconds) * decay(seconds, half * 0.8, 0.003) * 0.7
    return norm(out, gain)


BELL = [1, 2.76, 5.4]


def chime(freq, seconds=0.7, half=0.12):
    return modes([freq * r for r in BELL], [half, half / 2, half / 4], [1, 0.22, 0.08], seconds)


def bubble(freq, seconds=0.12):
    return tone(glide(freq, freq * 2.1, seconds, 1.6)) * hump(seconds, 0.25, 1.4)


def crunch(pitch, seconds, middle, low, ring=0.0, grit=40, span=0.09, click=0.5):
    """A hit in three layers that peak together: a sharp click, a crunchy middle and a low
    thump. Middle and low say how loud each is next to the other. A ring on top is what
    tells a critical hit apart."""
    snap = norm(band(noise(0.012), 2600 * pitch, 8000) * decay(0.012, 0.0022, 0.0004), click)
    # Chips break close together at first, as when a waffle cone cracks.
    wafer = norm(grains(span, grit, 900 * pitch, 5200 * pitch, (0.003, 0.012)))
    chew = norm(band(noise(span), 700 * pitch, 3000 * pitch) * decay(span, span / 5, 0.001))
    body = norm(mix(wafer, chew * 0.8), middle)
    weight = norm(thump(230 * pitch, 62 * pitch, seconds, seconds / 7, 0.3), low)
    layers = [snap, body, weight]
    if ring:
        notes = [1760 * pitch, 2637 * pitch, 3520 * pitch]
        layers.append((shimmer(notes, 0.45, 0.07, ring), 0.012))
    return room(warm(mix(*layers), 1.5), 0.16, 0.07)


def snap(pitch, seconds, start, end, tick=0.45):
    """Something let go of: a hard tick, then air."""
    hard = norm(modes([900 * pitch, 2100 * pitch], [0.012, 0.006], [1, 0.5], 0.06), tick)
    return room(mix(hard, whoosh(seconds, start * pitch, end * pitch, 0.22) * 0.8), 0.14, 0.07)


def versions(name, make, pitches=(0.94, 1.0, 1.07)):
    """The same sound three times, each with its own pitch and crumbs."""
    return {f"{name}{letter}": (lambda p=p: make(p)) for letter, p in zip("ABC", pitches)}


SOUNDS = {
    # On foot
    "Step": lambda: room(mix(norm(band(noise(0.09), 180, 1500) * decay(0.09, 0.014, 0.004)), norm(grains(0.08, 9, 2000, 6000), 0.16)), 0.12, 0.05),
    "Jump": lambda: room(mix(norm(tone(glide(240, 620, 0.17, 0.8)) * hump(0.17, 0.2, 1.2)), whoosh(0.2, 700, 2200) * 0.2), 0.15, 0.08),
    "Land": lambda: room(mix(norm(thump(170, 65, 0.2, 0.04, 0.4)), norm(band(noise(0.14), 300, 2200) * decay(0.14, 0.025, 0.004), 0.28)), 0.18, 0.08),
    "Roll": lambda: mix(whoosh(0.32, 350, 1500) * 0.9, (whoosh(0.26, 500, 1100) * 0.55, 0.2), (norm(band(noise(0.1), 180, 900) * decay(0.1, 0.02, 0.006), 0.5), 0.3)),
    "Slip": lambda: room(mix(norm(tone(glide(1500, 380, 0.5, 0.75) * (1 + 0.025 * np.sin(2 * np.pi * 11 * t(0.5)))) * hump(0.5, 0.15, 0.9)), whoosh(0.4, 1800, 500) * 0.25), 0.22, 0.12),
    "Dizzy": lambda: room(norm(sum(tone(f * (1 + 0.07 * np.sin(2 * np.pi * 5.5 * t(1.1) + p))) * hump(1.1, 0.2, 1) for f, p in ((620, 0), (930, 1.6)))), 0.3, 0.15),
    # Pops, squishes and springs
    "Pop": lambda: room(pluck_pop(380, 1250, 0.09, 0.018), 0.14, 0.09),
    "Tap": lambda: room(mix(norm(modes([640, 1700], [0.018, 0.007], [1, 0.25], 0.12)), norm(band(noise(0.01), 2500, 7000) * decay(0.01, 0.002, 0.0004), 0.1)), 0.1, 0.06),
    "Equip": lambda: room(mix(norm(modes([980, 2500], [0.012, 0.006], [1, 0.4], 0.06), 0.6), (norm(modes([1320, 3300], [0.012, 0.006], [1, 0.4], 0.06), 0.7), 0.065), (chime(1568, 0.4, 0.06) * 0.45, 0.08)), 0.15, 0.08),
    "Bubble": lambda: room(mix(norm(bubble(330)), (norm(bubble(460, 0.1), 0.8), 0.13), (norm(bubble(390, 0.11), 0.7), 0.23), (norm(bubble(620, 0.08), 0.6), 0.35)), 0.16, 0.1),
    "Squish": lambda: room(mix(norm(sweep(noise(0.32), 1500, 280, 1.2) * hump(0.32, 0.18, 1.2) * (1 + 0.6 * np.sin(2 * np.pi * 34 * t(0.32)))), (norm(bubble(210, 0.13), 0.7), 0.1), (norm(bubble(290, 0.09), 0.45), 0.2)), 0.12, 0.05),
    "Squeak": lambda: norm(band(warm(tone(np.concatenate([glide(760, 1420, 0.09), glide(1420, 980, 0.12)])) + 0.4 * tone(np.concatenate([glide(1520, 2840, 0.09), glide(2840, 1960, 0.12)])), 1.3), 500, 5200) * hump(0.21, 0.25, 0.9)[: int(0.09 * RATE) + int(0.12 * RATE)]),
    "SuitBounce": lambda: room(mix(norm(boing(190, 0.75, 9, 0.35, 0.14)), norm(thump(150, 70, 0.2, 0.04), 0.6)), 0.2, 0.1),
    "SuitPop": lambda: room(mix(norm(pluck_pop(240, 900, 0.16, 0.03)), norm(band(noise(0.12), 500, 6000) * decay(0.12, 0.014, 0.001), 0.7), (whoosh(0.35, 1500, 400) * 0.3, 0.03)), 0.3, 0.16),
    "Deflate": lambda: norm(band(warm(tone(glide(330, 110, 0.7, 1.3) * (1 + 0.12 * np.sin(2 * np.pi * np.cumsum(np.linspace(38, 17, int(0.7 * RATE))) / RATE))), 4), 180, 2600) * hump(0.7, 0.12, 0.8) + 0.25 * band(noise(0.7), 1500, 5000) * hump(0.7, 0.2, 1)),
    "Inflate": lambda: norm(mix(*[(norm(whoosh(0.17, 700 + 160 * i, 1500 + 250 * i, 0.5), 0.6) + 0.35 * tone(glide(260 + 90 * i, 330 + 110 * i, 0.17)) * hump(0.17), 0.19 * i) for i in range(3)])),
    # Blows
    "Bonk": lambda: room(mix(norm(modes([410, 980, 1720], [0.035, 0.016, 0.008], [1, 0.45, 0.2], 0.3)), norm(boing(300, 0.4, 13, 0.16, 0.07), 0.4), norm(thump(180, 90, 0.12, 0.025), 0.5)), 0.2, 0.1),
    "Launch": lambda: room(mix(norm(thump(210, 60, 0.3, 0.06, 0.5)), norm(tone(glide(420, 1900, 0.75, 0.7) * (1 + 0.012 * np.sin(2 * np.pi * 14 * t(0.75)))) * hump(0.75, 0.25, 1.1), 0.5), whoosh(0.8, 500, 3200, 0.4) * 0.5), 0.35, 0.14),
    "Crash": lambda: room(mix(norm(thump(170, 60, 0.3, 0.05, 0.7)), norm(modes([523, 811, 1287, 1933, 2711], [0.09, 0.07, 0.05, 0.03, 0.02], [0.6, 0.7, 0.5, 0.35, 0.2], 0.6), 0.45), norm(band(noise(0.25), 500, 5000) * decay(0.25, 0.03), 0.5), (norm(grains(0.5, 26, 1500, 5000), 0.3), 0.08)), 0.35, 0.14),
    "Boom": lambda: room(warm(mix(norm(thump(150, 34, 1.1, 0.19, 0.5)), norm(sweep(noise(1.1), 2600, 160, 2.2) * decay(1.1, 0.13, 0.004), 0.75), (norm(grains(0.9, 45, 500, 3200, (0.008, 0.03)), 0.25), 0.18)), 1.8), 0.7, 0.2),
    "ArrowBoom": lambda: room(warm(mix(norm(thump(240, 55, 0.6, 0.09, 0.6)), norm(sweep(noise(0.6), 4000, 350, 2) * decay(0.6, 0.06, 0.002), 0.7), (shimmer([2093, 2637, 3136], 0.6, 0.08, 0.2), 0.05)), 1.5), 0.45, 0.18),
    "Rocket": lambda: room(mix(norm(thump(260, 70, 0.28, 0.05, 0.6)), norm(sweep(noise(0.95), 1000, 2800, 2) * hump(0.95, 0.12, 1.1), 0.6), norm(tone(glide(700, 1500, 0.8, 0.8)) * hump(0.8, 0.3), 0.12)), 0.3, 0.12),
    "Zap": lambda: room(norm(band(tone(glide(2300, 330, 0.26, 0.55) * (1 + 0.35 * np.sin(2 * np.pi * 70 * t(0.26)))) * decay(0.26, 0.07) + 0.4 * tone(glide(1150, 170, 0.26, 0.55)) * decay(0.26, 0.09), 150, 6000)), 0.22, 0.12),
    "ConeCrash": lambda: room(mix(norm(grains(0.55, 90, 900, 5200)), norm(thump(220, 90, 0.2, 0.03, 0.6), 0.6), norm(band(noise(0.1), 700, 4500) * decay(0.1, 0.014), 0.8)), 0.25, 0.1),
    "CannonLoad": lambda: room(mix(norm(modes([310, 740, 1500], [0.03, 0.02, 0.01], [1, 0.5, 0.3], 0.15), 0.7), (whoosh(0.18, 500, 900) * 0.3, 0.08), (norm(mix(thump(190, 80, 0.2, 0.035, 0.6), modes([420, 1130, 2100], [0.04, 0.02, 0.01], [0.6, 0.5, 0.25], 0.2))), 0.26)), 0.25, 0.12),
    "MineLand": lambda: room(mix(norm(modes([520, 1240, 2230], [0.04, 0.02, 0.01], [1, 0.45, 0.2], 0.2)), norm(thump(170, 80, 0.15, 0.03), 0.6), (norm(modes([700, 1600], [0.015, 0.008], [1, 0.4], 0.08), 0.35), 0.13)), 0.18, 0.1),
    # Weapons
    "Unsheath": lambda: room(mix(whoosh(0.28, 2500, 5500, 0.6, 1.1) * 0.4, (shimmer([2350, 3520, 5290], 0.9, 0.16, 0.7), 0.14)), 0.4, 0.14),
    "SwordSwing": lambda: mix(whoosh(0.24, 700, 2800, 0.5, 1.5, 2.4), (shimmer([3100, 4650], 0.25, 0.05, 0.07), 0.08)),
    "SwordHeavy": lambda: mix(whoosh(0.42, 260, 1500, 0.55, 1.8, 2.4), (whoosh(0.3, 900, 2600, 0.5) * 0.3, 0.1), (shimmer([1900, 2850], 0.35, 0.07, 0.08), 0.18)),
    "SlashHit": lambda: room(mix(norm(sweep(noise(0.14), 5500, 1500, 1.4) * decay(0.14, 0.022, 0.001)), norm(thump(260, 120, 0.1, 0.02), 0.55), (shimmer([2800, 4200], 0.4, 0.06, 0.3), 0.01)), 0.2, 0.1),
    "SlashHeavyHit": lambda: room(mix(norm(sweep(noise(0.3), 4500, 600, 1.8) * decay(0.3, 0.045, 0.001)), norm(thump(190, 52, 0.4, 0.07, 0.6), 0.9), (shimmer([1760, 2640, 3960], 0.7, 0.11, 0.3), 0.01)), 0.4, 0.15),
    "ChainThrow": lambda: mix(whoosh(0.4, 500, 1900) * 0.5, *[(norm(modes([f, f * 1.52, f * 2.3], [0.02, 0.014, 0.008], [1, 0.6, 0.3], 0.1), 0.45), 0.035 * i) for i, f in enumerate(rng.uniform(1900, 3100, 9))]),
    "BowDraw": lambda: norm(mix(*[(norm(modes([f, f * 2.2], [0.008, 0.004], [1, 0.4], 0.04), 0.4 + 0.05 * i), at) for i, (f, at) in enumerate(zip(np.linspace(380, 620, 11), np.cumsum(np.linspace(0.055, 0.03, 11))))], norm(tone(glide(130, 210, 0.5)) * hump(0.5, 0.8), 0.25))),
    "BowShot": lambda: room(mix(norm(modes([196, 392, 590, 985], [0.07, 0.04, 0.025, 0.012], [1, 0.6, 0.4, 0.2], 0.4)), whoosh(0.3, 1200, 4200, 0.25) * 0.6), 0.2, 0.1),
    # Rewards
    "Pickup": lambda: room(mix(chime(1319, 0.5, 0.09) * 0.8, (chime(1976, 0.7, 0.12), 0.07)), 0.35, 0.14),
    "Twinkle": lambda: room(mix(*[(chime(f, 0.7, 0.11) * (1 - 0.1 * i), 0.055 * i) for i, f in enumerate((1568, 1976, 2349, 3136))]), 0.5, 0.18),
    "Rustle": lambda: norm(band(grains(0.9, 170, 1800, 7000, fade=False) * hump(0.9, 0.35, 0.8), 1200, 7000) + 0.4 * whoosh(0.9, 1500, 2600)),
    # Horns, one for each driver
    "Honk": lambda: room(mix(chord((349, 440), 0.17), (chord((349, 440), 0.36), 0.24)), 0.25, 0.1),
    "HonkBuggy": lambda: room(mix(reed(620, 0.1), (reed(740, 0.15), 0.15)), 0.2, 0.1),
    "HonkHauler": lambda: room(chord((147, 185, 220), 0.95, bright=0.88, attack=0.05, release=0.16), 0.5, 0.16),
    "HonkTank": lambda: room(chord((98, 147), 0.85, bright=0.9, attack=0.06, release=0.2), 0.5, 0.16),
    "HonkFire": lambda: room(chord((233, 294, 349), 1.0, bright=0.9, attack=0.03, release=0.14), 0.5, 0.16),
    "HonkRoadster": lambda: room(chord((415, 523), 0.42, bright=0.88, attack=0.006), 0.25, 0.1),
    "HonkCruiser": lambda: room(norm(band(warm(tone(np.concatenate([glide(520, 1150, 0.28), glide(1150, 560, 0.3)])), 1.6), 300, 4200)) * np.concatenate([hump(0.58, 0.15, 0.5), np.zeros(2)])[: int(0.28 * RATE) + int(0.3 * RATE)], 0.35, 0.14),
    "HonkCabriolet": lambda: room(mix(*[(reed(f, d, vibrato=0.008), at) for f, d, at in ((523, 0.12, 0), (659, 0.12, 0.14), (784, 0.12, 0.28), (1047, 0.42, 0.42))]), 0.35, 0.14),
}

# Added at the end, so every sound above stays as it was.
SOUNDS |= {
    **versions("HitCrunch", lambda p: crunch(p * 1.15, 0.16, 0.85, 0.5, grit=26, span=0.06)),
    **versions("CritCrunch", lambda p: crunch(p * 0.82, 0.3, 0.9, 0.95, 0.42, grit=46, span=0.11)),
    **versions("FinalCrunch", lambda p: mix(crunch(p * 0.68, 0.5, 1, 1, 0.3, grit=90, span=0.2), (norm(chime(1319 * p, 0.8, 0.14), 0.3), 0.1), (norm(chime(1976 * p, 0.8, 0.16), 0.3), 0.19))),
    **versions("RocketCrunch", lambda p: mix(crunch(p * 0.72, 0.6, 0.9, 1, grit=90, span=0.26), (norm(grains(0.5, 40, 900, 3600), 0.22), 0.12))),
    **versions("SlashCrunch", lambda p: crunch(p * 1.3, 0.14, 0.95, 0.35, 0.08, grit=30, span=0.07, click=0.7)),
    **versions("HeavyCrunch", lambda p: crunch(p * 0.85, 0.42, 1, 0.9, 0.12, grit=70, span=0.18, click=0.7)),
    **versions("ArrowCrunch", lambda p: crunch(p, 0.34, 0.9, 0.8, 0.2, grit=50, span=0.13, click=0.7)),
    **versions("HammerCrunch", lambda p: mix(crunch(p * 0.8, 0.3, 0.7, 1, grit=36, span=0.12), (norm(boing(260 * p, 0.35, 12, 0.2, 0.07), 0.3), 0.02))),
    **versions("ZapCrunch", lambda p: crunch(p * 1.1, 0.2, 0.8, 0.4, 0.3, grit=44, span=0.1)),
    **versions("CannonCrunch", lambda p: mix(crunch(p * 0.62, 0.6, 0.8, 1, grit=80, span=0.24), (norm(sweep(noise(0.3), 1400, 300, 1.3) * hump(0.3, 0.2), 0.35), 0.04))),
    **versions("RocketFire", lambda p: room(mix(norm(thump(300 * p, 80 * p, 0.24, 0.04, 0.9)), (norm(sweep(noise(0.7), 900 * p, 2600 * p, 1.8) * hump(0.7, 0.12, 1.1), 0.5), 0.01), norm(grains(0.07, 16, 1500, 5000), 0.35)), 0.25, 0.1)),
    **versions("SwingSnap", lambda p: snap(p * 1.1, 0.2, 900, 3200, 0.3)),
    **versions("ChainSnap", lambda p: mix(snap(p, 0.26, 600, 2200, 0.35), *[(norm(modes([f, f * 1.52], [0.014, 0.008], [1, 0.5], 0.06), 0.3), 0.02 + 0.03 * i) for i, f in enumerate((2100 * p, 2500 * p, 2900 * p))])),
    **versions("BowSnap", lambda p: mix(snap(p * 0.9, 0.24, 1300, 4200, 0.6), norm(modes([196 * p, 392 * p, 590 * p], [0.06, 0.035, 0.02], [1, 0.6, 0.4], 0.3), 0.7))),
    **versions("CannonFire", lambda p: room(mix(norm(thump(190 * p, 48 * p, 0.45, 0.08, 0.9)), norm(grains(0.1, 22, 900, 3600), 0.4), (norm(pluck_pop(200 * p, 620 * p, 0.14, 0.03)), 0.01)), 0.35, 0.14)),
    **versions("ZapFire", lambda p: room(norm(mix(band(tone(glide(2100 * p, 300 * p, 0.24, 0.5) * (1 + 0.3 * np.sin(2 * np.pi * 64 * t(0.24)))) * decay(0.24, 0.06), 150, 5500), norm(thump(260, 110, 0.14, 0.03), 0.6))), 0.2, 0.1)),
    # Ultimates
    "RageReady": lambda: room(mix(whoosh(0.3, 500, 2600, 0.8) * 0.25, *[(norm(chime(f, 0.6, 0.11), g), at) for f, g, at in ((784, 0.6, 0.12), (1175, 0.7, 0.2), (1568, 0.9, 0.28))], (norm(thump(200, 80, 0.2, 0.04), 0.6), 0.28)), 0.4, 0.15),
    "UltimateWindup": lambda: room(mix(whoosh(0.5, 250, 2400, 0.85, 1.8) * 0.7, norm(tone(glide(150, 600, 0.45, 1.4)) * hump(0.45, 0.85, 1.4), 0.4), (norm(thump(210, 60, 0.3, 0.06, 0.6), 0.9), 0.4)), 0.3, 0.12),
}


def finish(x, is_loop):
    """No rumble or hiss, an even level, and no clicks at either end."""
    if is_loop:
        size = len(x)
        x = band(np.concatenate([x, x, x]), 38, 11000)[size : size * 2]
        return norm(x - x.mean(), 0.82)
    x = band(np.concatenate([x, np.zeros(200)]), 38, 11000)
    x -= x.mean()
    loud = np.nonzero(np.abs(x) > np.abs(x).max() * 0.002)[0]
    x = x[max(loud[0] - 40, 0) : loud[-1] + 1]
    fade = min(int(0.012 * RATE), len(x) // 4)
    x[:40] *= np.linspace(0, 1, 40)
    x[-fade:] *= np.linspace(1, 0, fade)
    return norm(x, 0.82)


def pack(folder, file, module, sounds):
    gap = np.zeros(int(GAP * RATE))
    pieces, lines, at = [gap], [], len(gap)
    for name, make in sounds.items():
        x = finish(make(), name.endswith("Bed"))
        rms = np.sqrt(np.mean(x**2))
        spectrum = np.abs(np.fft.rfft(x)) ** 2
        middle = (spectrum * np.fft.rfftfreq(len(x), 1 / RATE)).sum() / spectrum.sum()
        lines.append(f"\t{name} = NumberRange.new({at / RATE:.3f}, {(at + len(x)) / RATE:.3f}),")
        print(f"{name:14} {len(x) / RATE:5.2f}s  rms {rms:.2f}  middle {middle:6.0f} Hz")
        pieces += [x, gap]
        at += len(x) + len(gap)
    data = (np.concatenate(pieces) * 32767).astype("<i2")
    with wave.open(f"{folder}/{file}.wav", "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(data.tobytes())
    with open(f"{folder}/{module}.luau", "w", newline="\n") as out:
        out.write(f"--!strict\n\n-- Made by tools/sounds/{file}.py, in seconds.\n")
        out.write("const REGIONS: { [string]: NumberRange } = {\n")
        out.write("\n".join(lines) + "\n}\n\nreturn REGIONS\n")
    print(f"{len(data) / RATE:.1f} seconds")


if __name__ == "__main__":
    pack(sys.argv[1], "toy_sounds", "ToyRegions", SOUNDS)

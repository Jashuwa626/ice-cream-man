"""Renders a Jersey club song for each boss, from notes alone.

    python tools/music/boss_songs.py <output folder> [map id ...]

Every melody is original, and nothing is sampled. Each song is a loop that opens with
six bars of build-up, about as long as a boss's entrance, so the beat drops when the
fight starts. Needs numpy.
"""

import sys
import wave
from pathlib import Path

import numpy as np

from truck_songs import RATE, bass808, clap, kick, master, noise, pitch, saw, seconds, soften

random = np.random.default_rng(11)

# Sixteenths. Five kicks to a bar are what makes a beat Jersey club, and every fourth
# bar trips over itself in threes.
KICKS = (0, 4, 8, 11, 14)
FILL_KICKS = (0, 4, 8, 32 / 3, 40 / 3)
SECTIONS = ("intro",) * 6 + ("hook",) * 8 + ("break",) * 4 + ("answer",) * 8
SECTIONS += ("bridge",) * 4 + ("final",) * 8

MINOR = (0, 3, 7)
MAJOR = (0, 4, 7)

# Peaks of the throat for a few vowels, in hertz.
VOWELS = {
    "ah": (730, 1090, 2440),
    "eh": (530, 1840, 2480),
    "oh": (500, 850, 2400),
    "ee": (300, 2250, 3000),
}


class Bus:
    """A stereo loop. Whatever rings past the end comes back at the start."""

    def __init__(self, length):
        self.sound = np.zeros((2, round(length * RATE)))

    def add(self, sound, at, volume=1.0, pan=0.0):
        size = self.sound.shape[1]
        start = round(at * RATE) % size
        for side, share in ((0, np.cos((pan + 1) * np.pi / 4)), (1, np.sin((pan + 1) * np.pi / 4))):
            place, left = start, sound * (volume * share * 1.414)
            while len(left):
                part = left[: size - place]
                self.sound[side, place : place + len(part)] += part
                left, place = left[len(part) :], 0

    def echo(self, delay, amount, repeats=3):
        dry = self.sound.copy()
        for repeat in range(1, repeats + 1):
            # Each repeat lands on the other side.
            turned = dry[::-1] if repeat % 2 else dry
            self.sound += np.roll(turned, round(delay * repeat * RATE), 1) * amount**repeat
        return self

    def room(self, amount, length=1.4):
        t = seconds(length)
        size = self.sound.shape[1]
        for side in range(2):
            tail = random.normal(size=len(t)) * np.exp(-t * 6 / length)
            tail = np.convolve(tail, np.ones(8) / 8, "same")
            tail /= np.sqrt(np.sum(tail**2))
            wet = np.fft.irfft(np.fft.rfft(self.sound[side]) * np.fft.rfft(tail, size), size)
            self.sound[side] += wet * amount
        return self


def harmonics(frequency, length, weigh, wobble=0.0, speed=5.5, top=11000):
    """Adds up a tone. weigh gives each harmonic's level over time."""
    t = seconds(length)
    grow = np.clip(t / 0.25, 0, 1)
    turn = 2 * np.pi * np.cumsum(frequency * (1 + wobble * grow * np.sin(2 * np.pi * speed * t))) / RATE
    sound = np.zeros(len(t))
    for number in range(1, max(int(top / frequency), 1) + 1):
        sound += weigh(number, number * frequency, t) * np.sin(turn * number)
    return sound


def harpsichord(frequency, length):
    def weigh(number, hertz, t):
        return number**-0.7 * abs(np.sin(number * np.pi * 0.13)) * np.exp(-t * (2.2 + number * 0.55))

    ring = max(length, 0.7)
    pair = harmonics(frequency, ring, weigh) + 0.6 * harmonics(frequency * 2.003, ring, weigh)
    return soften(pair * 0.8, 0.001, 0.08)


def bouzouki(frequency, length):
    def weigh(number, hertz, t):
        return number**-0.8 * abs(np.sin(number * np.pi * 0.19)) * np.exp(-t * (3 + number * 0.8))

    ring = max(length, 0.55)
    pair = harmonics(frequency, ring, weigh) + harmonics(frequency * 1.006, ring, weigh)
    return soften(pair * 0.75, 0.001, 0.08)


def kalimba(frequency, length):
    t = seconds(max(length, 1.0))
    sound = np.sin(2 * np.pi * frequency * t) * np.exp(-t * 4)
    sound += 0.3 * np.sin(2 * np.pi * frequency * 2 * t) * np.exp(-t * 7)
    sound += 0.12 * np.sin(2 * np.pi * min(frequency * 5.4, 9000) * t) * np.exp(-t * 30)
    return soften(sound, 0.001, 0.08)


def flute(frequency, length):
    levels = (1, 0.42, 0.2, 0.07, 0.03)
    sound = harmonics(
        frequency,
        length,
        lambda number, hertz, t: levels[number - 1] if number <= 5 else 0.0,
        0.006,
        5.2,
        frequency * 5.5,
    )
    air = noise(length, 0.5, 1800, 6000) * 0.05
    return soften(sound * 0.7 + air, 0.035, min(0.09, length / 3))


def accordion(frequency, length):
    def weigh(number, hertz, t):
        return number**-0.85 * (1.0 if number % 2 else 0.6) / (1 + (hertz / 4200) ** 3)

    sound = harmonics(frequency, length, weigh) + harmonics(frequency * 1.007, length, weigh)
    return soften(sound * 0.42, 0.014, min(0.05, length / 3))


def clarinet(frequency, length):
    def weigh(number, hertz, t):
        return (number**-0.9 if number % 2 else 0.1 / number) / (1 + (hertz / 3200) ** 4)

    return soften(harmonics(frequency, length, weigh, 0.004) * 0.9, 0.012, min(0.05, length / 3))


def brass(frequency, length):
    """The brighter harmonics speak a moment later, as in a real horn."""

    def weigh(number, hertz, t):
        opening = np.clip(t / (0.02 + number * 0.006), 0, 1)
        return number**-0.75 * opening * np.exp(-t * 0.5 * number**0.4) / (1 + (hertz / 3800) ** 4)

    sound = harmonics(frequency, length, weigh, 0.003) + harmonics(frequency * 1.004, length, weigh)
    return soften(np.tanh(sound * 0.7), 0.012, min(0.06, length / 3))


def glitter(frequency, length):
    """A wide synth with a shimmer an octave up."""
    ring = max(length, 0.3)
    voices = (0.988, 0.995, 1.0, 1.005, 1.012)
    return saw(frequency, ring, 9000, 3.2, voices) + 0.3 * saw(frequency * 2, ring, 11000, 5, voices)


def voice(frequency, length, vowel="ah", glide=0.0):
    """A sung note, short enough to be a chop."""
    peaks = VOWELS[vowel]

    def weigh(number, hertz, t):
        level = sum(
            share * np.exp(-(((hertz - peak) / (90 + peak * 0.07)) ** 2))
            for peak, share in zip(peaks, (1, 0.6, 0.28))
        )
        return level + 0.05 / number

    sound = harmonics(frequency * (1 + glide), length, weigh, 0.008, 5.8, 5000)
    sound += 0.7 * harmonics(frequency * 1.009, length, weigh, 0.01, 5.1, 5000)
    return soften(np.tanh(sound * 0.9), 0.008, min(0.05, length / 3))


def shout(length=0.17):
    """A crowd's "hey!"."""
    crowd = np.zeros(int(length * RATE))
    for base in (190, 236, 262, 318):
        one = voice(base * random.uniform(0.98, 1.02), length, "eh", 0.05)
        crowd += one[: len(crowd)] * random.uniform(0.7, 1)
    return crowd * 0.4 * np.exp(-seconds(length) * 5)[: len(crowd)]


def choir(frequency, length):
    voices = [voice(frequency * share, length, "oh") for share in (0.994, 1.0, 1.007)]
    return soften(sum(voices) / 3, 0.12, 0.25)


def drum(low=70, length=0.55):
    t = seconds(length)
    turn = 2 * np.pi * np.cumsum(low * (1 + 0.9 * np.exp(-t * 22))) / RATE
    skin = np.sin(turn) * np.exp(-t * 7)
    return soften(np.tanh(skin * 1.7) + noise(length, 40, 300, 2500) * 0.35, 0.001, 0.05)


def ding(frequency=1180, length=0.9):
    """A cable car's bell, or a ship's one lower down."""
    t = seconds(length)
    sound = np.zeros(len(t))
    for ratio, level, decay in ((0.5, 0.4, 3), (1, 1, 4), (1.19, 0.5, 5), (2, 0.5, 7), (2.74, 0.3, 10)):
        sound += level * np.sin(2 * np.pi * frequency * ratio * t) * np.exp(-t * decay)
    return soften(sound * 0.5, 0.0008, 0.05)


def squeak(up=True, length=0.09):
    """A rubber toy: the bounce between the kicks."""
    t = seconds(length)
    share = t / length if up else 1 - t / length
    turn = 2 * np.pi * np.cumsum(620 + 520 * share) / RATE
    return soften((np.sin(turn) + 0.3 * np.sin(turn * 3)) * np.sin(np.pi * t / length), 0.004, 0.02)


def riser(length):
    sound = noise(length, 0.01, 900, 9000)
    return sound * np.linspace(0, 1, len(sound)) ** 2


def crash():
    return noise(1.8, 2.6, 2800, 13000)


# Each phrase is four bars of (sixteenth, semitones from the root, length in sixteenths).
SONGS = {
    # A bored queen: a harpsichord that shows off, and horns that announce her.
    "SundaeSummit": {
        "bpm": 132, "root": 0, "lead": harpsichord, "second": brass, "pad": choir,
        "octave": 5, "chords": [(0, MINOR), (-4, MAJOR), (3, MAJOR), (-5, MAJOR)],
        "hook": [
            [(0, 12, 2), (2, 11, 1), (3, 12, 1), (4, 7, 2), (6, 8, 2), (8, 7, 2), (10, 5, 1), (11, 3, 1), (12, 2, 2), (14, 3, 2)],
            [(0, 8, 2), (2, 7, 1), (3, 8, 1), (4, 3, 2), (6, 5, 2), (8, 3, 2), (10, 2, 1), (11, 0, 1), (12, 3, 2), (14, 8, 2)],
            [(0, 10, 2), (2, 8, 1), (3, 10, 1), (4, 7, 2), (6, 10, 2), (8, 15, 3), (11, 14, 1), (12, 12, 2), (14, 10, 2)],
            [(0, 11, 2), (2, 7, 1), (3, 11, 1), (4, 14, 2), (6, 11, 2), (8, 7, 1), (9, 8, 1), (10, 7, 1), (11, 5, 1), (12, 2, 2), (14, -1, 2)],
        ],
        "answer": [
            [(0, 0, 3), (4, 0, 1), (6, 3, 2), (8, 7, 5), (14, 5, 2)],
            [(0, 3, 3), (4, 3, 1), (6, 8, 2), (8, 12, 5), (14, 10, 2)],
            [(0, 10, 3), (4, 7, 1), (6, 3, 2), (8, 7, 5), (14, 3, 2)],
            [(0, 2, 3), (4, 2, 1), (6, 7, 2), (8, 11, 7)],
        ],
        "chops": [(2, 12), (6, 15), (10, 12), (13, 7)], "vowel": "ah",
    },
    # A show-off pirate: a squeezebox reel, and the ship's bell.
    "SunnyPier": {
        "bpm": 134, "root": 2, "lead": accordion, "second": brass, "pad": accordion,
        "octave": 5, "chords": [(0, MINOR), (-2, MAJOR), (3, MAJOR), (-2, MAJOR)],
        "hook": [
            [(0, 0, 2), (2, 3, 1), (3, 5, 1), (4, 7, 2), (6, 9, 2), (8, 7, 1), (9, 5, 1), (10, 3, 2), (12, 5, 2), (14, 7, 2)],
            [(0, 5, 2), (2, 2, 1), (3, 5, 1), (4, 10, 2), (6, 9, 2), (8, 5, 1), (9, 3, 1), (10, 2, 2), (12, -2, 4)],
            [(0, 3, 2), (2, 7, 1), (3, 10, 1), (4, 12, 2), (6, 10, 2), (8, 7, 1), (9, 5, 1), (10, 3, 2), (12, 7, 2), (14, 10, 2)],
            [(0, 9, 1), (1, 10, 1), (2, 9, 2), (4, 5, 2), (6, 2, 2), (8, 5, 2), (10, 3, 1), (11, 2, 1), (12, 0, 3)],
        ],
        "answer": [
            [(0, 12, 3), (3, 10, 1), (4, 9, 2), (6, 7, 2), (8, 12, 3), (11, 10, 1), (12, 14, 4)],
            [(0, 10, 3), (3, 9, 1), (4, 5, 2), (6, 2, 2), (8, 5, 3), (11, 9, 1), (12, 10, 4)],
            [(0, 15, 3), (3, 14, 1), (4, 12, 2), (6, 10, 2), (8, 7, 3), (11, 10, 1), (12, 12, 4)],
            [(0, 10, 2), (2, 9, 2), (4, 5, 2), (6, 9, 2), (8, 7, 2), (10, 2, 2), (12, 0, 4)],
        ],
        "chops": [(2, 7), (3, 7), (6, 12), (11, 10), (14, 7)], "vowel": "oh", "bell": 620,
    },
    # A grump in his armchair: a creeping clarinet, and the cable car's bell.
    "SanFrancisco": {
        "bpm": 130, "root": 4, "lead": clarinet, "second": brass, "pad": clarinet,
        "octave": 4, "chords": [(0, MINOR), (5, MINOR), (-4, MAJOR), (-5, MAJOR)],
        "hook": [
            [(0, 12, 1), (2, 12, 1), (3, 11, 1), (4, 10, 2), (7, 7, 1), (8, 6, 1), (9, 7, 1), (10, 3, 2), (13, 2, 1), (14, 0, 2)],
            [(0, 12, 1), (2, 12, 1), (3, 11, 1), (4, 8, 2), (7, 5, 1), (8, 4, 1), (9, 5, 1), (10, 0, 2), (13, 3, 1), (14, 5, 2)],
            [(0, 8, 1), (2, 8, 1), (3, 7, 1), (4, 3, 2), (7, 0, 1), (8, 2, 1), (9, 3, 1), (10, 8, 2), (13, 7, 1), (14, 3, 2)],
            [(0, 11, 1), (2, 11, 1), (3, 9, 1), (4, 7, 2), (7, 6, 1), (8, 7, 1), (9, 6, 1), (10, 2, 2), (12, -1, 3)],
        ],
        "answer": [
            [(0, 0, 1), (2, 3, 1), (4, 6, 1), (6, 7, 2), (10, 6, 1), (12, 7, 3)],
            [(0, 0, 1), (2, 5, 1), (4, 7, 1), (6, 8, 2), (10, 7, 1), (12, 5, 3)],
            [(0, 0, 1), (2, 3, 1), (4, 7, 1), (6, 8, 2), (10, 10, 1), (12, 8, 3)],
            [(0, 7, 1), (2, 6, 1), (4, 7, 1), (6, 11, 2), (10, 9, 1), (12, 7, 3)],
        ],
        "chops": [(3, 0), (6, 3), (7, 0), (11, 7)], "vowel": "eh", "bell": 1180,
    },
    # A calm enchantress: kalimba like rain on leaves, under a flute.
    "StorybookForest": {
        "bpm": 130, "root": -3, "lead": kalimba, "second": flute, "pad": choir,
        "octave": 5, "chords": [(0, MINOR), (5, MAJOR), (-4, MAJOR), (-2, MAJOR)],
        "hook": [
            [(0, 7, 2), (2, 12, 1), (3, 10, 2), (6, 7, 2), (8, 14, 2), (10, 12, 1), (11, 10, 2), (14, 7, 2)],
            [(0, 9, 2), (2, 12, 1), (3, 5, 2), (6, 9, 2), (8, 14, 2), (10, 12, 1), (11, 9, 2), (14, 5, 2)],
            [(0, 8, 2), (2, 12, 1), (3, 7, 2), (6, 3, 2), (8, 15, 2), (10, 14, 1), (11, 12, 2), (14, 8, 2)],
            [(0, 10, 2), (2, 14, 1), (3, 5, 2), (6, 10, 2), (8, 17, 2), (10, 14, 1), (11, 10, 2), (14, 9, 2)],
        ],
        "answer": [
            [(0, 7, 6), (6, 10, 2), (8, 12, 5), (13, 10, 3)],
            [(0, 9, 6), (6, 5, 2), (8, 12, 5), (13, 14, 3)],
            [(0, 15, 6), (6, 14, 2), (8, 12, 5), (13, 8, 3)],
            [(0, 10, 6), (6, 9, 2), (8, 5, 8)],
        ],
        "chops": [(2, 12), (5, 14), (10, 12), (13, 10)], "vowel": "oh",
    },
    # A joyful giant: war drums, low horns, and a crowd that shouts along.
    "MountKaboom": {
        "bpm": 136, "root": 5, "lead": brass, "second": glitter, "pad": choir,
        "octave": 3, "chords": [(0, MINOR), (1, MAJOR), (0, MINOR), (-2, MINOR)],
        "hook": [
            [(0, 12, 2), (3, 12, 1), (4, 13, 2), (7, 12, 1), (8, 10, 2), (10, 12, 3)],
            [(0, 13, 2), (3, 13, 1), (4, 15, 2), (7, 13, 1), (8, 12, 2), (10, 8, 3), (14, 10, 2)],
            [(0, 12, 2), (3, 12, 1), (4, 13, 2), (7, 12, 1), (8, 15, 2), (10, 17, 3), (14, 15, 2)],
            [(0, 13, 2), (3, 13, 1), (4, 10, 2), (7, 8, 1), (8, 5, 2), (10, 1, 2), (12, 0, 4)],
        ],
        "answer": [
            [(0, 0, 1), (1, 0, 1), (3, 3, 1), (4, 5, 2), (8, 7, 1), (9, 7, 1), (11, 5, 1), (12, 3, 3)],
            [(0, 1, 1), (1, 1, 1), (3, 5, 1), (4, 8, 2), (8, 7, 1), (9, 8, 1), (11, 5, 1), (12, 1, 3)],
            [(0, 0, 1), (1, 0, 1), (3, 3, 1), (4, 7, 2), (8, 10, 1), (9, 10, 1), (11, 8, 1), (12, 7, 3)],
            [(0, 5, 1), (1, 5, 1), (3, 3, 1), (4, 1, 2), (8, 1, 1), (9, 3, 1), (11, 1, 1), (12, 0, 3)],
        ],
        "chops": [(2, 0), (6, 0), (10, 1), (13, 0)], "vowel": "ah", "war": True,
    },
    # A vain star prince: bouzouki runs in a Greek scale, wrapped in glitter.
    "StarfallSteps": {
        "bpm": 138, "root": 4, "lead": bouzouki, "second": glitter, "pad": choir,
        "octave": 4, "chords": [(0, MAJOR), (1, MAJOR), (5, MINOR), (0, MAJOR)],
        "hook": [
            [(0, 7, 1), (1, 7, 1), (2, 8, 1), (3, 7, 1), (4, 5, 2), (6, 4, 2), (8, 5, 1), (9, 7, 1), (10, 8, 2), (12, 7, 1), (13, 5, 1), (14, 4, 2)],
            [(0, 5, 1), (1, 5, 1), (2, 8, 1), (3, 5, 1), (4, 1, 2), (6, 5, 2), (8, 8, 1), (9, 10, 1), (10, 13, 2), (12, 10, 1), (13, 8, 1), (14, 5, 2)],
            [(0, 12, 1), (1, 12, 1), (2, 13, 1), (3, 12, 1), (4, 10, 2), (6, 8, 2), (8, 5, 1), (9, 8, 1), (10, 12, 2), (12, 10, 1), (13, 8, 1), (14, 5, 2)],
            [(0, 7, 1), (1, 8, 1), (2, 7, 1), (3, 5, 1), (4, 4, 1), (5, 5, 1), (6, 4, 1), (7, 1, 1), (8, 0, 2), (10, 1, 1), (11, 4, 1), (12, 0, 4)],
        ],
        "answer": [
            [(0, 12, 3), (4, 16, 3), (8, 19, 3), (11, 17, 1), (12, 16, 4)],
            [(0, 17, 3), (4, 13, 3), (8, 17, 3), (11, 16, 1), (12, 13, 4)],
            [(0, 12, 3), (4, 17, 3), (8, 20, 3), (11, 19, 1), (12, 17, 4)],
            [(0, 16, 3), (4, 12, 3), (8, 13, 2), (10, 16, 2), (12, 12, 4)],
        ],
        "chops": [(2, 12), (6, 12), (7, 13), (10, 12), (14, 7)], "vowel": "ee",
    },
}  # fmt: skip


def render(song):
    beat = 60 / song["bpm"]
    sixteenth = beat / 4
    length = beat * 4 * len(SECTIONS)
    lead, wide, low, drums, tops, chops = (Bus(length) for _bus in range(6))
    root, octave = song["root"], song["octave"]
    kicks = []
    thump, snap = kick(0.3, 50, 190), clap()
    tick, shaker = noise(0.045, 75, 7000, 15000), noise(0.09, 34, 4500, 12000)
    ups = (squeak(True), squeak(False))
    cheer = shout()

    def play(bus, instrument, notes, start, height, volume, pan=0.0):
        for at, note, size in notes:
            tone = instrument(pitch(root + note, height), size * sixteenth * 0.94)
            bus.add(tone, start + at * sixteenth, volume * (1.0 if at % 4 == 0 else 0.86), pan)

    for bar, section in enumerate(SECTIONS):
        start = bar * 4 * beat
        phrase = bar % 4 if section == "intro" else (bar - 6) % 4
        first = bar == 0 or SECTIONS[bar - 1] != section
        last = bar + 1 == len(SECTIONS) or SECTIONS[bar + 1] != section
        base, chord = song["chords"][phrase]
        is_full = section in ("hook", "answer", "final")
        builds = section in ("intro", "bridge") and last

        # What each boss brings.
        if section in ("hook", "final", "break", "intro"):
            quiet = 0.62 if section in ("intro", "break") else 1.0
            if section != "intro" or bar < 5:
                play(lead, song["lead"], song["hook"][phrase], start, octave, 0.5 * quiet)
        if section in ("answer", "bridge"):
            height = octave if song["second"] is not brass else 4
            play(lead, song["second"], song["answer"][phrase], start, height, 0.4)
        if section == "answer":
            play(wide, song["lead"], song["hook"][phrase], start, octave, 0.2, 0.45)
        if section == "final":
            play(wide, song["second"], song["answer"][phrase], start, octave, 0.22, -0.4)
            play(wide, song["lead"], song["hook"][phrase], start, octave + 1, 0.16, 0.5)

        # Chords: long ones under the quiet parts, stabs off the beat under the rest.
        for part, pan in zip(chord, (-0.5, 0.0, 0.5)):
            tone = pitch(root + base + part, 4)
            if is_full:
                for at in (3, 6, 10, 13):
                    wide.add(saw(tone, 0.2, 5200, 9), start + at * sixteenth, 0.2, pan)
            else:
                wide.add(song["pad"](tone, beat * 3.9), start, 0.16, pan)

        # The bass follows the kicks, so the two hit as one.
        steps = FILL_KICKS if phrase == 3 else KICKS
        if is_full:
            for index, at in enumerate(steps):
                gap = (steps[index + 1] if index < 4 else 16) - at
                lift = 12 if index == 4 and phrase % 2 else 0
                tone = pitch(root + base + lift, 2 if root + base > -4 else 3)
                low.add(bass808(tone, gap * sixteenth * 0.95), start + at * sixteenth, 0.52)
                drums.add(thump, start + at * sixteenth, 0.95)
                kicks.append(start + at * sixteenth)
        elif section == "break":
            low.add(bass808(pitch(root + base, 2 if root + base > -4 else 3), beat * 3), start, 0.4)
            for at in (0, 8) if not last else (0, 4, 8, 11, 14):
                drums.add(thump, start + at * sixteenth, 0.7)
                kicks.append(start + at * sixteenth)
        elif builds:
            # Faster and faster, then one breath of nothing before the drop.
            for at in (0, 2, 4, 6, 8, 9, 10, 11, 12, 12.5, 13, 13.5):
                drums.add(snap, start + at * sixteenth, 0.2 + 0.03 * at)
        elif bar >= 3 or section == "bridge":
            for at in (0, 4, 8, 12):
                drums.add(thump, start + at * sixteenth, 0.55)
                kicks.append(start + at * sixteenth)

        if section != "intro" and not builds:
            for at in (4, 12):
                drums.add(snap, start + at * sixteenth, 0.55)
            if is_full and phrase == 1:
                for at in (14, 15):
                    drums.add(snap, start + at * sixteenth, 0.3)
        if is_full or section == "break":
            for at in range(16):
                level = 0.22 if at % 4 == 2 else 0.1
                tops.add(tick, start + at * sixteenth, level, 0.25 if at % 2 else -0.15)
            for at in (2, 6, 10, 14):
                tops.add(shaker, start + at * sixteenth, 0.12, -0.4)
        if is_full:
            for index, at in enumerate((2, 6, 9.5, 13)):
                tops.add(ups[index % 2], start + at * sixteenth, 0.13, 0.5 - index % 2)
            for at, note in song["chops"]:
                # Every other bar the voice answers itself.
                if (bar + (at > 8)) % 2 == 0:
                    tone = voice(pitch(root + note, 4), sixteenth * 1.5, song["vowel"], 0.0)
                    chops.add(tone, start + at * sixteenth, 0.3)
        if song.get("war") and not builds:
            for at in (0, 3, 6, 8, 11, 14) if is_full else (0, 6, 10):
                size = 62 if at in (0, 8) else 88
                drums.add(drum(size), start + at * sixteenth, 0.34, -0.3 if at % 2 else 0.3)
            for at in (4, 12):
                chops.add(cheer, start + at * sixteenth, 0.34)
        elif section == "final":
            chops.add(cheer, start + 12 * sixteenth, 0.26)
        if song.get("bell") and (first or phrase == 3):
            for at in (0, 1.5) if first else (8, 9.5):
                tops.add(ding(song["bell"]), start + at * sixteenth, 0.2, 0.35)
        if first and is_full:
            tops.add(crash(), start, 0.3)
        if builds:
            tops.add(riser(beat * 3.5), start, 0.3)

    # Everything but the drums ducks under the kick, for the bounce.
    size = lead.sound.shape[1]
    duck = np.ones(size)
    curve = 0.4 + 0.6 * np.clip(seconds(0.16) / 0.16, 0, 1)
    for at in kicks:
        place = round(at * RATE) % size
        part = duck[place : place + len(curve)]
        duck[place : place + len(curve)] = np.minimum(part, curve[: len(part)])
    lead.echo(beat * 0.75, 0.24, 3).room(0.12)
    chops.echo(beat * 0.75, 0.3, 2).room(0.16)
    wide.room(0.14)
    tuned = lead.sound * 0.95 + wide.sound * 0.8 + chops.sound * 0.8
    return tuned * (0.3 + 0.7 * duck) + low.sound * duck * 0.72 + drums.sound * 0.78 + tops.sound * 1.5


def main():
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or SONGS:
        sides = render(SONGS[name])
        size = sides.shape[1]
        # Both sides at once, so the picture stays centered.
        sound = master(sides.reshape(-1), 0.22).reshape(2, size)
        with wave.open(str(folder / f"boss-{name}.wav"), "wb") as file:
            file.setnchannels(2)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes((sound.T * 32767).astype("<i2").tobytes())
        level = np.sqrt(np.mean(sound**2))
        print(f"{name}: {size / RATE:.3f} s, level {level:.3f}, peak {np.abs(sound).max():.2f}")


if __name__ == "__main__":
    main()

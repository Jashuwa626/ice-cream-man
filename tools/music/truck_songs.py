"""Renders the ice cream truck's three songs as loops, from notes alone.

    python tools/music/truck_songs.py <output folder>

"Pop Goes the Weasel" is in the public domain. The trap beat is original, and
nothing is sampled. Needs numpy.
"""

import sys
import wave
from pathlib import Path

import numpy as np

RATE = 44100
random = np.random.default_rng(7)

# Eighth notes, two groups of three a bar, in semitones from C. None is a rest.
_ = None
WEASEL = [
    [0, _, 0, 2, _, 2], [4, 7, 4, 0, _, -5], [0, _, 0, 2, _, 2], [4, _, _, 0, _, -5],
    [0, _, 0, 2, _, 2], [4, 7, 4, 0, _, _], [9, _, _, 2, _, 5], [4, _, _, 0, _, _],
    [12, _, 12, 9, _, 12], [11, 14, 11, 7, _, 7], [12, _, 12, 9, _, 12], [11, _, _, 7, _, _],
    [5, _, 4, 5, _, 7], [9, _, 11, 12, _, _], [9, _, _, 2, _, 5], [4, _, _, 0, _, _],
]  # fmt: skip
# Two chords a bar, as roots, for the same bars.
CHORDS = [
    (0, 7), (0, 0), (0, 7), (0, 0), (0, 7), (0, 0), (5, 7), (0, 0),
    (0, 5), (7, 7), (0, 5), (7, 7), (5, 5), (5, 0), (5, 7), (0, 0),
]  # fmt: skip


def pitch(semitone, octave=5):
    """Frequency of a note counted from the C of an octave."""
    return 440 * 2 ** ((semitone - 9) / 12 + octave - 4)


def seconds(length):
    return np.arange(int(length * RATE)) / RATE


class Track:
    """A loop. Whatever rings past the end comes back at the start."""

    def __init__(self, length):
        self.sound = np.zeros(round(length * RATE))

    def add(self, sound, at, volume=1.0):
        spots = (round(at * RATE) + np.arange(len(sound))) % len(self.sound)
        np.add.at(self.sound, spots, sound * volume)

    def echo(self, delay, amount, repeats=4):
        dry = self.sound.copy()
        for repeat in range(1, repeats + 1):
            self.sound += np.roll(dry, round(delay * repeat * RATE)) * amount**repeat
        return self

    def room(self, amount, length=0.9):
        t = seconds(length)
        tail = random.normal(size=len(t)) * np.exp(-t * 7 / length)
        tail = np.convolve(tail, np.ones(12) / 12, "same")
        tail /= np.sqrt(np.sum(tail**2))
        size = len(self.sound)
        wet = np.fft.irfft(np.fft.rfft(self.sound) * np.fft.rfft(tail, size), size)
        self.sound += wet * amount
        return self


def soften(sound, attack=0.002, release=0.01):
    into, out = int(attack * RATE), int(release * RATE)
    sound[:into] *= np.linspace(0, 1, into)
    sound[-out:] *= np.linspace(1, 0, out)
    return sound


def bell(frequency, length=1.3, bright=1.0):
    """A music box tine: a clear note with a short metal ping on top."""
    t = seconds(length)
    sound = np.sin(2 * np.pi * frequency * t) * np.exp(-t * 3.6)
    sound += 0.35 * np.sin(2 * np.pi * frequency * 2 * t) * np.exp(-t * 5.5)
    for ratio, level, decay in ((4.07, 0.16, 14), (6.9, 0.07, 26)):
        if frequency * ratio < 14000:
            sound += bright * level * np.sin(2 * np.pi * frequency * ratio * t) * np.exp(-t * decay)
    return soften(sound, 0.0015, 0.05)


def saw(frequency, length, top, decay=6.0, voices=(0.994, 1.0, 1.006)):
    """A pluck whose top harmonics fade first, like a filter closing."""
    t = seconds(length)
    sound = np.zeros(len(t))
    for voice in voices:
        f = frequency * voice
        start = random.uniform(0, 2 * np.pi)
        for harmonic in range(1, int(min(top, 13000) / f) + 1):
            fade = np.exp(-t * decay * (0.4 + harmonic * f / 2600))
            sound += np.sin(2 * np.pi * f * harmonic * t + start * harmonic) / harmonic * fade
    return soften(sound / len(voices), 0.003, 0.02)


def kick(length=0.32, low=48, punch=170):
    t = seconds(length)
    turn = 2 * np.pi * np.cumsum(low + punch * np.exp(-t * 34)) / RATE
    return soften(np.tanh(1.6 * np.sin(turn) * np.exp(-t * 9)), 0.001, 0.03)


def noise(length, decay, low, high):
    count = int(length * RATE)
    spectrum = np.fft.rfft(random.normal(size=count))
    hertz = np.fft.rfftfreq(count, 1 / RATE)
    spectrum *= 1 / (1 + (low / np.maximum(hertz, 1)) ** 6) / (1 + (hertz / high) ** 6)
    sound = np.fft.irfft(spectrum, count)
    return soften(sound / np.max(np.abs(sound)) * np.exp(-seconds(length) * decay), 0.0008, 0.005)


def clap():
    sound = np.zeros(int(0.26 * RATE))
    for start, level in ((0, 0.6), (0.011, 0.7), (0.023, 1.0)):
        burst = noise(0.2, 24, 900, 6500) * level
        at = int(start * RATE)
        sound[at : at + len(burst)] += burst
    return sound


def bass808(frequency, length, slide_to=None):
    """A long 808. The drive adds harmonics, so phones can play it too."""
    t = seconds(length)
    line = np.full(len(t), frequency, dtype=float)
    if slide_to:
        share = np.clip((t - length * 0.55) / 0.12, 0, 1)
        line = frequency * (slide_to / frequency) ** share
    turn = 2 * np.pi * np.cumsum(line + 90 * np.exp(-t * 45)) / RATE
    return soften(np.tanh(2.6 * np.sin(turn) * np.exp(-t * 1.5)), 0.002, 0.04)


def classic():
    """The old tune, cleaned up: a real music box over soft low notes."""
    step = 0.185
    tune = Track(step * 6 * 16)
    low = Track(step * 6 * 16)
    for bar, notes in enumerate(WEASEL):
        for index, note in enumerate(notes):
            at = (bar * 6 + index) * step
            if note is not None:
                accent = 1 if index % 3 == 0 else 0.8
                tune.add(bell(pitch(note, 5)), at, accent)
                tune.add(bell(pitch(note, 6), 0.7), at, 0.16 * accent)
        for half, root in enumerate(CHORDS[bar]):
            at = (bar * 6 + half * 3) * step
            low.add(bell(pitch(root - (12 if root > 4 else 0), 4), 0.8, 0.3), at, 0.42)
            third = 4
            for part in (third, 7):
                note = root - (12 if root > 4 else 0) + part
                low.add(bell(pitch(note, 4), 0.5, 0.2), at + 2 * step, 0.2)
    return tune.sound + low.sound, 0.2


def trap():
    """An original beat: a lonely music box, a sliding 808 and rolling hats."""
    beat = 60 / 140
    sixteenth = beat / 4
    bars = 16
    length = beat * 4 * bars
    tune, low, drums, hats = (Track(length) for _track in range(4))

    # A minor, four bars long: sixteenth, note.
    hook = [
        [(0, 9), (3, 12), (6, 16), (10, 14), (12, 12)],
        [(0, 11), (3, 8), (6, 4), (12, 8), (14, 11)],
        [(0, 12), (3, 9), (6, 5), (10, 9), (12, 12)],
        [(0, 11), (4, 16), (7, 14), (10, 11), (13, 8)],
    ]
    answer = [
        [(0, 21), (2, 16), (4, 12), (8, 21), (10, 16), (12, 12)],
        [(0, 20), (2, 16), (4, 11), (8, 20), (10, 16), (12, 11)],
        [(0, 17), (2, 12), (4, 9), (8, 17), (10, 12), (12, 9)],
        [(0, 16), (4, 20), (8, 23), (12, 20)],
    ]
    roots = [-3, -8, -7, -8]
    for bar in range(bars):
        start = bar * 4 * beat
        phrase = bar % 4
        is_lift = 8 <= bar < 12
        for sixteen, note in (answer if is_lift else hook)[phrase]:
            tune.add(bell(pitch(note, 5), 1.5), start + sixteen * sixteenth, 0.8)
            if bar >= 12:
                tune.add(bell(pitch(note, 6), 0.8), start + sixteen * sixteenth, 0.22)
        for part in (12, 15 if phrase == 0 else 16, 19):
            chord = saw(pitch(roots[phrase] + part, 3), beat * 3.8, 1500, 0.8)
            low.add(chord, start, 0.07)

        # The last bar before the lift drops out, so its first hit lands.
        is_gap = bar == 7
        hits = [0, 6, 10] if phrase % 2 == 0 else [0, 7, 10, 14]
        for hit in hits[:1] if is_gap else hits:
            drums.add(kick(), start + hit * sixteenth, 0.85)
        root = pitch(roots[phrase], 2)
        after = pitch(roots[(phrase + 1) % 4], 2)
        if is_gap:
            low.add(bass808(root, beat * 1.5), start, 0.5)
        else:
            low.add(bass808(root, beat * 1.4), start, 0.5)
            low.add(bass808(root, beat * 0.9), start + 6 * sixteenth, 0.45)
            low.add(bass808(root * 2, beat * 1.4, after), start + 10 * sixteenth, 0.4)
        drums.add(clap(), start + 8 * sixteenth, 0.75)
        for sixteen in range(0, 16, 2):
            if not is_gap or sixteen < 8:
                level = 0.24 if sixteen % 4 == 0 else 0.16
                hats.add(noise(0.05, 70, 6500, 14000), start + sixteen * sixteenth, level)
        # Rolls change length from bar to bar.
        at, count, gap = [(12, 6, 2 / 3), (6, 4, 0.5), (14, 6, 1 / 3), (10, 8, 0.5)][phrase]
        for hit in range(count):
            level = 0.08 + 0.13 * hit / count
            spot = start + (at + hit * gap) * sixteenth
            hats.add(noise(0.04, 80, 7000, 15000), spot, level)
        if phrase == 3:
            hats.add(noise(0.3, 12, 6000, 13000), start + 14 * sixteenth, 0.16)
    tune.echo(beat * 0.75, 0.3, 3).room(0.16, 1.3)
    return tune.sound * 0.85 + low.sound * 0.62 + drums.sound * 0.9 + hats.sound * 2.6, 0.24


def techno():
    """The old tune at 132 beats a minute, over a kick on every beat."""
    beat = 60 / 132
    # A group of three eighths becomes one beat, so the tune still skips.
    spots = (0, 0.5, 0.75)
    length = beat * 64
    lead, low, drums, hats = (Track(length) for _track in range(4))
    for turn in range(2):
        for bar, notes in enumerate(WEASEL):
            start = (turn * 32 + bar * 2) * beat
            for index, note in enumerate(notes):
                if note is None:
                    continue
                at = start + (index // 3 + spots[index % 3]) * beat
                lead.add(saw(pitch(note, 5), 0.32, 7000, 7), at, 0.5)
                lead.add(bell(pitch(note, 5), 0.6), at, 0.3)
                if turn == 1:
                    lead.add(saw(pitch(note, 6), 0.22, 9000, 10), at, 0.16)
            for half, root in enumerate(CHORDS[bar]):
                at = start + half * beat
                floor = root - (12 if root > 4 else 0)
                for step in (0.25, 0.5, 0.75):
                    low.add(saw(pitch(floor, 2), beat * 0.24, 1400, 5, (1.0,)), at + step * beat, 0.75)
                if turn == 1:
                    for part in (0, 4, 7):
                        stab = saw(pitch(floor + part, 4), 0.2, 4500, 9)
                        low.add(stab, at + 0.5 * beat, 0.14)
    for count in range(64):
        at = count * beat
        # A breath before each "Pop!", which then hits with everything.
        is_breath = count % 32 in (11, 27)
        if not is_breath:
            drums.add(kick(0.3, 50, 200), at, 1.0)
        if count % 2 == 1:
            drums.add(clap(), at, 0.42)
        hats.add(noise(0.12, 26, 7000, 15000), at + beat / 2, 0.26)
        for quarter in (0.25, 0.75):
            hats.add(noise(0.04, 80, 8000, 15000), at + quarter * beat, 0.1)
        if is_breath:
            for hit in range(4):
                drums.add(clap(), at + hit * beat / 4, 0.16 + hit * 0.07)
        if count % 32 in (12, 28):
            hats.add(noise(0.9, 5, 3000, 12000), at, 0.3)
    # Everything ducks under the kick, for the pump.
    phase = (np.arange(len(lead.sound)) / RATE % beat) / beat
    duck = 0.35 + 0.65 * np.clip(phase / 0.45, 0, 1)
    lead.echo(beat * 0.75, 0.26, 3).room(0.1, 0.8)
    pumped = lead.sound * (0.4 + 0.6 * duck) * 1.7 + low.sound * duck * 0.55
    return pumped + drums.sound * 0.62 + hats.sound * 2.0, 0.24


def master(sound, loudness):
    """Brings a song to an even loudness, and rounds off what would clip."""
    spectrum = np.fft.rfft(sound)
    hertz = np.fft.rfftfreq(len(sound), 1 / RATE)
    spectrum[hertz < 28] = 0
    sound = np.fft.irfft(spectrum, len(sound))
    # Louder songs lose their peaks, so the gain is found by trying.
    gain = loudness / np.sqrt(np.mean(sound**2))
    for _pass in range(8):
        level = np.sqrt(np.mean(np.tanh(sound * gain) ** 2))
        gain *= loudness / level
    return np.tanh(sound * gain) * 0.97


def main():
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for name, make in (("classic", classic), ("trap", trap), ("techno", techno)):
        sound = master(*make())
        with wave.open(str(folder / f"truck-{name}.wav"), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes((sound * 32767).astype("<i2").tobytes())
        level = np.sqrt(np.mean(sound**2))
        jump = abs(sound[0] - sound[-1])
        print(f"{name}: {len(sound) / RATE:.4f} s, level {level:.3f}, seam {jump:.4f}")


if __name__ == "__main__":
    main()

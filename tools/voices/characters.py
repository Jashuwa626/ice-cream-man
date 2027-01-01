"""What turns a person's recording into each boss. Every number to tune by ear is here.

`Pitch` is where the character talks, in hertz. A voice moves toward it from wherever the
actor's own voice is, `Reach` semitones at most: further than that stops sounding human.
"""

import numpy as np

import dsp

# Early echoes: milliseconds after the voice, and how loud.
HALL = [(23, 0.5), (37, 0.4), (53, 0.32), (71, 0.25)]
HOLD = [(9, 0.7), (15, 0.6), (24, 0.45), (33, 0.35)]
PARLOR = [(7, 0.6), (12, 0.5), (19, 0.35)]
TREES = [(41, 0.35), (67, 0.3), (103, 0.22)]
CAVE = [(17, 0.7), (29, 0.6), (47, 0.5), (73, 0.4), (110, 0.3)]
SPACE = [(60, 0.2), (95, 0.18)]

SHAPES = {
    "queen": {"Pitch": 196, "Reach": 3, "Size": -0.6, "Liveliness": 1.12, "Gravel": 0},
    "captain": {"Pitch": 112, "Reach": 4, "Size": -1.3, "Liveliness": 1.2, "Gravel": 0.22},
    "minti": {"Pitch": 104, "Reach": 5, "Size": -1.0, "Liveliness": 1.15, "Gravel": 0.34},
    "lavendra": {"Pitch": 214, "Reach": 3, "Size": 0.4, "Liveliness": 0.92, "Gravel": 0},
    "volcano": {"Pitch": 82, "Reach": 7, "Size": -1.9, "Liveliness": 1.1, "Gravel": 0.16},
    "starberry": {"Pitch": 158, "Reach": 3, "Size": 0.6, "Liveliness": 1.1, "Gravel": 0},
}


def queen(voice, pitch):
    """A silky double, and a big marble throne room."""
    voice = dsp.equalize(
        voice, ("low", 220, 2.5, 1.5), ("bell", 380, -1.5, 1), ("bell", 3200, 1.5, 1.2),
        ("high", 9000, 4, 1.5),
    )
    double = np.array([dsp.wobble(voice, 19, 1.8, 0.6), dsp.wobble(voice, 26, 2.2, 0.47, 2)])
    room = dsp.build_room(2.2, 6500, HALL)
    return dsp.layer(voice, double * 0.2, dsp.duck(dsp.reverb(voice, room, 0.03), voice) * 0.17)


def captain(voice, pitch):
    """Chest and gravel, in the hold of a wooden ship."""
    voice = dsp.saturate(voice, 7) * 0.45 + voice * 0.6
    voice = dsp.equalize(
        voice, ("low", 200, 3.5, 1.5), ("bell", 750, 1.5, 1), ("bell", 2600, 2.5, 1.2),
    )
    wide = np.array([dsp.wobble(voice, 13, 1.2, 0.5), dsp.wobble(voice, 17, 1.2, 0.62, 2)])
    room = dsp.build_room(0.7, 3400, HOLD, width=0.7)
    slap = dsp.delay(voice, 105, 0.5, 1, 2800)
    return dsp.layer(
        voice, wide * 0.14, dsp.duck(dsp.reverb(voice, room, 0.004), voice) * 0.2, dsp.duck(slap, voice) * 0.22
    )


def minti(voice, pitch):
    """A stuffed nose and a dry throat, in a small parlor with cold air in it."""
    voice = dsp.saturate(voice, 5) * 0.35 + voice * 0.7
    voice = dsp.equalize(
        voice, ("low", 180, 3, 1.5), ("bell", 1050, 4, 0.8), ("bell", 2300, -2, 0.8),
        ("high", 7000, -2, 1.5),
    )
    frost = dsp.equalize(dsp.whisper(voice), ("lowcut", 3500, 0, 1))
    room = dsp.build_room(0.55, 4200, PARLOR, width=0.6)
    return dsp.layer(voice, frost * 0.22, dsp.duck(dsp.reverb(voice, room, 0.003), voice) * 0.16)


def lavendra(voice, pitch):
    """A whisper under every word, and echoes that come back from between the trees."""
    voice = dsp.equalize(
        voice, ("low", 180, -1.5, 1.5), ("bell", 420, -1.5, 1), ("high", 8000, 5, 1.8),
    )
    breath = dsp.whisper(voice)
    double = np.array([dsp.wobble(voice, 22, 3, 0.35), dsp.wobble(voice, 29, 3, 0.28, 2)])
    room = dsp.build_room(3.0, 7000, TREES)
    echoes = dsp.delay(voice, 330, 0.5, 3, 4200)
    return dsp.layer(
        voice,
        breath * 0.3,
        double * 0.2,
        dsp.duck(dsp.reverb(voice + breath * 0.5, room, 0.045), voice) * 0.2,
        dsp.duck(echoes, voice) * 0.2,
    )


def volcano(voice, pitch):
    """A rumble under the words, warm crunch, and rock on every side."""
    voice = dsp.saturate(voice, 9) * 0.5 + voice * 0.55
    voice = dsp.equalize(
        voice, ("low", 160, 4.5, 1.5), ("bell", 320, -2, 0.9), ("bell", 2100, 4, 1.4),
        ("high", 6000, 1.5, 1.5),
    )
    room = dsp.build_room(1.5, 2800, CAVE)
    return dsp.layer(
        voice,
        dsp.rumble(voice, pitch, 0) * 0.32,
        dsp.duck(dsp.reverb(voice, room, 0.012), voice) * 0.17,
        dsp.duck(dsp.delay(voice, 190, 0.45, 2, 2200), voice) * 0.16,
    )


def starberry(voice, pitch):
    """A slow shimmer, a sparkle an octave up, and echoes that drift off into space."""
    voice = dsp.equalize(
        voice, ("low", 170, 1, 1.5), ("bell", 3600, 2, 1.2), ("high", 9500, 4.5, 1.5),
    )
    shimmer = np.array([dsp.wobble(voice, 9, 2.4, 0.22), dsp.wobble(voice, 12, 2.4, 0.19, 2)])
    sparkle = dsp.equalize(dsp.shift(voice, pitch, 12), ("lowcut", 1800, 0, 1))
    room = dsp.build_room(2.8, 8000, SPACE)
    echoes = dsp.delay(voice, 410, 0.55, 4, 5000)
    return dsp.layer(
        voice,
        shimmer * 0.18,
        dsp.duck(dsp.reverb(voice * 0.6 + sparkle, room, 0.05), voice) * 0.1,
        dsp.duck(echoes, voice) * 0.08,
    )


PLACES = {
    "queen": queen,
    "captain": captain,
    "minti": minti,
    "lavendra": lavendra,
    "volcano": volcano,
    "starberry": starberry,
}


def perform(key, recording, own_pitch=None):
    """Turns one clean mono recording into a boss. Returns stereo.

    `own_pitch` is the actor's usual pitch over all their lines, so a shout stays higher
    than a mutter instead of both landing on the same note.
    """
    shape = SHAPES[key]
    voice = dsp.trim(dsp.clean(recording))
    voice = dsp.compress(dsp.deess(voice))
    voice = voice / (np.max(np.abs(voice)) + 1e-9) * 0.7
    pitch = dsp.get_pitch(voice)
    middle = own_pitch or dsp.get_median_pitch(pitch)
    wanted = 12 * np.log2(shape["Pitch"] / middle) if middle else 0
    semitones = float(np.clip(wanted, -shape["Reach"], shape["Reach"]))
    # A deep voice comes from a big throat already. Much bigger and the words blur.
    room_to_grow = np.clip((middle - 70) / 90, 0.35, 1) if shape["Size"] < 0 else 1
    size = shape["Size"] * room_to_grow + semitones * 0.12
    voice = dsp.shift(voice, pitch, semitones, size, shape["Liveliness"], shape["Gravel"])
    out = PLACES[key](voice, dsp.get_pitch(voice))
    return dsp.finish(cut_tail(out))


def cut_tail(sound):
    """Ends once the echo is too quiet to hear."""
    level = np.max(np.abs(sound), axis=0)
    loud = np.flatnonzero(level > np.max(level) * dsp.db(-46))
    end = min(sound.shape[1], (loud[-1] if len(loud) else 0) + int(0.05 * dsp.RATE))
    out = sound[:, :end].copy()
    fade = min(end, int(0.15 * dsp.RATE))
    out[:, end - fade :] *= np.linspace(1, 0, fade) ** 2
    return out

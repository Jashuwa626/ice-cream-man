"""Sound processing for the boss voices. Only numpy.

A sound is a float array at RATE, between -1 and 1. Mono is one row of samples and
stereo is two.
"""

import numpy as np

RATE = 48000
FRAME = 2048
HOP = 512


def db(value):
    return 10 ** (value / 20)


def stft(sound, frame=FRAME, hop=HOP):
    window = np.hanning(frame + 1)[:-1]
    padded = np.pad(sound, (frame, frame + hop))
    count = 1 + (len(padded) - frame) // hop
    index = np.arange(frame)[None, :] + hop * np.arange(count)[:, None]
    return np.fft.rfft(padded[index] * window, axis=1)


def istft(spectrum, length, frame=FRAME, hop=HOP):
    window = np.hanning(frame + 1)[:-1]
    frames = np.fft.irfft(spectrum, frame, axis=1) * window
    out = np.zeros(hop * len(frames) + frame)
    weight = np.zeros_like(out)
    for number, piece in enumerate(frames):
        start = number * hop
        out[start : start + frame] += piece
        weight[start : start + frame] += window**2
    return (out / np.maximum(weight, 1e-3))[frame : frame + length]


def convolve(sound, impulse):
    """As long as both together, so a tail never gets cut."""
    length = len(sound) + len(impulse) - 1
    size = 1 << (length - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(impulse, size), size)[:length]


# Tone


def equalize(sound, *bands):
    """Bands are (kind, hertz, decibels, octaves wide). Cuts take no decibels."""
    size = len(sound) + RATE // 5
    hertz = np.maximum(np.fft.rfftfreq(size, 1 / RATE), 1)
    gain = np.zeros_like(hertz)
    for kind, at, amount, wide in bands:
        octaves = np.log2(hertz / at)
        if kind == "bell":
            gain += amount * np.exp(-0.5 * (octaves / (wide / 2)) ** 2)
        elif kind == "low":
            gain += amount / (1 + np.exp(octaves * 4 / wide))
        elif kind == "high":
            gain += amount / (1 + np.exp(-octaves * 4 / wide))
        elif kind == "lowcut":
            gain -= 12 * np.log2(1 + (at / hertz) ** 2)
        elif kind == "highcut":
            gain -= 12 * np.log2(1 + (hertz / at) ** 2)
    return np.fft.irfft(np.fft.rfft(sound, size) * db(np.maximum(gain, -90)), size)[: len(sound)]


# Cleanup


def clean(sound):
    """Takes out rumble and the hiss or hum of the room it was recorded in."""
    sound = equalize(sound - np.mean(sound), ("lowcut", 70, 0, 1))
    spectrum = stft(sound)
    size = np.abs(spectrum)
    loudness = np.sqrt(np.mean(size**2, axis=1))
    heard = loudness > 1e-7
    if heard.sum() < 8:
        return sound
    # The quietest moments are the room by itself.
    quiet = size[heard][np.argsort(loudness[heard])[: max(4, heard.sum() // 10)]]
    room = np.mean(quiet, axis=0)
    # A quiet room needs no help, and a recording with no pauses has nothing to learn
    # from. Either way it would only dull the voice.
    share = np.sqrt(np.mean(room**2)) / np.percentile(loudness, 90)
    if not 0.004 < share < 0.18:
        return sound
    keep = np.clip(1 - 1.4 * room / np.maximum(size, 1e-9), 0.15, 1)
    # Smoothed over time and pitch, or what is left would chirp.
    for axis, width in ((0, 3), (1, 5)):
        kernel = np.ones(width) / width
        keep = np.apply_along_axis(lambda row: np.convolve(row, kernel, "same"), axis, keep)
    return istft(spectrum * keep, len(sound))


def trim(sound, before=0.07, after=0.15):
    """Cuts the silence off both ends, and fades what is left."""
    level = envelope(sound, 0.01, 0.05)
    loud = np.flatnonzero(level > max(np.max(level) * db(-38), 1e-5))
    if len(loud) == 0:
        return sound
    start = max(0, loud[0] - int(before * RATE))
    end = min(len(sound), loud[-1] + int(after * RATE))
    out = sound[start:end].copy()
    fade = min(len(out) // 4, int(0.012 * RATE))
    ramp = np.linspace(0, 1, fade)
    out[:fade] *= ramp
    out[-fade:] *= ramp[::-1]
    return out


# Loudness


def envelope(sound, attack, release):
    """How loud it is at every sample, worked out every 16 samples."""
    step = 16
    size = -(-len(sound) // step)
    peaks = np.max(np.abs(np.pad(sound, (0, size * step - len(sound)))).reshape(size, step), axis=1)
    rise = np.exp(-step / (attack * RATE))
    fall = np.exp(-step / (release * RATE))
    out = np.empty(size)
    level = 0.0
    for number, peak in enumerate(peaks):
        share = rise if peak > level else fall
        level = peak + (level - peak) * share
        out[number] = level
    return np.interp(np.arange(len(sound)), np.arange(size) * step + step / 2, out)


def compress(sound, threshold=-22, ratio=3.5, attack=0.006, release=0.12):
    """Evens out loud and quiet words. The threshold is under the loudest peak."""
    top = np.max(np.abs(sound)) + 1e-9
    level = 20 * np.log10(envelope(sound / top, attack, release) + 1e-6)
    return sound * db(-np.maximum(level - threshold, 0) * (1 - 1 / ratio))


def deess(sound, amount=6):
    """Softens sharp S sounds, which pitch and reverb both make worse."""
    sharp = equalize(sound, ("lowcut", 5200, 0, 1))
    share = envelope(sharp, 0.002, 0.04) / (envelope(sound, 0.002, 0.04) + 1e-5)
    return sound - sharp * (1 - db(-amount * np.clip((share - 0.35) / 0.3, 0, 1)))


def get_loudness(sound):
    """In LUFS, close to how loud ears find it, without the pauses."""
    rows = np.atleast_2d(sound)
    power = 0
    for row in rows:
        weighted = equalize(row, ("lowcut", 60, 0, 1), ("high", 1500, 4, 1))
        block = int(0.4 * RATE)
        padded = np.pad(weighted**2, (0, max(0, block - len(weighted))))
        sums = np.concatenate([[0], np.cumsum(padded)])
        starts = np.arange(0, len(padded) - block + 1, block // 4)
        power = power + (sums[starts + block] - sums[starts]) / block
    loud = power[power > 1e-7]
    if len(loud) == 0:
        return -70.0
    gate = np.mean(loud) * 0.1
    return float(-0.691 + 10 * np.log10(np.mean(loud[loud > gate])))


def finish(sound, loudness=-15, ceiling=-1.0):
    """Brings every line to the same loudness, and holds back peaks without a click."""
    sound = np.atleast_2d(sound)
    for _ in range(3):
        sound = sound * db(np.clip(loudness - get_loudness(sound), -30, 40))
        peak = np.max(np.abs(sound), axis=0)
        need = np.minimum(1, db(ceiling) / np.maximum(peak, 1e-9))
        # It starts to turn down before a peak arrives.
        reach = int(0.004 * RATE)
        held = np.min(np.lib.stride_tricks.sliding_window_view(
            np.pad(need, reach, mode="edge"), 2 * reach + 1), axis=1)
        smooth = np.hanning(2 * reach + 1)
        gain = np.convolve(np.pad(held, reach, mode="edge"), smooth / smooth.sum(), "valid")
        sound = sound * gain
    return np.clip(sound, -db(ceiling), db(ceiling))


# Pitch


def get_pitch(sound, low=60, high=420):
    """Returns the pitch in hertz every 5 ms, 0 where there is none, such as in an S."""
    step = RATE // 200
    size = int(RATE / low * 2.2)
    small = 4  # it listens at a quarter of the rate, which is plenty for this
    listened = equalize(sound, ("highcut", 1100, 0, 1))[::small]
    rate, frame, hop = RATE // small, size // small, step // small
    padded = np.pad(listened, (frame // 2, frame))
    count = len(sound) // step + 1
    index = np.arange(frame)[None, :] + hop * np.arange(count)[:, None]
    frames = padded[np.minimum(index, len(padded) - 1)]
    frames = frames - frames.mean(axis=1, keepdims=True)
    window = np.hanning(frame)
    fft = 1 << (2 * frame - 1).bit_length()
    match = np.fft.irfft(np.abs(np.fft.rfft(frames * window, fft, axis=1)) ** 2, fft, axis=1)
    own = np.fft.irfft(np.abs(np.fft.rfft(window, fft)) ** 2, fft)
    nearest, farthest = rate // high, rate // low
    lags = np.arange(nearest, farthest)
    score = match[:, nearest:farthest] / np.maximum(match[:, :1], 1e-12)
    score = score / (own[nearest:farthest] / own[0])
    # Short lags win ties, or a voice would read an octave too low.
    cost = 1 - score + 0.12 * np.log2(lags / nearest) / np.log2(farthest / nearest)

    # The smoothest path through all the good matches.
    keep = 12
    best = np.argsort(cost, axis=1)[:, :keep]
    costs = np.take_along_axis(cost, best, axis=1)
    places = np.log2(lags[best])
    total = costs[0].copy()
    came = np.zeros((count, keep), int)
    for number in range(1, count):
        jumps = total[None, :] + 1.2 * np.abs(places[number][:, None] - places[number - 1][None, :])
        came[number] = np.argmin(jumps, axis=1)
        total = costs[number] + np.min(jumps, axis=1)
    path = np.empty(count, int)
    path[-1] = np.argmin(total)
    for number in range(count - 1, 0, -1):
        path[number - 1] = came[number][path[number]]
    row = np.arange(count)
    chosen = best[row, path]
    middle = np.clip(chosen, 1, len(lags) - 2)
    left, top, right = (score[row, middle + side] for side in (-1, 0, 1))
    bend = left - 2 * top + right
    lag = lags[middle] + np.where(np.abs(bend) > 1e-9, 0.5 * (left - right) / bend, 0).clip(-1, 1)
    loud = np.sqrt(np.mean(frames**2, axis=1))
    voiced = (score[row, chosen] > 0.5) & (loud > np.percentile(loud, 95) * 0.05)
    # Specks of voice or silence shorter than 25 ms are mistakes.
    votes = np.convolve(voiced.astype(float), np.ones(5) / 5, "same")
    return np.where(votes > 0.5, rate / lag, 0)


def get_median_pitch(pitch):
    voiced = pitch[pitch > 0]
    return float(np.median(voiced)) if len(voiced) else 0.0


def shift(sound, pitch, semitones, size=0.0, liveliness=1.0, gravel=0.0, seed=1):
    """Moves the pitch and the size of the throat on their own, and keeps the timing.

    It cuts the voice into single beats of the vocal cords and lays them out again closer
    together or further apart (PSOLA). Size is in semitones too: under 0 is a bigger body.
    Liveliness stretches the ups and downs of the melody. Gravel roughens every beat.
    """
    rng = np.random.default_rng(seed)
    count = len(sound)
    voiced = pitch > 0
    middle = get_median_pitch(pitch)
    if middle == 0:
        return resample_grains(sound, size)
    melody = np.where(voiced, middle * (np.maximum(pitch, 1) / middle) ** liveliness, 0)
    target = melody * 2 ** (semitones / 12)

    def read(values, at):
        return values[min(len(values) - 1, int(at / RATE * 200))]

    # Marks go on the strongest point of every beat, or every 5 ms where there is none.
    marks, gaps = [], []
    at = 0
    fallback = RATE / 200
    while at < count:
        hertz = read(pitch, at)
        gap = RATE / hertz if hertz > 0 else fallback
        if hertz > 0:
            near = int(gap * (0.22 if marks and at - marks[-1] < gap * 1.6 else 0.5))
            start = max(0, int(at) - near)
            window = sound[start : int(at) + near + 1]
            if len(window):
                at = start + int(np.argmax(window))
        if marks and at <= marks[-1]:
            at = marks[-1] + max(1, int(gap * 0.8))
        marks.append(int(at))
        gaps.append(gap)
        at += gap
    marks, gaps = np.array(marks), np.array(gaps)

    ratio = 2 ** (size / 12)
    out = np.zeros(count + RATE)
    weight = np.zeros_like(out)
    spot = float(marks[0])
    beat = 0
    while spot < count:
        number = int(np.searchsorted(marks, spot))
        if number >= len(marks) or (
            number > 0 and spot - marks[number - 1] < marks[number] - spot
        ):
            number -= 1
        hertz = read(target, spot)
        gap = RATE / hertz if hertz > 0 else fallback
        # The piece is two beats of what was recorded, played at the new throat size.
        half = int(max(gaps[number], 2) / ratio)
        offsets = np.arange(-half, half + 1)
        source = marks[number] + offsets * ratio
        piece = np.interp(source, np.arange(count), sound, left=0, right=0)
        window = 0.5 + 0.5 * np.cos(np.pi * offsets / (half + 1))
        level = 1.0
        jump = 0.0
        if hertz > 0 and gravel > 0:
            # Every second beat is weaker and a little late, as in a rough throat.
            level = 1 - gravel * (0.45 * (beat % 2) + 0.25 * rng.random())
            jump = gravel * gap * (0.05 * (beat % 2) + 0.06 * (rng.random() - 0.5))
        start = int(round(spot + jump)) - half
        first = max(0, -start)
        place = slice(start + first, start + len(offsets))
        out[place] += (piece * window * level)[first:]
        weight[place] += window[first:]
        spot += gap
        beat += 1
    # Beats far apart leave gaps on purpose. Only overlaps are evened out.
    return (out / np.maximum(weight, 1))[:count]


def resample_grains(sound, size):
    """The throat size alone, for a whisper with no pitch at all."""
    if size == 0:
        return sound
    return warp(sound, size)


def warp(sound, semitones):
    """Moves every frequency of the voice's shape up or down, and its pitch stays."""
    spectrum = stft(sound)
    size = np.abs(spectrum)
    shape = get_shape(size)
    bins = np.arange(size.shape[1])
    ratio = 2 ** (semitones / 12)
    moved = np.array([np.interp(bins / ratio, bins, row) for row in shape])
    return istft(spectrum * np.clip(moved / np.maximum(shape, 1e-9), 0.05, 20), len(sound))


def get_shape(size, detail=40):
    """The outline of a voice over its frequencies, without its pitch."""
    logs = np.log(np.maximum(size, 1e-9))
    cepstrum = np.fft.irfft(logs, axis=1)
    cepstrum[:, detail:-detail + 1] = 0
    return np.exp(np.fft.rfft(cepstrum, axis=1).real)


# Layers


def whisper(sound, seed=3):
    """The same words from breath alone."""
    spectrum = stft(sound)
    shape = get_shape(np.abs(spectrum), 60)
    noise = np.exp(2j * np.pi * np.random.default_rng(seed).random(spectrum.shape))
    return equalize(istft(shape * noise, len(sound)), ("lowcut", 500, 0, 1))


def saturate(sound, drive):
    """Warm crunch. The drive is in decibels."""
    top = np.max(np.abs(sound)) + 1e-9
    pushed = np.tanh(sound / top * db(drive) + 0.12) - np.tanh(0.12)
    return equalize(pushed / np.max(np.abs(pushed)) * top, ("lowcut", 45, 0, 1))


def rumble(sound, pitch, semitones):
    """A soft tone an octave under the voice, that only sounds while it does."""
    step = np.arange(len(pitch)) * RATE / 200
    voiced = pitch > 0
    if not voiced.any():
        return np.zeros_like(sound)
    held = np.interp(step, step[voiced], pitch[voiced]) * 2 ** (semitones / 12) / 2
    hertz = np.interp(np.arange(len(sound)), step, held)
    turn = 2 * np.pi * np.cumsum(hertz) / RATE
    on = np.interp(np.arange(len(sound)), step, np.convolve(voiced, np.ones(7) / 7, "same"))
    return np.sin(turn) * envelope(sound, 0.015, 0.09) * on


def wobble(sound, delay, depth, speed, start=0.0):
    """A copy that is late by a changing few milliseconds."""
    now = np.arange(len(sound))
    late = (delay + depth * np.sin(2 * np.pi * speed * now / RATE + start)) / 1000 * RATE
    return np.interp(now - late, now, sound, left=0, right=0)


# Rooms


def build_room(seconds, darkness, early, seed=5, width=1.0):
    """The echo of a place, for the left and the right ear.

    Darkness is where its highs are gone, in hertz. Early is its first few echoes off the
    walls, as (milliseconds, how loud).
    """
    rng = np.random.default_rng(seed)
    count = int(seconds * 1.15 * RATE)
    time = np.arange(count) / RATE
    ears = []
    shared = rng.normal(size=count)
    for ear in range(2):
        noise = shared * (1 - width) + rng.normal(size=count) * width
        tail = np.zeros(count)
        # Highs die first, as they do in the air and on the walls.
        for low, high, life in ((90, 500, 1.0), (500, 2200, 0.85), (2200, 6500, 0.5)):
            band = equalize(
                noise, ("lowcut", low, 0, 1), ("highcut", min(high, darkness), 0, 1)
            )
            tail += band * 10 ** (-3 * time / (seconds * life))
        tail *= np.clip(time / 0.02, 0, 1)
        tail /= np.sqrt(np.sum(tail**2)) + 1e-9
        for number, (milliseconds, level) in enumerate(early):
            spot = int((milliseconds + (ear * 1.7 if number % 2 else -ear * 1.3)) / 1000 * RATE)
            tail[max(1, spot)] += level
        ears.append(tail)
    return np.array(ears)


def reverb(sound, room, before=0.02):
    """Only the echo. The gap before it keeps the words clear."""
    gap = np.zeros(int(before * RATE))
    return np.array([np.concatenate([gap, convolve(sound, ear)]) for ear in room])


def duck(echo, voice, amount=0.55):
    """Holds an echo back while the words are said, and lets it bloom after them."""
    level = envelope(voice, 0.01, 0.18)
    level = np.clip(level / (np.percentile(level, 90) + 1e-9), 0, 1)
    echo = np.atleast_2d(echo)
    held = np.pad(level, (0, max(0, echo.shape[1] - len(level))))[: echo.shape[1]]
    return echo * (1 - amount * held)


def delay(sound, milliseconds, keep, repeats, darkness=3500):
    """Echoes that bounce from one ear to the other. Only the echoes."""
    step = int(milliseconds / 1000 * RATE)
    out = np.zeros((2, len(sound) + step * repeats))
    echo = sound
    for number in range(1, repeats + 1):
        echo = equalize(echo, ("highcut", darkness, 0, 1), ("lowcut", 220, 0, 1)) * keep
        ear = number % 2
        start = step * number
        out[ear, start : start + len(echo)] += echo
        out[1 - ear, start : start + len(echo)] += echo * 0.35
    return out


def layer(*sounds):
    """Adds sounds of any length together. Mono goes to both ears."""
    stereo = [np.atleast_2d(sound) for sound in sounds]
    out = np.zeros((2, max(sound.shape[1] for sound in stereo)))
    for sound in stereo:
        out[:, : sound.shape[1]] += sound
    return out

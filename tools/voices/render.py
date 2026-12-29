"""Turns a folder of raw recordings into finished boss lines.

    python tools/voices/render.py <queen|captain|minti|lavendra|volcano|starberry> <in> <out>

Writes one 48 kHz stereo WAV for each recording, under the same name. WAV files are read
as they are. Anything else, such as a phone's M4A or an MP3, goes through Blender, which
can open them all: set BLENDER to its path if it is not on PATH.
"""

import os
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

import characters
import dsp

SOUNDS = {".wav", ".mp3", ".m4a", ".aac", ".ogg", ".opus", ".flac", ".webm", ".mp4"}
CONVERT = (
    "import aud, sys; source, out = sys.argv[-2:]; "
    "aud.Sound(source).resample(48000, 3).write("
    "out, 48000, 1, aud.FORMAT_S16, aud.CONTAINER_WAV, aud.CODEC_PCM)"
)


def parse_wav(data):
    if data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        raise ValueError("not a WAV file")
    at = 12
    layout = None
    while at + 8 <= len(data):
        name, size = data[at : at + 4], struct.unpack_from("<I", data, at + 4)[0]
        body = data[at + 8 : at + 8 + size]
        if name == b"fmt ":
            kind, channels, rate, _, _, bits = struct.unpack_from("<HHIIHH", body)
            if kind == 0xFFFE:
                kind = struct.unpack_from("<H", body, 24)[0]
            layout = kind, channels, rate, bits
        elif name == b"data" and layout:
            return decode(body, *layout)
        at += 8 + size + size % 2
    raise ValueError("no sound in it")


def decode(body, kind, channels, rate, bits):
    if kind == 3:
        values = np.frombuffer(body[: len(body) // (bits // 8) * (bits // 8)], f"<f{bits // 8}")
    elif kind == 1 and bits == 16:
        values = np.frombuffer(body[: len(body) // 2 * 2], "<i2") / 32768
    elif kind == 1 and bits == 24:
        triples = np.frombuffer(body[: len(body) // 3 * 3], np.uint8).reshape(-1, 3)
        padded = np.pad(triples, ((0, 0), (1, 0))).copy()
        values = padded.view("<i4")[:, 0] / 2**31
    elif kind == 1 and bits == 32:
        values = np.frombuffer(body[: len(body) // 4 * 4], "<i4") / 2**31
    else:
        raise ValueError(f"WAV kind {kind} with {bits} bits")
    whole = values[: len(values) // channels * channels].reshape(-1, channels)
    # Phones often put the voice in one ear only, so the louder one counts.
    levels = np.sqrt(np.mean(whole**2, axis=0))
    mono = whole[:, levels > 0.5 * levels.max()].mean(axis=1) if levels.max() else whole[:, 0]
    if rate == dsp.RATE:
        return mono.astype(float)
    # Resampled through its frequencies, which adds none that were not there.
    count = round(len(mono) * dsp.RATE / rate)
    spectrum = np.fft.rfft(np.pad(mono, (0, rate // 10)))
    size = round((len(mono) + rate // 10) * dsp.RATE / rate)
    fitted = np.zeros(size // 2 + 1, complex)
    shared = min(len(fitted), len(spectrum))
    fitted[:shared] = spectrum[:shared]
    return (np.fft.irfft(fitted, size) * size / (len(mono) + rate // 10))[:count]


def read(path):
    if path.suffix.lower() == ".wav":
        return parse_wav(path.read_bytes())
    with tempfile.TemporaryDirectory() as folder:
        out = Path(folder) / "voice.wav"
        subprocess.run(
            [os.environ.get("BLENDER", "blender"), "-b", "--factory-startup",
             "--python-expr", CONVERT, "--", str(path.resolve()), str(out)],
            check=True, capture_output=True,
        )
        return parse_wav(out.read_bytes())


def write(path, sound):
    # A little noise under the last bit, which hides the steps between levels.
    noise = np.random.default_rng(0).triangular(-1, 0, 1, sound.shape) / 32768
    frames = np.clip(np.round((sound + noise) * 32767), -32768, 32767).astype("<i2").T.tobytes()
    head = struct.pack(
        "<4sI4s4sIHHIIHH4sI", b"RIFF", 36 + len(frames), b"WAVE", b"fmt ", 16, 1, 2,
        dsp.RATE, dsp.RATE * 4, 4, 16, b"data", len(frames),
    )
    path.write_bytes(head + frames)


def main(key, source, target):
    if key not in characters.SHAPES:
        sys.exit(f"No boss called {key}. There are: {', '.join(characters.SHAPES)}")
    files = sorted(p for p in Path(source).iterdir() if p.suffix.lower() in SOUNDS)
    if not files:
        sys.exit(f"No recordings in {source}")
    Path(target).mkdir(parents=True, exist_ok=True)
    recordings = {}
    for path in files:
        try:
            recordings[path] = read(path)
        except (ValueError, struct.error, subprocess.CalledProcessError) as problem:
            print(f"SKIPPED {path.name}: {problem}")
    usual = [dsp.get_median_pitch(dsp.get_pitch(sound)) for sound in recordings.values()]
    usual = [hertz for hertz in usual if hertz]
    own_pitch = float(np.median(usual)) if usual else None
    print(f"{key}: the actor talks around {own_pitch or 0:.0f} Hz")
    for path, sound in recordings.items():
        top = np.max(np.abs(sound))
        if top < 0.01 or len(sound) < dsp.RATE // 5:
            print(f"SKIPPED {path.name}: too quiet or too short")
            continue
        if np.mean(np.abs(sound) > 0.985 * max(top, 0.98)) > 0.001:
            print(f"WARNING {path.name}: recorded too loud, it is distorted. Ask for another take")
        out = characters.perform(key, sound, own_pitch)
        write(Path(target) / f"{path.stem}.wav", out)
        print(f"{path.name}: {len(sound) / dsp.RATE:.1f} s in, {out.shape[1] / dsp.RATE:.1f} s out")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])

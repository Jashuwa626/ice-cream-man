"""Joins a boss's finished lines into the one file the game plays them from.

    python tools/voices/pack.py <boss> <folder from render.py> <file to write.wav>
    python tools/voices/pack.py <boss> <folder from render.py> <file to write.wav> <asset id>

The first makes the WAV to upload. Once it is on Roblox, the second writes its id and where
each line is to recordings.json and the game's BossVoiceCatalog.
"""

import json
import sys
from pathlib import Path

import numpy as np

import dsp
import make_docs
import render
from lines import get_lines

GAP = 0.25  # seconds between lines, so that the end of one never leaks into the next


def read_stereo(path):
    """A file as render.py writes them: 48 kHz, 16 bits, both ears."""
    return np.frombuffer(path.read_bytes()[44:], "<i2").reshape(-1, 2).T / 32768


def pack(key, folder):
    known = [name for name, *_ in get_lines(key)]
    found = {path.stem: path for path in Path(folder).glob("*.wav")}
    strange = sorted(set(found) - set(known))
    if strange:
        sys.exit(f"Not lines of {key}: {', '.join(strange)}")
    if not found:
        sys.exit(f"No finished lines in {folder}")
    gap = np.zeros((2, int(GAP * dsp.RATE)))
    pieces, regions, at = [gap], {}, gap.shape[1]
    for name in known:
        if name in found:
            sound = read_stereo(found[name])
            end = at + sound.shape[1]
            regions[name] = [round(at / dsp.RATE, 3), round(end / dsp.RATE, 3)]
            pieces += [sound, gap]
            at = end + gap.shape[1]
    missing = [name for name in known if name not in found]
    return np.concatenate(pieces, axis=1), regions, missing


def main(key, folder, target, asset_id=None):
    if key not in make_docs.BOSSES:
        sys.exit(f"No boss called {key}. There are: {', '.join(make_docs.BOSSES)}")
    if asset_id and not asset_id.isdigit():
        sys.exit("The asset id is only digits")
    sound, regions, missing = pack(key, folder)
    render.write(Path(target), sound)
    print(f"{len(regions)} lines, {sound.shape[1] / dsp.RATE:.0f} s")
    if missing:
        print(f"Still in beeps: {', '.join(missing)}")
    if asset_id:
        recordings = json.loads(make_docs.RECORDINGS.read_text(encoding="utf-8"))
        recordings[key] = {"id": f"rbxassetid://{asset_id}", "lines": regions}
        make_docs.write(make_docs.RECORDINGS, json.dumps(recordings, indent=2) + "\n")
        make_docs.write(make_docs.CATALOG, make_docs.make_catalog())
        print("Wrote the catalog. Run stylua next")


if __name__ == "__main__":
    if len(sys.argv) not in (4, 5):
        sys.exit(__doc__)
    main(*sys.argv[1:])

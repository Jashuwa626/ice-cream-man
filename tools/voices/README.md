# Boss voices

`lines.py` holds everything the bosses say. `make_docs.py` turns it into the recording guide and the
game's `BossVoiceCatalog`.

Until somebody has recorded a boss, it talks in beeps (`Utilities/TalkBeeps`). `beeps` in
`lines.py` says how each one sounds.

`render.py` turns raw recordings into finished lines:

```
python tools/voices/render.py captain <folder of recordings> <folder for the results>
```

It needs Python with numpy. Phone formats (M4A, MP3) also need Blender, with its path in `BLENDER`.
Put one actor's lines for one boss in a folder: the tool finds the voice's usual pitch from all of
them, then moves it toward the character.

1. Takes out rumble and room noise, cuts the silence, softens sharp S sounds, evens out the volume.
2. Moves the pitch and the size of the throat separately, and keeps the timing.
3. Adds the character's tone, layers and room. Echoes step back while the words are said.
4. Brings every line to the same loudness.

Every number to tune by ear is in `characters.py`.

`pack.py` joins the finished lines of a boss into one file to upload, then writes where each line
is to `recordings.json` and `BossVoiceCatalog`. Any line that is missing stays in
beeps, except the oof, which stays silent.

```
python tools/voices/pack.py captain <folder of results> captain.wav
python tools/voices/pack.py captain <folder of results> captain.wav <asset id>
```

The uploaded file must belong to the group that owns the game, or it stays silent there.

Keep raw recordings out of Git. A person's voice goes to Roblox only after they agree to it.

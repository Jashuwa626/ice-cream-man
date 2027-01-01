"""Writes what comes from lines.py: the recording guide, a GitHub issue for each boss,
and the game's voice catalog.

    python tools/voices/make_docs.py <folder for the issues> <address of the boss pictures>
"""

import json
import pathlib
import sys

from lines import BOSSES, get_lines

ROOT = pathlib.Path(__file__).resolve().parents[2]
CATALOG = (
    ROOT / "places/main/src/ServerScriptService/Modules/Systems/Gameplay/BossSystem"
    "/Implementation/BossVoiceCatalog.luau"
)

# What has been recorded and uploaded, by boss. pack.py fills it in.
RECORDINGS = pathlib.Path(__file__).with_name("recordings.json")

GAME = (
    "**Ice Cream Man** is a Roblox party game. Players run up a hill while a killer ice cream "
    "truck tries to flatten them. Whoever makes it to the castle at the top has to steal the "
    "Golden Scoop from the boss who guards it. Every map has its own boss, and this one is yours."
)

HOW_TO = """- **One file per line, named by its code**, like `{key}-opening.wav`. WAV is best, MP3 is fine.
- **Quiet room**, no music, fan or TV, about a hand's width from the mic. A phone is okay.
- Leave **half a second of silence** before and after.
- Do **2 or 3 takes** of each line in the same file. The best one gets used.
- **Use your own natural pitch.** Don't put on a deep, high or echoey voice and don't add effects. All of that is added afterward, and it needs a clean recording.
- **Overact.** Effects flatten a voice, so go bigger than feels normal.
- Feel free to change a word or add a line of your own if it is funnier. Keep it kid-friendly."""

CLAIM = """1. **Comment "I got this one"** so nobody records the same boss twice. You'll be assigned here.
2. Record the lines. **Short on time? Do the ⭐ lines first.** They play in every fight.
3. **Drop the files in a comment here.** Zip them if there are a lot (up to 25 MB for each file).
4. Your voice gets turned into {short}, and a sample gets posted here so you can say what you think."""

PRIVACY = (
    "This page is public, so anybody can hear what you attach. If you'd rather keep your raw "
    "recording private, send it straight to the person who invited you. By sending a recording you "
    "agree that it can be edited and used in the game and its trailers. **Under 18? Ask a parent or "
    "guardian first.**"
)


def make_table(key, wants_first):
    rows = ["| File name | Line | When it plays |", "|---|---|---|"]
    for name, text, when, is_first in get_lines(key):
        if is_first == wants_first:
            rows.append(f"| `{name}` | {text} | {when[0].upper() + when[1:]} |")
    return "\n".join(rows)


def make_about(key):
    boss = BOSSES[key]
    return f"""**Say it:** {boss['say']}
**Flavor:** {boss['flavor']}
**Lives in:** {boss['place']}
**Always has:** {boss['prop']}
**Personality:** {', '.join(boss['traits'])}
**Famous line:** "{boss['signature']}\"""".replace("\n", "  \n")


def make_issue(key, pictures):
    boss = BOSSES[key]
    short = boss.get("short", boss["name"])
    return f"""<p>
<img src="{pictures}/{key}.png" alt="{boss['name']} on the throne" height="380">
<img src="{pictures}/{key}-sheet.png" alt="{boss['name']} from the front, side and back, with four expressions" height="380">
</p>

{GAME}

## Who is {short}?

{make_about(key)}

{boss['background']}

## How to play it

{boss['acting']}

**Stay away from:** {boss['avoid']}

**What will be done to your voice:** {boss['effects']}

## How this works

{CLAIM.format(short=short)}

## Recording tips

{HOW_TO.format(key=key)}

## ⭐ Record these first

{make_table(key, True)}

## Then these

{make_table(key, False)}

---

{PRIVACY}
"""


def make_guide():
    parts = [
        "# Boss voice lines to record",
        "Made by `tools/voices/make_docs.py` from `tools/voices/lines.py`. Each boss also has a GitHub issue that people can claim.",
        "## Recording tips",
        HOW_TO.format(key="queen"),
    ]
    for key, boss in BOSSES.items():
        parts += [
            f"## {boss['name']}",
            make_about(key),
            boss["background"],
            f"**How to play it:** {boss['acting']}",
            f"**Stay away from:** {boss['avoid']}",
            f"**What gets done to the voice:** {boss['effects']}",
            "### ⭐ First",
            make_table(key, True),
            "### Then",
            make_table(key, False),
        ]
    return "\n\n".join(parts) + "\n"


def quote(text):
    return json.dumps(text, ensure_ascii=False)


def make_list(texts):
    return "{ " + ", ".join(quote(text) for text in texts) + " }"


def make_recording(key, recording):
    words = {name: text for name, text, _, _ in get_lines(key)}
    oof_name = f"{key}-oof"
    regions = [
        f"[{quote(words[name])}] = NumberRange.new({start}, {end}),"
        for name, (start, end) in recording["lines"].items()
        if name != oof_name
    ]
    # The one recording that is a sound instead of words.
    oof = recording["lines"].get(oof_name)
    sounds = [f"Oof = NumberRange.new({oof[0]}, {oof[1]}),"] if oof else []
    return ["Recording = {", f"Id = {quote(recording['id'])},", "Lines = {", *regions, "},", *sounds, "},"]


def make_catalog():
    recordings = json.loads(RECORDINGS.read_text(encoding="utf-8"))
    out = [
        "--!strict",
        "",
        "-- Made by tools/voices/make_docs.py. Change the lines in tools/voices/lines.py.",
        "",
        'const BossTypes = require("../SystemPackage/BossTypes")',
        "",
        "-- One voice for each map's boss, by map id.",
        "local VOICES: { [string]: BossTypes.Voice? } = {",
    ]
    for key, boss in BOSSES.items():
        beeps = boss["beeps"]
        out += [
            f"{boss['map']} = {{",
            f"Speaker = {{ Tone = {quote(beeps['Tone'])}, Pitch = {beeps['Pitch']}, Range = {beeps['Range']}, Speed = {beeps['Speed']} }},",
            *(make_recording(key, recordings[key]) if key in recordings else []),
            f"Laugh = {quote(boss['laugh'][0])},",
            f"Yell = {quote(boss['yell'][0])},",
            f"Opening = {quote(boss['opening'])},",
            f"Taunts = {make_list([boss['signature'], *boss['taunts']])},",
            "Attacks = {",
            *[f"{kind} = {make_list(texts)}," for kind, (_, texts) in boss["attacks"].items()],
            "},",
            f"Hurts = {make_list(boss['hurts'])},",
            f"Defeat = {quote(boss['defeat'])},",
            f"Downs = {make_list(boss['downs'])},",
            f"Win = {quote(boss['win'])},",
            "},",
        ]
    out += [
        "}",
        "",
        "local Module = {}",
        "",
        "--[[",
        "\tReturns what the boss of a map says. Maps without their own share one.",
        "]]",
        "function Module.get(mapId: unknown): BossTypes.Voice",
        '\tlocal voice = if typeof(mapId) == "string" then VOICES[mapId] else nil',
        "\treturn voice or VOICES.SundaeSummit :: BossTypes.Voice",
        "end",
        "",
        "return Module",
    ]
    return "\n".join(out) + "\n"


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as file:
        file.write(text)


if __name__ == "__main__":
    folder, pictures = pathlib.Path(sys.argv[1]), sys.argv[2]
    folder.mkdir(parents=True, exist_ok=True)
    for key in BOSSES:
        write(folder / f"{key}.md", make_issue(key, pictures))
    write(ROOT / "docs/boss-voice-lines.md", make_guide())
    write(CATALOG, make_catalog())
    print({key: len(get_lines(key)) for key in BOSSES}, "run stylua next")

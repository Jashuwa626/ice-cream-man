"""Who the six bosses are and everything they say.

`make_docs.py` turns this into the recording guide, the GitHub issues, and the game's
voice catalog, so a line only ever changes here.
"""

BOSSES = {
    "queen": {
        "name": "Queen Neapolitia",
        "say": "nee-uh-po-LISH-uh",
        "flavor": "Neapolitan (strawberry, vanilla, chocolate)",
        "map": "SundaeSummit",
        "place": "Sundae Summit, a mountain made of ice cream",
        "prop": "her royal book",
        "background": (
            "Queen Neapolitia rules all of Sundae Summit. Long ago the strawberry, vanilla and "
            "chocolate kingdoms were at war, and she ended it by wearing all three flavors at "
            "once. Since that day she believes the world only works when everything is in "
            "perfect balance, and that she is the one who decides what balance is. The Golden "
            "Scoop is the crown jewel of her castle. She wrote the rules of her kingdom in a "
            "royal book, and she reads it on her throne while people try to rob her, because "
            "robbers bore her."
        ),
        "traits": ["Elegant", "Bossy", "Amused", "Never rattled, until she is"],
        "acting": (
            "Smooth, rich and unhurried, like every word is a gift. Smile while you talk down "
            "to people. Draw out words like *darling*. When she is hurt the polish cracks for a "
            "second and she sounds truly offended, then she collects herself."
        ),
        "avoid": "Screeching or a cartoon witch. She never needs to raise her voice.",
        "effects": "A touch warmer and fuller, a silky shine on top, a soft double behind her, and a big marble throne room.",
        "attacks": {
            "Stripes": ("She snaps, and strawberry, vanilla and chocolate stripes burn across the floor", [
                "Strawberry. Vanilla. Chocolate. Choose wisely, darling.",
                "Stay in your lane!",
            ]),
            "Beam": ("A glare that fires a rose-gold beam", [
                "Look at me when I am melting you.",
                "One royal glare should do it.",
            ]),
            "Cones": ("Giant golden spoons fall from above", [
                "Silver spoon? How common. GOLD.",
                "Dessert is served. From very high up.",
            ]),
        },
        "signature": "All flavors bow to balance!",
        "opening": "Guests? At this hour? How deliciously rude.",
        "laugh": ("Ah ha ha ha! Oh, darling.", "a slow royal laugh behind her hand"),
        "yell": ("My croooown!", "blasted into the sky, getting farther away"),
        "hurts": [
            "You touched the hair. Nobody touches the hair.",
            "Enough! Playtime is OVER!",
            "I am not melting. I am... glistening!",
        ],
        "defeat": "Very well. You may have ONE scoop.",
        "taunts": [
            "Three flavors. One queen. Zero mercy.",
            "Shh. I am at the good part of my book.",
            "Bow lower. I can still see your cones.",
            "I do not chase, darling. I am served.",
            "You are plain vanilla, and I mean that badly.",
            "The Golden Scoop matches my crown. It stays.",
        ],
        "downs": ["Next!", "Oh dear. Somebody sweep that up."],
        "win": "Balance is restored. You may applaud.",
        "beeps": {"Tone": "Reed", "Pitch": 250, "Range": 0.16, "Speed": 30},
    },
    "captain": {
        "name": "Captain Sherbetti",
        "say": "sher-BET-ee",
        "flavor": "Sherbet (orange, lime, raspberry)",
        "map": "SunnyPier",
        "place": "Sunny Pier, a beach town with a boardwalk",
        "prop": "sherbet scoops that he juggles",
        "background": (
            "Captain Sherbetti sailed the seven sherbet seas and robbed every ice cream ship on "
            "them, mostly so people would talk about it. When he heard about the Golden Scoop he "
            "parked his ship at Sunny Pier, took over the castle, and never left, because the "
            "crowd there is so good. He is a pirate second and a performer first. He juggles, "
            "bows, winks, and swears every fight is his farewell show."
        ),
        "traits": ["Loud", "Charming", "Show-off", "Always playing to a crowd"],
        "acting": (
            "Big and booming with a pirate growl. Roll your R's, laugh between words, and talk "
            "like there are a thousand people in the back row. Even when he is hurt he makes a "
            "show of it."
        ),
        "avoid": "Mean or scary. He is having the best day of his life.",
        "effects": "Deeper and wider with some gravel, and the wooden echo of a ship's hold with a short slap back.",
        "attacks": {
            "Cones": ("Gumballs drop like cannonballs", [
                "Fire the GUM-nons!",
                "Gumballs away!",
            ]),
            "Spray": ("Trick shots with scoops of sherbet", [
                "Watch this one, crew! No hands!",
                "Scoops for everybody!",
            ]),
            "Beam": ("He raises his cutlass and brings down a freezing beam", [
                "Feel the FREEZE, landlubbers!",
                "Chill out! That be an order!",
            ]),
        },
        "signature": "Scoop the seas, claim the cream!",
        "opening": "Ahoy, sprinkles! Prepare to be brain-frozen!",
        "laugh": ("Yar, har har har!", "a big belly laugh"),
        "yell": ("Man overbooooard!", "blasted into the sky, getting farther away"),
        "hurts": [
            "Me hat! That was vintage raspberry!",
            "Ye've cracked me hull! Now I be MAD!",
            "I be takin' on milk!",
        ],
        "defeat": "Tell the crew... I went down with the dip...",
        "taunts": [
            "I'll make ye walk the wafer!",
            "X marks the scoop!",
            "Seven seas? I be wantin' seven scoops!",
            "Yo ho ho and a bottle of fudge!",
            "Smile, crew! They came to see ME!",
            "Keep yer paws off me golden booty!",
        ],
        "downs": ["Man down! Take a bow!", "Swab that one off me deck!"],
        "win": "And THAT, me hearties, is how ye steal a show!",
        "beeps": {"Tone": "Sax", "Pitch": 125, "Range": 0.18, "Speed": 32},
    },
    "minti": {
        "name": "Minti Grumpino",
        "say": "MIN-tee grum-PEE-no",
        "flavor": "Mint chip",
        "map": "SanFrancisco",
        "place": "San Francisco, up on the steepest hill in town",
        "prop": "his newspaper, The Scoop",
        "background": (
            "Minti Grumpino opened the first ice cream parlor in San Francisco, back when a cone "
            "cost a nickel and people said thank you. He has one flavor, one suit and one chair, "
            "and he sees no reason to change any of them. He guards the Golden Scoop because he "
            "is sure nobody today would treat it right. All he wants is to finish his newspaper "
            "in peace, and you keep blowing things up in the middle of the sports page."
        ),
        "traits": ["Cranky", "Old-fashioned", "Tired", "Soft inside, and he will deny it"],
        "acting": (
            "Slow and grumbly, from the back of your throat. Start lines with a sigh, a *hmph* "
            "or a cough. He is annoyed, not evil, like a grandpa whose nap you ruined."
        ),
        "avoid": "Yelling every line. The mutters are what make the yells funny.",
        "effects": "Deeper and a little raspy with a chesty, nasal edge, in a cozy old parlor with a bit of cold air around him.",
        "attacks": {
            "Spray": ("He shakes his beard and mint icicles fly out", [
                "Now look! My beard is falling off!",
                "Icicles! And they're ALL yours!",
            ]),
            "Slam": ("He stomps the floor, then his foot hurts", [
                "Down in front! ...Ow. My foot.",
                "Quit stomping! That's MY job!",
            ]),
            "Cones": ("Giant chocolate chips drop from above", [
                "Take my chips and GO HOME!",
                "Heads up! Or don't. See if I care!",
            ]),
        },
        "signature": "Hmph... back in my day, people RESPECTED ice cream!",
        "opening": "WHO is making all that racket? I'm READING!",
        "laugh": ("Hmph! Hmph hmph hmph.", "a grumble that turns into a laugh by accident"),
        "yell": ("My neeeewspaper!", "blasted into the sky, getting farther away"),
        "hurts": [
            "Hey! That was my good chocolate chip!",
            "That's IT! You ripped the funny pages!",
            "I'm too old to melt!",
        ],
        "defeat": "Fine! I needed a nap anyway...",
        "taunts": [
            "In MY day, cones were uphill both ways!",
            "You kids are on my last scoop!",
            "I was MINT to be alone!",
            "Turn that music down!",
            "That Golden Scoop is older than you!",
            "No running in the castle!",
        ],
        "downs": ["Told you not to run.", "Hmph. One less noise."],
        "win": "Finally. Peace and quiet. Now, where was I?",
        "beeps": {"Tone": "Boink", "Pitch": 104, "Range": 0.1, "Speed": 28},
    },
    "lavendra": {
        "name": "Lavendra Crème",
        "say": "luh-VEN-druh KREM",
        "flavor": "Lavender honey",
        "map": "StorybookForest",
        "place": "Storybook Forest, deep in the old trees",
        "prop": "a lavender flower",
        "background": (
            "Lavendra Crème is the enchantress of Storybook Forest. The bees bring her honey, the "
            "flowers open when she walks by, and the trees hide her castle because she asked them "
            "nicely. People think sweet means weak, and she lets them, right up until the petals "
            "start to spin. She put the Golden Scoop to sleep under a lullaby a hundred years ago "
            "and does not want it woken."
        ),
        "traits": ["Calm", "Graceful", "Mysterious", "Kind, with a warning in it"],
        "acting": (
            "Soft, slow and close to the mic, almost like telling a bedtime story. Let the ends of "
            "lines float. When she gets angry she gets QUIETER, not louder."
        ),
        "avoid": "Sleepy or flat. There is always a little smile and a little danger in it.",
        "effects": "Airy and glowing, a whisper layered under her voice, and long dreamy echoes like a voice between trees.",
        "attacks": {
            "Spray": ("A fountain of lavender honey rains down", [
                "Have some honey. Have ALL of the honey.",
                "Sticky, isn't it?",
            ]),
            "Beam": ("A lavender cloud gathers overhead and fires a beam", [
                "Look up, little ones.",
                "Even clouds do as I ask.",
            ]),
            "Slam": ("Petals burst across the floor in a shockwave", [
                "Bloom.",
                "The forest is awake now.",
            ]),
        },
        "signature": "Sweetness is a form of power.",
        "opening": "Hush now. You have walked into my dream.",
        "laugh": ("Mm hm hm hm...", "a low, soft laugh with her mouth closed"),
        "yell": ("I will bloom agaaaain!", "blasted into the sky, getting farther away"),
        "hurts": [
            "Careful. That was a petal I liked.",
            "I have been gentle. That is over.",
            "My flowers... are wilting...",
        ],
        "defeat": "Sweet dreams, little thieves. You earned them.",
        "taunts": [
            "The bees told me you were coming.",
            "Bee careful where you step.",
            "Honey never spoils. You might.",
            "Breathe in. Doesn't it make you sleepy?",
            "You may leave. The trees may not let you.",
            "The Golden Scoop is sleeping. Do not wake it.",
        ],
        "downs": ["Rest now.", "Good night, little one."],
        "win": "And they all slept happily ever after.",
        "beeps": {"Tone": "Chime", "Pitch": 520, "Range": 0.12, "Speed": 26},
    },
    "volcano": {
        "name": "Volcano Fudge (Fudgemaru)",
        "short": "Volcano Fudge",
        "say": "FUJ-uh-mah-roo",
        "flavor": "Hot fudge",
        "map": "MountKaboom",
        "place": "Mount Kaboom, an erupting volcano",
        "prop": "a chocolate dumbbell",
        "background": (
            "Fudgemaru trained inside Mount Kaboom for twenty years, lifting boulders and drinking "
            "hot fudge for breakfast, until the volcano started calling HIM boss. Everybody else "
            "calls him Volcano Fudge. He guards the Golden Scoop because it is the only prize he "
            "has not won in a contest, and he would love a real challenger. He likes you a lot. He "
            "is still going to throw a mountain at you."
        ),
        "traits": ["Huge", "Joyful", "Proud", "Respects a good fight"],
        "acting": (
            "A giant, warm voice from the bottom of your belly. Short punchy lines, with grunts of "
            "effort, like you are lifting something heavy. He laughs all the time, even when he "
            "gets hit."
        ),
        "avoid": "Putting on an accent. His size and his joy are the character.",
        "effects": "The deepest and biggest one, with rumble under the words, warm crunch, and a rocky cave around him.",
        "attacks": {
            "Cones": ("He hurls heavy chocolate weights", [
                "Catch! It is only one ton!",
                "Heavy delivery!",
            ]),
            "Slam": ("Both fists pound the ground", [
                "FUDGE QUAKE!",
                "One more rep!",
            ]),
            "Spray": ("He shakes his head and hot fudge flies everywhere", [
                "Extra hot fudge, coming UP!",
                "Who ordered lava?",
            ]),
        },
        "signature": "Things are about to get MELTED!",
        "opening": "HA! Challengers! I was getting bored!",
        "laugh": ("HA! HA! HA! HA!", "from the belly, the biggest laugh you have"),
        "yell": ("What a THROOOOW!", "blasted into the sky, delighted, getting farther away"),
        "hurts": [
            "Ho! That one tickled!",
            "NOW I am warmed up!",
            "My muscles! They are going soft-serve!",
        ],
        "defeat": "Good fight, little scoops. Same time tomorrow?",
        "taunts": [
            "I eat rockets with whipped cream!",
            "Run faster! It is good for your legs!",
            "The volcano is my rice cooker!",
            "I am not angry. I am BOILING!",
            "Hold on. I must flex. Okay. Continue!",
            "The Golden Scoop? I use it for curls!",
        ],
        "downs": ["Shake it off! Get up!", "Too much heat for you!"],
        "win": "Victory! Hot fudge for EVERYBODY!",
        "beeps": {"Tone": "Growl", "Pitch": 92, "Range": 0.12, "Speed": 26},
    },
    "starberry": {
        "name": "Starberry Zeusio",
        "say": "STAR-bair-ee ZOO-see-oh",
        "flavor": "Blueberry cheesecake",
        "map": "StarfallSteps",
        "place": "Starfall Steps, a Greek island town at night",
        "prop": "a star-shaped mirror",
        "background": (
            "Starberry Zeusio says he fell from the stars. The people of Starfall Steps say he "
            "tripped on the stairs, but the stars do follow him around, so nobody argues. He is "
            "young, beautiful, and sure that the whole night sky was hung up as his mirror. He "
            "took the Golden Scoop because it was the only thing on the island as shiny as he is. "
            "When things don't go his way he throws the most elegant tantrum you ever saw."
        ),
        "traits": ["Vain", "Dreamy", "Dramatic", "A spoiled prince under the glitter"],
        "acting": (
            "Light, silky and a little bored, like everything is beneath you. Sigh. Admire "
            "yourself. When he is hurt he drops the act and gets whiny and fast, then pulls "
            "himself together."
        ),
        "avoid": "Deep or heroic. He is floating, not marching.",
        "effects": "A little brighter, with a slow shimmer, sparkle on the highs, and echoes that drift off into space.",
        "attacks": {
            "Spray": ("He claps and glowing sprinkles shower down", [
                "Make a wish. Then duck.",
                "Stardust! You're welcome.",
            ]),
            "Cones": ("Enchanted blueberries fall from the sky", [
                "A berry falling star!",
                "Catch one. I dare you.",
            ]),
            "Beam": ("His halo charges up and fires a beam of starlight", [
                "Bask in me!",
                "Do try not to stare. Actually, do.",
            ]),
            "Slam": ("He stomps both feet in a tantrum and stars scatter", [
                "It's not FAIR!",
                "I said, LOOK AT ME!",
            ]),
        },
        "signature": "Even the stars crave a taste of me!",
        "opening": "Ah. My audience has arrived. You're late.",
        "laugh": ("Ha ha ha... oh, I'm wonderful.", "light and airy, enjoying himself"),
        "yell": ("Nooot the faaaace!", "blasted into the sky, getting farther away"),
        "hurts": [
            "My crown! It's crooked! FIX IT!",
            "You will all be SO sorry!",
            "Stars! Do something! Stars?",
        ],
        "defeat": "Fine. I looked better than you anyway...",
        "taunts": [
            "The moon asked for my autograph.",
            "You smell like regular cheesecake.",
            "Don't touch the cape. It's real sky.",
            "I would fight harder, but my hair.",
            "Count the stars. They're all looking at me.",
            "The Golden Scoop and I are the same shade of perfect.",
        ],
        "downs": ["Eww. Sticky.", "Your star has fallen."],
        "win": "Naturally. Now, who has a mirror?",
        "beeps": {"Tone": "Whistle", "Pitch": 640, "Range": 0.24, "Speed": 32},
    },
}

HURT_WHEN = ("the first big hit", "half health, when they get angry", "almost beaten")


def get_lines(key):
    """Every recording of a boss: file name, words, when it plays, and if it comes first."""
    boss = BOSSES[key]
    rows = [
        ("opening", boss["opening"], "the fight starts", True),
        ("signature", boss["signature"], "their famous line", True),
    ]
    for number, (text, when) in enumerate(zip(boss["hurts"], HURT_WHEN), 1):
        rows.append((f"hurt-{number}", text, when, True))
    rows.append(("defeat", boss["defeat"], "they lose", True))
    rows.append(("laugh", boss["laugh"][0], boss["laugh"][1], True))
    rows.append(("oof", "(a short, pained \"oof!\")", "hit by a rocket", True))
    rows.append(("yell", boss["yell"][0], boss["yell"][1], True))
    rows.append(("win", boss["win"], "they win the fight", True))
    for number, text in enumerate(boss["downs"], 1):
        rows.append((f"down-{number}", text, "a runner gets knocked out", False))
    for kind, (when, texts) in boss["attacks"].items():
        for number, text in enumerate(texts, 1):
            rows.append((f"{kind.lower()}-{number}", text, when, False))
    for number, text in enumerate(boss["taunts"], 1):
        rows.append((f"taunt-{number}", text, "in the middle of the fight", False))
    return [(f"{key}-{name}", text, when, first) for name, text, when, first in rows]

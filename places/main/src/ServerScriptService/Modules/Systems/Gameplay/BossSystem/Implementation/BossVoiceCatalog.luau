--!strict

-- Made by tools/voices/make_docs.py. Change the lines in tools/voices/lines.py.

const BossTypes = require("../SystemPackage/BossTypes")

-- One voice for each map's boss, by map id.
local VOICES: { [string]: BossTypes.Voice? } = {
	SundaeSummit = {
		Speaker = { Tone = "Reed", Pitch = 250, Range = 0.16, Speed = 30 },
		Laugh = "Ah ha ha ha! Oh, darling.",
		Yell = "My croooown!",
		Opening = "Guests? At this hour? How deliciously rude.",
		Taunts = {
			"All flavors bow to balance!",
			"Three flavors. One queen. Zero mercy.",
			"Shh. I am at the good part of my book.",
			"Bow lower. I can still see your cones.",
			"I do not chase, darling. I am served.",
			"You are plain vanilla, and I mean that badly.",
			"The Golden Scoop matches my crown. It stays.",
		},
		Attacks = {
			Stripes = {
				"Strawberry. Vanilla. Chocolate. Choose wisely, darling.",
				"Stay in your lane!",
			},
			Beam = { "Look at me when I am melting you.", "One royal glare should do it." },
			Cones = { "Silver spoon? How common. GOLD.", "Dessert is served. From very high up." },
		},
		Hurts = {
			"You touched the hair. Nobody touches the hair.",
			"Enough! Playtime is OVER!",
			"I am not melting. I am... glistening!",
		},
		Defeat = "Very well. You may have ONE scoop.",
		Downs = { "Next!", "Oh dear. Somebody sweep that up." },
		Win = "Balance is restored. You may applaud.",
	},
	SunnyPier = {
		Speaker = { Tone = "Sax", Pitch = 125, Range = 0.18, Speed = 32 },
		Recording = {
			Id = "rbxassetid://86622235904677",
			Lines = {
				["Ahoy, sprinkles! Prepare to be brain-frozen!"] = NumberRange.new(0.25, 5.357),
				["Scoop the seas, claim the cream!"] = NumberRange.new(5.607, 9.09),
				["Me hat! That was vintage raspberry!"] = NumberRange.new(9.34, 12.883),
				["Ye've cracked me hull! Now I be MAD!"] = NumberRange.new(13.133, 16.498),
				["I be takin' on milk!"] = NumberRange.new(16.748, 18.718),
				["Tell the crew... I went down with the dip..."] = NumberRange.new(18.968, 21.65),
				["Yar, har har har!"] = NumberRange.new(21.9, 24.091),
				["Man overbooooard!"] = NumberRange.new(25.451, 28.003),
				["And THAT, me hearties, is how ye steal a show!"] = NumberRange.new(
					28.253,
					31.608
				),
				["Man down! Take a bow!"] = NumberRange.new(31.858, 33.878),
				["Swab that one off me deck!"] = NumberRange.new(34.128, 36.279),
				["Fire the GUM-nons!"] = NumberRange.new(36.529, 38.757),
				["Gumballs away!"] = NumberRange.new(39.007, 40.957),
				["Watch this one, crew! No hands!"] = NumberRange.new(41.207, 44.168),
				["Scoops for everybody!"] = NumberRange.new(44.418, 46.53),
				["Feel the FREEZE, landlubbers!"] = NumberRange.new(46.78, 49.615),
				["Chill out! That be an order!"] = NumberRange.new(49.865, 52.211),
				["I'll make ye walk the wafer!"] = NumberRange.new(52.461, 54.612),
				["X marks the scoop!"] = NumberRange.new(54.862, 56.689),
				["Seven seas? I be wantin' seven scoops!"] = NumberRange.new(56.939, 60.198),
				["Yo ho ho and a bottle of fudge!"] = NumberRange.new(60.448, 63.54),
				["Smile, crew! They came to see ME!"] = NumberRange.new(63.79, 66.893),
				["Keep yer paws off me golden booty!"] = NumberRange.new(67.143, 69.805),
			},
			Oof = NumberRange.new(24.341, 25.201),
		},
		Laugh = "Yar, har har har!",
		Yell = "Man overbooooard!",
		Opening = "Ahoy, sprinkles! Prepare to be brain-frozen!",
		Taunts = {
			"Scoop the seas, claim the cream!",
			"I'll make ye walk the wafer!",
			"X marks the scoop!",
			"Seven seas? I be wantin' seven scoops!",
			"Yo ho ho and a bottle of fudge!",
			"Smile, crew! They came to see ME!",
			"Keep yer paws off me golden booty!",
		},
		Attacks = {
			Cones = { "Fire the GUM-nons!", "Gumballs away!" },
			Spray = { "Watch this one, crew! No hands!", "Scoops for everybody!" },
			Beam = { "Feel the FREEZE, landlubbers!", "Chill out! That be an order!" },
		},
		Hurts = {
			"Me hat! That was vintage raspberry!",
			"Ye've cracked me hull! Now I be MAD!",
			"I be takin' on milk!",
		},
		Defeat = "Tell the crew... I went down with the dip...",
		Downs = { "Man down! Take a bow!", "Swab that one off me deck!" },
		Win = "And THAT, me hearties, is how ye steal a show!",
	},
	SanFrancisco = {
		Speaker = { Tone = "Boink", Pitch = 104, Range = 0.1, Speed = 28 },
		Laugh = "Hmph! Hmph hmph hmph.",
		Yell = "My neeeewspaper!",
		Opening = "WHO is making all that racket? I'm READING!",
		Taunts = {
			"Hmph... back in my day, people RESPECTED ice cream!",
			"In MY day, cones were uphill both ways!",
			"You kids are on my last scoop!",
			"I was MINT to be alone!",
			"Turn that music down!",
			"That Golden Scoop is older than you!",
			"No running in the castle!",
		},
		Attacks = {
			Spray = { "Now look! My beard is falling off!", "Icicles! And they're ALL yours!" },
			Slam = { "Down in front! ...Ow. My foot.", "Quit stomping! That's MY job!" },
			Cones = { "Take my chips and GO HOME!", "Heads up! Or don't. See if I care!" },
		},
		Hurts = {
			"Hey! That was my good chocolate chip!",
			"That's IT! You ripped the funny pages!",
			"I'm too old to melt!",
		},
		Defeat = "Fine! I needed a nap anyway...",
		Downs = { "Told you not to run.", "Hmph. One less noise." },
		Win = "Finally. Peace and quiet. Now, where was I?",
	},
	StorybookForest = {
		Speaker = { Tone = "Chime", Pitch = 520, Range = 0.12, Speed = 26 },
		Recording = {
			Id = "rbxassetid://134720752363805",
			Lines = {
				["Hush now. You have walked into my dream."] = NumberRange.new(0.25, 4.682),
				["Sweetness is a form of power."] = NumberRange.new(4.932, 9.033),
				["Careful. That was a petal I liked."] = NumberRange.new(9.283, 13.05),
				["I have been gentle. That is over."] = NumberRange.new(13.3, 17.485),
				["My flowers... are wilting..."] = NumberRange.new(17.735, 21.725),
				["Sweet dreams, little thieves. You earned them."] = NumberRange.new(
					21.975,
					26.633
				),
				["Mm hm hm hm..."] = NumberRange.new(26.883, 31.063),
				["I will bloom agaaaain!"] = NumberRange.new(34.135, 38.247),
				["And they all slept happily ever after."] = NumberRange.new(38.497, 42.986),
				["Rest now."] = NumberRange.new(43.236, 45.995),
				["Good night, little one."] = NumberRange.new(46.245, 48.965),
				["Have some honey. Have ALL of the honey."] = NumberRange.new(49.215, 53.906),
				["Sticky, isn't it?"] = NumberRange.new(54.156, 57.46),
				["Look up, little ones."] = NumberRange.new(57.71, 60.668),
				["Even clouds do as I ask."] = NumberRange.new(60.918, 64.627),
				["Bloom."] = NumberRange.new(64.877, 67.373),
				["The forest is awake now."] = NumberRange.new(67.623, 71.296),
				["The bees told me you were coming."] = NumberRange.new(71.546, 74.857),
				["Bee careful where you step."] = NumberRange.new(75.107, 78.849),
				["Honey never spoils. You might."] = NumberRange.new(79.099, 83.265),
				["Breathe in. Doesn't it make you sleepy?"] = NumberRange.new(83.515, 87.476),
				["You may leave. The trees may not let you."] = NumberRange.new(87.726, 92.051),
				["The Golden Scoop is sleeping. Do not wake it."] = NumberRange.new(92.301, 96.909),
			},
			Oof = NumberRange.new(31.313, 33.885),
		},
		Laugh = "Mm hm hm hm...",
		Yell = "I will bloom agaaaain!",
		Opening = "Hush now. You have walked into my dream.",
		Taunts = {
			"Sweetness is a form of power.",
			"The bees told me you were coming.",
			"Bee careful where you step.",
			"Honey never spoils. You might.",
			"Breathe in. Doesn't it make you sleepy?",
			"You may leave. The trees may not let you.",
			"The Golden Scoop is sleeping. Do not wake it.",
		},
		Attacks = {
			Spray = { "Have some honey. Have ALL of the honey.", "Sticky, isn't it?" },
			Beam = { "Look up, little ones.", "Even clouds do as I ask." },
			Slam = { "Bloom.", "The forest is awake now." },
		},
		Hurts = {
			"Careful. That was a petal I liked.",
			"I have been gentle. That is over.",
			"My flowers... are wilting...",
		},
		Defeat = "Sweet dreams, little thieves. You earned them.",
		Downs = { "Rest now.", "Good night, little one." },
		Win = "And they all slept happily ever after.",
	},
	MountKaboom = {
		Speaker = { Tone = "Growl", Pitch = 92, Range = 0.12, Speed = 26 },
		Recording = {
			Id = "rbxassetid://131986078520252",
			Lines = {
				["HA! Challengers! I was getting bored!"] = NumberRange.new(0.25, 4.176),
				["Things are about to get MELTED!"] = NumberRange.new(4.426, 7.653),
				["Ho! That one tickled!"] = NumberRange.new(7.903, 10.628),
				["NOW I am warmed up!"] = NumberRange.new(10.878, 13.418),
				["My muscles! They are going soft-serve!"] = NumberRange.new(13.668, 17.651),
				["Good fight, little scoops. Same time tomorrow?"] = NumberRange.new(
					17.901,
					21.767
				),
				["HA! HA! HA! HA!"] = NumberRange.new(22.017, 24.686),
				["What a THROOOOW!"] = NumberRange.new(24.936, 27.681),
				["Victory! Hot fudge for EVERYBODY!"] = NumberRange.new(27.931, 31.61),
				["Shake it off! Get up!"] = NumberRange.new(31.86, 34.246),
				["Too much heat for you!"] = NumberRange.new(34.496, 37.263),
				["Catch! It is only one ton!"] = NumberRange.new(37.513, 41.393),
				["Heavy delivery!"] = NumberRange.new(41.643, 43.736),
				["FUDGE QUAKE!"] = NumberRange.new(43.986, 46.742),
				["One more rep!"] = NumberRange.new(46.992, 49.236),
				["Extra hot fudge, coming UP!"] = NumberRange.new(49.486, 52.343),
				["Who ordered lava?"] = NumberRange.new(52.593, 54.422),
				["I eat rockets with whipped cream!"] = NumberRange.new(54.672, 58.166),
				["Run faster! It is good for your legs!"] = NumberRange.new(58.416, 62.001),
				["The volcano is my rice cooker!"] = NumberRange.new(62.251, 65.235),
				["I am not angry. I am BOILING!"] = NumberRange.new(65.485, 68.879),
				["Hold on. I must flex. Okay. Continue!"] = NumberRange.new(69.129, 73.83),
				["The Golden Scoop? I use it for curls!"] = NumberRange.new(74.08, 77.745),
			},
		},
		Laugh = "HA! HA! HA! HA!",
		Yell = "What a THROOOOW!",
		Opening = "HA! Challengers! I was getting bored!",
		Taunts = {
			"Things are about to get MELTED!",
			"I eat rockets with whipped cream!",
			"Run faster! It is good for your legs!",
			"The volcano is my rice cooker!",
			"I am not angry. I am BOILING!",
			"Hold on. I must flex. Okay. Continue!",
			"The Golden Scoop? I use it for curls!",
		},
		Attacks = {
			Cones = { "Catch! It is only one ton!", "Heavy delivery!" },
			Slam = { "FUDGE QUAKE!", "One more rep!" },
			Spray = { "Extra hot fudge, coming UP!", "Who ordered lava?" },
		},
		Hurts = {
			"Ho! That one tickled!",
			"NOW I am warmed up!",
			"My muscles! They are going soft-serve!",
		},
		Defeat = "Good fight, little scoops. Same time tomorrow?",
		Downs = { "Shake it off! Get up!", "Too much heat for you!" },
		Win = "Victory! Hot fudge for EVERYBODY!",
	},
	StarfallSteps = {
		Speaker = { Tone = "Whistle", Pitch = 640, Range = 0.24, Speed = 32 },
		Recording = {
			Id = "rbxassetid://78551278361524",
			Lines = {
				["Ah. My audience has arrived. You're late."] = NumberRange.new(0.25, 5.293),
				["Even the stars crave a taste of me!"] = NumberRange.new(5.543, 9.618),
				["My crown! It's crooked! FIX IT!"] = NumberRange.new(9.868, 14.096),
				["You will all be SO sorry!"] = NumberRange.new(14.346, 18.556),
				["Stars! Do something! Stars?"] = NumberRange.new(18.806, 22.666),
				["Fine. I looked better than you anyway..."] = NumberRange.new(22.916, 27.097),
				["Ha ha ha... oh, I'm wonderful."] = NumberRange.new(27.347, 31.295),
				["Nooot the faaaace!"] = NumberRange.new(33.327, 35.817),
				["Naturally. Now, who has a mirror?"] = NumberRange.new(36.067, 39.654),
				["Eww. Sticky."] = NumberRange.new(39.904, 41.978),
			},
			Oof = NumberRange.new(31.545, 33.077),
		},
		Laugh = "Ha ha ha... oh, I'm wonderful.",
		Yell = "Nooot the faaaace!",
		Opening = "Ah. My audience has arrived. You're late.",
		Taunts = {
			"Even the stars crave a taste of me!",
			"The moon asked for my autograph.",
			"You smell like regular cheesecake.",
			"Don't touch the cape. It's real sky.",
			"I would fight harder, but my hair.",
			"Count the stars. They're all looking at me.",
			"The Golden Scoop and I are the same shade of perfect.",
		},
		Attacks = {
			Spray = { "Make a wish. Then duck.", "Stardust! You're welcome." },
			Cones = { "A berry falling star!", "Catch one. I dare you." },
			Beam = { "Bask in me!", "Do try not to stare. Actually, do." },
			Slam = { "It's not FAIR!", "I said, LOOK AT ME!" },
		},
		Hurts = {
			"My crown! It's crooked! FIX IT!",
			"You will all be SO sorry!",
			"Stars! Do something! Stars?",
		},
		Defeat = "Fine. I looked better than you anyway...",
		Downs = { "Eww. Sticky.", "Your star has fallen." },
		Win = "Naturally. Now, who has a mirror?",
	},
}

local Module = {}

--[[
	Returns what the boss of a map says. Maps without their own share one.
]]
function Module.get(mapId: unknown): BossTypes.Voice
	local voice = if typeof(mapId) == "string" then VOICES[mapId] else nil
	return voice or VOICES.SundaeSummit :: BossTypes.Voice
end

return Module

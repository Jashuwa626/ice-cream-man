--!strict

export type Temperament = {
	NapSeconds: number, -- standing still this long puts it to sleep
	Wander: number, -- share of the usual distance it strays
	BlinkSeconds: number,
	Line: string, -- when it wakes up
	IsBrave: boolean?, -- stays put when the truck comes
}

const DEFAULT: Temperament = { NapSeconds = 5, Wander = 1, BlinkSeconds = 3.6, Line = "Hi!" }
const TEMPERAMENTS: { [string]: Temperament } = {
	-- The puppy of the group.
	Sprinkles = {
		NapSeconds = 5,
		Wander = 1.2,
		BlinkSeconds = 3,
		Line = "Hi! Hi! Hi!",
	},
	-- Can't sit still.
	Boingo = {
		NapSeconds = 8,
		Wander = 1.5,
		BlinkSeconds = 2.6,
		Line = "Boing! I'm up!",
	},
	-- The racer with something to prove.
	Zoomer = {
		NapSeconds = 7,
		Wander = 0.8,
		BlinkSeconds = 3.4,
		Line = "Eat my slime!",
	},
	-- Shy, and easily startled.
	BooBubble = {
		NapSeconds = 4,
		Wander = 0.5,
		BlinkSeconds = 1.8,
		Line = "Eek! Oh. You.",
	},
	-- A dragon stands its ground.
	Toasty = {
		NapSeconds = 6,
		Wander = 0.9,
		BlinkSeconds = 4.6,
		Line = "WHO WOKE ME?",
		IsBrave = true,
	},
	-- Tired of being mistaken for chocolate chip.
	Oatie = {
		NapSeconds = 3.5,
		Wander = 0.6,
		BlinkSeconds = 4,
		Line = "They're raisins. Deal.",
	},
	-- Never says sorry.
	Smudge = {
		NapSeconds = 5,
		Wander = 0.9,
		BlinkSeconds = 3.6,
		Line = "Not sorry.",
	},
	-- Has a point to make.
	Stubby = {
		NapSeconds = 6,
		Wander = 0.8,
		BlinkSeconds = 3.2,
		Line = "I have a point!",
	},
	-- The neat freak.
	Sudsy = {
		NapSeconds = 7,
		Wander = 1.1,
		BlinkSeconds = 2.8,
		Line = "Is that... dirt?!",
	},
	-- The gym friend who counts your cups.
	Gulp = {
		NapSeconds = 7,
		Wander = 1,
		BlinkSeconds = 3,
		Line = "Did you drink water?",
	},
	-- The happiest one here.
	Scoopy = {
		NapSeconds = 8,
		Wander = 1.4,
		BlinkSeconds = 2.4,
		Line = "BEST day EVER!",
	},
	-- Lives at the gym.
	Dumbelle = {
		NapSeconds = 9,
		Wander = 1.2,
		BlinkSeconds = 3,
		Line = "One more rep!",
	},
	-- Laid back until it rolls downhill.
	Treads = {
		NapSeconds = 3.5,
		Wander = 1.3,
		BlinkSeconds = 4.8,
		Line = "That's how I roll.",
	},
	-- The know-it-all.
	Globey = {
		NapSeconds = 6,
		Wander = 0.6,
		BlinkSeconds = 3.8,
		Line = "Actually, I'm round.",
	},
	-- The tough one.
	Kettle = {
		NapSeconds = 6,
		Wander = 0.5,
		BlinkSeconds = 5.5,
		Line = "No days off.",
		IsBrave = true,
	},
	-- Three sodas before breakfast.
	Sparky = {
		NapSeconds = 12,
		Wander = 1.6,
		BlinkSeconds = 1.3,
		Line = "I'M AWAKE! ARE YOU?",
	},
	-- Always on time, and tells you.
	TickTock = {
		NapSeconds = 10,
		Wander = 0.5,
		BlinkSeconds = 2,
		Line = "You're late.",
	},
	-- Won once. Mentions it daily.
	Champ = {
		NapSeconds = 5,
		Wander = 0.7,
		BlinkSeconds = 4.2,
		Line = "Did I say I won?",
		IsBrave = true,
	},
	-- Up all night.
	Disco = {
		NapSeconds = 14,
		Wander = 1.5,
		BlinkSeconds = 2.8,
		Line = "The party's HERE!",
	},
	-- Not from around here.
	Nova = {
		NapSeconds = 5,
		Wander = 1.1,
		BlinkSeconds = 5,
		Line = "Take me to your freezer.",
	},
}

local Module = {}

function Module.get(petId: string): Temperament
	return TEMPERAMENTS[petId] or DEFAULT
end

return Module

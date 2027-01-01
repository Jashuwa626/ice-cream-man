--!strict

const TalkBeeps = require("@game/ServerScriptService/Modules/Utilities/TalkBeeps")

export type Stage =
	"Waiting" -- in the middle of the castle floor, before anybody is armed
	| "Entrance" -- the scene that shows who it is, while everybody is held still
	| "Fighting" -- from its throne
	| "Falling"
	| "Scoop" -- the prize waits for a runner

export type AttackKind = "Cones" | "Beam" | "Slam" | "Spray" | "Stripes"

-- What a boss does with its body to start an attack.
export type Cast =
	"Throw"
	| "Shake"
	| "Stomp"
	| "Tantrum"
	| "Pound"
	| "Strike"
	| "Snap"
	| "Conduct"
	| "Glare"
	| "Slash"
	| "Volley"
	| "Bloom"
	| "Command"
	| "Clap"
	| "Halo"

-- What an attack throws, or what a beam comes out of.
export type Missile =
	"Chip"
	| "Icicle"
	| "Gumball"
	| "Scoop"
	| "Spoon"
	| "Weight"
	| "Fudge"
	| "Nectar"
	| "Blueberry"
	| "Sprinkle"
	| "Sky"
	| "Eyes"
	| "Cloud"

export type Move = {
	Kind: AttackKind,
	Cast: Cast,
	Missile: Missile?,
}

export type Attack = {
	Kind: AttackKind,
	Cast: Cast,
	Missile: Missile?,
	StartsAt: number, -- workspace server time of the first warning
	-- Where cones and sprayed drops land. A beam goes from the first spot to the
	-- second. A slam cracks the floor open from the first spot to each of the others.
	-- Stripes are the middles of the lanes hit first. The lanes between them follow.
	Spots: { Vector3 },
}

export type Stance = "Grump" | "Showman" | "Regal" | "Flexer" | "Enchantress" | "Stargazer"

-- The joints of a sculpted boss, from between its hips, as tools/bosses made them.
-- The front is along -Z.
export type Rig = {
	Meshes: string, -- the folder of its meshes
	Stance: Stance,
	Shoulder: Vector3, -- the right one
	Upper: number, -- how long each half of an arm is
	Fore: number,
	Neck: Vector3,
	Jaw: Vector3,
	Hair: Vector3?, -- where loose hair hangs from
	Cape: Vector3?,
	Hip: number, -- from the middle to each leg
	Lap: number?, -- how much of its thighs' tilt a skirt follows, 1 if left out
	Leg: number, -- how long a whole leg is
	LegWidth: number, -- around a thigh, which is how high it sits
	Body: { Vector2 }, -- balls that stop rockets: height, and width
}

export type Look = {
	Name: string,
	Rig: Rig,
	Scoops: { Color3 }, -- bottom, middle, and head
	Sauce: Color3,
	Waffle: Color3,
	Eye: Color3,
	Sprinkles: { Color3 },
	Moves: { Move }, -- in order, with a rest after the last one
}

-- What an actor recorded, all in one file.
export type Recording = {
	Id: string,
	Lines: { [string]: NumberRange? }, -- where each line is in it, in seconds, by its words
	Oof: NumberRange?, -- a short cry as a rocket hits
}

export type Voice = {
	Speaker: TalkBeeps.Voice, -- for the lines nobody has recorded
	Recording: Recording?,
	Laugh: string,
	Yell: string, -- as it is blasted off its throne
	Opening: string,
	Taunts: { string },
	Attacks: {
		Cones: { string }?,
		Beam: { string }?,
		Slam: { string }?,
		Spray: { string }?,
		Stripes: { string }?,
	},
	Hurts: { string }, -- as it falls past three quarters, half, and a quarter
	Defeat: string, -- after it lands, once it gives up
	Downs: { string }, -- as a runner goes down
	Win: string,
}

return {}

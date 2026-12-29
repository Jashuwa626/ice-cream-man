--!strict

export type Stage =
	"Rising" -- the entrance, while everybody is held still
	| "Fighting"
	| "Falling"
	| "Scoop" -- the prize waits for a runner

export type AttackKind = "Cones" | "Beam" | "Slam"

export type Attack = {
	Kind: AttackKind,
	StartsAt: number, -- workspace server time of the first warning
	-- Where cones land. A beam goes from the first spot to the second. A slam
	-- cracks the floor open from the first spot to each of the others.
	Spots: { Vector3 },
}

export type Stance = "Grump" | "Showman" | "Schemer" | "Flexer" | "Moper" | "Tyrant"

-- The joints of a sculpted boss, from the middle of its foot, as tools/bosses made
-- them. The front is along -Z.
export type Rig = {
	Meshes: string, -- the folder of its meshes
	Stance: Stance,
	Shoulder: Vector3, -- the right one
	Upper: number, -- how long each half of an arm is
	Fore: number,
	Neck: Vector3,
	Jaw: Vector3,
	Body: { Vector2 }, -- balls that stop rockets: height, and width
}

export type Look = {
	Name: string,
	Rig: Rig,
	Scoops: { Color3 }, -- bottom, middle, and head
	Sauce: Color3,
	Arm: Color3,
	Waffle: Color3,
	Eye: Color3,
	Mouth: Color3,
	Sprinkles: { Color3 },
	Topper: "Cherry" | "Anchor" | "Trolley" | "Volcano" | "Laurel" | "Crown",
}

export type Voice = {
	Opening: string,
	Taunts: { string },
	Attacks: { Cones: { string }, Slam: { string }, Beam: { string } },
	Hurts: { string }, -- as it falls past three quarters, half, and a quarter
	Defeat: string,
}

return {}

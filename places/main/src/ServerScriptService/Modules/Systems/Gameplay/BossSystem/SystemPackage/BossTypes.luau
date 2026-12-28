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

export type Look = {
	Name: string,
	Scoops: { Color3 }, -- bottom, middle, and head
	Sauce: Color3,
	Arm: Color3,
	Waffle: Color3,
	Eye: Color3,
	Mouth: Color3,
	Sprinkles: { Color3 },
	Topper: "Cherry" | "Anchor" | "Trolley" | "Volcano" | "Laurel" | "Crown",
}

return {}

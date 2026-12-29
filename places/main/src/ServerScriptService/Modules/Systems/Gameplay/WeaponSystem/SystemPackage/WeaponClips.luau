--!strict

const WeaponRig = require("./WeaponRig")

type Pose = WeaponRig.Pose

export type Ease = "Smooth" | "Strike" | "Even"

type Key = { At: number, Pose: Pose, Ease: Ease }

export type Clip = {
	Keys: { Key },
	Seconds: number,
	IsWholeBody: boolean, -- the legs join in even while running
	Sounds: { { At: number, Name: string } },
	IsStrike: boolean, -- the aura burns harder
}

export type Stance = {
	Stand: Pose,
	Run: Pose,
	Drawn: Pose?, -- with a bow drawn all the way
	Nocked: Pose?, -- and as the draw starts
}

local Module = {}

const v = Vector3.new

local function with(base: Pose, changes: { [string]: any }): Pose
	local pose = table.clone(base :: any)
	for key, value in changes do
		pose[key] = value
	end
	return pose
end

const NEUTRAL: Pose = {
	Hips = Vector3.zero,
	Turn = Vector3.zero,
	Chest = Vector3.zero,
	Spin = Vector3.zero,
	RightHand = v(1.5, -0.7, -0.3),
	RightBlade = v(0, 0, -1),
	LeftHand = v(-1.5, -0.7, -0.3),
	LeftBlade = v(0, 0, -1),
	RightFoot = v(0.6, 0, 0),
	LeftFoot = v(-0.6, 0, 0),
	RightTwirl = 0,
	LeftTwirl = 0,
	RightReach = 0,
	LeftReach = 0,
}

-- A long, low lunge toward the enemy, one blade held level overhead and the other low in
-- front.
const KATANA_STAND = with(NEUTRAL, {
	Hips = v(0, -0.95, 0.35),
	Turn = v(0, -62, 0),
	Chest = v(-6, -66, 6),
	RightHand = v(0.75, 2.05, 0.35),
	RightBlade = v(-0.1, -0.12, -1).Unit,
	LeftHand = v(-0.35, -0.45, -1.35),
	LeftBlade = v(0.1, 0.05, -1).Unit,
	RightFoot = v(0.45, 0, 1.3),
	LeftFoot = v(-0.35, 0, -1.85),
})
-- Leaning into the run with both blades trailing low behind.
const KATANA_RUN = with(NEUTRAL, {
	Chest = v(-20, 0, 0),
	RightHand = v(1.55, -0.55, 0.75),
	RightBlade = v(0.35, -0.12, 1).Unit,
	LeftHand = v(-1.55, -0.55, 0.75),
	LeftBlade = v(-0.35, -0.12, 1).Unit,
})
const CHAIN_STAND = with(NEUTRAL, {
	Hips = v(0, -0.6, 0.15),
	Turn = v(0, 32, 0),
	Chest = v(-10, 36, 0),
	RightHand = v(0.95, 0.35, -1.35),
	RightBlade = v(-0.35, 0.6, -0.7).Unit,
	LeftHand = v(-1.6, -0.1, 0.45),
	LeftBlade = v(0, -1, 0.05).Unit,
	RightFoot = v(0.55, 0, -1.15),
	LeftFoot = v(-0.6, 0, 0.95),
	LeftReach = 1.1,
})
const CHAIN_RUN = with(NEUTRAL, {
	Chest = v(-16, 0, 0),
	RightHand = v(1.5, 0.25, -0.75),
	RightBlade = v(0.2, 0.75, -0.6).Unit,
	LeftHand = v(-1.6, -0.35, 0.5),
	LeftBlade = v(-0.1, -1, 0.2).Unit,
	LeftReach = 0.8,
})
const BOW_STAND = with(NEUTRAL, {
	Hips = v(0, -0.3, 0.05),
	Turn = v(0, -38, 0),
	Chest = v(-3, -42, 0),
	LeftHand = v(-0.75, -0.25, -1.4),
	LeftBlade = v(0.45, 0.85, -0.1).Unit,
	RightHand = v(1.05, -0.35, -0.5),
	RightBlade = v(0, 0, -1),
	RightFoot = v(0.6, 0, 0.75),
	LeftFoot = v(-0.45, 0, -0.85),
})
const BOW_RUN = with(NEUTRAL, {
	Chest = v(-14, -8, 0),
	LeftHand = v(-1.45, -0.45, -0.75),
	LeftBlade = v(0.1, 0.45, -0.9).Unit,
	RightHand = v(1.35, -0.2, -0.6),
})
const BOW_NOCKED = with(BOW_STAND, {
	Hips = v(0, -0.55, 0),
	Turn = v(0, -70, 0),
	Chest = v(0, -74, 0),
	LeftHand = v(-0.1, 1, -1.95),
	LeftBlade = v(0.18, 0.98, 0).Unit,
	RightHand = v(0.05, 1, -1.35),
	RightBlade = v(0, 1, 0),
	RightFoot = v(0.3, 0, 1.15),
	LeftFoot = v(-0.2, 0, -1.3),
})
const BOW_DRAWN = with(BOW_NOCKED, {
	Hips = v(0, -0.75, 0.15),
	Chest = v(0, -82, 0),
	RightHand = v(0.25, 1.05, 0.5),
})

Module.Stances = {
	EmberFrost = { Stand = KATANA_STAND, Run = KATANA_RUN } :: Stance,
	ReaperChains = { Stand = CHAIN_STAND, Run = CHAIN_RUN } :: Stance,
	ThunderBow = {
		Stand = BOW_STAND,
		Run = BOW_RUN,
		Nocked = BOW_NOCKED,
		Drawn = BOW_DRAWN,
	} :: Stance,
}

type Step = { At: number, Ease: Ease?, [string]: any }

-- Whatever a step leaves out stays the way it was in the one before.
local function clip(
	start: Pose,
	seconds: number,
	steps: { Step },
	options: {
		IsWholeBody: boolean?,
		Sounds: { { At: number, Name: string } }?,
		IsQuiet: boolean?,
	}?
): Clip
	local settings = options or {} :: any
	local keys: { Key } = {}
	local last = start
	for _, step in steps do
		local changes = table.clone(step :: any)
		changes.At = nil
		changes.Ease = nil
		last = with(last, changes)
		table.insert(keys, { At = step.At, Pose = last, Ease = step.Ease or "Smooth" })
	end
	return {
		Keys = keys,
		Seconds = seconds,
		IsWholeBody = settings.IsWholeBody == true,
		Sounds = settings.Sounds or {},
		IsStrike = not settings.IsQuiet,
	}
end

const SWORD = { { At = 0.06, Name = "SwordSwing" } }
const THROW = { { At = 0.1, Name = "ChainThrow" } }

local function getStormSounds(): { { At: number, Name: string } }
	local sounds = { { At = 0.02, Name = "Unsheath" } }
	for index = 0, 5 do
		table.insert(sounds, { At = 0.34 + index * 0.1, Name = "SwordSwing" })
	end
	return sounds
end

const CLIPS: { [string]: Clip } = {
	-- From over the right shoulder down across the body.
	KatanaRight = clip(KATANA_STAND, 0.58, {
		{
			At = 0,
			Hips = v(0, -0.5, 0.3),
			Turn = v(0, -58, 0),
			Chest = v(6, -72, -8),
			RightHand = v(1.35, 1.95, 0.75),
			RightBlade = v(0.45, 0.65, 0.6).Unit,
			LeftHand = v(-0.7, 0.1, -1.4),
			LeftBlade = v(0.6, 0.2, -0.8).Unit,
			RightFoot = v(0.7, 0, 1),
			LeftFoot = v(-0.4, 0, -0.9),
		},
		{
			At = 0.17,
			Ease = "Strike",
			Hips = v(0, -0.9, -0.45),
			Turn = v(0, 38, 0),
			Chest = v(-20, 58, 8),
			RightHand = v(-0.85, -0.25, -1.7),
			RightBlade = v(-0.9, -0.35, -0.35).Unit,
			LeftHand = v(-1.6, 0.2, 0.55),
			LeftBlade = v(-0.5, 0.1, 0.9).Unit,
			RightFoot = v(0.5, 0, -1.4),
			LeftFoot = v(-0.6, 0, 1),
		},
		{
			At = 0.34,
			Chest = v(-22, 70, 8),
			RightHand = v(-1.45, -0.55, -0.95),
			RightBlade = v(-0.75, -0.3, 0.65).Unit,
		},
	}, { Sounds = SWORD }),
	-- The other blade, back the other way and rising.
	KatanaLeft = clip(KATANA_STAND, 0.58, {
		{
			At = 0,
			Hips = v(0, -0.75, 0.1),
			Turn = v(0, 48, 0),
			Chest = v(-14, 66, 6),
			LeftHand = v(-1.45, -0.55, 0.65),
			LeftBlade = v(-0.6, -0.35, 0.75).Unit,
			RightHand = v(0.8, 0.2, -1.35),
			RightBlade = v(-0.6, 0.2, -0.8).Unit,
			RightFoot = v(0.5, 0, -1.1),
			LeftFoot = v(-0.6, 0, 1),
		},
		{
			At = 0.17,
			Ease = "Strike",
			Hips = v(0, -0.55, -0.4),
			Turn = v(0, -42, 0),
			Chest = v(4, -62, -6),
			LeftHand = v(1.05, 1.5, -1.5),
			LeftBlade = v(0.85, 0.5, -0.3).Unit,
			RightHand = v(1.65, 0.1, 0.55),
			RightBlade = v(0.5, 0, 0.9).Unit,
			RightFoot = v(0.6, 0, 0.95),
			LeftFoot = v(-0.45, 0, -1.35),
		},
		{
			At = 0.34,
			Chest = v(6, -72, -6),
			LeftHand = v(1.35, 1.85, -0.75),
			LeftBlade = v(0.7, 0.5, 0.5).Unit,
		},
	}, { Sounds = SWORD }),
	-- Up from the floor with a hop, turning all the way around.
	KatanaRise = clip(KATANA_STAND, 0.74, {
		{
			At = 0,
			Hips = v(0, -1.2, 0.2),
			Turn = v(0, -35, 0),
			Chest = v(-28, -48, 0),
			RightHand = v(1.15, -1.1, 0.75),
			RightBlade = v(0.1, -0.35, 0.95).Unit,
			LeftHand = v(-1.2, 0.2, -1),
			LeftBlade = v(0.1, 0.4, -0.9).Unit,
			RightFoot = v(0.7, 0, 0.9),
			LeftFoot = v(-0.5, 0, -0.95),
		},
		{
			At = 0.19,
			Ease = "Strike",
			Hips = v(0, 0.85, -0.3),
			Turn = v(0, 10, 0),
			Chest = v(16, 24, 0),
			RightHand = v(0.35, 2.5, -0.65),
			RightBlade = v(0.05, 0.85, -0.5).Unit,
			LeftHand = v(-1.65, -0.1, 0.45),
			LeftBlade = v(-0.45, -0.3, 0.85).Unit,
			RightFoot = v(0.4, 1.35, -0.35),
			LeftFoot = v(-0.4, 0.75, 0.7),
		},
		{
			At = 0.5,
			Hips = v(0, -0.7, 0),
			Spin = v(0, 360, 0),
			RightHand = v(1.5, 1.2, 0.4),
			RightBlade = v(0.7, 0.3, 0.6).Unit,
			RightFoot = v(0.7, 0, 0.8),
			LeftFoot = v(-0.6, 0, -0.9),
		},
	}, { IsWholeBody = true, Sounds = SWORD }),
	-- A leap with both blades over the head, crossing as they come down.
	KatanaCross = clip(KATANA_STAND, 0.95, {
		{
			At = 0,
			Hips = v(0, -1.1, 0.2),
			Chest = v(-22, 0, 0),
			Turn = v(0, 0, 0),
			RightHand = v(1.35, -0.75, 0.4),
			RightBlade = v(0.4, -0.2, 0.9).Unit,
			LeftHand = v(-1.35, -0.75, 0.4),
			LeftBlade = v(-0.4, -0.2, 0.9).Unit,
			RightFoot = v(0.7, 0, 0.6),
			LeftFoot = v(-0.6, 0, -0.5),
		},
		{
			At = 0.2,
			Ease = "Strike",
			Hips = v(0, 1.7, -0.1),
			Chest = v(24, 0, 0),
			RightHand = v(1.15, 2.35, 0.45),
			RightBlade = v(0.35, 0.45, 0.85).Unit,
			LeftHand = v(-1.15, 2.35, 0.45),
			LeftBlade = v(-0.35, 0.45, 0.85).Unit,
			RightFoot = v(0.5, 2.1, 0.9),
			LeftFoot = v(-0.5, 2.3, 0.4),
		},
		{ At = 0.27 },
		{
			At = 0.38,
			Ease = "Strike",
			Hips = v(0, -1.1, -0.6),
			Chest = v(-36, 0, 0),
			RightHand = v(-0.75, -0.35, -1.6),
			RightBlade = v(-0.75, -0.45, -0.5).Unit,
			LeftHand = v(0.75, -0.15, -1.7),
			LeftBlade = v(0.75, -0.45, -0.5).Unit,
			RightFoot = v(0.7, 0, 0.85),
			LeftFoot = v(-0.55, 0, -1.6),
		},
		{
			At = 0.66,
			Chest = v(-26, 0, 0),
			RightHand = v(1.55, -0.55, -0.5),
			RightBlade = v(0.9, -0.2, -0.3).Unit,
			LeftHand = v(-1.55, -0.55, -0.5),
			LeftBlade = v(-0.9, -0.2, -0.3).Unit,
		},
	}, {
		IsWholeBody = true,
		Sounds = { { At = 0.02, Name = "SwordSwing" }, { At = 0.28, Name = "SwordHeavy" } },
	}),
	-- A tucked flip into a whirlwind of both blades.
	KatanaStorm = clip(KATANA_STAND, 1.6, {
		{
			At = 0,
			Hips = v(0, -1.2, 0),
			Turn = v(0, 0, 0),
			Chest = v(-30, 0, 0),
			RightHand = v(0.75, -0.2, -1.2),
			RightBlade = v(-0.8, 0.2, -0.4).Unit,
			LeftHand = v(-0.75, 0.2, -1.2),
			LeftBlade = v(0.8, 0.2, -0.4).Unit,
			RightFoot = v(0.6, 0, 0.3),
			LeftFoot = v(-0.6, 0, -0.3),
		},
		{
			At = 0.36,
			Ease = "Even",
			Hips = v(0, 3, -0.2),
			Spin = v(-360, 0, 0),
			RightFoot = v(0.5, 3.4, -0.9),
			LeftFoot = v(-0.5, 3.6, -0.6),
		},
		{
			At = 0.46,
			Spin = v(-360, 180, 0),
			Chest = v(0, 0, 0),
			RightHand = v(2, 0.9, -0.2),
			RightBlade = v(1, 0.1, -0.1).Unit,
			LeftHand = v(-2, 0.9, 0.2),
			LeftBlade = v(-1, 0.1, 0.1).Unit,
			RightFoot = v(0.5, 2, 0.5),
			LeftFoot = v(-0.4, 2.9, 0.2),
		},
		{ At = 0.98, Ease = "Even", Hips = v(0, 2.3, -0.2), Spin = v(-360, 1440, 0) },
		{
			At = 1.14,
			Ease = "Strike",
			Hips = v(0, -1.3, 0.1),
			Chest = v(-26, -30, 0),
			Turn = v(0, -30, 0),
			RightHand = v(1.8, -0.1, 0.7),
			RightBlade = v(0.75, 0.25, 0.6).Unit,
			LeftHand = v(-0.6, -0.4, -1.6),
			LeftBlade = v(-0.7, 0.1, -0.6).Unit,
			RightFoot = v(1, 0, 0.9),
			LeftFoot = v(-0.7, 0, -1.3),
		},
		{ At = 1.32 },
	}, { IsWholeBody = true, Sounds = getStormSounds() }),
	-- Each blade gets a look and a twirl before the stance.
	KatanaInspect = clip(KATANA_STAND, 2.9, {
		{
			At = 0,
			Hips = v(0, -0.1, 0),
			Turn = v(0, 0, 0),
			Chest = v(0, 0, 0),
			RightHand = v(1.4, -0.6, 0.1),
			RightBlade = v(0.2, -0.75, -0.6).Unit,
			LeftHand = v(-1.4, -0.6, 0.1),
			LeftBlade = v(-0.2, -0.75, -0.6).Unit,
			RightFoot = v(0.6, 0, 0.15),
			LeftFoot = v(-0.6, 0, -0.15),
		},
		{
			At = 0.35,
			Chest = v(-4, 16, 0),
			RightHand = v(0.55, 0.75, -1.45),
			RightBlade = v(-0.35, 0.92, -0.15).Unit,
		},
		{ At = 0.7, RightHand = v(0.5, 0.85, -1.4), RightBlade = v(-0.6, 0.78, 0.1).Unit },
		{
			At = 1.2,
			RightTwirl = -720,
			RightHand = v(1.15, 0.45, -1.35),
			RightBlade = v(0.15, 0.7, -0.7).Unit,
		},
		{
			At = 1.45,
			Chest = v(-4, -16, 0),
			LeftHand = v(-0.55, 0.75, -1.45),
			LeftBlade = v(0.35, 0.92, -0.15).Unit,
			RightHand = v(1.55, -0.4, 0.2),
			RightBlade = v(0.4, -0.5, 0.75).Unit,
		},
		{ At = 1.7, LeftHand = v(-0.5, 0.85, -1.4), LeftBlade = v(0.6, 0.78, 0.1).Unit },
		{
			At = 2.2,
			LeftTwirl = -720,
			LeftHand = v(-1.2, 0.35, -1.3),
			LeftBlade = v(-0.15, 0.6, -0.8).Unit,
		},
		{
			At = 2.62,
			Hips = KATANA_STAND.Hips,
			Turn = KATANA_STAND.Turn,
			Chest = KATANA_STAND.Chest,
			RightHand = KATANA_STAND.RightHand,
			RightBlade = KATANA_STAND.RightBlade,
			LeftHand = KATANA_STAND.LeftHand,
			LeftBlade = KATANA_STAND.LeftBlade,
			RightFoot = KATANA_STAND.RightFoot,
			LeftFoot = KATANA_STAND.LeftFoot,
		},
	}, {
		IsQuiet = true,
		Sounds = {
			{ At = 0.05, Name = "Unsheath" },
			{ At = 0.75, Name = "SwordSwing" },
			{ At = 1.3, Name = "Unsheath" },
			{ At = 1.75, Name = "SwordSwing" },
		},
	}),
	-- The blade goes out on its chain and snaps back into the hand.
	ChainThrowRight = clip(CHAIN_STAND, 0.72, {
		{
			At = 0,
			Turn = v(0, -30, 0),
			Chest = v(4, -52, 0),
			RightHand = v(1.45, 1.35, 1),
			RightBlade = v(0.1, 0.3, 0.95).Unit,
			LeftHand = v(-0.9, 0.2, -1.3),
			LeftReach = 0,
			RightFoot = v(0.6, 0, 0.9),
			LeftFoot = v(-0.5, 0, -0.9),
		},
		{
			At = 0.2,
			Ease = "Strike",
			Hips = v(0, -0.85, -0.5),
			Turn = v(0, 32, 0),
			Chest = v(-20, 48, 0),
			RightHand = v(0.35, 0.65, -2),
			RightBlade = v(0, 0, -1),
			RightReach = 13,
			LeftHand = v(-1.55, 0.1, 0.6),
			RightFoot = v(0.5, 0, -1.4),
			LeftFoot = v(-0.6, 0, 0.9),
		},
		{ At = 0.28, RightReach = 15 },
		{ At = 0.52, RightReach = 0, RightHand = v(0.95, 0.5, -0.9) },
	}, { Sounds = THROW }),
	ChainThrowLeft = clip(CHAIN_STAND, 0.72, {
		{
			At = 0,
			Turn = v(0, 32, 0),
			Chest = v(-6, 54, 0),
			LeftHand = v(-1.7, 0.3, 0.95),
			LeftBlade = v(-0.6, 0, 0.8).Unit,
			LeftReach = 1.5,
			RightFoot = v(0.55, 0, -1),
			LeftFoot = v(-0.6, 0, 0.9),
		},
		{
			At = 0.2,
			Ease = "Strike",
			Hips = v(0, -0.85, -0.5),
			Turn = v(0, -36, 0),
			Chest = v(-16, -54, 0),
			LeftHand = v(-0.3, 0.6, -2),
			LeftBlade = v(0, 0, -1),
			LeftReach = 13,
			RightHand = v(1.6, 0.4, 0.5),
			RightFoot = v(0.6, 0, 0.9),
			LeftFoot = v(-0.5, 0, -1.4),
		},
		{ At = 0.28, LeftReach = 15 },
		{ At = 0.52, LeftReach = 0.4, LeftHand = v(-0.95, 0.4, -0.8) },
	}, { Sounds = THROW }),
	-- Both blades wheel overhead, then come down on the floor together.
	ChainCrush = clip(CHAIN_STAND, 1.25, {
		{
			At = 0,
			Hips = v(0, -0.7, 0),
			Turn = v(0, 0, 0),
			Chest = v(4, 0, 0),
			RightHand = v(0.45, 2.45, -0.1),
			RightBlade = v(1, 0.15, 0).Unit,
			LeftHand = v(-0.45, 2.45, -0.1),
			LeftBlade = v(-1, 0.15, 0).Unit,
			RightReach = 2,
			LeftReach = 2,
			RightFoot = v(0.8, 0, 0.3),
			LeftFoot = v(-0.8, 0, -0.3),
		},
		{
			At = 0.46,
			Ease = "Even",
			Hips = v(0, 0.6, 0),
			Spin = v(0, 720, 0),
			RightReach = 6,
			LeftReach = 6,
			RightFoot = v(0.7, 0.9, 0.3),
			LeftFoot = v(-0.7, 1.2, -0.2),
		},
		{
			At = 0.62,
			Ease = "Strike",
			Hips = v(0, -1.2, -0.3),
			Chest = v(-40, 0, 0),
			RightHand = v(0.55, -0.4, -1.8),
			RightBlade = v(0.05, -0.22, -1).Unit,
			LeftHand = v(-0.55, -0.4, -1.8),
			LeftBlade = v(-0.05, -0.22, -1).Unit,
			RightReach = 8,
			LeftReach = 8,
			RightFoot = v(0.9, 0, 0.7),
			LeftFoot = v(-0.8, 0, -1.2),
		},
		{ At = 0.8 },
		{ At = 1.05, RightReach = 0, LeftReach = 0.6, Chest = v(-20, 0, 0) },
	}, {
		IsWholeBody = true,
		Sounds = {
			{ At = 0.02, Name = "ChainThrow" },
			{ At = 0.25, Name = "ChainThrow" },
			{ At = 0.55, Name = "SwordHeavy" },
		},
	}),
	-- A cyclone with a blade out on each side.
	ChainCyclone = clip(CHAIN_STAND, 1.6, {
		{
			At = 0,
			Hips = v(0, -1, 0),
			Turn = v(0, 0, 0),
			Chest = v(-12, -40, 0),
			RightHand = v(-0.5, 0.4, -1.4),
			RightBlade = v(-1, 0, -0.1).Unit,
			LeftHand = v(0.5, 0.1, -1.4),
			LeftBlade = v(1, 0, -0.1).Unit,
			LeftReach = 0,
			RightFoot = v(0.8, 0, 0.3),
			LeftFoot = v(-0.8, 0, -0.3),
		},
		{
			At = 0.25,
			Ease = "Strike",
			Hips = v(0, 1, 0),
			Chest = v(0, 0, 0),
			RightHand = v(2, 0.9, 0),
			RightBlade = v(1, 0.05, 0).Unit,
			LeftHand = v(-2, 0.9, 0),
			LeftBlade = v(-1, 0.05, 0).Unit,
			RightReach = 9,
			LeftReach = 9,
			RightFoot = v(0.4, 1.2, 0.2),
			LeftFoot = v(-0.4, 1.8, 0.3),
		},
		{ At = 1.12, Ease = "Even", Hips = v(0, 1.4, 0), Spin = v(0, 1440, 0) },
		{
			At = 1.3,
			Ease = "Strike",
			Hips = v(0, -1, 0),
			RightReach = 0,
			LeftReach = 0.6,
			RightHand = v(1.4, 1.1, -1),
			RightBlade = v(0.2, 0.8, -0.5).Unit,
			LeftHand = v(-1.5, -0.3, 0.5),
			RightFoot = v(0.8, 0, -0.9),
			LeftFoot = v(-0.8, 0, 0.9),
		},
		{ At = 1.4 },
	}, {
		IsWholeBody = true,
		Sounds = {
			{ At = 0.1, Name = "ChainThrow" },
			{ At = 0.38, Name = "ChainThrow" },
			{ At = 0.66, Name = "ChainThrow" },
			{ At = 0.94, Name = "ChainThrow" },
		},
	}),
	ChainInspect = clip(CHAIN_STAND, 2.7, {
		{
			At = 0,
			Hips = v(0, -0.1, 0),
			Turn = v(0, 0, 0),
			Chest = v(0, 0, 0),
			RightHand = v(0.5, 0.7, -1.45),
			RightBlade = v(-0.3, 0.9, -0.2).Unit,
			LeftHand = v(-0.5, 0.7, -1.45),
			LeftBlade = v(0.3, 0.9, -0.2).Unit,
			LeftReach = 0,
			RightFoot = v(0.6, 0, 0.15),
			LeftFoot = v(-0.6, 0, -0.15),
		},
		{ At = 0.55 },
		{
			At = 0.8,
			Hips = v(0, -0.5, 0),
			Chest = v(-6, 20, 0),
			RightHand = v(1.7, 0.9, -0.5),
			RightBlade = v(0.2, 0, -1).Unit,
			RightReach = 1.6,
			LeftHand = v(-1.2, -0.2, -0.9),
			LeftBlade = v(0.2, 0.7, -0.6).Unit,
		},
		{ At = 1.6, Ease = "Even", RightTwirl = -1440 },
		{ At = 1.75, RightReach = 0, RightHand = CHAIN_STAND.RightHand },
		{
			At = 2.35,
			Hips = CHAIN_STAND.Hips,
			Turn = CHAIN_STAND.Turn,
			Chest = CHAIN_STAND.Chest,
			RightBlade = CHAIN_STAND.RightBlade,
			LeftHand = CHAIN_STAND.LeftHand,
			LeftBlade = CHAIN_STAND.LeftBlade,
			LeftReach = CHAIN_STAND.LeftReach,
			RightFoot = CHAIN_STAND.RightFoot,
			LeftFoot = CHAIN_STAND.LeftFoot,
		},
	}, {
		IsQuiet = true,
		Sounds = { { At = 0.05, Name = "Unsheath" }, { At = 0.85, Name = "ChainThrow" } },
	}),
	-- The hand flies back off the string.
	BowRelease = clip(BOW_DRAWN, 0.5, {
		{ At = 0 },
		{
			At = 0.08,
			Ease = "Strike",
			Hips = v(0, -0.7, 0.3),
			Chest = v(4, -92, 0),
			RightHand = v(0.95, 1.1, 1.35),
			LeftHand = v(-0.15, 1.15, -1.9),
			LeftBlade = v(0.1, 0.95, -0.3).Unit,
		},
		{ At = 0.28 },
	}, { Sounds = { { At = 0, Name = "BowShot" } } }),
	-- Down on one knee with the bow on its side.
	BowTriple = clip(BOW_NOCKED, 0.95, {
		{
			At = 0,
			Hips = v(0, -0.4, 0),
			LeftBlade = v(1, 0.15, 0).Unit,
			LeftHand = v(-0.1, 0.4, -1.6),
			RightHand = v(0.7, 1.6, 0.55),
		},
		{ At = 0.12, RightHand = v(0.05, 0.55, -1.2) },
		{
			At = 0.36,
			Hips = v(0, -1.35, 0.25),
			Chest = v(-4, -80, 0),
			LeftHand = v(-0.1, 0.7, -1.95),
			RightHand = v(0.3, 0.75, 0.45),
			RightFoot = v(0.4, 0, 1.35),
			LeftFoot = v(-0.3, 0, -1.25),
		},
		{
			At = 0.46,
			Ease = "Strike",
			Hips = v(0, -1.25, 0.45),
			RightHand = v(1, 0.9, 1.25),
			LeftBlade = v(0.8, 0.55, 0).Unit,
		},
		{ At = 0.7 },
	}, {
		IsWholeBody = true,
		Sounds = { { At = 0.05, Name = "BowDraw" }, { At = 0.42, Name = "BowShot" } },
	}),
	-- A backflip, then straight up at the sky.
	BowRain = clip(BOW_NOCKED, 1.75, {
		{
			At = 0,
			Hips = v(0, -1.1, 0),
			Turn = v(0, -20, 0),
			Chest = v(-14, -20, 0),
			LeftHand = v(-0.9, 0.2, -1.2),
			RightHand = v(0.9, 0.2, -1),
		},
		{
			At = 0.42,
			Ease = "Even",
			Hips = v(0, 3, 0.6),
			Spin = v(360, 0, 0),
			RightFoot = v(0.5, 3.2, -0.6),
			LeftFoot = v(-0.5, 3.5, -0.3),
		},
		{
			At = 0.62,
			Hips = v(0, 3.2, 0.6),
			Turn = v(20, -60, 0),
			Chest = v(28, -66, 0),
			LeftHand = v(-0.1, 2.5, -1.2),
			LeftBlade = v(0.1, 0.5, 0.85).Unit,
			RightHand = v(0.1, 1.9, -0.7),
			RightFoot = v(0.5, 2.6, 0.7),
			LeftFoot = v(-0.4, 3.5, -0.3),
		},
		{ At = 0.86, RightHand = v(0.5, 0.75, 0.55) },
		{
			At = 0.95,
			Ease = "Strike",
			RightHand = v(1.2, 0.3, 1),
			LeftHand = v(-0.1, 2.6, -1.1),
		},
		{ At = 1.12 },
		{
			At = 1.34,
			Ease = "Strike",
			Hips = v(0, -1.1, 0.3),
			Turn = v(0, -30, 0),
			Chest = v(-18, -34, 0),
			LeftHand = v(-1, 0, -1.3),
			LeftBlade = v(0.5, 0.8, -0.2).Unit,
			RightHand = v(1.4, -0.5, 0.4),
			RightFoot = v(0.7, 0, 0.9),
			LeftFoot = v(-0.6, 0, -1),
		},
		{ At = 1.5 },
	}, {
		IsWholeBody = true,
		Sounds = { { At = 0.5, Name = "BowDraw" }, { At = 0.93, Name = "BowShot" } },
	}),
	BowInspect = clip(BOW_STAND, 2.6, {
		{
			At = 0,
			Hips = v(0, -0.1, 0),
			Turn = v(0, 0, 0),
			Chest = v(-2, 8, 0),
			LeftHand = v(-0.35, 0.55, -1.6),
			LeftBlade = v(0.85, 0.5, 0).Unit,
			RightHand = v(0.7, 0.45, -1.45),
			RightFoot = v(0.6, 0, 0.15),
			LeftFoot = v(-0.6, 0, -0.15),
		},
		{ At = 0.55 },
		{ At = 1.15, LeftTwirl = 360, LeftBlade = v(0.15, 0.98, 0).Unit },
		-- Back over the shoulder for an arrow.
		{ At = 1.5, RightHand = v(0.85, 1.9, 0.75), Chest = v(4, -14, 0) },
		{ At = 1.85, RightHand = v(0.2, 0.75, -1.3), LeftHand = v(-0.3, 0.8, -1.8) },
		{
			At = 2.35,
			Hips = BOW_STAND.Hips,
			Turn = BOW_STAND.Turn,
			Chest = BOW_STAND.Chest,
			LeftHand = BOW_STAND.LeftHand,
			LeftBlade = BOW_STAND.LeftBlade,
			RightHand = BOW_STAND.RightHand,
			RightFoot = BOW_STAND.RightFoot,
			LeftFoot = BOW_STAND.LeftFoot,
		},
	}, { IsQuiet = true, Sounds = { { At = 0.6, Name = "BowDraw" } } }),
}

Module.Clips = CLIPS

const INSPECTIONS: { [string]: string } = {
	EmberFrost = "KatanaInspect",
	ReaperChains = "ChainInspect",
	ThunderBow = "BowInspect",
}

--[[
	Returns the name of what a weapon's new owner does with it first.
]]
function Module.getInspection(weapon: string): string
	return INSPECTIONS[weapon]
end

local function ease(share: number, kind: Ease): number
	if kind == "Strike" then
		return 1 - (1 - share) ^ 3
	elseif kind == "Even" then
		return share
	end
	return share * share * (3 - 2 * share)
end

--[[
	Returns the pose of a clip some seconds in.
]]
function Module.sample(clipToSample: Clip, seconds: number): Pose
	local keys = clipToSample.Keys
	for index = 2, #keys do
		local to = keys[index]
		if seconds < to.At then
			local from = keys[index - 1]
			local share = math.clamp((seconds - from.At) / (to.At - from.At), 0, 1)
			return WeaponRig.mix(from.Pose, to.Pose, ease(share, to.Ease))
		end
	end
	return keys[#keys].Pose
end

return Module

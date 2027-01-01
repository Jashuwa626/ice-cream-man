--!strict

--[[
	The timeline of a box opening: hold it, set it down, peek, dig, nearly fall in, and
	come up with the prize. Only numbers, so the world, the corner of the screen, and the
	server all follow the same one.
]]

const BoxPoser = require("./BoxPoser")
const MysteryBoxModel = require("./MysteryBoxModel")

type Pose = BoxPoser.Pose
type Key = { At: number, Change: { [string]: number } }

const USUAL_HEIGHT = 3
-- No wider than a chest, so both arms go down beside it, and low enough to bend over.
const BOX_SCALE = 0.68
const SIDE = MysteryBoxModel.Size * BOX_SCALE / 2
const BOX_DISTANCE = 2.05
const HELD = Vector3.new(0, -1.25, -1.72)
const LID_ANGLE = math.rad(128)
const LID_SECONDS = 0.3
const LAND_SECONDS = 1
const OPEN_SECONDS = 1.6
const DIG_SECONDS = 2.9
const FALL_SECONDS = 4.3
const CLIMB_SECONDS = 5.1
const PULL_SECONDS = 5.5
const REVEAL_SECONDS = 6.1
const SECONDS = 8
const DIG_SPEED = 13

const STANDING: Pose = {
	Lean = 0,
	Waist = 0,
	Neck = 0,
	Twist = 0,
	Side = 0,
	Rise = 0,
	Reach = 0,
	RightX = 1.6,
	RightY = -0.95,
	RightZ = -0.15,
	RightOutside = 0,
	LeftX = -1.6,
	LeftY = -0.95,
	LeftZ = -0.15,
	LeftOutside = 0,
	Splay = 0.3,
	FootX = 0,
	FootY = 0,
	FootZ = 0,
	FootFlat = 1,
	Kick = 0,
}

local function hold(y: number, z: number): { [string]: number }
	return {
		RightX = SIDE,
		RightY = y,
		RightZ = z,
		RightOutside = 1.8,
		LeftX = -SIDE,
		LeftY = y,
		LeftZ = z,
		LeftOutside = 1.8,
	}
end

local function mix(first: { [string]: number }, second: { [string]: number }): { [string]: number }
	local mixed = table.clone(first)
	for name, value in second do
		mixed[name] = value
	end
	return mixed
end

-- Arms up beside the head, with the prize on the hands.
const CARRYING = {
	Lean = 3,
	Waist = 3,
	Neck = 16,
	RightX = 1,
	RightY = 3,
	RightZ = -0.1,
	LeftX = -1,
	LeftY = 3,
	LeftZ = -0.1,
}

-- Found by measuring seven avatars against the box. The body stands left of it while
-- the right arm digs, since shoulders are wider than the box.
const KEYS: { Key } = {
	{ At = 0, Change = mix(hold(-0.5, -1), { Lean = 5, Waist = 4, Reach = 0.15, Splay = 0 }) },
	{ At = 0.5, Change = mix(hold(-0.38, -1), { Lean = 8, Waist = 6, Reach = 0.17, Splay = 0 }) },
	{
		At = LAND_SECONDS,
		Change = mix(
			hold(-1.47, -1.5),
			{ Lean = -13, Waist = -9, Neck = 8, Rise = -0.15, Reach = 0.18, Splay = 0.14 }
		),
	},
	{
		At = 1.25,
		Change = {
			Lean = -6,
			RightX = 2.1,
			RightY = -0.8,
			RightZ = -0.8,
			LeftX = -2.1,
			LeftY = -0.8,
			LeftZ = -0.8,
		},
	},
	{ At = 1.45, Change = { Neck = -12 } },
	{
		At = 1.8,
		Change = {
			Lean = 6,
			Waist = 6,
			Neck = -14,
			RightX = 1.8,
			RightY = 0.9,
			RightZ = -0.8,
			LeftX = -1.8,
			LeftY = 0.9,
			LeftZ = -0.8,
		},
	},
	{
		At = 2.4,
		Change = {
			Lean = -22,
			Waist = -8,
			Neck = -8,
			Twist = 5,
			Side = -0.9,
			FootX = -0.9,
			RightX = 0.3,
			RightY = 0.3,
			RightZ = -1.9,
			LeftX = -2.6,
			LeftY = -0.7,
			LeftZ = -0.9,
			Splay = 0.6,
		},
	},
	{
		At = DIG_SECONDS,
		Change = {
			Lean = -43,
			Waist = -11,
			Neck = -9,
			Twist = 9,
			Side = -1.27,
			FootX = -1.09,
			RightX = 0.02,
			RightY = -1.69,
			RightZ = -2.2,
			LeftX = -2.9,
			LeftY = -0.8,
			LeftZ = -1.25,
			Splay = 1.2,
		},
	},
	{
		At = 4.1,
		Change = {
			Lean = -45,
			Waist = -11,
			Neck = -9,
			Twist = 9,
			Side = -1.27,
			FootX = -1.09,
			RightX = 0.02,
			RightY = -1.75,
			RightZ = -2.2,
			LeftX = -2.9,
			LeftY = -0.8,
			LeftZ = -1.25,
			Splay = 1.2,
		},
	},
	{
		At = 4.5,
		Change = {
			Lean = -77,
			Waist = 5,
			Neck = 10,
			Twist = 11,
			Side = -1.05,
			Rise = 0.72,
			Reach = -0.23,
			RightX = 0.18,
			RightY = -1.67,
			RightZ = -2.08,
			LeftX = -2.9,
			LeftY = -0.9,
			LeftZ = -2.15,
			Splay = 0,
			FootX = -1.05,
			FootY = 2,
			FootZ = 1.6,
			FootFlat = 0,
		},
	},
	{
		At = 5.1,
		Change = {
			Lean = -79,
			Waist = 5,
			Neck = 10,
			Twist = 11,
			Side = -1.05,
			Rise = 0.72,
			Reach = -0.23,
			RightX = 0.18,
			RightY = -1.67,
			RightZ = -2.08,
			LeftX = -2.9,
			LeftY = -0.9,
			LeftZ = -2.15,
			Splay = 0,
			FootX = -1.05,
			FootY = 2,
			FootZ = 1.6,
			FootFlat = 0,
		},
	},
	{
		At = 5.35,
		Change = {
			Lean = -30,
			Waist = -6,
			Neck = 4,
			Twist = 6,
			Side = -0.9,
			FootX = -0.9,
			Rise = 0.2,
			RightX = 0.3,
			RightY = 0.3,
			RightZ = -1.9,
			LeftX = -2.5,
			LeftY = -0.5,
			LeftZ = -0.9,
			FootY = 0.2,
			Splay = 0.6,
		},
	},
	{
		At = 5.65,
		Change = {
			Lean = 2,
			Neck = 10,
			Side = -0.3,
			FootX = -0.3,
			RightX = 1.7,
			RightY = 1.2,
			RightZ = -1.1,
			LeftX = -1.9,
			LeftY = 1.2,
			LeftZ = -1.1,
		},
	},
	{ At = REVEAL_SECONDS, Change = mix(CARRYING, { Rise = -0.12 }) },
	{ At = 6.35, Change = CARRYING },
	{ At = SECONDS, Change = CARRYING },
}

const POSES: { { At: number, Pose: { [string]: number } } } = {}
for _, key in KEYS do
	table.insert(POSES, { At = key.At, Pose = mix(STANDING :: any, key.Change) })
end

local Module = {}

Module.Seconds = SECONDS
Module.LandSeconds = LAND_SECONDS
Module.OpenSeconds = OPEN_SECONDS
Module.DigSeconds = DIG_SECONDS
Module.FallSeconds = FALL_SECONDS
Module.PullSeconds = PULL_SECONDS
-- The prize is up in the air from here on.
Module.RevealSeconds = REVEAL_SECONDS

--[[
	Returns how big the box is next to somebody with their middle this high above the
	floor. MysteryBoxModel.build takes it.
]]
function Module.getBoxScale(height: number): number
	return BOX_SCALE * height / USUAL_HEIGHT
end

--[[
	Returns where the box stands on the floor, from the middle of whoever opens it.
]]
function Module.getFloorSpot(height: number): CFrame
	return CFrame.new(0, -height, -BOX_DISTANCE * height / USUAL_HEIGHT)
end

local function ease(share: number): number
	return (1 - math.cos(math.clamp(share, 0, 1) * math.pi)) / 2
end

--[[
	Returns where the box is at a time and how far its lid is open.
]]
function Module.getBox(seconds: number, height: number): (CFrame, number)
	local held = CFrame.new(HELD * height / USUAL_HEIGHT)
	local lift = CFrame.new(0, ease(seconds / 0.5) * 0.15 * height / USUAL_HEIGHT, 0)
	local down = ease((seconds - 0.5) / (LAND_SECONDS - 0.5))
	local spot = (held * lift):Lerp(Module.getFloorSpot(height), down)
	local sinceOpen = math.max(seconds - OPEN_SECONDS, 0)
	local open = math.clamp(sinceOpen / LID_SECONDS, 0, 1)
	-- The lid swings past its stop once and settles.
	local swing = math.sin(sinceOpen * 14) * math.exp(-sinceOpen * 4) * 0.25
	return spot, (LID_ANGLE + swing) * open
end

--[[
	Returns the pose at a time, eased between the two around it.
]]
function Module.getPose(seconds: number): Pose
	local before = POSES[1]
	local mixed: any = POSES[#POSES].Pose
	for _, after in POSES do
		if after.At > seconds then
			local share = ease((seconds - before.At) / math.max(after.At - before.At, 0.001))
			mixed = {}
			for name, value in before.Pose do
				mixed[name] = value + (after.Pose[name] - value) * share
			end
			break
		end
		before = after
	end
	mixed = table.clone(mixed)
	if seconds > DIG_SECONDS and seconds < CLIMB_SECONDS then
		local dig = math.sin((seconds - DIG_SECONDS) * DIG_SPEED)
		mixed.RightX += dig * 0.09
		mixed.RightY += math.abs(dig) * 0.3
		mixed.Waist += dig * 2
	end
	if seconds > FALL_SECONDS + 0.1 and seconds < CLIMB_SECONDS then
		mixed.Kick = math.sin((seconds - FALL_SECONDS) * 17) * 0.45 * mixed.FootY / 2
	end
	return mixed
end

--[[
	Returns where the bottom of the prize is at a time, or nil while it is still in the
	box. It jumps out in front of the face and lands on both hands.
]]
function Module.getPrize(
	seconds: number,
	height: number,
	hands: { [string]: CFrame },
	sizes: { [string]: Vector3 }
): CFrame?
	local share = (seconds - PULL_SECONDS) / (REVEAL_SECONDS - PULL_SECONDS)
	if share < 0 then
		return nil
	end
	local top = 0
	local middle = Vector3.zero
	for _, side in { "Right", "Left" } do
		local hand = hands[`{side}Hand`]
		middle += hand.Position / 2
		top += (hand.Position.Y + sizes[`{side}Hand`].Y / 2) / 2
	end
	local goal = Vector3.new(0, top, middle.Z)
	if share >= 1 then
		return CFrame.new(goal)
	end
	local size = height / USUAL_HEIGHT
	local start = Vector3.new(0, 0.3 - USUAL_HEIGHT, -BOX_DISTANCE) * size
	goal = Vector3.new(0, 2.5, -0.1) * size
	-- Up first and back late, or it would go through the face.
	local across = start:Lerp(goal, share * share * share)
	local rise = start.Y + (goal.Y - start.Y) * math.sin(math.min(share * 1.35, 1) * math.pi / 2)
	local hop = math.sin(math.clamp((share - 0.45) / 0.55, 0, 1) * math.pi) * size
	return CFrame.new(across.X, rise + hop, across.Z)
		* CFrame.Angles(0, ease(share) * math.pi * 2, 0)
end

--[[
	Returns how big the prize is at a time: small enough for the box at first, then 1.
]]
function Module.getPrizeScale(seconds: number): number
	return 0.35 + 0.65 * ease((seconds - PULL_SECONDS) / (REVEAL_SECONDS - PULL_SECONDS))
end

return Module

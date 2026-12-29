--!strict

const BossTypes = require("./BossTypes")

type Rig = BossTypes.Rig

export type Hands = {
	-- Each as if it were the right one: X goes out from the body.
	Left: Vector3,
	Right: Vector3,
	Raised: Vector3,
	Slammed: Vector3,
	Spread: Vector3,
	Nod: number, -- radians, up when positive
	Tilt: number,
}

local Module = {}

-- From 0 to 1 and back, resting at both ends.
local function swing(now: number, seconds: number): number
	local wave = math.sin(now * math.pi * 2 / seconds) * 1.6
	return (math.clamp(wave, -1, 1) + 1) / 2
end

-- What each one does with its hands and head while nothing else happens.
const STANCES: { [BossTypes.Stance]: (Rig, number) -> (Vector3, Vector3, number, number) } = {
	-- Fists on the ground, shaking its head.
	Grump = function(rig: Rig, now: number)
		local huff = math.sin(now * 2.2)
		local fist = Vector3.new(rig.Shoulder.X + 9, 14 + huff, -19)
		return fist, fist - Vector3.yAxis * huff * 2, -0.08, math.sin(now * 3.1) * 0.05
	end,
	-- The hook up high, and the other hand sweeping over its crowd.
	Showman = function(rig: Rig, now: number)
		local sweep = swing(now, 6)
		local hook =
			Vector3.new(rig.Shoulder.X + 11, rig.Shoulder.Y + 8 + math.sin(now * 1.3) * 2, -20)
		local hand =
			Vector3.new(rig.Shoulder.X - 6 + sweep * 24, rig.Shoulder.Y - 12 + sweep * 6, -26)
		return hook, hand, 0.06, math.sin(now * 1.1) * 0.1
	end,
	-- One hand behind its back, and one that comes up to straighten its glasses.
	Schemer = function(rig: Rig, now: number)
		local lift = math.clamp(math.sin(now * 0.8) * 3 - 1.6, 0, 1)
		local low = Vector3.new(rig.Shoulder.X + 3, 27, -15)
		local glasses = Vector3.new(5.5, rig.Neck.Y + 1, rig.Neck.Z - 15)
		return Vector3.new(rig.Shoulder.X + 4, 26, 6), low:Lerp(glasses, lift), -0.05, 0.04
	end,
	-- A set of curls, then a pose for the crowd.
	Flexer = function(rig: Rig, now: number)
		local pose = swing(now, 13)
		local curl = swing(now, 1.9)
		local down = Vector3.new(rig.Shoulder.X + 8, 26, -20)
		local up = Vector3.new(rig.Shoulder.X + 7, rig.Shoulder.Y + 4, -21)
		local flexed = Vector3.new(rig.Shoulder.X + 9, rig.Shoulder.Y + 21, -6)
			+ Vector3.yAxis * math.sin(now * 7) * 0.7
		return down:Lerp(flexed, pose), down:Lerp(up, curl):Lerp(flexed, pose), 0.08, 0.06
	end,
	-- Hands that just hang there, swaying with each sigh.
	Moper = function(rig: Rig, now: number)
		local sway = math.sin(now * 0.7) * 2.5
		local hand = Vector3.new(rig.Shoulder.X + 3, 5, -10)
		return hand + Vector3.xAxis * sway,
			hand - Vector3.xAxis * sway,
			-0.2,
			math.sin(now * 0.7) * 0.07
	end,
	-- A scepter held out, and an open palm for everybody's worship.
	Tyrant = function(rig: Rig, now: number)
		local palm =
			Vector3.new(rig.Shoulder.X + 14, rig.Shoulder.Y - 10 + math.sin(now * 0.9) * 2, -23)
		local scepter = Vector3.new(rig.Shoulder.X + 6, rig.Shoulder.Y - 16, -24)
		return palm, scepter, 0.1, math.sin(now * 0.6) * 0.05
	end,
}

--[[
	Returns where a boss's hands and head want to be at a time.
]]
function Module.get(rig: Rig, now: number): Hands
	local left, right, nod, tilt = STANCES[rig.Stance](rig, now)
	local shoulder = rig.Shoulder
	return {
		Left = left,
		Right = right,
		Raised = shoulder + Vector3.new(5, 34, -12),
		Slammed = Vector3.new(shoulder.X + 2, 5, -36),
		Spread = shoulder + Vector3.new(27, 14, -12),
		Nod = nod,
		Tilt = tilt,
	}
end

return Module

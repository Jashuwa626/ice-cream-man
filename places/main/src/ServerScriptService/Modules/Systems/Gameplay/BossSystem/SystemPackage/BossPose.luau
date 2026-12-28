--!strict

const BossModelBuilder = require("./BossModelBuilder")
const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")

type Bone = BossModelBuilder.Bone

export type Moment = {
	Stage: BossTypes.Stage,
	Age: number, -- seconds into the stage
	Now: number, -- workspace server time
	Attack: BossTypes.Attack?, -- the last one it started
	-- Which way whoever it watches is, in radians from straight ahead.
	Heading: number,
	HurtShare: number, -- 1 right after a rocket, down to 0
}

const SUNK = 100
const RISE_FROM = 0.5
const RISE_TO = 3.4
const ROAR_FROM = 3.7
const ROAR_TO = 6.6
const REST_HAND = Vector3.new(40, 24, -14)
const RAISED_HAND = Vector3.new(31, 78, -12)
const SLAM_HAND = Vector3.new(27, 6, -40)
const SPREAD_HAND = Vector3.new(50, 60, -8)
const SHOULDER = Vector3.new(20, 37, 0)
const ARM_SHARES = { 0.12, 0.46, 0.76 }

local Module = {}

local function ease(share: number): number
	local clamped = math.clamp(share, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
end

-- Up over the first part of the warning, held, then down as it lands.
local function getStrike(age: number, landsAt: number): (number, number)
	local lift = ease(age / (landsAt * 0.6))
	local drop = ease((age - landsAt + 0.18) / 0.18)
	local back = ease((age - landsAt - 0.5) / 0.7)
	return lift * (1 - drop), drop * (1 - back)
end

--[[
	How wide open the mouth is at a moment of the entrance, from 0 to 1.
]]
function Module.getRoar(age: number): number
	return ease((age - ROAR_FROM) / 0.35) * (1 - ease((age - ROAR_TO + 0.4) / 0.4))
end

Module.RoarFrom = ROAR_FROM

--[[
	Returns where every bone is, from the middle of the foot.
]]
function Module.get(moment: Moment): { [string]: CFrame }
	local rest = BossModelBuilder.Rest
	local now = moment.Now
	local breath = math.sin(now * 1.7)
	local sway = math.sin(now * 0.9)
	local height = 0
	local roar = 0.12 + 0.08 * math.sin(now * 2.3)
	local lean = CFrame.identity
	local melt = 0
	local left = REST_HAND + Vector3.new(sway * 2, breath * 2, sway * 3)
	local right = REST_HAND + Vector3.new(-sway * 2, -breath * 2, -sway * 3)

	if moment.Stage == "Rising" then
		height = -SUNK * (1 - ease((moment.Age - RISE_FROM) / (RISE_TO - RISE_FROM)))
		roar = Module.getRoar(moment.Age)
		-- It climbs out with its arms up, and spreads them for the roar.
		local up = 1 - ease((moment.Age - RISE_TO + 0.5) / 0.6)
		left = left:Lerp(RAISED_HAND, up):Lerp(SPREAD_HAND, roar)
		right = right:Lerp(RAISED_HAND, up):Lerp(SPREAD_HAND, roar)
		lean = CFrame.Angles(roar * 0.14, 0, math.sin(now * 38) * 0.012 * roar)
	elseif moment.Stage == "Falling" then
		melt = ease(moment.Age / BossRules.FallSeconds)
		roar = 0.9 * (1 - melt)
		height = -SUNK * melt * melt
		lean = CFrame.Angles(math.sin(now * 5) * 0.05, 0, math.sin(now * 3.4) * 0.16 * (1 - melt))
		left = left:Lerp(RAISED_HAND, 1 - melt)
		right = right:Lerp(SPREAD_HAND, 1 - melt)
	elseif moment.Stage == "Scoop" then
		height = -SUNK
	else
		local attack = moment.Attack
		local age = if attack then now - attack.StartsAt else math.huge
		if attack and attack.Kind == "Slam" then
			local lift, drop = getStrike(age, BossRules.SlamWarning)
			left = left:Lerp(RAISED_HAND, lift):Lerp(SLAM_HAND, drop)
			right = right:Lerp(RAISED_HAND, lift):Lerp(SLAM_HAND, drop)
			lean = CFrame.Angles(lift * 0.1 - drop * 0.2, 0, 0)
			roar = math.max(roar, drop)
		elseif attack and attack.Kind == "Cones" then
			-- One arm calls them down.
			local lift, drop = getStrike(age, BossRules.ConeWarning * 0.7)
			right = right:Lerp(RAISED_HAND, lift):Lerp(SPREAD_HAND * Vector3.new(1, 0.7, 4), drop)
			lean = CFrame.Angles(0, drop * 0.12, 0)
			roar = math.max(roar, lift * 0.7)
		elseif attack and attack.Kind == "Beam" then
			local hold = ease(age / 0.6)
				* (1 - ease((age - BossRules.BeamWarning - BossRules.BeamSeconds) / 0.5))
			left = left:Lerp(SPREAD_HAND, hold)
			right = right:Lerp(SPREAD_HAND, hold)
			roar = math.max(roar, hold)
			lean = CFrame.Angles(hold * 0.06, 0, 0)
		end
		lean *= CFrame.Angles(
			moment.HurtShare * 0.07,
			0,
			math.sin(now * 40) * 0.02 * moment.HurtShare
		)
	end

	local base = CFrame.new(0, height, 0)
	local body = base * lean
	local bob = CFrame.new(0, breath * 0.7, 0)
	local squash = CFrame.new(0, -melt * 12, 0)
	local head = body * squash * bob * rest.Head * CFrame.Angles(roar * 0.12, moment.Heading, 0)
	local pose: { [string]: CFrame } = {
		Base = base * rest.Base,
		Belly = body * squash * bob * rest.Belly * CFrame.Angles(0, moment.Heading * 0.35, 0),
		Head = head,
		Jaw = head * CFrame.new(rest.Head.Position):Inverse() * rest.Jaw * CFrame.new(
			0,
			-roar * 4.6,
			0
		) * CFrame.Angles(-roar * 0.32, 0, 0),
	}
	local function placeArm(side: number, hand: Vector3, bones: { Bone })
		local mirrored = hand * Vector3.new(side, 1, 1)
		local from = SHOULDER * Vector3.new(side, 1, 1)
		for index, share in ARM_SHARES do
			local sag = Vector3.yAxis * math.sin(share * math.pi) * 5
			pose[bones[index]] = body * bob * CFrame.new(from:Lerp(mirrored, share) + sag)
		end
		-- The palm turns up as the hand goes up.
		local tilt = math.clamp((mirrored.Y - REST_HAND.Y) / 50, -0.4, 1.1)
		pose[bones[4]] = body * bob * CFrame.new(mirrored) * CFrame.Angles(tilt, 0, 0)
	end
	placeArm(-1, left, { "LeftArm1", "LeftArm2", "LeftArm3", "LeftHand" })
	placeArm(1, right, { "RightArm1", "RightArm2", "RightArm3", "RightHand" })
	return pose
end

return Module

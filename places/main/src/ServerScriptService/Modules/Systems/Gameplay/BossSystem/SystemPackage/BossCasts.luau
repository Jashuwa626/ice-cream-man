--!strict

const BossManners = require("./BossManners")
const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")
const MannerKit = require("./MannerKit")

type Attack = BossTypes.Attack
type Goal = BossManners.Goal
type Rig = BossTypes.Rig

-- Moves a seated boss for an attack: its age, when it ends, and the shared time.
type Cast = (goal: Goal, rig: Rig, age: number, ends: number, now: number) -> ()

const ease = MannerKit.ease

local Module = {}

-- Up over the first part of the warning, held, then down as it lands.
local function getStrike(age: number, landsAt: number): (number, number)
	local lift = ease(age / (landsAt * 0.6))
	local drop = ease((age - landsAt + 0.18) / 0.18)
	local back = ease((age - landsAt - 0.5) / 0.7)
	return lift * (1 - drop), drop * (1 - back)
end

local function getHold(age: number, from: number, to: number): number
	return ease((age - from) / 0.35) * (1 - ease((age - to) / 0.4))
end

local function getRaised(rig: Rig): Vector3
	return rig.Shoulder + Vector3.new(5, 30, -12)
end

const CASTS: { [BossTypes.Cast]: Cast } = {
	Throw = function(goal: Goal, rig: Rig, age: number)
		local lift, drop = getStrike(age, BossRules.ConeWarning * 0.45)
		goal.Right = goal.Right
			:Lerp(getRaised(rig) + Vector3.new(4, -4, 14), lift)
			:Lerp(rig.Shoulder + Vector3.new(-2, 0, -36), drop)
		goal.Left = goal.Left:Lerp(rig.Shoulder + Vector3.new(4, 0, -26), lift)
		goal.Lean += Vector3.new(lift * 0.16 - drop * 0.2, lift * -0.36 + drop * 0.34, 0)
		goal.Roar = math.max(goal.Roar, drop)
		goal.Haste = 22
	end,
	Shake = function(goal: Goal, rig: Rig, age: number, ends: number, now: number)
		-- Holding on to the armrests, it shakes its head until everything flies off.
		local hold = getHold(age, 0.2, ends - 0.3)
		local grip = MannerKit.getArmrest(rig)
		goal.Left = goal.Left:Lerp(grip, hold)
		goal.Right = goal.Right:Lerp(grip, hold)
		goal.Lean += Vector3.new(-0.14 * hold, 0, math.sin(now * 15) * 0.06 * hold)
		goal.Turn += math.sin(now * 15) * 0.75 * hold
		goal.Tilt += math.cos(now * 15) * 0.2 * hold
		goal.Nod -= 0.12 * hold
		goal.Roar = math.max(goal.Roar, 0.7 * hold)
		goal.Haste = 26
	end,
	Stomp = function(goal: Goal, rig: Rig, age: number)
		local lift, drop = getStrike(age, BossRules.SlamWarning)
		goal.RightFoot += Vector3.new(2, 20, -4) * lift
		goal.Left = goal.Left:Lerp(MannerKit.getArmrest(rig), lift)
		goal.Right = goal.Right:Lerp(getRaised(rig), lift * 0.8)
		goal.Lean += Vector3.new(lift * 0.16 - drop * 0.2, 0, 0)
		goal.Roar = math.max(goal.Roar, drop, lift * 0.5)
		goal.Haste = 24
		-- It should not have done that. Both hands go to the sore foot.
		local sore = getHold(age, BossRules.SlamWarning + 0.6, BossRules.SlamWarning + 2)
		if sore > 0 then
			goal.RightFoot += Vector3.new(0, 7 + math.sin(age * 20), 0) * sore
			local knee = MannerKit.getKnee(rig, 2) + Vector3.new(0, 3, -4)
			goal.Left = goal.Left:Lerp(knee * Vector3.new(-0.6, 1, 1), sore)
			goal.Right = goal.Right:Lerp(knee, sore)
			goal.Lean += Vector3.new(-0.12, 0, 0) * sore
			goal.Tilt += math.sin(age * 16) * 0.1 * sore
			goal.Roar = math.max(goal.Roar, 0.5 * sore)
		end
	end,
	Tantrum = function(goal: Goal, rig: Rig, age: number)
		-- Both feet, like a prince that was told no.
		local lift, drop = getStrike(age, BossRules.SlamWarning)
		goal.LeftFoot += Vector3.new(2, 21, -6) * lift
		goal.RightFoot += Vector3.new(2, 21, -6) * lift
		goal.Left = goal.Left:Lerp(MannerKit.getArmrest(rig), lift + drop)
		goal.Right = goal.Right:Lerp(MannerKit.getArmrest(rig), lift + drop)
		goal.Hips += Vector3.yAxis * lift * 3
		goal.Lean += Vector3.new(lift * 0.22 - drop * 0.24, 0, 0)
		goal.Tilt += math.sin(age * 22) * 0.08 * (lift + drop)
		goal.Roar = math.max(goal.Roar, drop, lift * 0.6)
		goal.Haste = 24
	end,
	Pound = function(goal: Goal, rig: Rig, age: number)
		local lift, drop = getStrike(age, BossRules.SlamWarning)
		local pounded = Vector3.new(rig.Shoulder.X - 8, 4, -33)
		goal.Left = goal.Left:Lerp(getRaised(rig), lift):Lerp(pounded, drop)
		goal.Right = goal.Right:Lerp(getRaised(rig), lift):Lerp(pounded, drop)
		goal.Hips += Vector3.yAxis * lift * 2
		goal.Lean += Vector3.new(lift * 0.16 - drop * 0.34, 0, 0)
		goal.Roar = math.max(goal.Roar, drop)
		goal.Haste = 24
	end,
	Strike = function(goal: Goal, rig: Rig, age: number)
		-- One hand falls on the armrest, as light as a petal.
		local lift, drop = getStrike(age, BossRules.SlamWarning)
		goal.Right = goal.Right
			:Lerp(getRaised(rig) + Vector3.new(6, 0, 4), lift)
			:Lerp(MannerKit.getArmrest(rig), drop)
		goal.Left = goal.Left:Lerp(rig.Shoulder + Vector3.new(12, -4, -14), lift)
		goal.Lean += Vector3.new(lift * 0.1 - drop * 0.12, lift * -0.16, 0)
		goal.Nod += lift * 0.1 - drop * 0.12
		goal.Roar = math.max(goal.Roar, drop * 0.5)
		goal.Haste = 22
	end,
	Snap = function(goal: Goal, rig: Rig, age: number)
		-- Two fingers. It does not even get up.
		local hold = getHold(age, 0, 1.3)
		local snap = math.max(1 - math.abs(age - 0.9) / 0.12, 0)
		goal.Right = goal.Right:Lerp(rig.Shoulder + Vector3.new(6, 10 + snap * 5, -20), hold)
		goal.Nod += 0.08 * hold
		goal.Tilt += 0.14 * hold
		goal.Haste = 18
	end,
	Conduct = function(goal: Goal, rig: Rig, age: number)
		-- The big spoon comes down like a baton, and the sky follows it.
		local lift, drop = getStrike(age, 0.7)
		goal.Right = goal.Right
			:Lerp(getRaised(rig), lift)
			:Lerp(rig.Shoulder + Vector3.new(0, -14, -28), drop)
		goal.Left = goal.Left:Lerp(MannerKit.getArmrest(rig), lift + drop)
		goal.Lean += Vector3.new(lift * 0.12 - drop * 0.12, 0, 0)
		goal.Nod += lift * 0.12
		goal.Haste = 20
	end,
	Glare = function(goal: Goal, rig: Rig, age: number, ends: number)
		local hold = getHold(age, 0.1, ends)
		local rest = MannerKit.getArmrest(rig)
		goal.Left = goal.Left:Lerp(rest, hold)
		goal.Right = goal.Right:Lerp(rest, hold)
		goal.Lean = goal.Lean:Lerp(Vector3.new(-0.2, 0, 0), hold)
		goal.Turn *= 1 - hold
		goal.Tilt *= 1 - hold
		goal.Nod -= 0.12 * hold
		goal.Haste = 12
	end,
	Slash = function(goal: Goal, rig: Rig, age: number, ends: number)
		-- The cutlass goes up to call the storm, and cuts down to let it go.
		local hold = getHold(age, 0.1, ends - 0.2)
		local cut = ease((age - BossRules.BeamWarning + 0.2) / 0.2)
			* (1 - ease((age - BossRules.BeamWarning - 0.5) / 0.6))
		local up = rig.Shoulder + Vector3.new(4 + math.sin(age * 1.6) * 6, 30, -10)
		goal.Right = goal.Right:Lerp(up, hold):Lerp(rig.Shoulder + Vector3.new(-6, -4, -36), cut)
		goal.Left = goal.Left:Lerp(MannerKit.getArmrest(rig), hold)
		goal.Lean += Vector3.new(0.12 * hold - 0.26 * cut, 0.2 * cut, 0)
		goal.Nod += 0.16 * hold - 0.12 * cut
		goal.Roar = math.max(goal.Roar, 0.6 * hold, cut)
		goal.Haste = 20
	end,
	Volley = function(goal: Goal, rig: Rig, age: number, ends: number, now: number)
		-- Scoops off both hands and from behind its back, one trick after another.
		local hold = getHold(age, 0.2, ends - 0.2)
		local beat = now * 9
		local left = rig.Shoulder + Vector3.new(6, 6 + math.sin(beat) * 15, -20)
		local right = rig.Shoulder + Vector3.new(6, 6 - math.sin(beat) * 15, -20)
		goal.Left = goal.Left:Lerp(left, hold)
		goal.Right = goal.Right:Lerp(right, hold)
		goal.Lean += Vector3.new(0.05, math.sin(beat) * 0.2, 0) * hold
		goal.Turn += math.sin(beat * 0.5) * 0.3 * hold
		goal.Roar = math.max(goal.Roar, 0.5 * hold)
		goal.Haste = 22
	end,
	Bloom = function(goal: Goal, rig: Rig, age: number, ends: number, now: number)
		-- It gathers nectar in both hands, then lets it rise like a fountain.
		local hold = getHold(age, 0, ends - 0.2)
		local rise = ease((age - BossRules.SprayWarning * 0.6) / 0.5)
		local wave = math.sin(now * 6) * 3 * rise
		local bowl = Vector3.new(3, 20, -20)
		local open = rig.Shoulder + Vector3.new(9, 18 + wave, -10)
		goal.Left = goal.Left:Lerp(bowl:Lerp(open, rise), hold)
		goal.Right = goal.Right:Lerp(bowl:Lerp(open, rise), hold)
		goal.Lean += Vector3.new(-0.12 + rise * 0.22, 0, 0) * hold
		goal.Nod += (-0.2 + rise * 0.36) * hold
		goal.Haste = 14
	end,
	Command = function(goal: Goal, rig: Rig, age: number, ends: number)
		-- The cloud goes where its hand goes.
		local hold = getHold(age, 0.1, ends - 0.2)
		local sweep = math.sin(age * 1.6)
		goal.Right = goal.Right:Lerp(rig.Shoulder + Vector3.new(6 + sweep * 10, 16, -20), hold)
		goal.Left = goal.Left:Lerp(rig.Shoulder + Vector3.new(12, -10, -12), hold)
		goal.Lean += Vector3.new(0.06, sweep * -0.14, 0) * hold
		goal.Turn += sweep * -0.2 * hold
		goal.Nod += 0.1 * hold
		goal.Haste = 10
	end,
	Clap = function(goal: Goal, rig: Rig, age: number, ends: number, now: number)
		-- Two claps, and the servants of the sky do the rest.
		local hold = getHold(age, 0, ends - 0.6)
		local clap = math.abs(math.sin(now * 7))
		local hands = Vector3.new(clap * 9 - 1, rig.Shoulder.Y - 2, -22)
		goal.Left = goal.Left:Lerp(hands, hold)
		goal.Right = goal.Right:Lerp(hands, hold)
		goal.Turn += -0.2 * hold
		goal.Nod += 0.12 * hold
		goal.Haste = 26
	end,
	Halo = function(goal: Goal, rig: Rig, age: number, ends: number, now: number)
		-- It rises off its seat, with the light of every star between its hands.
		local hold = getHold(age, 0.1, ends - 0.3)
		goal.Left = goal.Left:Lerp(rig.Shoulder + Vector3.new(7, 24, -8), hold)
		goal.Right = goal.Right:Lerp(rig.Shoulder + Vector3.new(7, 24, -8), hold)
		goal.Hips += Vector3.yAxis * (9 + math.sin(now * 2.4) * 1.6) * hold
		goal.LeftFoot += Vector3.new(0, 7, 6) * hold
		goal.RightFoot += Vector3.new(0, 5, 8) * hold
		goal.Lean = goal.Lean:Lerp(Vector3.new(0.12, 0, 0), hold)
		goal.Tilt *= 1 - hold
		goal.Nod += 0.16 * hold
		goal.Roar = math.max(goal.Roar, 0.3 * hold)
		goal.Flow += Vector3.new(-0.18, 0, math.sin(now * 3) * 0.2) * hold
		goal.Haste = 10
	end,
}

--[[
	Moves a seated boss through one of its attacks.
]]
function Module.act(goal: Goal, rig: Rig, attack: Attack, now: number)
	local ends = BossRules.getEnd(attack) - attack.StartsAt
	CASTS[attack.Cast](goal, rig, now - attack.StartsAt, ends, now)
end

return Module

--!strict

const BossTypes = require("./BossTypes")

type Attack = BossTypes.Attack

local Module = {}

-- Studs for each unit the bosses were sculpted in.
Module.Scale = 0.55
-- How high an ankle is off the ground, in those units.
Module.AnkleHeight = 6
-- How far out each wrist is when a boss holds up a newspaper.
Module.PaperReach = 26.5
-- How far the top of the page leans away from its reader, in radians.
Module.PaperLean = 0.24

-- How high an armrest is over the seat, in those units.
Module.ArmrestHeight = 13

Module.EntranceSeconds = 11
Module.EmoteFrom = 2.2 -- seconds into the entrance
Module.EmoteTo = 5.8
Module.TurnedAt = 6.5
Module.ArrivedAt = 9.3
Module.RestSeconds = 5 -- after each round of attacks
Module.RageSeconds = 2 -- after its health falls past a half
Module.WeakShare = 0.25 -- of its health, when it starts to wear out
Module.TauntSeconds = 1.5 -- after a runner goes down
Module.FallSeconds = 7.2
Module.FlingAt = 0.55 -- seconds into the fall
Module.FlightSeconds = 3.2
-- The prize comes down last, after every coin.
Module.PrizeDropsAt = 5.2
Module.PrizeLandsAt = 6.4
-- After this long the prize goes to the nearest runner.
Module.ScoopSeconds = 15
Module.ScoopReach = 8

Module.ConeWarning = 1.6
Module.ConeRadius = 8
Module.ConeStandSeconds = 9
Module.ConeDamage = 28

Module.BeamWarning = 1.4
Module.BeamSeconds = 4.6
Module.BeamRadius = 6.5
Module.BeamDamage = 24

-- Long enough to walk out of a crack's way from its middle twice over.
Module.SlamWarning = 1.7
Module.SlamSpeed = 60
Module.SlamReach = 215
Module.SlamWidth = 11 -- of each crack
Module.SlamDepth = 6 -- of the wave that runs along it
Module.SlamDamage = 22

Module.SprayWarning = 1.5
Module.SpraySeconds = 2.4 -- from the first drop to the last
Module.SprayRadius = 4.5
Module.SprayDamage = 14

-- Long enough to walk out of the middle of a lane.
Module.StripeWarning = 1.9
Module.StripeGap = 1.6 -- until the lanes between them
Module.StripeSeconds = 0.35
Module.StripeDamage = 22

-- A player lands a rocket about every four seconds, and now and then an ultimate or a
-- critical hit on top, so any number of them wins in
-- about half a minute. Bots on the team add little, so they count for nothing.
const BASE_HEALTH = 11
const HEALTH_PER_PLAYER = 10
Module.BotShare = 0.2 -- of what a player's hit takes

-- How hard and how often a boss hits, against one player and against many.
const LEAST_PRESSURE = 0.8
const PRESSURE_PER_PLAYER = 0.08
const MOST_PRESSURE = 1.2
const FIGHT_SECONDS = 90

const CRACK_SPREAD = math.rad(150) -- the fan a slam makes, facing the crest
-- How far the fan may close or open so that a crack goes through a runner.
const NARROWEST_FAN = 0.85
const WIDEST_FAN = 1.1

--[[
	Returns how much health a boss gets against a number of real players, in rockets.
	The challenge of its map makes it tougher or weaker.
]]
function Module.getHealth(players: number, challenge: number): number
	return (BASE_HEALTH + HEALTH_PER_PLAYER * players) * challenge
end

--[[
	Returns the share of its usual harm a boss does against a number of real players.
	It rests longer by as much as it goes easy on them.
]]
function Module.getPressure(players: number): number
	return math.min(LEAST_PRESSURE + PRESSURE_PER_PLAYER * math.max(players - 1, 0), MOST_PRESSURE)
end

--[[
	Returns how long the runners have from the end of the entrance until the driver wins.
]]
function Module.getFightSeconds(challenge: number): number
	return FIGHT_SECONDS * math.max(challenge, 1)
end

--[[
	Returns which way each crack of a slam runs, from left to right, in radians from
	straight ahead. Both sides mirror each other, and one crack passes as near to the
	aim as the fan allows.
]]
function Module.getCrackAngles(count: number, aim: number): { number }
	local step = CRACK_SPREAD / (count - 1)
	local middle = (count + 1) / 2
	local best = step
	local bestMiss = math.huge
	for crack = math.floor(middle) + 1, count do
		local place = crack - middle
		local fitted = math.clamp(math.abs(aim) / place, step * NARROWEST_FAN, step * WIDEST_FAN)
		local miss = math.abs(fitted * place - math.abs(aim))
		if miss < bestMiss then
			best = fitted
			bestMiss = miss
		end
	end
	local angles: { number } = {}
	for crack = 1, count do
		table.insert(angles, (crack - middle) * best)
	end
	return angles
end

--[[
	Returns how much each hit counts. It grows as players go down, so the last one
	standing still has a chance.
]]
function Module.getDamageShare(startedWith: number, alive: number): number
	return Module.getHealth(startedWith, 1) / Module.getHealth(math.clamp(alive, 0, startedWith), 1)
end

--[[
	Returns how high the hips of a seated boss are over the foot of its throne, in the
	units it was sculpted in.
]]
function Module.getSeat(rig: BossTypes.Rig): number
	return rig.Leg / 2 + Module.AnkleHeight + 2
end

--[[
	Returns when one of the drops of a spray lands.
]]
function Module.getDropTime(attack: Attack, drop: number): number
	return attack.StartsAt
		+ Module.SprayWarning
		+ Module.SpraySeconds * (drop - 1) / math.max(#attack.Spots - 1, 1)
end

--[[
	Returns the first and the second time stripes hit.
]]
function Module.getStripeTimes(attack: Attack): (number, number)
	local first = attack.StartsAt + Module.StripeWarning
	return first, first + Module.StripeGap
end

--[[
	Returns how wide each lane is. Every other one is safe.
]]
function Module.getLaneWidth(attack: Attack): number
	return math.abs(attack.Spots[2].X - attack.Spots[1].X) / 2
end

--[[
	Whether a position is in one of the lanes that stripes hit first.
]]
function Module.isInLane(attack: Attack, position: Vector3): boolean
	local lane = math.round((position.X - attack.Spots[1].X) / Module.getLaneWidth(attack))
	return lane % 2 == 0
end

--[[
	Returns when an attack is over.
]]
function Module.getEnd(attack: Attack): number
	if attack.Kind == "Cones" then
		return attack.StartsAt + Module.ConeWarning
	elseif attack.Kind == "Beam" then
		return attack.StartsAt + Module.BeamWarning + Module.BeamSeconds
	elseif attack.Kind == "Spray" then
		return attack.StartsAt + Module.SprayWarning + Module.SpraySeconds
	elseif attack.Kind == "Stripes" then
		local _, second = Module.getStripeTimes(attack)
		return second + Module.StripeSeconds
	end
	return attack.StartsAt + Module.SlamWarning + Module.SlamReach / Module.SlamSpeed
end

--[[
	Returns where a beam burns the floor at a time, or nil while it does not.
]]
function Module.getBeamSpot(attack: Attack, now: number): Vector3?
	local share = (now - attack.StartsAt - Module.BeamWarning) / Module.BeamSeconds
	if share < 0 or share > 1 then
		return nil
	end
	return attack.Spots[1]:Lerp(attack.Spots[2], share)
end

--[[
	Returns how far a slam's waves have run at a time, or nil while there is none.
]]
function Module.getSlamReach(attack: Attack, now: number): number?
	local reach = (now - attack.StartsAt - Module.SlamWarning) * Module.SlamSpeed
	if reach < 0 or reach > Module.SlamReach then
		return nil
	end
	return reach
end

--[[
	Returns how far along one of a slam's cracks a position is, and how far beside its
	middle, to the right.
]]
function Module.getPlaceOnCrack(attack: Attack, crack: number, position: Vector3): (number, number)
	const FLAT = Vector3.new(1, 0, 1)
	local along = ((attack.Spots[crack + 1] - attack.Spots[1]) * FLAT).Unit
	local offset = (position - attack.Spots[1]) * FLAT
	return offset:Dot(along), offset:Dot(along:Cross(Vector3.yAxis))
end

--[[
	Whether an attack hurts somebody between two moments.
]]
function Module.isHit(attack: Attack, position: Vector3, from: number, to: number): boolean
	local function getGap(spot: Vector3): number
		return ((position - spot) * Vector3.new(1, 0, 1)).Magnitude
	end
	if attack.Kind == "Cones" then
		local landsAt = attack.StartsAt + Module.ConeWarning
		if landsAt <= from or landsAt > to then
			return false
		end
		for _, spot in attack.Spots do
			if getGap(spot) < Module.ConeRadius then
				return true
			end
		end
		return false
	elseif attack.Kind == "Beam" then
		local spot = Module.getBeamSpot(attack, to)
		return spot ~= nil and getGap(spot) < Module.BeamRadius
	elseif attack.Kind == "Spray" then
		for drop, spot in attack.Spots do
			local landsAt = Module.getDropTime(attack, drop)
			if landsAt > from and landsAt <= to and getGap(spot) < Module.SprayRadius then
				return true
			end
		end
		return false
	elseif attack.Kind == "Stripes" then
		local first, second = Module.getStripeTimes(attack)
		local isFirst = to >= first and from < first + Module.StripeSeconds
		local isSecond = to >= second and from < second + Module.StripeSeconds
		local isInLane = Module.isInLane(attack, position)
		return isFirst and isInLane or isSecond and not isInLane
	end
	local reach = Module.getSlamReach(attack, to)
	if not reach then
		return false
	end
	for crack = 1, #attack.Spots - 1 do
		local along, beside = Module.getPlaceOnCrack(attack, crack, position)
		if
			math.abs(along - reach) < Module.SlamDepth / 2
			and math.abs(beside) < Module.SlamWidth / 2
		then
			return true
		end
	end
	return false
end

return Module

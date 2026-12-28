--!strict

const BossTypes = require("./BossTypes")

type Attack = BossTypes.Attack

local Module = {}

Module.RiseSeconds = 7
Module.FallSeconds = 5
-- After this long the prize goes to the nearest runner.
Module.ScoopSeconds = 15
Module.ScoopReach = 8

Module.ConeWarning = 1.6
Module.ConeRadius = 8
Module.ConeStandSeconds = 9
Module.ConeDamage = 28

Module.BeamWarning = 1.4
Module.BeamSeconds = 3.6
Module.BeamRadius = 6.5
Module.BeamDamage = 24

-- Long enough to walk out of a crack's way from its middle twice over.
Module.SlamWarning = 1.7
Module.SlamSpeed = 60
Module.SlamReach = 165
Module.SlamWidth = 11 -- of each crack
Module.SlamDepth = 6 -- of the wave that runs along it
Module.SlamDamage = 22

const BASE_HEALTH = 10
const HEALTH_PER_RUNNER = 11

--[[
	Returns how much health a boss gets against a number of runners, in rockets.
]]
function Module.getHealth(runners: number): number
	return BASE_HEALTH + HEALTH_PER_RUNNER * runners
end

--[[
	Returns how much a rocket takes off. It grows as runners go down, so the last one
	standing still has a chance.
]]
function Module.getRocketDamage(startedWith: number, alive: number, isGolden: boolean): number
	local share = Module.getHealth(startedWith)
		/ Module.getHealth(math.clamp(alive, 1, startedWith))
	return share * (if isGolden then 2 else 1)
end

--[[
	Returns when an attack is over.
]]
function Module.getEnd(attack: Attack): number
	if attack.Kind == "Cones" then
		return attack.StartsAt + Module.ConeWarning
	elseif attack.Kind == "Beam" then
		return attack.StartsAt + Module.BeamWarning + Module.BeamSeconds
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

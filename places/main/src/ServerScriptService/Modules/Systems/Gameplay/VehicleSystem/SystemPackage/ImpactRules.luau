--!strict

export type Impact = {
	-- The runner's root relative to the truck's center, facing -Z.
	LocalPosition: Vector3,
	-- The truck's velocity in its own space.
	LocalVelocity: Vector3,
	TruckSize: Vector3,
	TopSpeed: number, -- the fastest the truck can go where it is heading
	IsAirborne: boolean,
}

const ROOT_TO_FEET = 3
const ROOT_TO_HEAD = 2
const RUNNER_REACH = 1.7
-- Feet this far below the roof still count as landing on it.
const ROOF_FORGIVENESS = 1

-- Shares of the truck's top speed. Full speed starts a little early, since
-- steering always costs some.
const HARMLESS_SHARE = 0.25
const FULL_SHARE = 0.95
const LETHAL_DAMAGE = 1000
-- Just under full speed, out of a runner's 100.
const MOST_DAMAGE = 90
const GRAZE_DAMAGE = 15
const AIRBORNE_SHARE = 0.45

local Module = {}

function Module.isTouching(impact: Impact): boolean
	local position = impact.LocalPosition
	local half = impact.TruckSize / 2
	return math.abs(position.X) <= half.X + RUNNER_REACH
		and math.abs(position.Z) <= half.Z + RUNNER_REACH
		and position.Y - ROOT_TO_FEET < half.Y - ROOF_FORGIVENESS
		and position.Y + ROOT_TO_HEAD > -half.Y - 1
end

--[[
	Returns the damage a touching truck deals. A hit at full speed is always
	lethal. Below that it grows with the speed, and a jump takes away over half.
	Sliding past only grazes.
]]
function Module.getDamage(impact: Impact): number
	local position = impact.LocalPosition
	local velocity = impact.LocalVelocity
	local half = impact.TruckSize / 2

	local isAtSide = math.abs(position.Z) < half.Z - 1 and math.abs(position.X) > half.X - 1
	local closingSpeed = if isAtSide
		then velocity.X * math.sign(position.X)
		else velocity.Z * math.sign(position.Z)

	local share = closingSpeed / impact.TopSpeed
	if share >= FULL_SHARE then
		return LETHAL_DAMAGE
	end
	local strength = math.max((share - HARMLESS_SHARE) / (FULL_SHARE - HARMLESS_SHARE), 0)
	local damage = strength * MOST_DAMAGE
	if isAtSide and velocity.Magnitude > HARMLESS_SHARE * impact.TopSpeed then
		damage = math.max(damage, GRAZE_DAMAGE)
	end
	return if impact.IsAirborne then damage * AIRBORNE_SHARE else damage
end

return Module

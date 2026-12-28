--!strict

export type Impact = {
	-- The runner's root relative to the truck's center, facing -Z.
	LocalPosition: Vector3,
	-- The truck's velocity in its own space.
	LocalVelocity: Vector3,
	TruckSize: Vector3,
	IsAirborne: boolean,
}

const ROOT_TO_FEET = 3
const ROOT_TO_HEAD = 2
const RUNNER_REACH = 1.7
-- Feet this far below the roof still count as landing on it.
const ROOF_FORGIVENESS = 1

const HARMLESS_SPEED = 20
const LETHAL_SPEED = 48
const MAX_DAMAGE = 110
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
	Returns the damage a touching truck deals: lethal head-on at speed, a graze
	along its side, and under half for a runner who jumped in time.
]]
function Module.getDamage(impact: Impact): number
	local position = impact.LocalPosition
	local velocity = impact.LocalVelocity
	local half = impact.TruckSize / 2

	local isAtSide = math.abs(position.Z) < half.Z - 1 and math.abs(position.X) > half.X - 1
	local closingSpeed = if isAtSide
		then velocity.X * math.sign(position.X)
		else velocity.Z * math.sign(position.Z)

	local strength =
		math.clamp((closingSpeed - HARMLESS_SPEED) / (LETHAL_SPEED - HARMLESS_SPEED), 0, 1)
	local damage = strength * MAX_DAMAGE
	if isAtSide and velocity.Magnitude > HARMLESS_SPEED then
		damage = math.max(damage, GRAZE_DAMAGE)
	end
	return if impact.IsAirborne then damage * AIRBORNE_SHARE else damage
end

return Module

--!strict

-- Real sound is so fast that a truck would barely change pitch, so here it is
-- slower and the swing is easy to hear.
const SOUND_SPEED = 240 -- studs a second
const LOWEST_PITCH = 0.75
const HIGHEST_PITCH = 1.4

local Module = {}

--[[
	Returns what to multiply a sound's pitch by, from how fast its source and the
	listener close in on each other. A negative speed means they move apart.
]]
function Module.getPitch(closingSpeed: number): number
	-- Kept below the speed of sound, where the formula breaks down.
	local speed = math.min(closingSpeed, SOUND_SPEED * 0.9)
	return math.clamp(SOUND_SPEED / (SOUND_SPEED - speed), LOWEST_PITCH, HIGHEST_PITCH)
end

--[[
	Returns how fast a source and a listener close in on each other.
]]
function Module.getClosingSpeed(
	source: Vector3,
	sourceVelocity: Vector3,
	listener: Vector3,
	listenerVelocity: Vector3
): number
	local offset = listener - source
	if offset.Magnitude < 1 then
		return 0
	end
	return (sourceVelocity - listenerVelocity):Dot(offset.Unit)
end

return Module

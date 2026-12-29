--!strict

const ROOT_HEIGHT = 3 -- from a standing runner's feet to their middle
const STEP_HEIGHT = 2.5 -- how far off the ground feet can be
const COUNT = 3
const NEAREST = 15 -- studs from the middle of the truck, clear of its nose
const FARTHEST = 21
const WOBBLE = math.rad(22) -- either way from an even spread

local Module = {}

Module.StepRadius = 3
Module.TossSeconds = 0.7
Module.TossGap = 0.18 -- between one mine and the next
Module.ArmSeconds = 0.35 -- from the landing to the beep
Module.FuseSeconds = 0.45 -- from the step to the blast

--[[
	Whether a runner's middle, seen from a mine on the ground, is over it.
]]
function Module.isStepping(offset: Vector3): boolean
	return (offset * Vector3.new(1, 0, 1)).Magnitude <= Module.StepRadius
		and math.abs(offset.Y - ROOT_HEIGHT) <= STEP_HEIGHT
end

--[[
	Returns where the mines land around a truck that faces -Z: one ahead and one off
	each back corner, never quite the same twice. Roll gives numbers from 0 to 1.
]]
function Module.getLandings(roll: () -> number): { Vector3 }
	local landings: { Vector3 } = {}
	for index = 0, COUNT - 1 do
		local angle = index / COUNT * math.pi * 2 + (roll() * 2 - 1) * WOBBLE
		local distance = NEAREST + roll() * (FARTHEST - NEAREST)
		table.insert(landings, Vector3.new(math.sin(angle), 0, -math.cos(angle)) * distance)
	end
	return landings
end

return Module

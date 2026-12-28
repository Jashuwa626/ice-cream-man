--!strict

const WIRE_HEIGHT = 1.3
const ROOT_HEIGHT = 3 -- from a standing runner's feet to their middle
const WIRE_REACH = 1.5 -- studs either side of the wire

local Module = {}

Module.WireHeight = WIRE_HEIGHT
-- How far apart the mines lie, and so how much of the road each one's wire
-- covers.
-- Three in a row leave a way around on every road.
Module.Spacing = 14

--[[
	Whether a runner touches a mine's wire. The offset runs from the mine to the
	runner's middle: across the road, up from it, and along it.
]]
function Module.isTripping(offset: Vector3): boolean
	return math.abs(offset.X) <= Module.Spacing / 2
		and math.abs(offset.Z) <= WIRE_REACH
		and offset.Y > 0
		and offset.Y - ROOT_HEIGHT < WIRE_HEIGHT
end

return Module

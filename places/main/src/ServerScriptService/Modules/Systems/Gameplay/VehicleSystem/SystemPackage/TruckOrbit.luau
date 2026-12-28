--!strict

-- Seconds without looking around before the view swings back behind the truck.
const REST_SECONDS = 1.5
const RETURN_RESPONSE = 3.5
-- How far the view tips from its usual height, in radians. Lower than this it
-- would dip into the road.
const LOWEST_PITCH = -0.3
const HIGHEST_PITCH = 0.75

local TruckOrbit = {}
TruckOrbit.__index = TruckOrbit

type TruckOrbitData = {
	Yaw: number, -- radians from straight behind, between -pi and pi
	Pitch: number,
	_RestedFor: number,
}

export type TruckOrbit = typeof(setmetatable({} :: TruckOrbitData, TruckOrbit))

local Module = {}

--[[
	Keeps how far a driver has turned the view around the truck.
]]
function Module.new(): TruckOrbit
	return setmetatable({ Yaw = 0, Pitch = 0, _RestedFor = 0 } :: TruckOrbitData, TruckOrbit)
end

--[[
	Turns the view, all the way around if wanted. Turning by nothing holds it in
	place.
]]
function TruckOrbit.Turn(self: TruckOrbit, yaw: number, pitch: number)
	-- Staying within half a turn makes the way back the short one.
	self.Yaw = (self.Yaw + yaw + math.pi) % (math.pi * 2) - math.pi
	self.Pitch = math.clamp(self.Pitch + pitch, LOWEST_PITCH, HIGHEST_PITCH)
	self._RestedFor = 0
end

--[[
	Swings the view back once the driver has stopped looking around. A parked
	truck keeps it where it is.
]]
function TruckOrbit.Update(self: TruckOrbit, deltaTime: number, isMoving: boolean)
	self._RestedFor += deltaTime
	if isMoving and self._RestedFor > REST_SECONDS then
		local left = math.exp(-RETURN_RESPONSE * deltaTime)
		self.Yaw *= left
		self.Pitch *= left
	end
end

return Module

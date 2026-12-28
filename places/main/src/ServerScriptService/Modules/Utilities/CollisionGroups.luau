--!strict

const PhysicsService = game:GetService("PhysicsService")

const GROUPS = { "Truck", "Driver", "Runner", "RunnerWall", "TruckWall", "TruckGuard" }

const SEPARATED_PAIRS = {
	{ "Driver", "Default" },
	{ "Driver", "Truck" },
	{ "Driver", "Driver" },
	{ "Driver", "Runner" },
	{ "Driver", "RunnerWall" },
	{ "Runner", "Runner" },
	-- A hit is worked out from where both are. If the truck pushed bodies too, it
	-- could squeeze one through a wall.
	{ "Runner", "Truck" },
	{ "RunnerWall", "Default" },
	{ "RunnerWall", "Truck" },
	{ "TruckGuard", "Default" },
	{ "TruckGuard", "Runner" },
	{ "TruckGuard", "Driver" },
	{ "TruckWall", "Default" },
	{ "TruckWall", "Runner" },
	{ "TruckWall", "Driver" },
}

local Module = {}

local isRegistered = false

--[[
	Sets up the game's collision groups. Any system that assigns one calls this
	first, and only the first call does anything.
]]
function Module.register()
	if isRegistered then
		return
	end
	isRegistered = true
	for _, group in GROUPS do
		PhysicsService:RegisterCollisionGroup(group)
	end
	for _, pair in SEPARATED_PAIRS do
		PhysicsService:CollisionGroupSetCollidable(pair[1], pair[2], false)
	end
end

return Module

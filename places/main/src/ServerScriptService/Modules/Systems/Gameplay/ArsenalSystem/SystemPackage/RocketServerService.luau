--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const RocketAim = require("./RocketAim")

export type Blast = {
	Position: Vector3,
	IsGolden: boolean,
	ByPlayer: Player?,
}

type Rocket = {
	Id: number,
	Position: Vector3,
	Velocity: Vector3,
	Travelled: number,
	IsGolden: boolean,
	ByPlayer: Player?,
	Target: BasePart?, -- what it turns toward
}

const LONGEST_TRIP = 700
-- A rocket passing this close to a target goes off, which forgives the delay
-- between a shooter's screen and the server.
const FUSE_DISTANCE = 4

local Module = {}

local rockets: { Rocket } = {}
local nextId = 0
local blastHandlers: { (blast: Blast) -> () } = {}
local getTargets: () -> { BasePart } = function()
	return {}
end
local getWorld: () -> Instance? = function()
	return nil
end

-- Returns how far along this step the rocket meets a target, or nil.
local function getTargetDistance(rocket: Rocket, step: Vector3): number?
	local length = step.Magnitude
	local direction = step.Unit
	local nearest: number? = nil
	for _, target in getTargets() do
		local along = math.clamp((target.Position - rocket.Position):Dot(direction), 0, length)
		local point = rocket.Position + direction * along
		local gap = (target:GetClosestPointOnSurface(point) - point).Magnitude
		if gap <= FUSE_DISTANCE and (not nearest or along < nearest) then
			nearest = along
		end
	end
	return nearest
end

local function explode(rocket: Rocket, position: Vector3)
	ReplicatedStorage.Remotes.Rocket:FireAllClients(rocket.Id)
	ReplicatedStorage.Remotes.Effect:FireAllClients("RocketBlast", position)
	local blast: Blast = {
		Position = position,
		IsGolden = rocket.IsGolden,
		ByPlayer = rocket.ByPlayer,
	}
	for _, handler in blastHandlers do
		handler(blast)
	end
end

local function step(deltaTime: number)
	local world = getWorld()
	for index = #rockets, 1, -1 do
		local rocket = rockets[index]
		local target = rocket.Target
		if target and target.Parent then
			rocket.Velocity =
				RocketAim.steer(rocket.Velocity, rocket.Position, target.Position, deltaTime)
		end
		local offset = rocket.Velocity * deltaTime
		local wall = Module:Raycast(rocket.Position, offset)
		local targetDistance = getTargetDistance(rocket, offset)
		local isBlocked = wall ~= nil and (not targetDistance or wall.Distance < targetDistance)
		rocket.Travelled += offset.Magnitude
		local isSpent = rocket.Travelled > LONGEST_TRIP or not world
		if wall and isBlocked or targetDistance or isSpent then
			local reach = if wall and isBlocked then wall.Distance else targetDistance or 0
			table.remove(rockets, index)
			explode(rocket, rocket.Position + offset.Unit * math.max(reach - 0.2, 0))
		else
			rocket.Position += offset
		end
	end
end

--[[
	Looks for a wall of the map along a line.
]]
function Module:Raycast(origin: Vector3, offset: Vector3): RaycastResult?
	local world = getWorld()
	if not world then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { world }
	params.RespectCanCollide = true
	return workspace:Raycast(origin, offset, params)
end

--[[
	Fires a rocket, which turns toward its target if it has one.
]]
function Module:Fire(
	origin: Vector3,
	velocity: Vector3,
	isGolden: boolean,
	byPlayer: Player?,
	target: BasePart?
)
	nextId += 1
	table.insert(rockets, {
		Id = nextId,
		Position = origin,
		Velocity = velocity,
		Travelled = 0,
		IsGolden = isGolden,
		ByPlayer = byPlayer,
		Target = target,
	})
	ReplicatedStorage.Remotes.Rocket:FireAllClients(nextId, origin, velocity, isGolden, target)
end

function Module:OnBlast(handler: (blast: Blast) -> ())
	table.insert(blastHandlers, handler)
end

--[[
	Sets what stops a rocket: a folder of walls, and parts to go off beside.
]]
function Module:SetWorld(newGetWorld: () -> Instance?, newGetTargets: () -> { BasePart })
	getWorld = newGetWorld
	getTargets = newGetTargets
end

function Module:Init()
	RunService.Heartbeat:Connect(step)
end

return Module

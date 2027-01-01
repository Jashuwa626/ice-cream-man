--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

-- How wide a blast reaches, and what it takes off a boss, in rockets, and off a truck.
export type Power = { Radius: number, BossDamage: number, TruckDamage: number }

-- What a shot ran into itself, which splash never has.
export type DirectHit = { Part: BasePart, Position: Vector3, Direction: Vector3 }

export type Blast = {
	Position: Vector3,
	IsGolden: boolean,
	ByPlayer: Player?,
	Power: Power,
	Direct: DirectHit?, -- nil too for a shot that can do no critical hits
	OnHit: (() -> ())?, -- for whoever finds that it hit something to call
}

export type FireOptions = {
	Origin: Vector3,
	Velocity: Vector3,
	Power: Power,
	IsGolden: boolean,
	ByPlayer: Player?,
	Look: string?, -- nil looks like a rocket
	Roll: number?, -- degrees the look leans
	FuseSeconds: number?, -- sticks first, and goes off after this long
	CanCrit: boolean?,
	IsFinisher: boolean?, -- the last shot of an ultimate, which ends it with a bang
	OnHit: (() -> ())?,
}

type Rocket = {
	Id: number,
	Position: Vector3,
	Velocity: Vector3,
	Travelled: number,
	Options: FireOptions,
	Direct: DirectHit?,
	Stuck: { To: BasePart?, Offset: Vector3, Until: number }?,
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

-- Returns how far along this step the rocket meets a target, and which one, or nil.
local function getTargetDistance(rocket: Rocket, step: Vector3): (number?, BasePart?)
	local length = step.Magnitude
	local direction = step.Unit
	local nearest: number? = nil
	local nearestTarget: BasePart? = nil
	for _, target in getTargets() do
		local along = math.clamp((target.Position - rocket.Position):Dot(direction), 0, length)
		local point = rocket.Position + direction * along
		local gap = (target:GetClosestPointOnSurface(point) - point).Magnitude
		if gap <= FUSE_DISTANCE and (not nearest or along < nearest) then
			nearest = along
			nearestTarget = target
		end
	end
	return nearest, nearestTarget
end

local function explode(rocket: Rocket, position: Vector3)
	const options = rocket.Options
	const effect = if options.Look then options.Look .. "Hit" else "RocketBlast"
	ReplicatedStorage.Remotes.Rocket:FireAllClients(rocket.Id)
	ReplicatedStorage.Remotes.Effect:FireAllClients(effect, position)
	if options.IsFinisher then
		ReplicatedStorage.Remotes.Effect:FireAllClients("UltimateFinish", position)
	end
	local blast: Blast = {
		Position = position,
		IsGolden = options.IsGolden,
		ByPlayer = options.ByPlayer,
		Power = options.Power,
		Direct = if options.CanCrit then rocket.Direct else nil,
		OnHit = options.OnHit,
	}
	for _, handler in blastHandlers do
		handler(blast)
	end
end

local function stick(rocket: Rocket, position: Vector3, to: BasePart?, seconds: number)
	rocket.Position = position
	rocket.Stuck = {
		To = to,
		Offset = if to then to.CFrame:PointToObjectSpace(position) else position,
		Until = os.clock() + seconds,
	}
	ReplicatedStorage.Remotes.Rocket:FireAllClients(rocket.Id, {
		Origin = position,
		Velocity = rocket.Velocity,
		StuckTo = to,
		IsStuck = true,
		Look = rocket.Options.Look,
	})
end

-- Returns whether it went off.
local function wait(rocket: Rocket): boolean
	local stuck = rocket.Stuck
	if not stuck then
		return false
	end
	local to = stuck.To
	if to and to.Parent then
		rocket.Position = to.CFrame * stuck.Offset
	end
	if os.clock() < stuck.Until then
		return false
	end
	explode(rocket, rocket.Position)
	return true
end

local function step(deltaTime: number)
	local world = getWorld()
	for index = #rockets, 1, -1 do
		local rocket = rockets[index]
		if rocket.Stuck then
			if wait(rocket) then
				table.remove(rockets, index)
			end
			continue
		end
		local offset = rocket.Velocity * deltaTime
		local wall = Module:Raycast(rocket.Position, offset)
		local targetDistance, hitTarget = getTargetDistance(rocket, offset)
		local isBlocked = wall ~= nil and (not targetDistance or wall.Distance < targetDistance)
		rocket.Travelled += offset.Magnitude
		local isSpent = rocket.Travelled > LONGEST_TRIP or not world
		if wall and isBlocked or targetDistance or isSpent then
			local reach = if wall and isBlocked then wall.Distance else targetDistance or 0
			local spot = rocket.Position + offset.Unit * math.max(reach - 0.2, 0)
			local part = if wall and isBlocked then wall.Instance else hitTarget
			if part and part:IsA("BasePart") then
				rocket.Direct = { Part = part, Position = spot, Direction = offset.Unit }
			end
			local fuse = rocket.Options.FuseSeconds
			if fuse and not isSpent then
				stick(rocket, spot, if isBlocked then nil else hitTarget, fuse :: number)
			else
				table.remove(rockets, index)
				explode(rocket, spot)
			end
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
	Fires a rocket, which flies straight on.
]]
function Module:Fire(options: FireOptions)
	nextId += 1
	table.insert(rockets, {
		Id = nextId,
		Position = options.Origin,
		Velocity = options.Velocity,
		Travelled = 0,
		Options = options,
		Direct = nil,
	})
	ReplicatedStorage.Remotes.Rocket:FireAllClients(nextId, {
		Origin = options.Origin,
		Velocity = options.Velocity,
		IsGolden = options.IsGolden,
		Look = options.Look,
		Roll = options.Roll,
	})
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

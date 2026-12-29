--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

-- What the server says about one in the air, or one that just stuck.
type Flight = {
	Origin: Vector3,
	Velocity: Vector3,
	IsGolden: boolean?,
	Look: string?,
	Roll: number?,
	IsStuck: boolean?,
	StuckTo: BasePart?,
}

-- Something else that flies like a rocket. Its parts are welded to an anchored root.
export type Look = {
	Model: Model,
	Root: BasePart,
	SpinSpeed: number?, -- radians a second around the way it flies
	FlipSpeed: number?, -- and end over end
	Sway: number?, -- radians it rocks to each side
	-- Runs every frame. Seconds start over once it sticks.
	Animate: ((seconds: number, isStuck: boolean) -> ())?,
	Launch: ((frame: CFrame) -> ())?,
}

type Rocket = {
	Parts: { { Part: Part, Offset: CFrame } },
	Look: Look?,
	Roll: number,
	Stuck: { To: BasePart?, Offset: CFrame }?,
	Position: Vector3,
	Velocity: Vector3,
	StartedAt: number,
	SincePuff: number,
}

const LONGEST_SECONDS = 7
const PUFF_SECONDS = 0.035
const SWAY_SPEED = 13
const RED = Color3.fromRGB(226, 72, 62)
const WHITE = Color3.fromRGB(250, 240, 220)
const GOLD = Color3.fromRGB(255, 205, 84)

local Module = {}

local rockets: { [number]: Rocket? } = {}
local lookBuilders: { [string]: (() -> Look)? } = {}
local trailHandlers: { (position: Vector3) -> () } = {}
local firedHandlers: { (position: Vector3) -> () } = {}

local function remove(id: number)
	local rocket = rockets[id]
	rockets[id] = nil
	if rocket then
		for _, piece in rocket.Parts do
			piece.Part:Destroy()
		end
		if rocket.Look then
			rocket.Look.Model:Destroy()
		end
	end
end

local function buildRocket(isGolden: boolean): { { Part: Part, Offset: CFrame } }
	local pieces = {}
	local function add(part: Part, offset: CFrame)
		part.Parent = workspace
		table.insert(pieces, { Part = part, Offset = offset })
	end
	const ahead = CFrame.Angles(math.rad(-90), 0, 0)
	const body = Shapes.column("Rocket", 1.6, 3, CFrame.identity, if isGolden then GOLD else WHITE)
	-- A column stands along its own X axis.
	add(body, CFrame.Angles(0, math.rad(90), 0))
	add(Shapes.cone("Rocket", 1.6, 1.9, CFrame.identity, RED), CFrame.new(0, 0, -2.4) * ahead)
	for fin = 0, 3 do
		add(
			Shapes.block("Rocket", Vector3.new(0.26, 1.3, 1.4), CFrame.identity, RED),
			CFrame.Angles(0, 0, fin * math.pi / 2) * CFrame.new(0, 1.2, 1.2)
		)
	end
	return pieces
end

local function stick(rocket: Rocket, flight: Flight)
	local frame = CFrame.lookAlong(flight.Origin, flight.Velocity)
	local to = flight.StuckTo
	rocket.Position = flight.Origin
	rocket.StartedAt = os.clock()
	rocket.Stuck = {
		To = to,
		Offset = if to then to.CFrame:ToObjectSpace(frame) else frame,
	}
end

local function onRocket(id: number, flight: Flight?)
	local flying = rockets[id]
	if flight and flight.IsStuck and flying then
		stick(flying, flight)
		return
	end
	remove(id)
	if not flight then
		return
	end
	local build = flight.Look and lookBuilders[flight.Look]
	local look = if build then build() else nil
	if look then
		local frame = CFrame.lookAlong(flight.Origin, flight.Velocity)
		-- Its welds only hold in the world, so out here every part has to move.
		look.Model:PivotTo(frame)
		look.Model.Parent = workspace
		if look.Launch then
			look.Launch(frame)
		end
	end
	rockets[id] = {
		Parts = if look then {} else buildRocket(flight.IsGolden == true),
		Look = look,
		Roll = math.rad(flight.Roll or 0),
		Position = flight.Origin,
		Velocity = flight.Velocity,
		StartedAt = os.clock(),
		SincePuff = 0,
	}
	if look then
		return
	end
	for _, handler in firedHandlers do
		handler(flight.Origin)
	end
end

local function place(rocket: Rocket)
	local seconds = os.clock() - rocket.StartedAt
	local stuck = rocket.Stuck
	local look = rocket.Look
	local frame: CFrame
	if stuck then
		local to = stuck.To
		frame = if to and to.Parent then to.CFrame * stuck.Offset else stuck.Offset
	else
		frame = CFrame.lookAlong(rocket.Position, rocket.Velocity)
	end
	if look then
		local spin = if stuck then 0 else seconds * (look.SpinSpeed or 0)
		local flip = if stuck then 0 else seconds * (look.FlipSpeed or 0)
		local sway = if stuck then 0 else math.sin(seconds * SWAY_SPEED) * (look.Sway or 0)
		look.Root.CFrame = frame
			* CFrame.Angles(0, 0, rocket.Roll + spin + sway)
			* CFrame.Angles(flip, 0, 0)
		if look.Animate then
			look.Animate(seconds, stuck ~= nil)
		end
		return
	end
	frame *= CFrame.Angles(0, 0, seconds * 9)
	for _, piece in rocket.Parts do
		piece.Part.CFrame = frame * piece.Offset
	end
	if rocket.SincePuff > PUFF_SECONDS then
		rocket.SincePuff = 0
		for _, handler in trailHandlers do
			handler(frame * Vector3.new(0, 0, 2.5))
		end
	end
end

local function update(deltaTime: number)
	for id, rocket in rockets do
		if not rocket or os.clock() - rocket.StartedAt > LONGEST_SECONDS then
			remove(id)
			continue
		end
		if not rocket.Stuck then
			rocket.Position += rocket.Velocity * deltaTime
			rocket.SincePuff += deltaTime
		end
		place(rocket)
	end
end

--[[
	Gives a kind of shot a look of its own in place of a rocket.
]]
function Module:RegisterLook(name: string, builder: () -> Look)
	lookBuilders[name] = builder
end

--[[
	Calls a handler along a rocket's path, for smoke.
]]
function Module:OnTrail(handler: (position: Vector3) -> ())
	table.insert(trailHandlers, handler)
end

function Module:OnFired(handler: (position: Vector3) -> ())
	table.insert(firedHandlers, handler)
end

function Module:Init()
	ReplicatedStorage.Remotes.Rocket.OnClientEvent:Connect(onRocket)
	RunService.PreRender:Connect(update)
end

return Module

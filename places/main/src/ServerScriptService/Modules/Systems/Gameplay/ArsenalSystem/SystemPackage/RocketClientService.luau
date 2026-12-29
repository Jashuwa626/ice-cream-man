--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const RocketAim = require("./RocketAim")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Rocket = {
	Parts: { { Part: Part, Offset: CFrame } },
	Position: Vector3,
	Velocity: Vector3,
	StartedAt: number,
	SincePuff: number,
	Target: BasePart?,
}

const LONGEST_SECONDS = 7
const PUFF_SECONDS = 0.035
const RED = Color3.fromRGB(226, 72, 62)
const WHITE = Color3.fromRGB(250, 240, 220)
const GOLD = Color3.fromRGB(255, 205, 84)

local Module = {}

local rockets: { [number]: Rocket? } = {}
local trailHandlers: { (position: Vector3) -> () } = {}
local firedHandlers: { (position: Vector3) -> () } = {}

local function remove(id: number)
	local rocket = rockets[id]
	rockets[id] = nil
	if rocket then
		for _, piece in rocket.Parts do
			piece.Part:Destroy()
		end
	end
end

local function build(isGolden: boolean): { { Part: Part, Offset: CFrame } }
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

local function onRocket(
	id: number,
	origin: Vector3?,
	velocity: Vector3?,
	isGolden: boolean?,
	target: BasePart?
)
	remove(id)
	if not origin or not velocity then
		return
	end
	rockets[id] = {
		Parts = build(isGolden == true),
		Position = origin,
		Velocity = velocity,
		StartedAt = os.clock(),
		SincePuff = 0,
		Target = target,
	}
	for _, handler in firedHandlers do
		handler(origin)
	end
end

local function update(deltaTime: number)
	for id, rocket in rockets do
		if not rocket or os.clock() - rocket.StartedAt > LONGEST_SECONDS then
			remove(id)
			continue
		end
		local target = rocket.Target
		-- The same turn the server gives it.
		if target and target.Parent then
			rocket.Velocity =
				RocketAim.steer(rocket.Velocity, rocket.Position, target.Position, deltaTime)
		end
		rocket.Position += rocket.Velocity * deltaTime
		local spin = CFrame.Angles(0, 0, os.clock() * 9)
		local frame = CFrame.lookAlong(rocket.Position, rocket.Velocity) * spin
		for _, piece in rocket.Parts do
			piece.Part.CFrame = frame * piece.Offset
		end
		rocket.SincePuff += deltaTime
		if rocket.SincePuff > PUFF_SECONDS then
			rocket.SincePuff = 0
			for _, handler in trailHandlers do
				handler(frame * Vector3.new(0, 0, 2.5))
			end
		end
	end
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

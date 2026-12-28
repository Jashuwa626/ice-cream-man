--!strict

const RunService = game:GetService("RunService")

const RocketServerService = require("./RocketServerService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Missile = {
	Body: Part,
	Model: Model,
	Direction: Vector3,
	Target: BasePart?,
	EndsAt: number,
	OnBlast: (position: Vector3) -> (),
}

const SPEED = 50
-- Slow enough to turn that a runner who cuts sideways late can slip it.
const TURN_RATE = 1.5 -- radians per second
const FLIGHT_SECONDS = 4.5
const FUSE_DISTANCE = 4
const RED = Color3.fromRGB(226, 62, 58)
const CREAM = Color3.fromRGB(252, 242, 222)
const DARK = Color3.fromRGB(48, 44, 56)
const FLAME = Color3.fromRGB(255, 150, 60)
const SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local Module = {}

local missiles: { Missile } = {}
local canChase = function(_target: BasePart): boolean
	return true
end

local function addTrail(body: Part)
	local tail = Instance.new("Attachment")
	tail.Position = Vector3.new(0, 0, 2.4)
	tail.Parent = body
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(FLAME, CREAM)
	smoke.LightEmission = 0.4
	smoke.Size = NumberSequence.new(1, 2.4)
	smoke.Transparency = NumberSequence.new(0.2, 1)
	smoke.Lifetime = NumberRange.new(0.5, 0.8)
	smoke.Speed = NumberRange.new(1, 3)
	smoke.Rate = 45
	smoke.Parent = tail
	local light = Instance.new("PointLight")
	light.Color = FLAME
	light.Range = 16
	light.Brightness = 2
	light.Parent = tail
end

-- A red-tipped cartoon missile with a single eye on its nose, for seeking.
local function build(cframe: CFrame): (Model, Part)
	local model = Instance.new("Model")
	model.Name = "Missile"
	local body = Shapes.block("Body", Vector3.new(1.3, 1.3, 3.4), cframe, CREAM)
	body.Parent = model
	model.PrimaryPart = body
	local function add(part: BasePart)
		part.Anchored = false
		part.Massless = true
		Shapes.weld(part, body)
		part.Parent = model
	end
	local ahead = CFrame.Angles(math.rad(-90), 0, 0)
	add(Shapes.cone("Nose", 1.8, 1.7, cframe * CFrame.new(0, 0, -2.5) * ahead, RED))
	add(Shapes.block("Band", Vector3.new(1.42, 1.42, 0.5), cframe * CFrame.new(0, 0, -0.7), RED))
	for fin = 0, 3 do
		local turn = CFrame.Angles(0, 0, math.rad(45 + fin * 90))
		add(
			Shapes.block(
				"Fin",
				Vector3.new(0.24, 1.2, 1.3),
				cframe * turn * CFrame.new(0, 1.1, 1.2),
				RED
			)
		)
	end
	for _, side in { -1, 1 } do
		local eye = cframe * CFrame.new(side * 0.68, 0.25, -1.3)
		add(Shapes.block("Eye", Vector3.new(0.1, 0.6, 0.6), eye, DARK))
	end
	return model, body
end

local function turnToward(from: Vector3, to: Vector3, most: number): Vector3
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1))
	return if angle < 0.001 then to else from:Lerp(to, math.min(most / angle, 1)).Unit
end

local function finish(index: number, position: Vector3)
	local missile = missiles[index]
	table.remove(missiles, index)
	missile.Model:Destroy()
	missile.OnBlast(position)
end

local function step(deltaTime: number)
	for index = #missiles, 1, -1 do
		local missile = missiles[index]
		local position = missile.Body.Position
		local target = missile.Target
		if target and (not target:IsDescendantOf(workspace) or not canChase(target)) then
			missile.Target = nil
			target = nil
		end
		if target then
			local offset = target.Position - position
			if offset.Magnitude < FUSE_DISTANCE then
				finish(index, position)
				continue
			end
			missile.Direction = turnToward(missile.Direction, offset.Unit, TURN_RATE * deltaTime)
		end
		local travel = missile.Direction * SPEED * deltaTime
		local wall = RocketServerService:Raycast(position, travel + missile.Direction * 2)
		if wall or os.clock() > missile.EndsAt then
			finish(index, if wall then wall.Position + wall.Normal else position)
			continue
		end
		-- Moved by physics, so it glides on every screen.
		missile.Body.AssemblyLinearVelocity = missile.Direction * SPEED
		local steer = missile.Body:FindFirstChildOfClass("AlignOrientation")
		if steer then
			steer.CFrame = CFrame.lookAlong(Vector3.zero, missile.Direction)
		end
	end
end

--[[
	Fires a missile that steers after a target, or flies straight without one. The
	handler runs where it goes off.
]]
function Module:Fire(cframe: CFrame, target: BasePart?, onBlast: (position: Vector3) -> ())
	local model, body = build(cframe)
	addTrail(body)
	local aim = Instance.new("Attachment")
	aim.Parent = body
	local steer = Instance.new("AlignOrientation")
	steer.Mode = Enum.OrientationAlignmentMode.OneAttachment
	steer.Attachment0 = aim
	steer.RigidityEnabled = true
	steer.CFrame = cframe.Rotation
	steer.Parent = body
	body.Anchored = false
	model.Parent = workspace
	body:SetNetworkOwner(nil)
	table.insert(missiles, {
		Body = body,
		Model = model,
		Direction = cframe.LookVector,
		Target = target,
		EndsAt = os.clock() + FLIGHT_SECONDS,
		OnBlast = onBlast,
	})
end

function Module:Clear()
	for _, missile in missiles do
		missile.Model:Destroy()
	end
	table.clear(missiles)
end

--[[
	Sets which targets a missile keeps after. It flies straight on once it loses
	one.
]]
function Module:SetChaseRule(rule: (target: BasePart) -> boolean)
	canChase = rule
end

function Module:Init()
	RunService.Heartbeat:Connect(step)
end

return Module

--!strict

const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type Hydrant = {
	Model: Model,
	Home: CFrame,
	Water: ParticleEmitter,
	BrokenUntil: number,
}

const RED = Color3.fromRGB(232, 66, 60)
const YELLOW = Color3.fromRGB(255, 205, 84)
const WATER = Color3.fromRGB(150, 222, 255)
const FOAM = Color3.fromRGB(235, 250, 255)

const HIT_RANGE = 5
const HIT_SPEED = 8
const SPOUT_SECONDS = 9
const RETURN_SECONDS = 14
const PUFF_SECONDS = 0.18
-- Out of each shop's doorway, and spread up the street.
const DOOR_OFFSET = 21

const STREET_MAPS: { [string]: boolean? } = { SunnyPier = true, SanFrancisco = true }

local Module = {}

local hydrants: { Hydrant } = {}
local sincePuff = 0

local function build(folder: Instance, home: CFrame): Hydrant
	local model = Instance.new("Model")
	model.Name = "Hydrant"
	local function addRing(diameter: number, height: number, middle: number, color: Color3)
		Shapes.column("Ring", diameter, height, home * CFrame.new(0, middle, 0), color).Parent =
			model
	end
	addRing(2.2, 0.5, 0.25, YELLOW)
	addRing(1.6, 2.4, 1.5, RED)
	addRing(2, 0.4, 2.7, YELLOW)
	Shapes.puff("Dome", Vector3.new(1.7, 1.5, 1.7), home * CFrame.new(0, 3, 0), RED).Parent = model
	for _, side in { -1, 1 } do
		Shapes.puff("Cap", Vector3.one * 0.9, home * CFrame.new(side, 1.9, 0), YELLOW).Parent =
			model
	end
	model.WorldPivot = home
	model.Parent = folder

	local pipe = Shapes.column("Pipe", 1.2, 0.4, home * CFrame.new(0, 0.1, 0), YELLOW)
	local water = Instance.new("ParticleEmitter")
	water.Texture = "rbxasset://textures/particles/smoke_main.dds"
	water.Color = ColorSequence.new(FOAM, WATER)
	water.Size = NumberSequence.new(1.4, 3.6)
	water.Transparency = NumberSequence.new(0.1, 1)
	water.Lifetime = NumberRange.new(1.2, 1.7)
	water.Speed = NumberRange.new(34, 42)
	water.Acceleration = Vector3.yAxis * -46
	water.SpreadAngle = Vector2.new(9, 9)
	water.EmissionDirection = Enum.NormalId.Top
	water.Rate = 90
	water.LightEmission = 0.3
	water.Enabled = false
	local mouth = Instance.new("Attachment")
	mouth.WorldCFrame = home
	mouth.Parent = pipe
	water.Parent = mouth
	pipe.Parent = folder
	return { Model = model, Home = home, Water = water, BrokenUntil = 0 }
end

local function burst(hydrant: Hydrant)
	hydrant.BrokenUntil = os.clock() + RETURN_SECONDS
	hydrant.Water.Enabled = true
	playSound("Bonk", hydrant.Home.Position)
	playSound("Water", hydrant.Home.Position)
	BurstClientService:Pop(hydrant.Home.Position, { WATER, FOAM }, 14, 14)
	BurstClientService:Word(hydrant.Home.Position + Vector3.yAxis * 6, "SPLOOSH!", WATER, 1.3)

	local flight = Instance.new("CFrameValue")
	flight.Value = hydrant.Home
	flight.Changed:Connect(function(cframe)
		hydrant.Model:PivotTo(cframe)
	end)
	local peak = hydrant.Home * CFrame.new(0, 60, 0) * CFrame.Angles(5, 2, 7)
	local tween = TweenService:Create(
		flight,
		TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Value = peak }
	)
	tween:Play()
	task.delay(1.1, function()
		hydrant.Model:PivotTo(hydrant.Home - Vector3.yAxis * 30)
	end)
	task.delay(SPOUT_SECONDS, function()
		hydrant.Water.Enabled = false
	end)
	task.delay(RETURN_SECONDS, function()
		flight:Destroy()
		hydrant.Model:PivotTo(hydrant.Home)
		playSound("Pop", hydrant.Home.Position)
	end)
end

local function update(deltaTime: number)
	sincePuff += deltaTime
	local isPuffDue = sincePuff > PUFF_SECONDS
	if isPuffDue then
		sincePuff = 0
	end
	local truck = workspace:FindFirstChild("Truck")
	local chassis = truck and truck:FindFirstChild("Chassis")
	for _, hydrant in hydrants do
		if hydrant.Water.Enabled and isPuffDue then
			BurstClientService:Pop(
				hydrant.Home.Position + Vector3.yAxis * 22,
				{ WATER, FOAM },
				2,
				9
			)
		end
		if
			chassis
			and chassis:IsA("BasePart")
			and os.clock() > hydrant.BrokenUntil
			and chassis.AssemblyLinearVelocity.Magnitude > HIT_SPEED
		then
			local spot = hydrant.Home.Position + Vector3.yAxis * 1.5
			if (chassis:GetClosestPointOnSurface(spot) - spot).Magnitude < HIT_RANGE then
				burst(hydrant)
			end
		end
	end
end

local function onHillAdded(hill: Instance)
	table.clear(hydrants)
	if not STREET_MAPS[tostring(hill:GetAttribute("MapId"))] then
		return
	end
	for _, cubby in HillLayout.getCubbies() do
		local across = cubby.Side * (HillLayout.getRoadWidth() / 2 + 1.7)
		local spot = HillLayout.toWorld(across, HillLayout.CurbHeight, cubby.Distance + DOOR_OFFSET)
		table.insert(hydrants, build(hill, CFrame.new(spot)))
	end
end

function Module:Start()
	workspace.ChildAdded:Connect(function(child)
		if child.Name == "Hill" then
			onHillAdded(child)
		end
	end)
	local hill = workspace:FindFirstChild("Hill")
	if hill then
		onHillAdded(hill)
	end
	RunService.Heartbeat:Connect(update)
end

return Module

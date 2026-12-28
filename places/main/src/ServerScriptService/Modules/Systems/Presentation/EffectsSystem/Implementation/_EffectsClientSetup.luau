--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const BurstClientService = require("../SystemPackage/BurstClientService")
const GrappleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/GrappleClientService"
)
const KnockoutClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/KnockoutClientService"
)
const RocketClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/RocketClientService"
)
const RunnerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerClientService"
)
const SceneryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/ScenerySystem/SystemPackage/SceneryClientService"
)
const VehicleWobbleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleWobbleClientService"
)
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

const PINK = Color3.fromRGB(255, 120, 170)
const YELLOW = Color3.fromRGB(255, 214, 70)
const MINT = Color3.fromRGB(110, 236, 196)
const BLUE = Color3.fromRGB(110, 180, 255)
const WHITE = Color3.fromRGB(255, 250, 240)
const FLAME = Color3.fromRGB(255, 138, 60)
const LEAF = Color3.fromRGB(110, 206, 70)
const CANDY = { PINK, YELLOW, MINT, WHITE }

const RAY_CHARGE_SECONDS = 1.2
const TURBO_PUFFS = 7
const TURBO_PUFF_SECONDS = 0.08
const HIT_WORDS = { "BONK!", "SPLAT!", "BOING!", "SQUISH!" }

local Module = {}

local effects: { [string]: ((position: Vector3, target: Vector3?) -> ())? } = {
	Hit = function(position)
		playSound("Bonk", position)
		BurstClientService:Pop(position, CANDY, 9, 8)
		BurstClientService:Word(position, HIT_WORDS[math.random(#HIT_WORDS)], YELLOW, 0.8)
		VehicleWobbleClientService:Kick(2)
	end,
	HammerSwing = function(position)
		playSound("Squeak", position)
	end,
	HammerHit = function(position)
		playSound("Squish", position)
		playSound("Bonk", position)
		BurstClientService:Confetti(position, 70)
		BurstClientService:Pop(position, { PINK, WHITE, YELLOW }, 10, 12)
		BurstClientService:Word(position + Vector3.yAxis * 5, "SQUEAK!", PINK, 1.7)
		SceneryClientService:Jiggle(position, 3, 70)
		VehicleWobbleClientService:Kick(5)
	end,
	GrappleMiss = function(position)
		playSound("Pop", position)
		BurstClientService:Pop(position, { WHITE }, 5, 3)
	end,
	Heal = function(position)
		playSound("Bubble", position)
		BurstClientService:Pop(position, { PINK, WHITE }, 12, 8)
	end,
	Vanish = function(position)
		playSound("Bubble", position)
		BurstClientService:Pop(position, { BLUE, WHITE }, 16, 8)
	end,
	BananaToss = function(position)
		playSound("Pop", position)
	end,
	Slip = function(position)
		playSound("Slip", position)
		BurstClientService:Pop(position, { YELLOW, WHITE }, 14, 10)
		BurstClientService:Word(position + Vector3.yAxis * 8, "WHOOPSIE!", YELLOW, 1.6)
		VehicleWobbleClientService:Kick(5)
	end,
	RocketBlast = function(position)
		playSound("Boom", position)
		BurstClientService:Pop(position, { FLAME, YELLOW, WHITE }, 26, 24)
		BurstClientService:Word(position + Vector3.yAxis * 4, "KABOOM!", FLAME, 1.6)
		SceneryClientService:Jiggle(position, 4, 90)
	end,
	ArmorHit = function(position)
		playSound("Bonk", position)
		local truck = workspace:FindFirstChild("Truck")
		local left = truck and truck:GetAttribute("Armor")
		local word = if typeof(left) == "number" and left > 1 then `{left} MORE!` else "ONE MORE!"
		BurstClientService:Word(position + Vector3.yAxis * 9, word, YELLOW, 1.4)
		VehicleWobbleClientService:Kick(6)
	end,
	Ray = function(position, target)
		playSound("Zap", position)
		BurstClientService:Beam(position, target or position, { PINK, YELLOW }, 0.9)
	end,
	Stunned = function(position)
		playSound("Dizzy", position)
		BurstClientService:Pop(position, { YELLOW, WHITE }, 14, 14)
		BurstClientService:Word(position + Vector3.yAxis * 8, "DIZZY!", YELLOW, 1.2)
		VehicleWobbleClientService:Kick(4)
	end,
	Blocked = function(position)
		playSound("Bubble", position)
		BurstClientService:Word(position + Vector3.yAxis * 8, "BUBBLE!", MINT, 1)
	end,
	Explosion = function(position)
		playSound("Pop", position)
		playSound("Bonk", position)
		BurstClientService:Pop(position, CANDY, 40, 40)
		BurstClientService:Word(position + Vector3.yAxis * 6, "SPLAT!", PINK, 2.4)
		SceneryClientService:Jiggle(position, 5, 160)
	end,
	Swallow = function(position)
		playSound("Rustle", position)
		playSound("Squeak", position)
		BurstClientService:Pop(position, { LEAF, WHITE, PINK }, 22, 18)
		BurstClientService:Word(position + Vector3.yAxis * 8, "GULP!", LEAF, 1.8)
		SceneryClientService:Jiggle(position, 6, 90)
	end,
	SpitOut = function(position)
		playSound("Pop", position)
		BurstClientService:Pop(position, { LEAF, WHITE }, 12, 14)
		VehicleWobbleClientService:Kick(4)
	end,
	CannonFired = function(position)
		playSound("Launch", position)
		BurstClientService:Pop(position, { PINK, WHITE }, 16, 14)
		BurstClientService:Word(position + Vector3.yAxis * 5, "FOOMP!", PINK, 1.6)
		VehicleWobbleClientService:Kick(7)
	end,
	Soaked = function(position)
		playSound("Bubble", position)
		playSound("Slip", position)
		BurstClientService:Pop(position, { BLUE, WHITE }, 18, 14)
		BurstClientService:Word(position + Vector3.yAxis * 5, "SPLOOSH!", BLUE, 1.3)
	end,
	Turbo = function(position)
		local truck = workspace:FindFirstChild("Truck")
		local chassis = truck and truck:FindFirstChild("Chassis")
		playSound("Rocket", position)
		VehicleWobbleClientService:Kick(3)
		BurstClientService:Word(position + Vector3.yAxis * 7, "ZOOM!", FLAME, 1.2)
		if not chassis or not chassis:IsA("BasePart") then
			return
		end
		task.spawn(function()
			for _ = 1, TURBO_PUFFS do
				local tail = chassis.CFrame
					* Vector3.new(0, -chassis.Size.Y / 4, chassis.Size.Z / 2)
				BurstClientService:Pop(tail, { FLAME, YELLOW }, 3, 4)
				task.wait(TURBO_PUFF_SECONDS)
			end
		end)
	end,
	Push = function(position)
		playSound("Bonk", position)
		BurstClientService:Pop(position, { YELLOW, WHITE }, 10, 7)
		BurstClientService:Word(position + Vector3.yAxis * 3, "SHOVE!", YELLOW, 0.9)
	end,
	Honk = function(position)
		local truck = workspace:FindFirstChild("Truck")
		local chassis = truck and truck:FindFirstChild("Chassis")
		playSound("Honk", if chassis and chassis:IsA("BasePart") then chassis else position)
		VehicleWobbleClientService:Kick(2.5)
		SceneryClientService:Jiggle(position, 1.5, 60)
	end,
}

local function onKnockoutMoment(moment: string, knockout: KnockoutClientService.Knockout)
	if moment == "Impact" then
		playSound("Bonk", knockout.Position)
		BurstClientService:Pop(knockout.Position, CANDY, if knockout.IsVictim then 26 else 16, 13)
		BurstClientService:Word(knockout.Position, "BONK!", YELLOW, 1.3)
		VehicleWobbleClientService:Kick(3)
	elseif moment == "Launch" then
		playSound("Launch", knockout.Position)
		SceneryClientService:Jiggle(knockout.Position, 2.5, 60)
	else
		playSound("Twinkle", knockout.Position)
		BurstClientService:Pop(knockout.Position, { YELLOW, WHITE }, 9, 26)
		BurstClientService:Word(knockout.Position, "\u{2605}", YELLOW, 5)
	end
end

local function onBounced(mushroom: BasePart)
	playSound("Mushroom", mushroom)
	BurstClientService:Pop(mushroom.Position, { PINK, WHITE }, 7, 7)
	local mesh = mushroom:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		mesh.Scale = Vector3.new(1.35, 0.45, 1.35)
		TweenService
			:Create(mesh, TweenInfo.new(0.7, Enum.EasingStyle.Elastic), { Scale = Vector3.one })
			:Play()
	end
end

-- The gun's tip swells and shakes as it charges, on every runner.
local function updateRayGuns()
	for _, character in workspace:GetChildren() do
		local gun = character:FindFirstChild("RayGun")
		local tip = gun and gun:FindFirstChild("Tip")
		local mesh = tip and tip:FindFirstChildOfClass("SpecialMesh")
		if not mesh then
			continue
		end
		local chargingSince = character:GetAttribute("ChargingSince")
		if typeof(chargingSince) == "number" then
			local charge = math.clamp(
				(workspace:GetServerTimeNow() - chargingSince) / RAY_CHARGE_SECONDS,
				0,
				1
			)
			mesh.Scale = Vector3.one
				* (1 + charge * 1.6 + math.sin(os.clock() * 40) * 0.15 * charge)
		else
			mesh.Scale = Vector3.one
		end
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.Effect.OnClientEvent:Connect(
		function(name: string, position: Vector3, target: Vector3?)
			local effect = effects[name]
			if effect then
				effect(position, target)
			end
		end
	)
	KnockoutClientService:OnMoment(onKnockoutMoment)
	RunnerClientService:OnBounced(onBounced)
	GrappleClientService:OnLatched(function(position)
		playSound("Launch", position)
		playSound("Pop", position)
		BurstClientService:Word(position, "THWOP!", YELLOW, 0.9)
	end)
	RocketClientService:OnFired(function(position)
		playSound("Rocket", position)
	end)
	RocketClientService:OnTrail(function(position)
		BurstClientService:Pop(position, { WHITE, FLAME }, 1, 2)
	end)
	RunService.PreRender:Connect(updateRayGuns)
end

return Module

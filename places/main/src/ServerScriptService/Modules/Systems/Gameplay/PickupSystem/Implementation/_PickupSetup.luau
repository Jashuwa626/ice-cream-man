--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const PickupServerService = require("../SystemPackage/PickupServerService")
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Runner = RunnerServerService.Runner

const HEAL_AMOUNT = 60
const WHITE = Color3.fromRGB(255, 250, 244)
const HEART = Color3.fromRGB(240, 70, 100)
const BOOST_SECONDS = 6

-- A heart, since the red cross is a protected emblem.
local function buildHealthPack(): Model
	local model = Instance.new("Model")
	model.Name = "HealthPack"
	local box = Shapes.block("Box", Vector3.new(2.6, 2.1, 1.3), CFrame.identity, WHITE)
	box.Parent = model
	model.PrimaryPart = box
	Shapes.block("Band", Vector3.new(2.7, 0.35, 1.4), CFrame.new(0, 0.75, 0), HEART).Parent = model
	Shapes.block("Handle", Vector3.new(1.1, 0.3, 0.4), CFrame.new(0, 1.35, 0), HEART).Parent = model
	for _, face in { -1, 1 } do
		local front = CFrame.new(0, -0.2, face * 0.68)
		for _, side in { -1, 1 } do
			Shapes.puff(
				"Heart",
				Vector3.new(0.72, 1.15, 0.3),
				front * CFrame.new(side * 0.22, 0, 0) * CFrame.Angles(0, 0, side * -0.6),
				HEART
			).Parent =
				model
		end
	end
	return model
end

local Module = {}

local function playPickup(runner: Runner)
	ReplicatedStorage.Remotes.Effect:FireAllClients("Pickup", runner.Root.Position)
end

function Module:Init()
	PickupServerService:SetCollectors(function()
		return RunnerServerService:GetAlive() :: { any }
	end)
	PickupServerService:RegisterKind("Hammer", {
		Label = "Squeakinator: 1 hit",
		Color = Color3.fromRGB(120, 180, 255),
		Diameter = 2.4,
		IsWeapon = true,
		Collect = function(runner: Runner)
			-- Found weapons work once and stay in this game.
			RunnerServerService:SetHammerCharges(runner, runner.HammerCharges + 1)
			playPickup(runner)
			return true
		end,
	})
	PickupServerService:RegisterKind("Heal", {
		Label = "Health pack",
		Color = Color3.fromRGB(255, 170, 190),
		Diameter = 4,
		Display = buildHealthPack,
		Collect = function(runner: Runner)
			if not RunnerServerService:IsHurt(runner) then
				return false
			end
			RunnerServerService:Heal(runner, HEAL_AMOUNT)
			ReplicatedStorage.Remotes.Effect:FireAllClients("Heal", runner.Root.Position)
			return true
		end,
	})
	PickupServerService:RegisterKind("Boost", {
		Label = "Sugar Rush",
		Color = Color3.fromRGB(255, 200, 80),
		Diameter = 1.8,
		Collect = function(runner: Runner)
			RunnerServerService:Boost(runner, BOOST_SECONDS)
			playPickup(runner)
			return true
		end,
	})
	PickupServerService:RegisterKind("RayGun", {
		Label = "Fizz Zapper: 1 zap",
		Color = Color3.fromRGB(80, 255, 200),
		Diameter = 2.4,
		IsWeapon = true,
		Collect = function(runner: Runner)
			RunnerServerService:SetRayShots(runner, runner.RayShots + 1)
			playPickup(runner)
			return true
		end,
	})
end

return Module

--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BossServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossServerService"
)
const BotServerService = require("../SystemPackage/BotServerService")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const LoadoutServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutServerService"
)
const MineServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/MineServerService"
)
const PickupServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PickupSystem/SystemPackage/PickupServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const SkillCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillCatalog"
)
const SkillRules = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillRules"
)
const SkillServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillServerService"
)
const TruckTuning = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/Implementation/TruckTuning"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)
const WeaponServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponServerService"
)

-- X-ray only changes what a screen shows, and a bot has none.
const USELESS_SKILLS = { "XrayScan" }
const PET_CHANCE = 0.5

local Module = {}

const random = Random.new()

local function teach(owner: Instance, role: SkillCatalog.Role, points: number)
	local tree = SkillCatalog.getTree(role)
	assert(tree, "Every role has a tree")
	SkillServerService:Teach(owner, SkillRules.spendAtRandom(tree, points, random, USELESS_SKILLS))
end

local function giveRandomPet(character: Model)
	local pets: { LoadoutCatalog.Item } = {}
	for _, item in LoadoutCatalog.Items do
		if item.Kind == "Pet" then
			table.insert(pets, item)
		end
	end
	LoadoutServerService:GivePet(character, pets[random:NextInteger(1, #pets)])
end

local function getUltimate(character: Model): string?
	local readyAt = character:GetAttribute("UltimateReadyAt")
	if typeof(readyAt) == "number" and workspace:GetServerTimeNow() < readyAt then
		return nil
	end
	return SkillServerService:GetUltimate(character, "Runner")
end

function Module:Init()
	BotServerService:SetWorld({
		AddRunner = function(character)
			return RunnerServerService:Add(character, nil)
		end,
		IsWaiting = function()
			local phase = ReplicatedStorage.RoundState:GetAttribute("Phase")
			return phase ~= "HeadStart" and phase ~= "Live" and phase ~= "Results"
		end,
		GetRunners = function()
			return RunnerServerService:GetAlive() :: { any }
		end,
		GetChassis = function()
			return VehicleServerService:GetChassis()
		end,
		GetMines = function()
			return MineServerService:GetArmed()
		end,
		FindPickup = function(kind, from)
			return PickupServerService:FindAvailable(kind, from)
		end,
		IsPowered = function(runner)
			return RunnerServerService:IsPowered(runner :: any)
		end,
		Act = function(runner, action, direction)
			RunnerServerService:Act(runner :: any, action, direction)
		end,
		Shoot = function(botRunner, direction)
			local runner = botRunner :: any
			if runner.Weapon then
				WeaponServerService:AttackFreely(runner, direction)
				return true
			end
			if not WeaponServerService:Attack(runner, "Ultimate", direction) then
				RunnerServerService:Act(runner, "FireRocket", direction)
			end
			return false
		end,
		UnstickTruck = function()
			VehicleServerService:Unstick()
		end,
		Prepare = function(character, skillPoints)
			teach(character, "Runner", skillPoints)
			if random:NextNumber() < PET_CHANCE then
				giveRandomPet(character)
			end
		end,
		TuneTruck = function(truck, stats, skillPoints)
			teach(truck, "Driver", skillPoints)
			return TruckTuning.tune(stats, function(id)
				return SkillServerService:GetPoints(truck, id)
			end)
		end,
		GetUltimate = function(runner)
			return getUltimate(runner.Character)
		end,
		GetDriverUltimate = function()
			local chassis = VehicleServerService:GetChassis()
			local truck = chassis and chassis.Parent
			return if truck and VehicleServerService:IsUltimateReady(nil)
				then SkillServerService:GetUltimate(truck, "Driver")
				else nil
		end,
		UseDriverUltimate = function()
			VehicleServerService:UseBotUltimate()
		end,
		GetBossStage = function()
			return BossServerService:GetStage()
		end,
		GetEscape = function(position)
			return BossServerService:GetEscape(position)
		end,
	})
end

return Module

--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HillFooting = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillFooting"
)
const ItemLevelRules = require(
	"@game/ServerScriptService/Modules/Systems/Progression/ItemLevelSystem/SystemPackage/ItemLevelRules"
)
const ItemLevelServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/ItemLevelSystem/SystemPackage/ItemLevelServerService"
)
const LoadoutServerService = require("../SystemPackage/LoadoutServerService")
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const ToyBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/ToyBuilder"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

type Runner = RunnerServerService.Runner

const GRAPPLE_SHOTS = 3
-- Three shots cover about a third of the hill, so a grapple is a head start
-- and never the whole trip.
const GRAPPLE_RANGE = 58
-- What the shooter's screen may add to that, with the runner a moment ahead.
const GRAPPLE_SLACK = 6
const SHORTEST_PULL = 4
const WALL_SLACK = 0.5
const FAINTEST = 0.5 -- a wall more see-through than this looks like thin air
const GRAPPLE_COOLDOWN = 1.2
const SQUEAKINATOR_HITS = 2
const ZAPPER_SHOTS = 2

const VANISH_PET = "BooBubble"
const VANISH_SECONDS = 5
const VANISH_COOLDOWN = 20
-- Studs between a runner and the truck's body where hiding stops working.
const SPOTTED_RANGE = 20
-- How close and how fast the truck has to come before a bot vanishes.
const BOT_VANISH_RANGE = 48
const BOT_VANISH_APPROACH_SPEED = 25

local Module = {}

local lastGrappleAt: { [Runner]: number? } = {}

local function getHillParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local hill = workspace:FindFirstChild("Hill")
	params.FilterDescendantsInstances = if hill then { hill } else {}
	params.RespectCanCollide = true
	-- Walls that only stop the truck are open to a plunger.
	params.CollisionGroup = "Runner"
	return params
end

-- Clients have the lamps, hydrants, and the rest of the scenery to themselves, so
-- the shooter says where the plunger stuck. Everything after that is decided here.
local function grapple(player: Player, point: unknown, isStuck: unknown)
	local runner = RunnerServerService:Find(player)
	local now = os.clock()
	if
		typeof(point) ~= "Vector3"
		or point ~= point
		or not runner
		or runner.GrappleShots <= 0
		or runner.Root.Anchored
		or runner.Humanoid.PlatformStand
		or now - (lastGrappleAt[runner] or 0) < GRAPPLE_COOLDOWN
	then
		return
	end
	local origin = runner.Root.Position + Vector3.yAxis * 2
	local offset = point - origin
	if offset.Magnitude < 0.1 or offset.Magnitude > GRAPPLE_RANGE + GRAPPLE_SLACK then
		return
	end
	lastGrappleAt[runner] = now
	local reach = offset.Unit * (offset.Magnitude + WALL_SLACK)
	local wall = workspace:Raycast(origin, reach, getHillParams())
	local target = if wall then wall.Position else point
	local isThinAir = isStuck ~= true
		or wall ~= nil and (wall.Instance :: BasePart).Transparency > FAINTEST
	local landing = if isThinAir then nil else HillFooting.findLanding(runner.Root.Position, target)
	if landing and (landing - runner.Root.Position).Magnitude < SHORTEST_PULL then
		landing = nil
	end
	-- A miss costs nothing, or thumbs on a phone would waste the lot.
	if landing then
		RunnerServerService:SetGrappleShots(runner, runner.GrappleShots - 1)
	end
	ReplicatedStorage.Remotes.RunnerGrapple:FireAllClients(runner.Character, target, landing)
end

local function isSpotted(runner: Runner, chassis: Part): boolean
	local position = runner.Root.Position
	return (chassis:GetClosestPointOnSurface(position) - position).Magnitude <= SPOTTED_RANGE
end

local function vanish(runner: Runner)
	local pet = LoadoutServerService:GetPet(runner.Player or runner.Character)
	local now = workspace:GetServerTimeNow()
	if
		not pet
		or pet.Id ~= VANISH_PET
		or now < runner.VanishReadyAt
		or runner.Root.Anchored
		or ReplicatedStorage.RoundState:GetAttribute("Phase") ~= "Live"
	then
		return
	end
	local chassis = VehicleServerService:GetChassis()
	if chassis and isSpotted(runner, chassis) then
		-- It would end at once, so it does not use up the wait.
		if runner.Player then
			WalletServerService:Tell(runner.Player, "The truck is too close to hide!")
		end
		return
	end
	RunnerServerService:SetVanishReadyAt(runner, now + VANISH_COOLDOWN)
	runner.Character:SetAttribute("VanishedUntil", now + VANISH_SECONDS)
	ReplicatedStorage.Remotes.Effect:FireAllClients("Vanish", runner.Root.Position)
end

local function revealNearTruck(runner: Runner, chassis: Part)
	local vanishedUntil = runner.Character:GetAttribute("VanishedUntil")
	local now = workspace:GetServerTimeNow()
	if typeof(vanishedUntil) == "number" and vanishedUntil > now and isSpotted(runner, chassis) then
		runner.Character:SetAttribute("VanishedUntil", now)
		ReplicatedStorage.Remotes.Effect:FireAllClients("Vanish", runner.Root.Position)
	end
end

local function vanishBotNearTruck(bot: Runner, chassis: BasePart)
	local offset = bot.Root.Position - chassis.Position
	local approach = chassis.AssemblyLinearVelocity:Dot(offset.Unit)
	if offset.Magnitude <= BOT_VANISH_RANGE and approach >= BOT_VANISH_APPROACH_SPEED then
		vanish(bot)
	end
end

local function equip(runner: Runner)
	local player = runner.Player
	local pet = LoadoutServerService:GetPet(player or runner.Character)
	if pet then
		RunnerServerService:SetPerks(runner, pet.SpeedShare or 1, pet.StunShare or 1)
		if pet.Id == VANISH_PET then
			RunnerServerService:SetVanishReadyAt(runner, runner.VanishReadyAt)
		end
	end
	if not player then
		return
	end
	local gadget = LoadoutServerService:GetGadget(player)
	if not gadget then
		return
	end
	local extra = ItemLevelRules.getExtraUses(ItemLevelServerService:GetLevel(player, gadget.Id))
	if gadget.Id == "Squeakinator" then
		RunnerServerService:SetHammerCharges(runner, SQUEAKINATOR_HITS + extra)
	elseif gadget.Id == "FizzZapper" then
		RunnerServerService:SetRayShots(runner, ZAPPER_SHOTS + extra)
	elseif gadget.Id == "PlungerBlaster" then
		RunnerServerService:SetGrappleShots(runner, GRAPPLE_SHOTS + extra)
		local torso = runner.Character:FindFirstChild("UpperTorso")
		if torso and torso:IsA("BasePart") then
			ToyBuilder.givePlungerBlaster(torso)
		end
	end
end

function Module:Init()
	RunnerServerService:OnAdded(equip)
	RunnerServerService:OnDowned(function(runner)
		lastGrappleAt[runner] = nil
	end)
	ReplicatedStorage.Remotes.GrappleShot.OnServerEvent:Connect(grapple)
	RunnerServerService:RegisterAction("Vanish", vanish)
	RunService.Heartbeat:Connect(function()
		local chassis = VehicleServerService:GetChassis()
		if not chassis then
			return
		end
		for _, runner in RunnerServerService:GetAlive() do
			revealNearTruck(runner, chassis)
			if not runner.Player then
				vanishBotNearTruck(runner, chassis)
			end
		end
	end)
end

return Module

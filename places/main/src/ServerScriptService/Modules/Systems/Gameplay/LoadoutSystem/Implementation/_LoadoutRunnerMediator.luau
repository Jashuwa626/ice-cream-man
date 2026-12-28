--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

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

type Runner = RunnerServerService.Runner

const GRAPPLE_SHOTS = 3
-- Three shots cover about a third of the hill, so a grapple is a head start
-- and never the whole trip.
const GRAPPLE_RANGE = 58
const GRAPPLE_COOLDOWN = 1.2
const TRUCK_FORGIVENESS = 3
-- The pull to the truck plus the ride on its roof.
const TRUCK_PROTECTED_SECONDS = 3
const SQUEAKINATOR_HITS = 2
const ZAPPER_SHOTS = 2

-- The pet decides on its own, which spares phones a button.
const VANISH_RANGE = 48
const VANISH_APPROACH_SPEED = 25
const VANISH_SECONDS = 1.5
const VANISH_COOLDOWN = 25

local Module = {}

local lastGrappleAt: { [Runner]: number? } = {}

local function getHillParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local hill = workspace:FindFirstChild("Hill")
	params.FilterDescendantsInstances = if hill then { hill } else {}
	params.RespectCanCollide = true
	return params
end

-- Returns how far along the shot the truck is, or nil for a miss.
local function getTruckDistance(origin: Vector3, direction: Vector3, chassis: Part): number?
	local along = (chassis.Position - origin):Dot(direction)
	if along <= 0 or along > GRAPPLE_RANGE + chassis.Size.Z / 2 then
		return nil
	end
	local nearest = origin + direction * along
	local surfacePoint = chassis:GetClosestPointOnSurface(nearest)
	return if (surfacePoint - nearest).Magnitude <= TRUCK_FORGIVENESS then along else nil
end

local function grapple(runner: Runner, direction: Vector3)
	local player = runner.Player
	local now = os.clock()
	if
		not player
		or runner.GrappleShots <= 0
		or now - (lastGrappleAt[runner] or 0) < GRAPPLE_COOLDOWN
	then
		return
	end
	local origin = runner.Root.Position + Vector3.yAxis * 2
	local wall = workspace:Raycast(origin, direction * GRAPPLE_RANGE, getHillParams())
	local chassis = VehicleServerService:GetChassis()
	local truckDistance = chassis and getTruckDistance(origin, direction, chassis)

	local target: BasePart
	local point: Vector3
	if chassis and truckDistance and (not wall or truckDistance < wall.Distance) then
		target = chassis
		point = chassis.CFrame * Vector3.new(0, chassis.Size.Y / 2, 0)
		RunnerServerService:Protect(runner, TRUCK_PROTECTED_SECONDS)
	elseif wall then
		target = wall.Instance :: BasePart
		point = wall.Position
	else
		-- A miss costs nothing, or thumbs on a phone would waste the lot.
		ReplicatedStorage.Remotes.Effect:FireAllClients(
			"GrappleMiss",
			origin + direction * GRAPPLE_RANGE
		)
		return
	end
	lastGrappleAt[runner] = now
	RunnerServerService:SetGrappleShots(runner, runner.GrappleShots - 1)
	ReplicatedStorage.Remotes.RunnerGrapple:FireAllClients(
		runner.Character,
		target,
		target.CFrame:PointToObjectSpace(point)
	)
end

local function vanishNearTruck(runner: Runner)
	local pet = LoadoutServerService:GetPet(runner.Player or runner.Character)
	local now = workspace:GetServerTimeNow()
	local chassis = VehicleServerService:GetChassis()
	if not pet or pet.Id ~= "BooBubble" or not chassis or now < runner.VanishReadyAt then
		return
	end
	local offset = runner.Root.Position - chassis.Position
	local approach = chassis.AssemblyLinearVelocity:Dot(offset.Unit)
	if offset.Magnitude > VANISH_RANGE or approach < VANISH_APPROACH_SPEED then
		return
	end
	runner.VanishReadyAt = now + VANISH_COOLDOWN
	runner.Character:SetAttribute("VanishedUntil", now + VANISH_SECONDS)
	ReplicatedStorage.Remotes.Effect:FireAllClients("Vanish", runner.Root.Position)
end

local function equip(runner: Runner)
	local player = runner.Player
	local pet = LoadoutServerService:GetPet(player or runner.Character)
	if pet then
		RunnerServerService:SetPerks(runner, pet.SpeedShare or 1, pet.JumpShare or 1)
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
	RunnerServerService:RegisterAction("Grapple", grapple)
	RunService.Heartbeat:Connect(function()
		for _, runner in RunnerServerService:GetAlive() do
			vanishNearTruck(runner)
		end
	end)
end

return Module

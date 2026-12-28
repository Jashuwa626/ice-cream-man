--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const DoorwayRules = require("../SystemPackage/DoorwayRules")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const RunnerServerService = require("../SystemPackage/RunnerServerService")
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

type Runner = RunnerServerService.Runner

const FLAT = Vector3.new(1, 0, 1)
const PUSH_SPEED = 34
const PUSH_LIFT = 10
const EXIT_SAFE_SECONDS = 1.6
-- Longer than that, so stepping in and out is no way to stay safe.
const EXIT_AGAIN_SECONDS = 6
const EXIT_TRUCK_DISTANCE = 45

local Module = {}

local shelters: { [Runner]: number? } = setmetatable({}, { __mode = "k" }) :: any
local exitedAt: { [Runner]: number? } = setmetatable({}, { __mode = "k" }) :: any
local patience = 0

-- How far the truck's nearest side is from a haven's doorway.
local function getGap(chassis: BasePart, haven: HillLayout.Cubby): number
	local door = HillLayout.getShopFront(haven).Position + Vector3.yAxis * 3
	return ((chassis:GetClosestPointOnSurface(door) - door) * FLAT).Magnitude
end

-- Whoever steps out next to the truck can't be hit for a moment.
local function shieldLeavers(chassis: BasePart)
	local now = os.clock()
	for _, runner in RunnerServerService:GetAlive() do
		local index = HillLayout.findHaven(runner.Root.Position)
		local last = shelters[runner]
		shelters[runner] = index
		if last and not index then
			exitedAt[runner] = now
		end
		local haven = if index then HillLayout.getCubbies()[index] else nil
		-- Kept up while they are inside, so it is already on at the first step out.
		if
			haven
			and getGap(chassis, haven) < EXIT_TRUCK_DISTANCE
			and now - (exitedAt[runner] or -math.huge) > EXIT_AGAIN_SECONDS
		then
			RunnerServerService:Shield(runner, EXIT_SAFE_SECONDS)
		end
	end
end

local function pushAway(chassis: BasePart, haven: HillLayout.Cubby)
	local door = HillLayout.getShopFront(haven)
	local along = HillLayout.toHill(chassis.Position).Z - haven.Distance
	-- Across the road, and on past the door the way it already leans.
	local away = door.LookVector * FLAT
	local onward = Vector3.zAxis * (if along > 0 then -0.5 else 0.5)
	VehicleServerService:Launch((away.Unit + onward).Unit * PUSH_SPEED + Vector3.yAxis * PUSH_LIFT)
	ReplicatedStorage.Remotes.Effect:FireAllClients("BoxPush", door.Position)
end

local function update(deltaTime: number)
	local chassis = VehicleServerService:GetChassis()
	if not chassis or not VehicleServerService:IsLive() then
		patience = 0
		return
	end
	shieldLeavers(chassis)
	local nearest = math.huge
	local camped: HillLayout.Cubby? = nil
	for _, runner in RunnerServerService:GetAlive() do
		local index = HillLayout.findHaven(runner.Root.Position)
		local haven = index and HillLayout.getCubbies()[index]
		local gap = if haven then getGap(chassis, haven) else math.huge
		if haven and gap < nearest then
			nearest = gap
			camped = haven
		end
	end
	patience = DoorwayRules.getPatience(patience, nearest, deltaTime)
	local truck = chassis.Parent
	if truck then
		truck:SetAttribute(
			"IsAtDoor",
			if DoorwayRules.isWarned(patience, nearest) then true else nil
		)
	end
	if patience >= 1 and camped then
		patience = DoorwayRules.PatienceAfterPush
		pushAway(chassis, camped)
	end
end

-- Keeps the truck from waiting at a haven's door for whoever is inside.
function Module:Init()
	RunService.Heartbeat:Connect(update)
end

return Module

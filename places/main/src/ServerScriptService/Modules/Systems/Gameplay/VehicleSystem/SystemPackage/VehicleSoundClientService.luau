--!strict

const RunService = game:GetService("RunService")

const VehicleCatalog = require("./VehicleCatalog")
const loopSound = require("@game/ServerScriptService/Modules/Utilities/loopSound")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

-- Every kind of truck sounds like what it is.
const ENGINES: { [VehicleCatalog.BodyStyle]: string } = {
	Van = "EngineVan",
	Buggy = "EngineBuggy",
	Hauler = "EngineHauler",
	Tank = "EngineTank",
	FireEngine = "EngineFire",
	Roadster = "EngineRoadster",
	Cabriolet = "EngineCabriolet",
}
const FULL_SPEED = 60
const ENGINE_RISE = 0.9 -- how much faster the engine runs at full speed
const DIZZY_SHARE = 0.55
const SKID_START = 9 -- studs per second sideways
const SKID_FULL = 24
const SKID_VOLUME = 0.35
const CRASH_LOSS = 15 -- studs per second lost in one step
const CRASH_COOLDOWN = 0.7
-- A reset puts the truck back at a standstill, which is no crash.
const TELEPORT_DISTANCE = 12

local Module = {}

local shownModel: Model? = nil
local engine: Sound? = nil
local skid: Sound? = nil
local lastSpeed = 0
local lastPosition = Vector3.zero
local crashedAt = 0
local wasOut = false

local function setModel(model: Model?, chassis: BasePart?)
	shownModel = model
	engine = nil
	skid = nil
	lastSpeed = 0
	wasOut = false
	if not model or not chassis then
		return
	end
	local vehicle = VehicleCatalog.find(model:GetAttribute("VehicleId")) or VehicleCatalog.Default
	engine = loopSound(ENGINES[vehicle.Body], chassis)
	local made = loopSound("Skid", chassis)
	made.Volume = 0
	skid = made
end

local function updateEngine(model: Model, speed: number)
	local sound = engine
	if not sound then
		return
	end
	local base = sound:GetAttribute("BaseSpeed")
	if typeof(base) ~= "number" then
		base = sound.PlaybackSpeed
		sound:SetAttribute("BaseSpeed", base)
	end
	local disabledUntil = model:GetAttribute("DisabledUntil")
	local isDizzy = typeof(disabledUntil) == "number"
		and disabledUntil > workspace:GetServerTimeNow()
	local pace = math.clamp(speed / FULL_SPEED, 0, 1)
	sound.PlaybackSpeed = (base :: number)
		* (if isDizzy then DIZZY_SHARE else 1 + pace * ENGINE_RISE)
end

local function updateSkid(chassis: BasePart)
	local sound = skid
	if not sound then
		return
	end
	local velocity = chassis.CFrame:VectorToObjectSpace(chassis.AssemblyLinearVelocity)
	-- In the air there is nothing to skid on.
	local isGrounded = math.abs(velocity.Y) < 8
	local share = math.clamp((math.abs(velocity.X) - SKID_START) / (SKID_FULL - SKID_START), 0, 1)
	local target = if isGrounded then share * SKID_VOLUME else 0
	sound.Volume += (target - sound.Volume) * 0.25
end

local function updateCrash(chassis: BasePart, speed: number)
	local hasJumped = (chassis.Position - lastPosition).Magnitude > TELEPORT_DISTANCE
	local isCrash = lastSpeed - speed > CRASH_LOSS and not hasJumped
	if isCrash and os.clock() - crashedAt > CRASH_COOLDOWN then
		crashedAt = os.clock()
		playSound("Crash", chassis)
	end
	lastSpeed = speed
	lastPosition = chassis.Position
end

local function update()
	local found = workspace:FindFirstChild("Truck")
	local model = if found and found:IsA("Model") then found else nil
	local body = model and model:FindFirstChild("Chassis")
	local chassis = if body and body:IsA("BasePart") and not body.Anchored then body else nil
	if not model or not chassis then
		if shownModel and model ~= shownModel then
			setModel(nil, nil)
		end
		return
	end
	if model ~= shownModel then
		setModel(model, chassis)
	end
	local speed = chassis.AssemblyLinearVelocity.Magnitude
	updateEngine(model, speed)
	updateSkid(chassis)
	updateCrash(chassis, speed)
	local isOut = model:GetAttribute("IsDriverOut") == true
	if isOut ~= wasOut then
		wasOut = isOut
		playSound("TruckDoor", chassis)
	end
end

function Module:Init()
	RunService.Heartbeat:Connect(update)
end

return Module

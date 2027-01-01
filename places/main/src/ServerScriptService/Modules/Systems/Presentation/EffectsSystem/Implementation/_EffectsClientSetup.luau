--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const BurstClientService = require("../SystemPackage/BurstClientService")
const GrappleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/GrappleClientService"
)
const ImpactClientService = require("../SystemPackage/ImpactClientService")
const KnockoutClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/KnockoutClientService"
)
const RollClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RollSystem/SystemPackage/RollClientService"
)
const RocketClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/RocketClientService"
)
const SceneryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/ScenerySystem/SystemPackage/SceneryClientService"
)
const ShakeClientService = require("../SystemPackage/ShakeClientService")
const SoundCatalog = require("@game/ServerScriptService/Modules/Utilities/SoundCatalog")
const VehicleWobbleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleWobbleClientService"
)
const loopSound = require("@game/ServerScriptService/Modules/Utilities/loopSound")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

const PINK = Color3.fromRGB(255, 120, 170)
const YELLOW = Color3.fromRGB(255, 214, 70)
const MINT = Color3.fromRGB(110, 236, 196)
const BLUE = Color3.fromRGB(110, 180, 255)
const WHITE = Color3.fromRGB(255, 250, 240)
const FLAME = Color3.fromRGB(255, 138, 60)
const EMBER = Color3.fromRGB(232, 74, 44)
const LEAF = Color3.fromRGB(110, 206, 70)
const CANDY = { PINK, YELLOW, MINT, WHITE }

const SKIN = Color3.fromRGB(242, 196, 158)

const RAY_CHARGE_SECONDS = 1.2
const RAY_CHARGE_RISE = 1.5 -- how much the hum climbs by the time the shot is ready
const DEFAULT_HONK = "Honk"
const HONKS: { [string]: string? } = {
	ScoopBuggy = "HonkBuggy",
	BigDipper = "HonkHauler",
	PoliceCar = "HonkCruiser",
	SundaeTank = "HonkTank",
	FireTruck = "HonkFire",
	LemonBolt = "HonkRoadster",
	BonbonDiva = "HonkCabriolet",
}
const TRUCK_SMOKE = 16 -- studs
const TURBO_PUFFS = 7
const TURBO_PUFF_SECONDS = 0.08
-- One more rocket finishes a truck with less health than this.
const WEAK_TRUCK = 34
const HIT_WORDS = { "BONK!", "SPLAT!", "BOING!", "SQUISH!" }

local Module = {}

local effects: { [string]: ((position: Vector3, target: Vector3?) -> ())? } = {
	Hit = function(position)
		playSound("Bonk", position)
		BurstClientService:Impact(position, YELLOW, 5)
		BurstClientService:Pop(position, CANDY, 7, 8)
		BurstClientService:Word(position, HIT_WORDS[math.random(#HIT_WORDS)], YELLOW, 0.8)
		VehicleWobbleClientService:Kick(2)
	end,
	HammerSwing = function(position)
		playSound("Squeak", position)
	end,
	HammerHit = function(position)
		playSound("Squish", position)
		playSound("HammerHit", position)
		BurstClientService:Impact(position, PINK, 9)
		BurstClientService:Confetti(position, 70)
		BurstClientService:Pop(position, { PINK, WHITE, YELLOW }, 10, 12)
		BurstClientService:Word(position + Vector3.yAxis * 5, "SQUEAK!", PINK, 1.7)
		SceneryClientService:Jiggle(position, 3, 70)
		VehicleWobbleClientService:Kick(5)
	end,
	Heal = function(position)
		playSound("Bubble", position)
		BurstClientService:Pop(position, { PINK, WHITE }, 12, 8)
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
		playSound("RocketHit", position)
		BurstClientService:Explode(position, { FLAME, YELLOW, EMBER }, 11)
		ImpactClientService:Chip(position, 10)
		BurstClientService:Word(position + Vector3.yAxis * 4, "KABOOM!", FLAME, 1.6)
		SceneryClientService:Jiggle(position, 4, 90)
	end,
	-- On top of whatever the last shot of an ultimate does.
	UltimateFinish = function(position)
		playSound("Boom", position)
		BurstClientService:Impact(position, WHITE, 16)
		BurstClientService:Explode(position, { WHITE, YELLOW, FLAME }, 15)
		ImpactClientService:Chip(position, 14)
		SceneryClientService:Jiggle(position, 5, 130)
		ShakeClientService:ShakeFrom(position, 1.1, 190)
	end,
	ArmorHit = function(position)
		playSound("Bonk", position)
		local truck = workspace:FindFirstChild("Truck")
		local health = truck and truck:GetAttribute("Health")
		local isWeak = typeof(health) == "number" and health < WEAK_TRUCK
		BurstClientService:Impact(position, FLAME, 9)
		local word = if isWeak then "ONE MORE!" else "CRUNCH!"
		BurstClientService:Word(position + Vector3.yAxis * 9, word, YELLOW, 1.4)
		VehicleWobbleClientService:Kick(6)
	end,
	Ray = function(position, target)
		playSound("RayFire", position)
		BurstClientService:Beam(position, target or position, { PINK, YELLOW }, 0.9)
	end,
	Stunned = function(position)
		playSound("RayHit", position)
		playSound("Dizzy", position)
		BurstClientService:Pop(position, { YELLOW, WHITE }, 14, 14)
		BurstClientService:Word(position + Vector3.yAxis * 8, "DIZZY!", YELLOW, 1.2)
		VehicleWobbleClientService:Kick(4)
	end,
	Explosion = function(position)
		playSound("Pop", position)
		playSound("CannonHit", position)
		BurstClientService:Explode(position, { FLAME, PINK, YELLOW, EMBER }, 19)
		BurstClientService:Pop(position, CANDY, 22, 40)
		ImpactClientService:Chip(position, 16)
		BurstClientService:Word(position + Vector3.yAxis * 6, "SPLAT!", PINK, 2.4)
		SceneryClientService:Jiggle(position, 5, 160)
	end,
	TruckGone = function(position)
		playSound("Pop", position)
		BurstClientService:Smoke(position, TRUCK_SMOKE)
	end,
	Swallow = function(position)
		playSound("Rustle", position)
		playSound("Squeak", position)
		BurstClientService:Pop(position, { LEAF, WHITE, PINK }, 22, 18)
		BurstClientService:Word(position + Vector3.yAxis * 8, "GULP!", LEAF, 1.8)
		SceneryClientService:Jiggle(position, 6, 90)
	end,
	BoxPush = function(position)
		playSound("Pop", position)
		BurstClientService:Word(position + Vector3.yAxis * 4, "OUT!", PINK, 1.2)
	end,
	SpitOut = function(position)
		playSound("Pop", position)
		BurstClientService:Pop(position, { LEAF, WHITE }, 12, 14)
		VehicleWobbleClientService:Kick(4)
	end,
	CannonFired = function(position)
		playSound("CannonFire", position)
		BurstClientService:Explode(position, { PINK, WHITE }, 6)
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
	MinesOut = function(position)
		playSound("Launch", position)
		BurstClientService:Word(position + Vector3.yAxis * 7, "WATCH YOUR STEP!", FLAME, 1.4)
		VehicleWobbleClientService:Kick(3)
	end,
	MissileFired = function(position)
		playSound("RocketFire", position)
		BurstClientService:Explode(position, { FLAME, YELLOW }, 5)
		BurstClientService:Word(position + Vector3.yAxis * 5, "FWOOSH!", FLAME, 1.4)
		VehicleWobbleClientService:Kick(5)
	end,
	SpeedBurst = function(position)
		playSound("Roll", position)
		BurstClientService:Pop(position - Vector3.yAxis * 2, { YELLOW, WHITE }, 10, 8)
		BurstClientService:Word(position + Vector3.yAxis * 3, "ZIP!", YELLOW, 0.9)
	end,
	Dodge = function(position)
		playSound("Unsheath", position)
		BurstClientService:Pop(position - Vector3.yAxis * 2, { MINT, WHITE }, 8, 9)
		BurstClientService:Word(position + Vector3.yAxis * 4, "DODGED!", MINT, 1.3)
	end,
	Pickup = function(position)
		playSound("Pickup", position)
		BurstClientService:Pop(position, { MINT, WHITE }, 8, 7)
	end,
	SuitHit = function(position)
		playSound("SuitBounce", position)
		VehicleWobbleClientService:Kick(5)
	end,
	SuitPop = function(position)
		playSound("SuitPop", position)
		playSound("Deflate", position)
		BurstClientService:Pop(position, { SKIN, SKIN, WHITE }, 26, 18)
		BurstClientService:Word(position + Vector3.yAxis * 5, "BOING!", YELLOW, 1.9)
		SceneryClientService:Jiggle(position, 2.5, 60)
	end,
	CannonLoaded = function(position)
		playSound("CannonLoad", position)
	end,
	Push = function(position)
		playSound("Bonk", position)
		BurstClientService:Impact(position, YELLOW, 4)
		BurstClientService:Pop(position, { YELLOW, WHITE }, 7, 7)
		BurstClientService:Word(position + Vector3.yAxis * 3, "SHOVE!", YELLOW, 0.9)
	end,
	Honk = function(position)
		local truck = workspace:FindFirstChild("Truck")
		local chassis = truck and truck:FindFirstChild("Chassis")
		local id = truck and truck:GetAttribute("VehicleId")
		local honk = if typeof(id) == "string" then HONKS[id] or DEFAULT_HONK else DEFAULT_HONK
		playSound(honk, if chassis and chassis:IsA("BasePart") then chassis else position)
		VehicleWobbleClientService:Kick(2.5)
		SceneryClientService:Jiggle(position, 1.5, 60)
	end,
}

local function onKnockoutMoment(moment: string, knockout: KnockoutClientService.Knockout)
	if moment == "Impact" then
		playSound("Bonk", knockout.Position)
		BurstClientService:Impact(knockout.Position, YELLOW, 9)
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

local tipSizes: { [BasePart]: Vector3? } = setmetatable({}, { __mode = "k" }) :: any
local hums: { [BasePart]: Sound? } = {}

-- The hum climbs until the shot is ready, so runners hear when to let go.
local function updateHum(tip: BasePart, charge: number?)
	local hum = hums[tip]
	if not charge then
		if hum then
			hum:Destroy()
			hums[tip] = nil
		end
		return
	end
	local playing = hum or loopSound("RayCharge", tip)
	hums[tip] = playing
	local entry = SoundCatalog.RayCharge
	playing.PlaybackSpeed = entry.LowestSpeed * (1 + charge * RAY_CHARGE_RISE)
	playing.Volume = entry.Volume * (0.45 + charge * 0.55)
end

-- The gun's tip swells and shakes as it charges, on every runner.
local function updateRayGuns()
	for tip in hums do
		if not tip:IsDescendantOf(workspace) then
			updateHum(tip, nil)
		end
	end
	for _, character in workspace:GetChildren() do
		local gun = character:FindFirstChild("RayGun")
		local tip = gun and gun:FindFirstChild("Tip")
		if not tip or not tip:IsA("BasePart") then
			continue
		end
		local size = tipSizes[tip] or tip.Size
		tipSizes[tip] = size
		local chargingSince = character:GetAttribute("ChargingSince")
		if typeof(chargingSince) == "number" then
			local charge = math.clamp(
				(workspace:GetServerTimeNow() - chargingSince) / RAY_CHARGE_SECONDS,
				0,
				1
			)
			tip.Size = size * (1 + charge * 1.2 + math.sin(os.clock() * 40) * 0.15 * charge)
			updateHum(tip, charge)
		else
			tip.Size = size
			updateHum(tip, nil)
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
	GrappleClientService:OnLatched(function(position)
		playSound("Launch", position)
		playSound("Pop", position)
		BurstClientService:Word(position, "THWOP!", YELLOW, 0.9)
	end)
	GrappleClientService:OnRetracted(function(position)
		playSound("Pop", position)
	end)
	RollClientService:OnRolled(function(character)
		local root = character:FindFirstChild("HumanoidRootPart")
		-- The figure in the hub rolls all day long.
		if root and root:IsA("BasePart") and not character:HasTag("RollShowcase") then
			playSound("Roll", root)
		end
	end)
	RocketClientService:OnFired(function(position)
		playSound("RocketFire", position)
	end)
	RocketClientService:OnTrail(function(position)
		BurstClientService:Pop(position, { WHITE, FLAME }, 1, 2)
	end)
	RunService.PreRender:Connect(updateRayGuns)
end

return Module

--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const BossRules = require("../SystemPackage/BossRules")
const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const GoldenScoopBuilder = require("../SystemPackage/GoldenScoopBuilder")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const ImpactClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/ImpactClientService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

-- Where the prize is at a moment, and how big. Nil while the boss has it.
type Place = { Spot: Vector3, Scale: number, Spin: number }

const PERCH_SCALE = 4
const PRIZE_SCALE = 1.9
const PRIZE_HEIGHT = 5
const GOLD = Color3.fromRGB(255, 214, 96)
const PALE = Color3.fromRGB(255, 246, 206)
const SPARKLE_GAP = 0.25
const SPARKLE_REACH = 260
-- Starts over the prize, so it never hides it.
const RAY_LIFT = 60
const TURN_SPEED = 1.3
-- The boss calls it down from the tower as it takes its seat, and swallows it up.
const CALLED_AT = BossRules.EmoteTo
const HOVERS_AT = BossRules.ArrivedAt
const HIDDEN_AT = BossRules.EntranceSeconds
const HOVER = HillLayout.ThronePosition + Vector3.new(0, 74, 6)
const POCKET = HillLayout.BossPosition
-- Out of the sky, from about where the boss left it.
const DROP_FROM = HillLayout.GoalPosition + Vector3.new(16, 190, -110)
const DROP_SPIN = 14
const BOUNCE_HEIGHT = 9
const BOUNCE_SECONDS = 0.75
const CRATER_RADIUS = 11

local Module = {}

local scoop: Model? = nil
local ray: BasePart? = nil
local streak: Trail? = nil
local sparkledAt = 0
local hasLanded = false

local function build(): Model
	local model = GoldenScoopBuilder.build(PERCH_SCALE)
	local grip = model.PrimaryPart :: BasePart
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 40
	light.Brightness = 2
	light.Parent = grip
	local top = Instance.new("Attachment")
	top.Position = Vector3.xAxis * 6
	top.Parent = grip
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.xAxis * -6
	bottom.Parent = grip
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.5
	trail.FaceCamera = true
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(PALE, GOLD)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Enabled = false
	trail.Parent = grip
	streak = trail
	local shaft = Shapes.column("ScoopRay", 5, 90, CFrame.identity, GOLD, {
		Material = Enum.Material.Neon,
		Transparency = 1,
	})
	shaft.CastShadow = false
	shaft.Parent = workspace
	ray = shaft
	return model
end

local function remove()
	if scoop then
		scoop:Destroy()
		scoop = nil
	end
	if ray then
		ray:Destroy()
		ray = nil
	end
	hasLanded = false
end

local function smooth(from: number, to: number, value: number): number
	local share = math.clamp((value - from) / (to - from), 0, 1)
	return share * share * (3 - 2 * share)
end

local function getPlace(stage: unknown, age: number): Place?
	local bob = Vector3.yAxis * math.sin(os.clock() * 1.8) * 0.8
	local goal = HillLayout.GoalPosition + Vector3.yAxis * PRIZE_HEIGHT
	if stage == "Entrance" then
		local called = smooth(CALLED_AT, HOVERS_AT, age)
		local pocketed = smooth(HOVERS_AT + 0.4, HIDDEN_AT, age)
		return {
			Spot = HillLayout.ScoopPerch:Lerp(HOVER, called):Lerp(POCKET, pocketed) + bob,
			Scale = PERCH_SCALE * (1 - math.sqrt(pocketed) * 0.9),
			Spin = pocketed * 10,
		}
	elseif stage == "Fighting" then
		return nil
	elseif stage == "Falling" then
		if age < BossRules.PrizeDropsAt then
			return nil
		end
		local share = (age - BossRules.PrizeDropsAt)
			/ (BossRules.PrizeLandsAt - BossRules.PrizeDropsAt)
		if share < 1 then
			return {
				Spot = DROP_FROM:Lerp(goal, share ^ 1.7),
				Scale = PRIZE_SCALE,
				Spin = age * DROP_SPIN,
			}
		end
		local bounce = math.clamp((age - BossRules.PrizeLandsAt) / BOUNCE_SECONDS, 0, 1)
		return {
			Spot = goal + Vector3.yAxis * math.sin(bounce * math.pi) * BOUNCE_HEIGHT,
			Scale = PRIZE_SCALE,
			Spin = age * DROP_SPIN * (1 - bounce),
		}
	elseif stage == "Scoop" then
		return { Spot = goal + bob, Scale = PRIZE_SCALE, Spin = 0 }
	end
	return { Spot = HillLayout.ScoopPerch + bob, Scale = PERCH_SCALE, Spin = 0 }
end

local function land()
	local floor = HillLayout.GoalPosition
	ImpactClientService:Blast(floor, { Radius = CRATER_RADIUS, Seconds = 6 })
	BurstClientService:Explode(floor + Vector3.yAxis * 4, { GOLD, PALE }, 9)
	BurstClientService:Word(floor + Vector3.yAxis * 14, "GOLDEN SCOOP!", GOLD, 2.4)
	playSound("Boom", floor)
end

local function update()
	local hill = workspace:FindFirstChild("Hill")
	local state = ReplicatedStorage.RoundState
	-- Whoever won holds it from here on.
	if not hill or state:GetAttribute("ScoopHolder") ~= nil then
		remove()
		return
	end
	local model = scoop or build()
	scoop = model
	local stage = state:GetAttribute("BossStage")
	local stageAt = state:GetAttribute("BossStageAt")
	local age = if typeof(stageAt) == "number" then workspace:GetServerTimeNow() - stageAt else 0
	local place = getPlace(stage, age)
	local isDown = stage == "Scoop" or stage == "Falling" and age >= BossRules.PrizeLandsAt
	if isDown and not hasLanded and stage == "Falling" then
		land()
	end
	hasLanded = isDown
	if ray then
		ray.Transparency = if isDown then 0.8 else 1
		ray.CFrame = CFrame.new(HillLayout.GoalPosition + Vector3.yAxis * RAY_LIFT)
			* CFrame.Angles(0, 0, math.rad(90))
	end
	if not place then
		model.Parent = nil
		return
	end
	model.Parent = workspace
	if math.abs(model:GetScale() * PERCH_SCALE - place.Scale) > 0.02 then
		model:ScaleTo(place.Scale / PERCH_SCALE)
	end
	if streak then
		streak.Enabled = stage == "Falling" and not isDown
	end
	-- Around the ice cream, and not around the leaning handle.
	model:PivotTo(
		CFrame.new(place.Spot)
			* CFrame.Angles(0, os.clock() * TURN_SPEED + place.Spin, 0)
			* CFrame.new(GoldenScoopBuilder.Middle * place.Scale * -0.6)
	)
	local time = os.clock()
	local camera = workspace.CurrentCamera
	local isNear = (camera.CFrame.Position - place.Spot).Magnitude < SPARKLE_REACH
	if stage and isNear and time - sparkledAt > SPARKLE_GAP then
		sparkledAt = time
		BurstClientService:Pop(place.Spot, { GOLD, PALE }, 3, 5)
	end
end

function Module:Start()
	RunService.PreRender:Connect(update)
end

return Module

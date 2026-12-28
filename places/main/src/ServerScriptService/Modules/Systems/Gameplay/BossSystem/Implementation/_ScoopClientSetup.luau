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
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const PERCH_SCALE = 4
const PRIZE_SCALE = 1.7
const PRIZE_HEIGHT = 5
const GOLD = Color3.fromRGB(255, 214, 96)
const PALE = Color3.fromRGB(255, 246, 206)
const SPARKLE_GAP = 0.25

local Module = {}

local scoop: Model? = nil
local ray: BasePart? = nil
local sparkledAt = 0

local function build(): Model
	local model = GoldenScoopBuilder.build(PERCH_SCALE)
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 40
	light.Brightness = 2
	light.Parent = model.PrimaryPart
	model.Parent = workspace
	local shaft = Shapes.column("ScoopRay", 9, 90, CFrame.identity, GOLD, {
		Material = Enum.Material.Neon,
		Transparency = 1,
	})
	shaft.CastShadow = false
	shaft.Parent = model
	ray = shaft
	return model
end

local function update()
	local hill = workspace:FindFirstChild("Hill")
	local state = ReplicatedStorage.RoundState
	-- Whoever won holds it from here on.
	local isTaken = state:GetAttribute("ScoopHolder") ~= nil
	if not hill or isTaken then
		if scoop then
			scoop:Destroy()
			scoop = nil
		end
		return
	end
	local model = scoop or build()
	scoop = model
	local stage = state:GetAttribute("BossStage")
	local stageAt = state:GetAttribute("BossStageAt")
	local age = if typeof(stageAt) == "number" then workspace:GetServerTimeNow() - stageAt else 0
	local share = 0
	if stage == "Falling" then
		-- It waits for the boss to go down first.
		share = math.clamp((age - 1.5) / (BossRules.FallSeconds - 1.5), 0, 1)
	elseif stage == "Scoop" then
		share = 1
	end
	local eased = share * share * (3 - 2 * share)
	local time = os.clock()
	local goal = HillLayout.GoalPosition + Vector3.yAxis * PRIZE_HEIGHT
	local spot = HillLayout.ScoopPerch:Lerp(goal, eased)
		+ Vector3.yAxis * (math.sin(time * 1.8) * 0.8 + math.sin(eased * math.pi) * 18)
	local scale = PERCH_SCALE + (PRIZE_SCALE - PERCH_SCALE) * eased
	if math.abs(model:GetScale() * PERCH_SCALE - scale) > 0.02 then
		model:ScaleTo(scale / PERCH_SCALE)
	end
	model:PivotTo(CFrame.new(spot) * CFrame.Angles(0, time * 1.3, 0.12))
	if ray then
		ray.Transparency = if stage == "Scoop" then 0.72 else 1
		ray.CFrame = CFrame.new(goal + Vector3.yAxis * 40) * CFrame.Angles(0, 0, math.rad(90))
	end
	local camera = workspace.CurrentCamera
	local isNear = (camera.CFrame.Position - spot).Magnitude < 200
	if share > 0 and isNear and time - sparkledAt > SPARKLE_GAP then
		sparkledAt = time
		BurstClientService:Pop(spot, { GOLD, PALE }, 3, 5)
	end
end

function Module:Start()
	RunService.PreRender:Connect(update)
end

return Module

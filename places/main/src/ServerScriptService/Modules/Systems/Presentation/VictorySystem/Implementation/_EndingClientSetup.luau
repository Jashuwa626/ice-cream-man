--!strict

const CollectionService = game:GetService("CollectionService")
const GuiService = game:GetService("GuiService")
const Lighting = game:GetService("Lighting")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const AnnouncerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/AnnouncerSystem/SystemPackage/AnnouncerClientService"
)
const BurnTitleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/BurnTitleClientService"
)
const DanceScene = require("./DanceScene")
const EndingRules = require("../SystemPackage/EndingRules")
const EndingTypes = require("./EndingTypes")
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const ParadeScene = require("./ParadeScene")
const RunnerCast = require("./RunnerCast")
const RunnersFallScene = require("./RunnersFallScene")
const SceneClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/SceneClientService"
)
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const ShotClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/ShotClientService"
)
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)
const TruckFallScene = require("./TruckFallScene")
const TruckPuppet = require("./TruckPuppet")

const FADE_SECONDS = 0.45
const LAST_FADE_SECONDS = 1.6
-- Black until the hub is there, or this long.
const LONGEST_BLACK_SECONDS = 6
const REMEMBER_GAP = 0.7
const RUN_PHASES: { [string]: boolean? } = { GetReady = true, HeadStart = true, Live = true }
const SHAKE_STEP = "EndingShake"
const SHAKE_FADE = 5
const HIDDEN_NAMES = { "Truck", "Boss", "BossProp" }

const BUILDERS: { [EndingRules.Ending]: (stage: EndingTypes.Stage) -> EndingTypes.Scene } = {
	Parade = ParadeScene.build,
	TruckFall = TruckFallScene.build,
	DanceBattle = DanceScene.build,
	RunnersFall = RunnersFallScene.build,
}

local Module = {}

local player = Players.LocalPlayer
local isPlaying = false
local shakeAmount = 0

local function isAtGame(): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Round" or activity == "Watching" or SpectateClientService:IsWatching()
end

-- Everything real that would stand around in a scene: the truck, the boss, whoever
-- played, and what lies on the castle floor. Some of it turns up while a scene runs.
local function gatherHidden(hidden: { [Instance]: boolean? })
	local function hide(model: Instance)
		if not hidden[model] then
			hidden[model] = true
			model:SetAttribute("IsOffstage", true)
		end
	end
	for _, tag in { "Pickup", "PickupDisplay" } do
		for _, pickup in CollectionService:GetTagged(tag) do
			hide(pickup)
		end
	end
	for _, model in workspace:GetChildren() do
		if table.find(HIDDEN_NAMES, model.Name) then
			hide(model)
		elseif model:IsA("Model") then
			local owner = Players:GetPlayerFromCharacter(model)
			local isInRound = owner ~= nil and owner:GetAttribute("Activity") == "Round"
			if isInRound or model:GetAttribute("IsRunner") then
				hide(model)
			end
		end
	end
end

local function setPartHidden(part: Instance, isHidden: boolean)
	if part:IsA("BasePart") or part:IsA("Decal") then
		(part :: any).LocalTransparencyModifier = if isHidden then 1 else 0
	elseif part:IsA("LayerCollector") then
		part.Enabled = not isHidden
	end
end

-- The camera scripts keep showing a player their own character, so this has to run on
-- every frame.
local function setHidden(models: { [Instance]: boolean? }, isHidden: boolean)
	for model in models do
		setPartHidden(model, isHidden)
		for _, part in model:GetDescendants() do
			setPartHidden(part, isHidden)
		end
	end
end

local function fade(cover: Frame, transparency: number, seconds: number)
	TweenService:Create(cover, TweenInfo.new(seconds), { BackgroundTransparency = transparency })
		:Play()
end

local function shake(deltaTime: number)
	shakeAmount *= math.exp(-SHAKE_FADE * deltaTime)
	if shakeAmount > 0.01 then
		local time = os.clock()
		local offset = Vector3.new(math.sin(time * 83), math.cos(time * 71), 0) * shakeAmount
		local camera = workspace.CurrentCamera
		camera.CFrame *= CFrame.new(offset)
	end
end

local function flash(seconds: number)
	local look = Instance.new("ColorCorrectionEffect")
	look.Saturation = -1
	look.Contrast = 1.4
	look.Brightness = 0.25
	look.Parent = Lighting
	task.delay(seconds, function()
		look:Destroy()
	end)
end

local function playAsync(ending: EndingRules.Ending)
	local isStill = GuiService.ReducedMotionEnabled or SettingsClientService:Get().HasCalmCamera
	local gui = Instance.new("ScreenGui")
	gui.Name = "Ending"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local cover = Instance.new("Frame")
	cover.Size = UDim2.fromScale(1, 1)
	cover.BorderSizePixel = 0
	cover.BackgroundColor3 = Color3.fromRGB(12, 8, 14)
	cover.BackgroundTransparency = 1
	cover.ZIndex = 5
	cover.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	fade(cover, 0, FADE_SECONDS)
	task.wait(FADE_SECONDS)

	SceneClientService:SetGuisShown(false)
	local folder = Instance.new("Folder")
	folder.Name = "Parade"
	folder.Parent = workspace
	local scene = BUILDERS[ending]({
		Folder = folder,
		IsStill = isStill,
		Runners = RunnerCast.getAll(),
		Shake = function(amount)
			if not isStill then
				shakeAmount = math.max(shakeAmount, amount)
			end
		end,
		Flash = function(seconds)
			if not isStill then
				flash(seconds)
			end
		end,
	})
	local hidden: { [Instance]: boolean? } = {}
	local startedAt = os.clock()
	local connections = {
		RunService.PreRender:Connect(function(deltaTime)
			gatherHidden(hidden)
			setHidden(hidden, true)
			scene.Update(os.clock() - startedAt, deltaTime)
		end),
		-- After the walk has set every joint for this frame.
		RunService.PreSimulation:Connect(function()
			if scene.Pose then
				scene.Pose(os.clock() - startedAt)
			end
		end),
	}
	-- Over the camera shots.
	RunService:BindToRenderStep(SHAKE_STEP, Enum.RenderPriority.Camera.Value + 6, shake)
	fade(cover, 1, FADE_SECONDS)
	task.delay(scene.VoiceAt, function()
		AnnouncerClientService:Say(scene.Voice)
	end)
	task.delay(scene.TitleAt, function()
		BurnTitleClientService:ShowAsync(scene.Title, scene.TitleSeconds, isStill)
		if gui.Parent and scene.Caption then
			local label = HudView.createLabel("Caption", 24, gui)
			label.AnchorPoint = Vector2.new(0.5, 1)
			label.Position = UDim2.new(0.5, 0, 1, -34)
			label.Text = scene.Caption
		end
	end)
	local sceneSeconds = 0
	for _, shot in scene.Shots do
		sceneSeconds += shot.Seconds
	end
	task.delay(sceneSeconds - LAST_FADE_SECONDS, fade, cover, 0, LAST_FADE_SECONDS)
	ShotClientService:PlayAsync(scene.Shots, isStill)
	SceneClientService:ReturnCamera()

	RunService:UnbindFromRenderStep(SHAKE_STEP)
	for _, connection in connections do
		connection:Disconnect()
	end
	if scene.Stop then
		scene.Stop()
	end
	folder:Destroy()
	RunnerCast.clear()
	local blackSince = os.clock()
	while isAtGame() and os.clock() - blackSince < LONGEST_BLACK_SECONDS do
		task.wait()
	end
	setHidden(hidden, false)
	for model in hidden do
		model:SetAttribute("IsOffstage", nil)
	end
	SceneClientService:SetGuisShown(true)
	fade(cover, 1, FADE_SECONDS)
	task.wait(FADE_SECONDS)
	gui:Destroy()
end

function Module:Start()
	AnnouncerClientService:Prepare({ "Victory!", "Defeat!" })
	local state = ReplicatedStorage.RoundState
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = state:GetAttribute("Phase")
		if phase == "Results" and isAtGame() and not isPlaying then
			local ending =
				EndingRules.choose(state:GetAttribute("Outcome"), player:GetAttribute("Side"))
			if ending then
				isPlaying = true
				playAsync(ending :: EndingRules.Ending)
				isPlaying = false
			end
		elseif phase == "GetReady" then
			RunnerCast.clear()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(REMEMBER_GAP)
			if RUN_PHASES[state:GetAttribute("Phase")] and not isPlaying and isAtGame() then
				RunnerCast.rememberNext()
				TruckPuppet.remember()
			end
		end
	end)
end

return Module

--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const SoundService = game:GetService("SoundService")
const TweenService = game:GetService("TweenService")

const AnnouncerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/AnnouncerSystem/SystemPackage/AnnouncerClientService"
)
const BurnTitleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/BurnTitleClientService"
)
const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const CrowdClientService = require("../SystemPackage/CrowdClientService")
const GoldenScoopBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/GoldenScoopBuilder"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const SceneClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/SceneClientService"
)
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const ShotClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/ShotClientService"
)
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)
const loopSound = require("@game/ServerScriptService/Modules/Utilities/loopSound")

type Shot = ShotClientService.Shot
type Marcher = {
	Model: Model,
	Offset: Vector3,
	Height: number,
	Shoulder: Instance?, -- the joint of the arm it waves with
}

-- Together with the fades this fills the seconds _RoundSetup leaves for it.
const MARCH_SECONDS = 12.6
const FADE_SECONDS = 0.45
const LAST_FADE_SECONDS = 1.6
-- Black until the hub is there, or this long.
const LONGEST_BLACK_SECONDS = 6
const MARCH_SPEED = 8
const MARCH_FROM = 4 -- studs down the road from the castle gate
const CROWD_SIZE = 52
const CROWD_GAP = 5.4
const TITLE_SECONDS = 3.6
const CONFETTI_GAP = 0.5
const WALK_ANIMATION = "rbxassetid://507777826"
const HOLD_ANIMATION = "rbxassetid://507768375"
const WAVE_SPEED = 9

local Module = {}

local player = Players.LocalPlayer
local isPlaying = false

local function isAtGame(): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Round" or activity == "Watching" or SpectateClientService:IsWatching()
end

local function findGround(position: Vector3): number
	local hill = workspace:FindFirstChild("Hill")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = if hill then { hill } else {}
	params.RespectCanCollide = true
	local hit = workspace:Raycast(position + Vector3.yAxis * 12, -Vector3.yAxis * 40, params)
	return if hit then hit.Position.Y else position.Y
end

-- The road at a distance down from the castle gate.
local function getRoad(across: number, down: number): Vector3
	return HillLayout.toWorld(across, 0, HillLayout.RampLength - down)
end

local function playTrack(animator: Animator, id: string, priority: Enum.AnimationPriority)
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = animator:LoadAnimation(animation)
	track.Looped = true
	track.Priority = priority
	track:Play()
end

local function dressMarcher(model: Model)
	for name in model:GetAttributes() do
		model:SetAttribute(name, nil)
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BaseScript") or descendant:IsA("Model") or descendant:IsA("Sound") then
			descendant:Destroy()
		elseif descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint") then
			(descendant :: any).Enabled = true
		elseif descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.LocalTransparencyModifier = 0
		end
	end
end

local function giveScoop(model: Model)
	local hand = model:FindFirstChild("RightHand")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local scoop = GoldenScoopBuilder.build(0.62, true)
	local grip = scoop.PrimaryPart :: BasePart
	-- Held out in front, the hand points forward, so this turns the scoop upright.
	scoop:PivotTo(hand.CFrame * CFrame.new(0, -0.3, -0.5) * CFrame.Angles(-math.pi / 2, 0, 0))
	Shapes.weld(grip, hand)
	scoop.Parent = model
	local sparkle = Instance.new("PointLight")
	sparkle.Color = Color3.fromRGB(255, 214, 96)
	sparkle.Range = 12
	sparkle.Parent = grip
end

local function gatherMarchers(stage: Instance): { Marcher }
	local marchers: { Marcher } = {}
	local others = 0
	for _, character in workspace:GetChildren() do
		if not character:IsA("Model") or not character:GetAttribute("IsRunner") then
			continue
		end
		local isHolder = character:GetAttribute("HasGoldenScoop") == true
		character.Archivable = true
		local model = character:Clone()
		dressMarcher(model)
		model.Name = "Marcher"
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart")
		if not humanoid or not root or not root:IsA("BasePart") then
			model:Destroy()
			continue
		end
		humanoid.PlatformStand = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		root.Anchored = true
		model.PrimaryPart = root
		model.Parent = stage
		local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = humanoid
		playTrack(animator, WALK_ANIMATION, Enum.AnimationPriority.Movement)
		local offset = Vector3.zero
		if isHolder then
			playTrack(animator, HOLD_ANIMATION, Enum.AnimationPriority.Action)
			giveScoop(model)
		else
			others += 1
			local side = if others % 2 == 0 then 1 else -1
			offset = Vector3.new(side * 5, 0, -2 - 5 * ((others - 1) // 2))
		end
		table.insert(marchers, {
			Model = model,
			Offset = offset,
			Height = humanoid.HipHeight + root.Size.Y / 2,
			Shoulder = if isHolder then nil else model:FindFirstChild("RightShoulder", true),
		})
	end
	return marchers
end

-- An emote would stop their legs, so the wave goes on top of the walk.
local function wave(marchers: { Marcher }, time: number)
	for index, marcher in marchers do
		if marcher.Shoulder then
			local swing = math.sin(time * WAVE_SPEED + index * 1.7) * 0.35
			(marcher.Shoulder :: any).Transform = CFrame.Angles(math.rad(168), 0, 0.3 + swing)
		end
	end
end

local function fillCrowd(stage: Instance)
	local spots: { CFrame } = {}
	local edge = math.min(HillLayout.getRampWidth() / 2 - 4, 19)
	for index = 0, CROWD_SIZE - 1 do
		local side = if index % 2 == 0 then 1 else -1
		local row = (index // 2) % 2
		local down = (index // 2) * CROWD_GAP / 1.4 + 6
		local spot = getRoad(side * (edge - 5 + row * 4.4), down)
		local ground = Vector3.new(spot.X, findGround(spot), spot.Z)
		-- Turned a little uphill, toward whoever is coming.
		table.insert(spots, CFrame.lookAlong(ground, Vector3.new(-side, 0, -0.45)))
	end
	CrowdClientService:Fill(spots, stage)
end

local function getShots(): { Shot }
	local function at(across: number, height: number, down: number): Vector3
		return getRoad(across, down) + Vector3.yAxis * height
	end
	return {
		-- Out of the gate, with the castle behind them.
		{
			Seconds = 4.2,
			FieldOfView = 60,
			From = { Eye = at(5, 4, 24), Target = at(0, 6, 4) },
			To = { Eye = at(-5, 6, 62), Target = at(0, 6, 34) },
		},
		-- From behind the crowd on one side.
		{
			Seconds = 3.9,
			FieldOfView = 55,
			From = { Eye = at(24, 9, 52), Target = at(0, 3, 40) },
			To = { Eye = at(22, 9, 84), Target = at(0, 3, 68) },
		},
		-- Up and away over everybody, back at the castle on its hill.
		{
			Seconds = MARCH_SECONDS - 4.2 - 3.9,
			FieldOfView = 66,
			From = { Eye = at(0, 9, 104), Target = at(0, 5, 76) },
			To = { Eye = at(0, 34, 138), Target = at(0, 14, 60) },
		},
	}
end

-- The truck, and whoever drove it. They are still up there after it blows up.
local function gatherHidden(): { Instance }
	local hidden: { Instance } = {}
	local truck = workspace:FindFirstChild("Truck")
	if truck then
		table.insert(hidden, truck)
	end
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local isInRound = other:GetAttribute("Activity") == "Round"
		if character and isInRound and not character:GetAttribute("IsRunner") then
			table.insert(hidden, character)
		end
	end
	for _, model in hidden do
		model:SetAttribute("IsOffstage", true)
	end
	return hidden
end

-- The camera scripts keep showing a player their own character, so this has to run on
-- every frame.
local function setHidden(models: { Instance }, isHidden: boolean)
	for _, model in models do
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") or part:IsA("Decal") then
				(part :: any).LocalTransparencyModifier = if isHidden then 1 else 0
			elseif part:IsA("LayerCollector") then
				part.Enabled = not isHidden
			end
		end
	end
end

local function fade(cover: Frame, transparency: number, seconds: number)
	TweenService:Create(cover, TweenInfo.new(seconds), { BackgroundTransparency = transparency })
		:Play()
end

local function playAsync()
	local isStill = GuiService.ReducedMotionEnabled or SettingsClientService:Get().HasCalmCamera
	local gui = Instance.new("ScreenGui")
	gui.Name = "Victory"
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
	local stage = Instance.new("Folder")
	stage.Name = "Parade"
	stage.Parent = workspace
	local marchers = gatherMarchers(stage)
	fillCrowd(stage)
	local hidden = gatherHidden()
	local cheer = loopSound("Crowd", SoundService)
	local startedAt = os.clock()
	local confettiAt = 0
	local march = RunService.PreRender:Connect(function()
		local time = os.clock() - startedAt
		local down = MARCH_FROM + time * MARCH_SPEED
		setHidden(hidden, true)
		for _, marcher in marchers do
			local spot = getRoad(marcher.Offset.X, down + marcher.Offset.Z)
			local ground = Vector3.new(spot.X, findGround(spot) + marcher.Height, spot.Z)
			marcher.Model:PivotTo(CFrame.lookAlong(ground, Vector3.zAxis))
		end
		if time - confettiAt > CONFETTI_GAP then
			confettiAt = time
			for _, side in { -1, 1 } do
				BurstClientService:Confetti(
					getRoad(side * 11, down + 6) + Vector3.yAxis * 5,
					if isStill then 5 else 12
				)
			end
		end
	end)
	-- After the walk has set every joint for this frame.
	local waving = RunService.PreSimulation:Connect(function()
		wave(marchers, os.clock() - startedAt)
	end)
	fade(cover, 1, FADE_SECONDS)
	AnnouncerClientService:Say("Victory!")
	task.spawn(function()
		BurnTitleClientService:ShowAsync("VICTORY!", TITLE_SECONDS, isStill)
		local holder = ReplicatedStorage.RoundState:GetAttribute("ScoopHolder")
		if gui.Parent and typeof(holder) == "string" then
			local label = HudView.createLabel("Holder", 24, gui)
			label.AnchorPoint = Vector2.new(0.5, 1)
			label.Position = UDim2.new(0.5, 0, 1, -34)
			label.Text = `{holder} won the Golden Scoop!`
		end
	end)
	task.delay(MARCH_SECONDS - LAST_FADE_SECONDS, fade, cover, 0, LAST_FADE_SECONDS)
	ShotClientService:PlayAsync(getShots(), isStill)
	SceneClientService:ReturnCamera()

	march:Disconnect()
	waving:Disconnect()
	CrowdClientService:Clear()
	stage:Destroy()
	TweenService:Create(cheer, TweenInfo.new(1), { Volume = 0 }):Play()
	task.delay(1, function()
		cheer:Destroy()
	end)
	local blackSince = os.clock()
	while isAtGame() and os.clock() - blackSince < LONGEST_BLACK_SECONDS do
		task.wait()
	end
	setHidden(hidden, false)
	for _, model in hidden do
		model:SetAttribute("IsOffstage", nil)
	end
	SceneClientService:SetGuisShown(true)
	fade(cover, 1, FADE_SECONDS)
	task.wait(FADE_SECONDS)
	gui:Destroy()
end

function Module:Start()
	local state = ReplicatedStorage.RoundState
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		local hasWon = state:GetAttribute("Outcome") == "GoldenScoop"
		if state:GetAttribute("Phase") == "Results" and hasWon and isAtGame() and not isPlaying then
			isPlaying = true
			playAsync()
			isPlaying = false
		end
	end)
end

return Module

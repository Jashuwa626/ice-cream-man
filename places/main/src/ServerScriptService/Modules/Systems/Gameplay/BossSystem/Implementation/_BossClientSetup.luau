--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const BossActor = require("../SystemPackage/BossActor")
const BossAttackEffects = require("./BossAttackEffects")
const BossBarView = require("../SystemPackage/BossBarView")
const BossCatalog = require("./BossCatalog")
const BossManners = require("../SystemPackage/BossManners")
const BossProps = require("../SystemPackage/BossProps")
const BossRules = require("../SystemPackage/BossRules")
const BossSculpture = require("../SystemPackage/BossSculpture")
const BossSpeech = require("../SystemPackage/BossSpeech")
const BossSpeechView = require("../SystemPackage/BossSpeechView")
const BossThrone = require("../SystemPackage/BossThrone")
const BossTypes = require("../SystemPackage/BossTypes")
const BossVoiceCatalog = require("./BossVoiceCatalog")
const BurnTitleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/BurnTitleClientService"
)
const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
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
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type Shot = ShotClientService.Shot
type Bones = { [string]: CFrame }

-- A boss as this player sees it.
type Show = {
	Hill: Instance,
	Look: BossTypes.Look,
	Boss: BossSculpture.Boss,
	Prop: BossProps.Prop,
	Throne: Model,
	Block: BasePart, -- keeps runners from walking through its boots
	GetLine: (BossSpeech.Fight) -> BossSpeech.Line?,
	Goal: BossManners.Goal,
	Facing: number,
	Bones: Bones, -- in the world, after the last frame
	Stage: BossTypes.Stage?,
	HasProp: boolean,
}

const TITLE_AT = 2.5
const TITLE_SECONDS = 2.9
const TURN_RESPONSE = 2
const FACING_RESPONSE = 6
const MOST_TURN = 0.7
const HURT_SECONDS = 0.35
const TRAIL_RESPONSE = 2.4
const SHAKE_FADE = 5
const GROWL_GAP = NumberRange.new(9, 15)
const FOOTSTEP_GAP = 0.45
const FOOTSTEP_REACH = 130
const SMOKE_REACH = 11
const BLOCK_SIZE = Vector3.new(26, 30, 16)
-- Around a match, whenever there is a map to stand on.
const WAITING_PHASES: { [unknown]: boolean? } = {
	Intro = true,
	GetReady = true,
	HeadStart = true,
	Live = true,
	Results = true,
}

local Module = {}

local player = Players.LocalPlayer
local show: Show? = nil
local lastAttack: BossTypes.Attack? = nil
local isTalking = false
local heading = 0
local hurtAt = 0
local trailShare = 1
local growlAt = 0
local steppedAt = 0
local shownAge = 0
local shakeAmount = 0
local random = Random.new()

local function isAtGame(): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Round" or activity == "Watching" or SpectateClientService:IsWatching()
end

local function isCalm(): boolean
	return GuiService.ReducedMotionEnabled or SettingsClientService:Get().HasCalmCamera
end

local function shake(amount: number)
	if not isCalm() then
		shakeAmount = math.max(shakeAmount, amount)
	end
end

local function removeShow()
	if show then
		show.Boss.Model:Destroy()
		show.Prop.Model:Destroy()
		show.Throne:Destroy()
		show.Block:Destroy()
	end
	show = nil
	lastAttack = nil
	isTalking = false
	BossAttackEffects.clear()
end

local function getStage(): BossTypes.Stage?
	local state = ReplicatedStorage.RoundState
	local stage = state:GetAttribute("BossStage")
	if typeof(stage) == "string" then
		return stage :: BossTypes.Stage
	end
	return if WAITING_PHASES[state:GetAttribute("Phase")] then "Waiting" else nil
end

local function buildShow(hill: Instance, bar: BossBarView.BossBar): Show
	local mapId = hill:GetAttribute("MapId")
	local look = BossCatalog.get(mapId)
	local boss = BossSculpture.build(look)
	boss.Model.Parent = workspace
	local throne =
		BossThrone.build(look, CFrame.new(HillLayout.ThronePosition) * CFrame.Angles(0, math.pi, 0))
	throne.Parent = workspace
	local block = Shapes.block(
		"BossBlock",
		BLOCK_SIZE,
		CFrame.new(HillLayout.BossMiddle + Vector3.yAxis * BLOCK_SIZE.Y / 2),
		Color3.new(1, 1, 1),
		{ Transparency = 1 }
	)
	block.CastShadow = false
	block.Parent = workspace
	BossBarView.setBoss(bar, look)
	heading = 0
	trailShare = 1
	return {
		Hill = hill,
		Look = look,
		Boss = boss,
		Prop = BossProps.build(look),
		Throne = throne,
		Block = block,
		GetLine = BossSpeech.new(BossVoiceCatalog.get(mapId)),
		Goal = BossManners.getPlain(look.Rig, 0),
		Facing = math.pi,
		Bones = {},
		HasProp = false,
	}
end

local function getShots(rig: BossTypes.Rig): { Shot }
	local middle = HillLayout.BossMiddle
	local throne = HillLayout.ThronePosition
	local face = (rig.Leg + BossRules.AnkleHeight + rig.Jaw.Y) * BossRules.Scale
	return {
		-- Up from its boots, while it minds its own business.
		{
			Seconds = BossRules.EmoteFrom,
			FieldOfView = 62,
			From = {
				Eye = middle + Vector3.new(-20, 4, 44),
				Target = middle + Vector3.new(0, face * 0.35, 0),
			},
			To = {
				Eye = middle + Vector3.new(-15, 9, 52),
				Target = middle + Vector3.new(0, face * 0.8, 0),
			},
		},
		-- Close enough to see its face as it shows off.
		{
			Seconds = BossRules.EmoteTo - BossRules.EmoteFrom,
			FieldOfView = 52,
			From = {
				Eye = middle + Vector3.new(22, face - 6, 66),
				Target = middle + Vector3.new(0, face - 7, 0),
			},
			To = {
				Eye = middle + Vector3.new(9, face - 9, 58),
				Target = middle + Vector3.new(0, face - 6, 0),
			},
		},
		-- After it, as it walks away.
		{
			Seconds = BossRules.ArrivedAt - BossRules.EmoteTo,
			FieldOfView = 64,
			From = {
				Eye = middle + Vector3.new(-32, 12, 44),
				Target = middle + Vector3.new(0, face * 0.7, 0),
			},
			To = {
				Eye = middle + Vector3.new(-24, 18, 14),
				Target = throne + Vector3.new(0, face * 0.6, 0),
			},
		},
		-- And how it sits down.
		{
			Seconds = BossRules.EntranceSeconds - BossRules.ArrivedAt,
			FieldOfView = 60,
			From = {
				Eye = throne + Vector3.new(16, 22, 92),
				Target = throne + Vector3.new(0, 28, 0),
			},
			To = {
				Eye = throne + Vector3.new(8, 24, 82),
				Target = throne + Vector3.new(0, 30, 0),
			},
		},
	}
end

local function playEntranceAsync(look: BossTypes.Look)
	SceneClientService:SetGuisShown(false)
	task.delay(TITLE_AT, function()
		if getStage() == "Entrance" then
			BurnTitleClientService:ShowAsync(string.upper(look.Name), TITLE_SECONDS, isCalm())
		end
	end)
	ShotClientService:PlayAsync(getShots(look.Rig), isCalm())
	SceneClientService:ReturnCamera()
	SceneClientService:SetGuisShown(true)
end

local function onStageChanged(newShow: Show, stage: BossTypes.Stage, age: number)
	newShow.Block.CanCollide = stage == "Waiting"
	if stage == "Entrance" and age < 1 then
		task.spawn(playEntranceAsync, newShow.Look)
	elseif stage == "Fighting" then
		growlAt = os.clock() + random:NextNumber(GROWL_GAP.Min, GROWL_GAP.Max)
	elseif stage == "Falling" then
		BossAttackEffects.clear()
		playSound("BossGrowl", HillLayout.BossPosition)
	end
end

local function getHeadingGoal(): number
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local watched = if root
			and root:IsA("BasePart")
			and character
			and character:GetAttribute("IsRunner")
		then root.Position
		else camera.CFrame.Position
	local offset = watched - HillLayout.BossMiddle
	return math.clamp(math.atan2(offset.X, offset.Z), -MOST_TURN, MOST_TURN)
end

local function getResponse(rate: number, deltaTime: number): number
	return 1 - math.exp(-rate * deltaTime)
end

-- Every part of a boss chases where it wants to be, so nothing it does ever snaps.
local function followGoal(goal: BossManners.Goal, wanted: BossManners.Goal, deltaTime: number)
	local share = getResponse(wanted.Haste, deltaTime)
	goal.Hips = goal.Hips:Lerp(wanted.Hips, share)
	goal.Lean = goal.Lean:Lerp(wanted.Lean, share)
	goal.Left = goal.Left:Lerp(wanted.Left, share)
	goal.Right = goal.Right:Lerp(wanted.Right, share)
	goal.LeftFoot = goal.LeftFoot:Lerp(wanted.LeftFoot, share)
	goal.RightFoot = goal.RightFoot:Lerp(wanted.RightFoot, share)
	goal.Nod += (wanted.Nod - goal.Nod) * share
	goal.Turn += (wanted.Turn - goal.Turn) * share
	goal.Tilt += (wanted.Tilt - goal.Tilt) * share
	goal.Grasp += (wanted.Grasp - goal.Grasp) * share
	goal.Roar += (wanted.Roar - goal.Roar) * share
end

local function smokeProp(current: Show)
	for _, bone in current.Prop.Poofs do
		local place = current.Bones[bone]
		if place then
			BurstClientService:Smoke(place.Position, SMOKE_REACH)
			playSound("Pop", place.Position)
		end
	end
end

local function movePieces(current: Show)
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	local function add(pieces: { BossSculpture.Piece })
		for _, piece in pieces do
			local bone = current.Bones[piece.Bone]
			local offset = piece.Offset
			table.insert(parts, piece.Part)
			table.insert(cframes, bone * (offset.Rotation + offset.Position * BossRules.Scale))
		end
	end
	add(current.Boss.Pieces)
	if current.HasProp then
		add(current.Prop.Pieces)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function stepLoudly(place: Vector3)
	if os.clock() - steppedAt < FOOTSTEP_GAP then
		return
	end
	steppedAt = os.clock()
	local gap = (workspace.CurrentCamera.CFrame.Position - place).Magnitude
	shake(0.4 * math.clamp(1 - gap / FOOTSTEP_REACH, 0, 1))
	playSound("Land", place)
end

local function playMoments(current: Show, stage: BossTypes.Stage, age: number)
	local rig: BossTypes.Rig = current.Look.Rig
	if stage == "Entrance" then
		local shown = age - BossRules.EmoteFrom
		if BossManners.isThump(rig.Stance, shownAge, shown) then
			shake(1.1)
			playSound("BossSlam", HillLayout.BossMiddle)
			BurstClientService:Smoke(HillLayout.BossMiddle + Vector3.yAxis * 2, SMOKE_REACH)
		end
		if shownAge < 2 and shown >= 2 then
			playSound("BossRoar", HillLayout.BossMiddle + Vector3.yAxis * 40)
		end
		shownAge = shown
	elseif stage == "Fighting" and os.clock() > growlAt then
		growlAt = os.clock() + random:NextNumber(GROWL_GAP.Min, GROWL_GAP.Max)
		playSound("BossGrowl", HillLayout.BossPosition)
	end
end

local function updateBoss(current: Show, stage: BossTypes.Stage, deltaTime: number)
	local state = ReplicatedStorage.RoundState
	local stageAt = state:GetAttribute("BossStageAt")
	local now = workspace:GetServerTimeNow()
	local age = if typeof(stageAt) == "number" then now - stageAt else 0
	if current.Stage ~= stage then
		current.Stage = stage
		onStageChanged(current, stage, age)
	end
	heading += (getHeadingGoal() - heading) * getResponse(TURN_RESPONSE, deltaTime)
	playMoments(current, stage, age)

	local restsAt = state:GetAttribute("BossRestsAt")
	local rig = current.Look.Rig
	local acting = BossActor.act(rig, {
		Stage = stage,
		Age = age,
		Now = now,
		Attack = lastAttack,
		Heading = heading,
		HurtShare = math.clamp(1 - (os.clock() - hurtAt) / HURT_SECONDS, 0, 1),
		IsTalking = isTalking,
		IsResting = typeof(restsAt) == "number"
			and now > restsAt
			and now < restsAt + BossRules.RestSeconds - 0.4,
	}, { Middle = HillLayout.BossMiddle, Throne = HillLayout.ThronePosition })
	followGoal(current.Goal, acting.Goal, deltaTime)
	-- The short way around.
	local turn = (acting.Facing - current.Facing + math.pi) % (math.pi * 2) - math.pi
	current.Facing += turn * getResponse(FACING_RESPONSE, deltaTime)
	if acting.IsWalking then
		stepLoudly(acting.Place)
	end

	local bones = BossSculpture.getBones(rig, current.Goal)
	if current.Prop.Move then
		current.Prop.Move(bones, now)
	end
	local root = CFrame.new(acting.Place) * CFrame.Angles(0, current.Facing, 0)
	for name, bone in bones do
		current.Bones[name] = root * (bone.Rotation + bone.Position * BossRules.Scale)
	end
	if acting.HasProp ~= current.HasProp then
		current.HasProp = acting.HasProp
		current.Prop.Model.Parent = if acting.HasProp then workspace else nil
		smokeProp(current)
	end
	movePieces(current)
end

local function getSource(cast: BossTypes.Cast): Vector3
	local bone = if show then show.Bones[if cast == "Throw" then "RightHand" else "Head"] else nil
	if not bone then
		return HillLayout.BossPosition
	end
	-- From the eyes, or off the top of the head.
	local lift = if cast == "Glare" then 5 elseif cast == "Shake" then 12 else 0
	return (bone * CFrame.new(0, lift, if cast == "Glare" then -7 else 0)).Position
end

local function updateBar(bar: BossBarView.BossBar, deltaTime: number)
	local state = ReplicatedStorage.RoundState
	local stage = state:GetAttribute("BossStage")
	local holder = bar.Gui:FindFirstChild("Holder") :: Frame
	holder.Visible = isAtGame() and (stage == "Fighting" or stage == "Falling")
	local health = state:GetAttribute("BossHealth")
	local most = state:GetAttribute("BossMaxHealth")
	if not holder.Visible or typeof(health) ~= "number" or typeof(most) ~= "number" then
		return
	end
	local share = health / most
	trailShare = math.max(
		trailShare + (share - trailShare) * (1 - math.exp(-TRAIL_RESPONSE * deltaTime)),
		share
	)
	BossBarView.setHealth(bar, share, trailShare)
end

local function updateSpeech(bubble: BossSpeechView.SpeechBubble)
	local state = ReplicatedStorage.RoundState
	local stage = state:GetAttribute("BossStage")
	local stageAt = state:GetAttribute("BossStageAt")
	local health = state:GetAttribute("BossHealth")
	local most = state:GetAttribute("BossMaxHealth")
	if
		not show
		or typeof(stage) ~= "string"
		or typeof(stageAt) ~= "number"
		or typeof(health) ~= "number"
		or typeof(most) ~= "number"
	then
		isTalking = BossSpeechView.show(bubble, nil, 0)
		return
	end
	local now = workspace:GetServerTimeNow()
	local line = show.GetLine({
		Stage = stage :: BossTypes.Stage,
		StageAt = stageAt,
		Now = now,
		HealthShare = health / most,
		Attack = lastAttack,
	})
	isTalking =
		BossSpeechView.show(bubble, line and line.Text, if line then now - line.StartsAt else 0)
end

-- Only moves the camera, because turning it would throw off a runner's aim.
local function updateShake(deltaTime: number)
	shakeAmount *= math.exp(-SHAKE_FADE * deltaTime)
	local camera = workspace.CurrentCamera
	if shakeAmount > 0.02 and camera and isAtGame() then
		local time = os.clock()
		local jolt = Vector3.new(math.sin(time * 71), math.cos(time * 83), 0) * shakeAmount
		camera.CFrame *= CFrame.new(jolt)
	end
end

function Module:Start()
	local state = ReplicatedStorage.RoundState
	task.spawn(function()
		local bar = BossBarView.build(player:WaitForChild("PlayerGui"))
		bar.Gui.Enabled = true
		local bubble = BossSpeechView.build(bar.Gui:FindFirstChild("Holder") :: Frame)
		BossAttackEffects.setShake(shake)
		BossAttackEffects.setSource(getSource)
		state:GetAttributeChangedSignal("BossHealth"):Connect(function()
			if state:GetAttribute("BossStage") == "Fighting" and show then
				hurtAt = os.clock()
				local spot = HillLayout.BossPosition
					+ Vector3.new(random:NextNumber(-10, 10), random:NextNumber(-12, 12), 12)
				BurstClientService:Pop(spot, show.Look.Scoops, 8, 10)
			end
		end)
		ReplicatedStorage.Remotes.BossAttack.OnClientEvent:Connect(
			function(attack: BossTypes.Attack)
				lastAttack = attack
				if show then
					BossAttackEffects.add(attack, show.Look)
				end
			end
		)
		RunService.PreRender:Connect(function(deltaTime: number)
			local hill = workspace:FindFirstChild("Hill")
			local stage = if hill and isAtGame() then getStage() else nil
			if show and (not stage or show.Hill ~= hill) then
				removeShow()
			end
			if hill and stage then
				local current = show or buildShow(hill, bar)
				show = current
				updateBoss(current, stage :: BossTypes.Stage, deltaTime)
			end
			BossAttackEffects.update(workspace:GetServerTimeNow())
			updateBar(bar, deltaTime)
			updateSpeech(bubble)
		end)
		RunService:BindToRenderStep("BossShake", Enum.RenderPriority.Camera.Value + 8, updateShake)
	end)
end

return Module

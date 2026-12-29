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
const BossVoiceClientService = require("../SystemPackage/BossVoiceClientService")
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
const ImpactClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/ImpactClientService"
)
const SceneClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/SceneClientService"
)
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const SettingsRules = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsRules"
)
const LootClientService = require("../SystemPackage/LootClientService")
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
	Charm: BossProps.Prop?,
	Throne: Model,
	Block: BasePart, -- keeps runners from walking through its boots
	GetLine: (BossSpeech.Fight) -> BossSpeech.Line?,
	Goal: BossManners.Goal,
	Facing: number,
	Bones: Bones, -- in the world, after the last frame
	Stage: BossTypes.Stage?,
	HasProp: boolean,
	IsGone: boolean,
}

const HAND_CASTS: { [BossTypes.Cast]: boolean? } = { Bloom = true, Throw = true, Volley = true }
const TITLE_AT = 2.5
const TITLE_SECONDS = 2.9
const TURN_RESPONSE = 2
const FACING_RESPONSE = 6
const MOST_TURN = 0.7
const HURT_SECONDS = 0.35
const TRAIL_RESPONSE = 2.4
const SHAKE_FADE = 5
const FOOTSTEP_GAP = 0.45
-- Everybody up here watches a beaten boss fly away, from this spot off the crest.
const FLIGHT_EYE = Vector3.new(0, 9, -26)
const FLIGHT_WATCH_SECONDS = BossRules.FlingAt + BossRules.FlightSeconds + 0.1
const FLIGHT_EASE_SECONDS = 0.35
-- They see the coins gush out before they look up after it.
const LOOKS_UP = NumberRange.new(1.5, 2.4)
-- Coins gush out of a beaten boss, then rain from where it left the sky.
const LOOT_BURSTS = { 50, 34, 26 }
const LOOT_GAP = 0.32
const LOOT_RAIN = 60
const RAIN_HEIGHT = 120
-- The view closes in on it as it gets smaller.
const FLIGHT_VIEW = NumberRange.new(26, 70)
const FLIGHT_TRAIL_SECONDS = 1.6
const FLIGHT_TRAIL_WIDTH = 9 -- studs to either side
const FOOTSTEP_REACH = 130
const SMOKE_REACH = 11
const KO_COLOR = Color3.fromRGB(255, 92, 84)
const STAR_COLOR = Color3.fromRGB(255, 240, 170)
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
local healthShare = 1
local ragedAt = -math.huge -- shared time
local downAt: number? = nil
local saidLine: BossSpeech.Line? = nil
local steppedAt = 0
local shownAge = 0
local flownSince = -math.huge
local lookBefore: Vector3? = nil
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
		if show.Charm then
			show.Charm.Model:Destroy()
		end
		show.Throne:Destroy()
		show.Block:Destroy()
	end
	show = nil
	lastAttack = nil
	isTalking = false
	BossAttackEffects.clear()
	LootClientService:Clear()
end

local function getStage(): BossTypes.Stage?
	local state = ReplicatedStorage.RoundState
	local stage = state:GetAttribute("BossStage")
	if typeof(stage) == "string" then
		return stage :: BossTypes.Stage
	end
	return if WAITING_PHASES[state:GetAttribute("Phase")] then "Waiting" else nil
end

-- Craters take the color of the floor they are in.
local function prepareCraters(hill: Instance)
	for _, part in hill:GetDescendants() do
		if
			part.Name == "SummitGrass"
			and part:IsA("BasePart")
			and part.Size.X == HillLayout.SummitWidth
		then
			task.spawn(ImpactClientService.PrepareAsync, ImpactClientService, part.Color)
			return
		end
	end
end

local function buildShow(hill: Instance, bar: BossBarView.BossBar): Show
	local mapId = hill:GetAttribute("MapId")
	local look = BossCatalog.get(mapId)
	local voice = BossVoiceCatalog.get(mapId)
	BossVoiceClientService:Prepare(voice)
	local boss = BossSculpture.build(look)
	boss.Model.Parent = workspace
	local charm = BossProps.buildCharm(look)
	if charm then
		charm.Model.Parent = workspace
	end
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
	prepareCraters(hill)
	heading = 0
	trailShare = 1
	ragedAt = -math.huge
	downAt = nil
	healthShare = 1
	return {
		Hill = hill,
		Look = look,
		Boss = boss,
		Prop = BossProps.build(look),
		Charm = charm,
		Throne = throne,
		Block = block,
		GetLine = BossSpeech.new(voice),
		Goal = BossManners.getPlain(look.Rig, 0),
		Facing = math.pi,
		Bones = {},
		HasProp = false,
		IsGone = false,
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

-- The truck and the runners still on the hill have a chase to finish.
local function canSeeEntrance(): boolean
	if player:GetAttribute("Activity") ~= "Round" then
		return true
	end
	const character = player.Character
	return character ~= nil and character:GetAttribute("IsInAudience") == true
end

local function playEntranceAsync(look: BossTypes.Look)
	if not canSeeEntrance() then
		return
	end
	SceneClientService:SetGuisShown(false)
	task.delay(TITLE_AT, function()
		if getStage() == "Entrance" then
			-- string.upper only knows plain letters.
			local title = string.gsub(string.upper(look.Name), "è", "È")
			BurnTitleClientService:ShowAsync(title, TITLE_SECONDS, isCalm())
		end
	end)
	ShotClientService:PlayAsync(getShots(look.Rig), isCalm())
	SceneClientService:ReturnCamera()
	SceneClientService:SetGuisShown(true)
end

-- The blast, and a star where it left the sky.
-- A streak behind it keeps it easy to follow against a dark sky.
local function addTrail(current: Show)
	local part: BasePart? = nil
	for _, piece in current.Boss.Pieces do
		if piece.Bone == "Head" then
			part = piece.Part
			break
		end
	end
	if not part then
		return
	end
	const left = Instance.new("Attachment")
	left.Position = Vector3.xAxis * -FLIGHT_TRAIL_WIDTH
	left.Parent = part
	const right = Instance.new("Attachment")
	right.Position = Vector3.xAxis * FLIGHT_TRAIL_WIDTH
	right.Parent = part
	const trail = Instance.new("Trail")
	trail.Attachment0 = left
	trail.Attachment1 = right
	trail.Lifetime = FLIGHT_TRAIL_SECONDS
	trail.FaceCamera = true
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(STAR_COLOR, current.Look.Scoops[1])
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = part
end

local function flingBoss(current: Show)
	local colors = current.Look.Scoops
	flownSince = os.clock()
	playSound("Boom", HillLayout.BossPosition)
	BurstClientService:Pop(HillLayout.BossPosition + Vector3.zAxis * 14, colors, 26, 34)
	shake(1.6)
	task.delay(BossRules.FlingAt, function()
		if show == current then
			addTrail(current)
			BurstClientService:Smoke(HillLayout.ThronePosition, 14)
			BurstClientService:Word(HillLayout.BossPosition, "K.O.!", KO_COLOR, 4)
			shake(1.6)
		end
	end)
	for burst, count in LOOT_BURSTS do
		task.delay(BossRules.FlingAt + (burst - 1) * LOOT_GAP, function()
			if show == current then
				LootClientService:Burst(HillLayout.BossPosition, count, colors)
				playSound("Pickup", HillLayout.BossPosition)
				BurstClientService:Impact(HillLayout.BossPosition, STAR_COLOR, 16)
			end
		end)
	end
	task.delay(BossRules.FlingAt + BossRules.FlightSeconds, function()
		local head = current.Bones.Head
		if show == current and head then
			BurstClientService:Pop(head.Position, { STAR_COLOR }, 18, 90)
			playSound("Pop", HillLayout.BossPosition)
			LootClientService:Rain(RAIN_HEIGHT, LOOT_RAIN, colors)
		end
	end)
end

local function onStageChanged(newShow: Show, stage: BossTypes.Stage, age: number)
	newShow.Block.CanCollide = stage == "Waiting"
	if stage == "Entrance" and age < 1 then
		task.spawn(playEntranceAsync, newShow.Look)
	elseif stage == "Falling" then
		BossAttackEffects.clear()
		if age < BossRules.FlingAt then
			flingBoss(newShow)
		end
	end
end

-- Half its health gone is when it stops being polite.
local function onHealthChanged(current: Show, health: unknown, most: unknown)
	if typeof(health) ~= "number" or typeof(most) ~= "number" then
		return
	end
	local share = health / most
	if share <= 0.5 and healthShare > 0.5 then
		ragedAt = workspace:GetServerTimeNow()
		shake(1)
		playSound("BossSlam", HillLayout.BossPosition)
		BurstClientService:Pop(HillLayout.BossPosition, current.Look.Scoops, 22, 26)
	end
	healthShare = share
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
	if current.Charm then
		add(current.Charm.Pieces)
	end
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
			BossVoiceClientService:SayMoment("Laugh", HillLayout.BossMiddle)
		end
		shownAge = shown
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
		HealthShare = healthShare,
		RageAge = now - ragedAt,
		TauntAge = now - (downAt or -math.huge),
	}, { Middle = HillLayout.BossMiddle, Throne = HillLayout.ThronePosition })
	BossManners.follow(current.Goal, acting.Goal, deltaTime)
	-- The short way around.
	local turn = (acting.Facing - current.Facing + math.pi) % (math.pi * 2) - math.pi
	current.Facing += turn * getResponse(FACING_RESPONSE, deltaTime)
	if acting.IsWalking then
		stepLoudly(acting.Place)
	end

	local bones = BossSculpture.getBones(rig, current.Goal)
	if current.Prop.Move then
		current.Prop.Move(bones, now, acting.IsArmed)
	end
	if current.Charm and current.Charm.Move then
		current.Charm.Move(bones, now, acting.IsArmed)
	end
	-- It tumbles around its waist.
	local waist = CFrame.new(0, (rig.Leg + BossRules.AnkleHeight) * BossRules.Scale, 0)
	local root = CFrame.new(acting.Place)
		* CFrame.Angles(0, current.Facing, 0)
		* waist
		* CFrame.Angles(acting.Spin, 0, 0)
		* waist:Inverse()
	for name, bone in bones do
		current.Bones[name] = root * (bone.Rotation + bone.Position * BossRules.Scale)
	end
	if acting.IsGone ~= current.IsGone then
		current.IsGone = acting.IsGone
		local parent = if acting.IsGone then nil else workspace
		current.Boss.Model.Parent = parent
		if current.Charm then
			current.Charm.Model.Parent = parent
		end
	end
	if acting.HasProp ~= current.HasProp then
		current.HasProp = acting.HasProp
		current.Prop.Model.Parent = if acting.HasProp then workspace else nil
		smokeProp(current)
	end
	movePieces(current)
end

local function getSource(cast: BossTypes.Cast): Vector3
	local bone = if show then show.Bones[if HAND_CASTS[cast] then "RightHand" else "Head"] else nil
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

local function isSame(line: BossSpeech.Line, other: BossSpeech.Line?): boolean
	return other ~= nil and line.Text == other.Text and line.StartsAt == other.StartsAt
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
		DownAt = downAt,
	})
	if line and not isSame(line, saidLine) then
		BossVoiceClientService:Say(line.Text, HillLayout.BossPosition)
	end
	saidLine = line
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

local function canWatchFlight(): boolean
	const character = player.Character
	const root = character and character:FindFirstChild("HumanoidRootPart")
	return character ~= nil
		and character:GetAttribute("IsRunner") == true
		and root ~= nil
		and root:IsA("BasePart")
		and HillLayout.hasCrossed(root.Position)
		and not isCalm()
end

local function watchFlight()
	const age = os.clock() - flownSince
	const head = show and show.Bones.Head
	const camera = workspace.CurrentCamera
	if age > FLIGHT_WATCH_SECONDS or not head or not canWatchFlight() then
		-- Back to where they were looking, and not up at the sky.
		if lookBefore then
			camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, lookBefore)
			camera.FieldOfView = FLIGHT_VIEW.Max
			lookBefore = nil
			SceneClientService:SetGuisShown(true)
		end
		return
	end
	if not lookBefore then
		lookBefore = camera.CFrame.LookVector
		SceneClientService:SetGuisShown(false)
	end
	const flown = math.clamp((age - BossRules.FlingAt) / (BossRules.FlightSeconds * 0.6), 0, 1)
	const raised = math.clamp((age - LOOKS_UP.Min) / (LOOKS_UP.Max - LOOKS_UP.Min), 0, 1)
	const target = HillLayout.BossPosition:Lerp(head.Position, raised * raised * (3 - 2 * raised))
	camera.FieldOfView = FLIGHT_VIEW.Max + (FLIGHT_VIEW.Min - FLIGHT_VIEW.Max) * flown * raised
	const goal = CFrame.lookAt(HillLayout.CrestPosition + FLIGHT_EYE, target)
	const share = math.min(age / FLIGHT_EASE_SECONDS, 1)
	camera.CFrame = camera.CFrame:Lerp(goal, share)
end

function Module:Start()
	local state = ReplicatedStorage.RoundState
	SettingsClientService:Observe(function(settings)
		BossVoiceClientService:SetLoudness(
			if settings.HasVoice then settings.Sounds / SettingsRules.Loudest else 0
		)
	end)
	task.spawn(function()
		local bar = BossBarView.build(player:WaitForChild("PlayerGui"))
		bar.Gui.Enabled = true
		local bubble = BossSpeechView.build(bar.Gui:FindFirstChild("Holder") :: Frame)
		BossAttackEffects.setShake(shake)
		BossAttackEffects.setSource(getSource)
		state:GetAttributeChangedSignal("BossHealth"):Connect(function()
			if state:GetAttribute("BossStage") == "Fighting" and show then
				hurtAt = os.clock()
				onHealthChanged(
					show,
					state:GetAttribute("BossHealth"),
					state:GetAttribute("BossMaxHealth")
				)
				local spot = HillLayout.BossPosition
					+ Vector3.new(random:NextNumber(-10, 10), random:NextNumber(-12, 12), 12)
				BurstClientService:Pop(spot, show.Look.Scoops, 8, 10)
			end
		end)
		local alive = state:GetAttribute("RunnersAlive")
		state:GetAttributeChangedSignal("Outcome"):Connect(function()
			-- The ending plays on the same floor.
			if state:GetAttribute("Outcome") then
				lastAttack = nil
				BossAttackEffects.clear()
			end
		end)
		state:GetAttributeChangedSignal("RunnersAlive"):Connect(function()
			local left = state:GetAttribute("RunnersAlive")
			local isDown = typeof(left) == "number" and typeof(alive) == "number" and left < alive
			alive = left
			if isDown and state:GetAttribute("BossStage") == "Fighting" then
				downAt = workspace:GetServerTimeNow()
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
		RunService:BindToRenderStep("BossFlight", Enum.RenderPriority.Camera.Value + 7, watchFlight)
		RunService:BindToRenderStep("BossShake", Enum.RenderPriority.Camera.Value + 8, updateShake)
	end)
end

return Module

--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const BossAttackEffects = require("./BossAttackEffects")
const BossBarView = require("../SystemPackage/BossBarView")
const BossCatalog = require("./BossCatalog")
const BossModelBuilder = require("../SystemPackage/BossModelBuilder")
const BossPose = require("../SystemPackage/BossPose")
const BossSculpture = require("../SystemPackage/BossSculpture")
const BossSpeech = require("../SystemPackage/BossSpeech")
const BossSpeechView = require("../SystemPackage/BossSpeechView")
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
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type Shot = ShotClientService.Shot

const TITLE_AT = 3.9
const TITLE_SECONDS = 2.9
const TURN_RESPONSE = 2
const MOST_TURN = 0.7
const HURT_SECONDS = 0.35
const TRAIL_RESPONSE = 2.4
const SHAKE_FADE = 5
const SPLASH_GAP = 0.12
const GROWL_GAP = NumberRange.new(9, 15)

local Module = {}

local player = Players.LocalPlayer
local boss: BossModelBuilder.Boss? = nil
local look: BossTypes.Look? = nil
local isSculpted = false
local lastAttack: BossTypes.Attack? = nil
local getLine: ((BossSpeech.Fight) -> BossSpeech.Line?)? = nil
local isTalking = false
local heading = 0
local hurtAt = 0
local trailShare = 1
local splashedAt = 0
local growlAt = 0
local hasRoared = false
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

local function removeBoss()
	if boss then
		boss.Model:Destroy()
	end
	boss = nil
	lastAttack = nil
	getLine = nil
	isTalking = false
	BossAttackEffects.clear()
end

local function getMapId(): unknown
	local hill = workspace:FindFirstChild("Hill")
	return hill and hill:GetAttribute("MapId")
end

local function getShots(): { Shot }
	local crest = HillLayout.CrestPosition
	local foot = HillLayout.BossPosition
	local face = if look and isSculpted then look.Rig.Jaw.Y else 46
	return {
		-- Low over the castle floor, as something stirs in the moat.
		{
			Seconds = 2.6,
			FieldOfView = 62,
			From = { Eye = crest + Vector3.new(-26, 7, -34), Target = foot + Vector3.new(0, 10, 0) },
			To = { Eye = crest + Vector3.new(-18, 6, -48), Target = foot + Vector3.new(0, 38, 0) },
		},
		-- Right up at the face for the roar.
		{
			Seconds = 2.7,
			FieldOfView = 58,
			From = {
				Eye = foot + Vector3.new(34, face - 12, 76),
				Target = foot + Vector3.new(0, face, 0),
			},
			To = {
				Eye = foot + Vector3.new(14, face - 8, 54),
				Target = foot + Vector3.new(0, face + 6, 0),
			},
		},
		-- Back to the gate, for how big it is.
		{
			Seconds = 1.7,
			FieldOfView = 72,
			From = { Eye = crest + Vector3.new(0, 10, -40), Target = foot + Vector3.new(0, 44, 0) },
			To = { Eye = crest + Vector3.new(0, 16, 14), Target = foot + Vector3.new(0, 40, 0) },
		},
	}
end

local function playEntranceAsync()
	if not isAtGame() then
		return
	end
	local state = ReplicatedStorage.RoundState
	local name = state:GetAttribute("BossName")
	SceneClientService:SetGuisShown(false)
	task.delay(TITLE_AT, function()
		if typeof(name) == "string" and state:GetAttribute("BossStage") == "Rising" then
			BurnTitleClientService:ShowAsync(string.upper(name), TITLE_SECONDS, isCalm())
		end
	end)
	ShotClientService:PlayAsync(getShots(), isCalm())
	SceneClientService:ReturnCamera()
	SceneClientService:SetGuisShown(true)
end

local function onStageChanged(bar: BossBarView.BossBar)
	local stage = ReplicatedStorage.RoundState:GetAttribute("BossStage")
	if stage == nil then
		removeBoss()
		return
	end
	if not boss then
		local newLook = BossCatalog.get(getMapId())
		look = newLook
		getLine = BossSpeech.new(BossVoiceCatalog.get(getMapId()))
		local sculpted = BossSculpture.build(newLook)
		isSculpted = sculpted ~= nil
		local newBoss = sculpted or BossModelBuilder.build(newLook)
		newBoss.Model.Parent = workspace
		boss = newBoss
		heading = 0
		trailShare = 1
		hasRoared = false
		BossBarView.setBoss(bar, newLook)
	end
	if stage == "Rising" then
		task.spawn(playEntranceAsync)
	elseif stage == "Fighting" then
		growlAt = os.clock() + random:NextNumber(GROWL_GAP.Min, GROWL_GAP.Max)
	elseif stage == "Falling" then
		BossAttackEffects.clear()
		playSound("BossGrowl", HillLayout.BossPosition + Vector3.yAxis * 50)
	elseif stage == "Scoop" then
		removeBoss()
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
	local offset = watched - HillLayout.BossPosition
	return math.clamp(math.atan2(offset.X, offset.Z), -MOST_TURN, MOST_TURN)
end

-- What it throws up as it comes out of the moat, and as it melts back into it.
local function splash(bossLook: BossTypes.Look, reach: number)
	if os.clock() - splashedAt < SPLASH_GAP then
		return
	end
	splashedAt = os.clock()
	local angle = random:NextNumber(0, math.pi * 2)
	local spot = HillLayout.BossPosition
		+ Vector3.new(math.cos(angle) * reach, 4, math.sin(angle) * reach * 0.6)
	BurstClientService:Pop(spot, bossLook.Scoops, 5, 18)
	shake(0.35)
end

local function updateBoss(deltaTime: number)
	local state = ReplicatedStorage.RoundState
	local stage = state:GetAttribute("BossStage")
	local stageAt = state:GetAttribute("BossStageAt")
	if not boss or not look or typeof(stageAt) ~= "number" or typeof(stage) ~= "string" then
		return
	end
	local now = workspace:GetServerTimeNow()
	local age = now - stageAt
	heading += (getHeadingGoal() - heading) * (1 - math.exp(-TURN_RESPONSE * deltaTime))
	if stage == "Rising" then
		if age > 0.4 and age < 3.6 then
			splash(look, 24)
		end
		if age > BossPose.RoarFrom and not hasRoared then
			hasRoared = true
			playSound("BossRoar", HillLayout.BossPosition + Vector3.yAxis * 50)
		end
		shake(BossPose.getRoar(age) * 0.7)
	elseif stage == "Falling" then
		splash(look, 26)
	elseif stage == "Fighting" and os.clock() > growlAt then
		growlAt = os.clock() + random:NextNumber(GROWL_GAP.Min, GROWL_GAP.Max)
		playSound("BossGrowl", HillLayout.BossPosition + Vector3.yAxis * 50)
	end
	local moment: BossPose.Moment = {
		Stage = stage :: BossTypes.Stage,
		Age = age,
		Now = now,
		Attack = lastAttack,
		Heading = heading,
		HurtShare = math.clamp(1 - (os.clock() - hurtAt) / HURT_SECONDS, 0, 1),
		IsTalking = isTalking,
	}
	local pose = if isSculpted then BossSculpture.getPose(look, moment) else BossPose.get(moment)
	local root = CFrame.new(HillLayout.BossPosition) * CFrame.Angles(0, math.pi, 0)
	local parts: { BasePart } = table.create(#boss.Pieces)
	local cframes: { CFrame } = table.create(#boss.Pieces)
	for _, piece in boss.Pieces do
		table.insert(parts, piece.Part)
		table.insert(cframes, root * pose[piece.Bone] * piece.Offset)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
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
		not getLine
		or typeof(stage) ~= "string"
		or typeof(stageAt) ~= "number"
		or typeof(health) ~= "number"
		or typeof(most) ~= "number"
	then
		isTalking = BossSpeechView.show(bubble, nil, 0)
		return
	end
	local now = workspace:GetServerTimeNow()
	local line = getLine({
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
		state:GetAttributeChangedSignal("BossStage"):Connect(function()
			onStageChanged(bar)
		end)
		state:GetAttributeChangedSignal("BossHealth"):Connect(function()
			if state:GetAttribute("BossStage") == "Fighting" and look then
				hurtAt = os.clock()
				local spot = HillLayout.BossPosition
					+ Vector3.new(random:NextNumber(-12, 12), random:NextNumber(20, 55), 20)
				BurstClientService:Pop(spot, look.Scoops, 8, 12)
			end
		end)
		ReplicatedStorage.Remotes.BossAttack.OnClientEvent:Connect(
			function(attack: BossTypes.Attack)
				lastAttack = attack
				if boss and look then
					BossAttackEffects.add(attack, look)
				end
			end
		)
		-- Joining in the middle of a fight.
		onStageChanged(bar)
		RunService.PreRender:Connect(function(deltaTime: number)
			updateBoss(deltaTime)
			BossAttackEffects.update(workspace:GetServerTimeNow())
			updateBar(bar, deltaTime)
			updateSpeech(bubble)
		end)
		RunService:BindToRenderStep("BossShake", Enum.RenderPriority.Camera.Value + 8, updateShake)
	end)
end

return Module

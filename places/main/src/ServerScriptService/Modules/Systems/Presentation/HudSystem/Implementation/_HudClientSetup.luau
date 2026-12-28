--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const StarterGui = game:GetService("StarterGui")
const UserInputService = game:GetService("UserInputService")

const Hotbar = require("./_Hotbar")
const HudView = require("../SystemPackage/HudView")
const ModalPanel = require("../SystemPackage/ModalPanel")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)
const RollClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RollSystem/SystemPackage/RollClientService"
)
const RunnerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerClientService"
)
const KnockoutClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/KnockoutClientService"
)
const SkillCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillCatalog"
)
const VehicleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleClientService"
)

const MINT = Color3.fromRGB(146, 219, 205)
const PINK = Color3.fromRGB(255, 160, 185)
const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(90, 230, 120)
const RED = Color3.fromRGB(235, 80, 90)

const TOUCH_BUTTON_SIZE = UDim2.fromOffset(104, 60)
const CHOICE_BUTTON_SIZE = UDim2.fromOffset(176, 60)

const ROUND_BOTTOM = 16
const ROCKET_NOTICE_SECONDS = 45
const NEWS_SECONDS = 2.5
const CLIMB_NEWS_SECONDS = 6
const RAY_CHARGE_SECONDS = 1.2
const NEEDLE_RESPONSE = 0.2 -- share of the gap closed each frame

const OUTCOME_TEXT: { [string]: string? } = {
	DriverDefeated = "Runners win! The driver got splatted!",
	DriverLeft = "Runners win! The driver left.",
	RunnersDown = "Driver wins! Everybody got scooped.",
	TimeUp = "Driver wins! Time ran out.",
}
const STUCK_SECONDS = 2.5

const DENIED_NEWS_SECONDS = 1.5
const DENIED_NEWS: { [string]: string? } = {
	TripMines = "No room for mines here!",
	HomingMissile = "No runner in sight!",
}

local Module = {}

local player = Players.LocalPlayer
local movedAt = 0
local bestClimb = 0

type Hud = {
	Timer: TextLabel,
	Goal: TextLabel,
	Status: TextLabel,
	Health: Frame,
	HealthFill: Frame,
	HealthNumber: TextLabel,
	Items: Frame,
	Bottom: Frame,
	Attack: TextButton,
	Roll: TextButton,
	Seat: TextButton,
	Drift: TextButton,
	Reset: TextButton,
	Honk: TextButton,
	Quiet: TextButton,
	Fire: TextButton,
	RunnerUltimate: TextButton,
	DriverUltimate: TextButton,
	Vanish: TextButton,
	Water: Frame,
	WaterNeedle: Frame,
	News: TextLabel,
	PlayNext: TextButton,
	GoToHub: TextButton,
	NextView: TextButton,
}

type Clock = { Attribute: string, Key: string }

local function build(): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local top = HudView.createStack("Top", UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0), gui)
	local bottom =
		HudView.createStack("Bottom", UDim2.new(0.5, 0, 1, -16), Vector2.new(0.5, 1), gui)
	local side = HudView.createStack("Side", UDim2.new(), Vector2.new(1, 0.5), gui)

	local timer = HudView.createLabel("Timer", 30, top)
	timer.LayoutOrder = 1
	local goal = HudView.createLabel("Goal", 20, top)
	goal.LayoutOrder = 2
	local news = HudView.createLabel("News", 26, top)
	news.LayoutOrder = 4
	news.Visible = false
	local water, waterNeedle = HudView.createWaterGauge(gui)
	-- With a touch screen the bottom corners belong to the thumbs.
	HudView.observeTouch(function(hasTouch)
		side.AnchorPoint = Vector2.new(1, if hasTouch then 0.5 else 1)
		side.Position = if hasTouch then UDim2.new(1, -12, 0.42, 0) else UDim2.new(1, -12, 1, -12)
		water.AnchorPoint = Vector2.new(0, if hasTouch then 0 else 1)
		water.Position = if hasTouch then UDim2.fromOffset(12, 60) else UDim2.new(0, 12, 1, -68)
	end)
	local status = HudView.createLabel("Status", 18, bottom)
	status.LayoutOrder = 1
	local health, healthFill, healthNumber = HudView.createHealthBar(bottom)
	health.LayoutOrder = 3
	local items = Hotbar.build(bottom)
	items.LayoutOrder = 2
	HudView.fitTownBar(gui, bottom)
	local choices = HudView.createRow("Choices", bottom)
	choices.LayoutOrder = 4
	local playNext = HudView.createButton(
		{ Name = "PlayNext", Text = "", Size = CHOICE_BUTTON_SIZE, Color = GOLD, LayoutOrder = 1 },
		choices
	)
	local goToHub = HudView.createButton({
		Name = "GoToHub",
		Text = "Back to town",
		Size = CHOICE_BUTTON_SIZE,
		Color = PINK,
		LayoutOrder = 2,
	}, choices)

	local nextView = HudView.createButton({
		Name = "NextView",
		Text = "Next player",
		Size = CHOICE_BUTTON_SIZE,
		Color = MINT,
		LayoutOrder = 0,
	}, choices)

	local function createSideButton(
		name: string,
		text: string,
		color: Color3,
		order: number
	): TextButton
		return HudView.createButton({
			Name = name,
			Text = text,
			Size = TOUCH_BUTTON_SIZE,
			Color = color,
			LayoutOrder = order,
		}, side)
	end
	local hud: Hud = {
		Timer = timer,
		Goal = goal,
		Status = status,
		Health = health,
		HealthFill = healthFill,
		HealthNumber = healthNumber,
		Items = items,
		Bottom = bottom,
		Attack = createSideButton("Attack", "", MINT, 1),
		Roll = createSideButton("Roll", "", GOLD, 2),
		Seat = createSideButton("Seat", "", GOLD, 4),
		Drift = createSideButton("Drift", "Drift", MINT, 1),
		Reset = createSideButton("Reset", "Back to top", GOLD, 2),
		Honk = createSideButton("Honk", "Honk", PINK, 3),
		Quiet = createSideButton("Quiet", "", MINT, 5),
		Fire = createSideButton("Fire", "", GOLD, 0),
		RunnerUltimate = createSideButton("RunnerUltimate", "", PINK, 3),
		DriverUltimate = createSideButton("DriverUltimate", "", PINK, 1),
		Vanish = createSideButton("Vanish", "", MINT, 4),
		Water = water,
		WaterNeedle = waterNeedle,
		News = news,
		PlayNext = playNext,
		GoToHub = goToHub,
		NextView = nextView,
	}
	-- The side is full on a phone, so there it goes beside the mute button.
	HudView.observeTouch(function(hasTouch)
		hud.Quiet.Parent = if hasTouch then gui else side
		hud.Quiet.Position = UDim2.fromOffset(66, 6)
		hud.Quiet.Size = if hasTouch then UDim2.fromOffset(108, 46) else TOUCH_BUTTON_SIZE
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return hud
end

local function isInHub(): boolean
	local activity = player:GetAttribute("Activity")
	return activity ~= "Round" and activity ~= "Watching"
end

local function getClimb(position: Vector3): number
	return math.clamp(
		math.round(HillLayout.toHill(position).Z / HillLayout.RampLength * 100),
		0,
		100
	)
end

-- Losing still shows progress, which is what makes one more try tempting.
local function getClimbText(climb: number): string
	if climb > bestClimb and bestClimb > 0 then
		return `You climbed {climb}%! That's your best yet!`
	end
	return if climb > 0 then `You climbed {climb}% of the hill!` else "So close! Try again!"
end

local function connect(hud: Hud)
	hud.Attack.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			RunnerClientService:SetTriggerHeld(true)
		end
	end)
	hud.Attack.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			RunnerClientService:SetTriggerHeld(false)
		end
	end)
	hud.Fire.Activated:Connect(function()
		VehicleClientService:FireCannon()
	end)
	hud.Fire.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			VehicleClientService:SetHoseHeld("Touch", true)
		end
	end)
	hud.Fire.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			VehicleClientService:SetHoseHeld("Touch", false)
		end
	end)
	hud.Honk.Activated:Connect(function()
		VehicleClientService:Honk()
	end)
	local newsId = 0
	local climb = 0
	local function showNews(text: string, seconds: number?)
		newsId += 1
		local shownId = newsId
		hud.News.Text = text
		hud.News.Visible = true
		task.delay(seconds or NEWS_SECONDS, function()
			if newsId == shownId then
				hud.News.Visible = false
			end
		end)
	end
	ReplicatedStorage.RoundState:GetAttributeChangedSignal("HuntLeader"):Connect(function()
		local leader = ReplicatedStorage.RoundState:GetAttribute("HuntLeader")
		if leader and not isInHub() then
			showNews(`{leader} made it to the top!`)
		end
	end)
	ReplicatedStorage.RoundState:GetAttributeChangedSignal("HasRockets"):Connect(function()
		if ReplicatedStorage.RoundState:GetAttribute("HasRockets") and not isInHub() then
			showNews("The rockets have landed!")
		end
	end)
	ReplicatedStorage.RoundState:GetAttributeChangedSignal("Phase"):Connect(function()
		local character = player.Character
		local isLive = ReplicatedStorage.RoundState:GetAttribute("Phase") == "Live"
		if isLive and character and character:GetAttribute("IsRunner") then
			showNews("Here comes the truck!")
		end
	end)
	ReplicatedStorage.Remotes.UltimateDenied.OnClientEvent:Connect(function(id: string)
		showNews(DENIED_NEWS[id] or "Not right now!", DENIED_NEWS_SECONDS)
	end)
	KnockoutClientService:OnMoment(function(moment, knockout)
		local character = player.Character
		local isRunner = character ~= nil and character:GetAttribute("IsRunner") == true
		if knockout.IsVictim and moment == "Impact" and isRunner then
			climb = getClimb(knockout.Position)
		elseif knockout.IsVictim and moment == "Star" and isRunner then
			showNews(getClimbText(climb), CLIMB_NEWS_SECONDS)
			bestClimb = math.max(bestClimb, climb)
		end
		-- Everybody hears about it from the elimination banner.
		if moment == "Launch" and knockout.IsMine and not knockout.IsVictim then
			showNews(`You launched {knockout.Name}!`)
		end
	end)
	hud.Quiet.Activated:Connect(function()
		VehicleClientService:ToggleQuiet()
	end)
	hud.Roll.Activated:Connect(function()
		RollClientService:TryRoll()
	end)
	hud.RunnerUltimate.Activated:Connect(function()
		RunnerClientService:Act("Ultimate")
	end)
	hud.Vanish.Activated:Connect(function()
		RunnerClientService:Act("Vanish")
	end)
	hud.DriverUltimate.Activated:Connect(function()
		ReplicatedStorage.Remotes.DriverUltimate:FireServer()
	end)
	hud.Seat.Activated:Connect(function()
		VehicleClientService:ToggleSeat()
	end)
	hud.Reset.Activated:Connect(function()
		VehicleClientService:RequestReset()
	end)
	hud.Drift.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			VehicleClientService:SetDriftHeld(true)
		end
	end)
	hud.Drift.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			VehicleClientService:SetDriftHeld(false)
		end
	end)
	hud.PlayNext.Activated:Connect(function()
		ReplicatedStorage.Remotes.HubAction:FireServer("PlayNext")
	end)
	hud.NextView.Activated:Connect(function()
		SpectateClientService:WatchNext()
	end)
	hud.GoToHub.Activated:Connect(function()
		SpectateClientService:Leave()
		ReplicatedStorage.Remotes.HubAction:FireServer("GoToHub")
	end)
end

local function getHubText(phase: unknown): string
	if player:GetAttribute("Activity") == "Queued" then
		if phase == "Countdown" then
			return "Get ready!"
		end
		return "You're in! Next game is coming up"
	end
	return ""
end

local function getGoalText(phase: unknown, isDriving: boolean, isRunner: boolean): string
	local state = ReplicatedStorage.RoundState
	if SpectateClientService:IsWatching() and phase ~= "Results" then
		local name = SpectateClientService:GetTargetName()
		return if name then `Watching {name}` else "Watching"
	end
	if isInHub() then
		return getHubText(phase)
	end
	if phase == "Results" then
		local outcome = state:GetAttribute("Outcome")
		local result = if typeof(outcome) == "string" then OUTCOME_TEXT[outcome] or "" else ""
		local highlight = state:GetAttribute("Highlight")
		return if typeof(highlight) == "string" then `{result}\n{highlight}` else result
	end
	if phase ~= "HeadStart" and phase ~= "Live" then
		return ""
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local boxClosesAt = state:GetAttribute("BoxClosesAt")
	if
		isRunner
		and root
		and root:IsA("BasePart")
		and typeof(boxClosesAt) == "number"
		and HillLayout.isInBox(root.Position)
	then
		local left = math.max(math.ceil(boxClosesAt - workspace:GetServerTimeNow()), 0)
		return `Leave the box! It closes in {left}`
	end
	if isRunner and state:GetAttribute("IsDriverAway") then
		return "The driver lost connection. Keep running!"
	end
	if phase == "HeadStart" and (isDriving or isRunner) then
		return if isDriving
			then "Your engine is warming up..."
			else "Run! The truck is still asleep!"
	end
	local hunter = state:GetAttribute("HuntLeader")
	if VehicleClientService:IsOnFoot() then
		return "Hide! Don't let the rockets find you"
	end
	if isDriving then
		return if hunter
			then "They have rockets! Drive, or get out and hide"
			else "Run them over before they reach the top!"
	end
	if not isRunner then
		return ""
	end
	local character = player.Character
	if character and character:GetAttribute("HasLauncher") then
		return "Blow up the driver!"
	end
	local rocketsAt = ReplicatedStorage.RoundState:GetAttribute("RocketsAt")
	local wait = if typeof(rocketsAt) == "number"
		then math.ceil(rocketsAt - workspace:GetServerTimeNow())
		else 0
	if wait > 0 and wait <= ROCKET_NOTICE_SECONDS then
		return `Reach the top! Rockets land in {wait}`
	end
	return if hunter
		then "Get to the top and grab a rocket launcher!"
		else "Hide, dash, and reach the top!"
end

local function updateTimer(hud: Hud, phase: unknown)
	local endsAt = ReplicatedStorage.RoundState:GetAttribute("EndsAt")
	-- The start has a countdown of its own.
	local isStarting = phase == "Intro" or phase == "GetReady" or phase == "HeadStart"
	if typeof(endsAt) ~= "number" or isStarting then
		hud.Timer.Visible = false
		return
	end
	local seconds = math.max(math.ceil(endsAt - workspace:GetServerTimeNow()), 0)
	hud.Timer.Visible = true
	hud.Timer.Text = string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Knocked-out players pick what happens next, and watch until they do.
local function updateChoices(hud: Hud, phase: unknown)
	local isWatching = SpectateClientService:IsWatching()
	local isOver = phase == "Results" and not isInHub()
	local isSignedUp = player:GetAttribute("PlaysNext") == true
		or player:GetAttribute("Activity") == "Queued"
	hud.PlayNext.Visible = isWatching or isOver
	hud.PlayNext.Text = if isSignedUp then "Playing next!" else "Play next game"
	hud.PlayNext.BackgroundColor3 = if isSignedUp then GREEN else GOLD
	hud.GoToHub.Visible = isWatching
	-- Watching from the screen in town, there is no game to leave.
	hud.GoToHub.Text = if isInHub() then "Back to town" else "Leave game"
	hud.NextView.Visible = isWatching
	local hasMouse = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	hud.NextView.Text = if hasMouse then "Next player\n(Click)" else "Next player"
end

local function getSecondsLeft(character: Model, attribute: string): number
	local readyAt = character:GetAttribute(attribute)
	return if typeof(readyAt) == "number"
		then math.max(math.ceil(readyAt - workspace:GetServerTimeNow()), 0)
		else 0
end

local function getRayText(character: Model): string
	local now = workspace:GetServerTimeNow()
	local chargingSince = character:GetAttribute("ChargingSince")
	if typeof(chargingSince) == "number" then
		return if now - chargingSince < RAY_CHARGE_SECONDS then "Charging..." else "Let go!"
	end
	local readyAt = character:GetAttribute("RayReadyAt")
	if typeof(readyAt) == "number" and readyAt > now then
		return `Reload {math.ceil(readyAt - now)}`
	end
	return "Hold to zap"
end

local function getActionText(character: Model, action: string?): string?
	if typeof(character:GetAttribute("ChargingSince")) == "number" then
		return getRayText(character)
	elseif action == "FireRocket" then
		local seconds = getSecondsLeft(character, "RocketReadyAt")
		return if seconds > 0 then `Loading {seconds}` else "Rocket!"
	elseif action == "Attack" then
		return `Squeak x{character:GetAttribute("HammerCharges")}`
	elseif action == "Grapple" then
		return `Grapple x{character:GetAttribute("GrappleShots")}`
	elseif action == "ChargeRay" then
		return getRayText(character)
	elseif action == "Banana" then
		return `Banana x{character:GetAttribute("Bananas")}`
	end
	return nil
end

local function updateRoll(hud: Hud, canAct: boolean)
	hud.Roll.Visible = canAct and RollClientService:CanRoll()
	local wait = RollClientService:GetWait()
	local hasTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local text = if hasTouch then "Roll" else "Roll\n(Shift)"
	hud.Roll.Text = if wait > 0 then tostring(math.ceil(wait)) else text
	hud.Roll.BackgroundTransparency = if wait > 0 then 0.5 else 0
end

local function getUltimate(role: SkillCatalog.Role): SkillCatalog.Skill?
	local tree = SkillCatalog.getTree(role)
	if not tree then
		return nil
	end
	for _, skill in tree.Skills do
		local points = player:GetAttribute("Skill_" .. skill.Id)
		if skill.ButtonName and typeof(points) == "number" and points > 0 then
			return skill
		end
	end
	return nil
end

-- Shows an ability's name and key, or the seconds until it is ready again.
local function showCooldown(button: TextButton, name: string, source: Instance, clock: Clock)
	local readyAt = source:GetAttribute(clock.Attribute)
	local wait = if typeof(readyAt) == "number"
		then math.ceil(readyAt - workspace:GetServerTimeNow())
		else 0
	local hasTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local text = if hasTouch then name else `{name}\n({clock.Key})`
	button.Text = if wait > 0 then `{name}\n{wait}` else text
	button.BackgroundTransparency = if wait > 0 then 0.5 else 0
end

local function updateVanish(hud: Hud, character: Model?, isLive: boolean)
	local canVanish = isLive and character ~= nil and character:GetAttribute("VanishReadyAt") ~= nil
	hud.Vanish.Visible = canVanish
	if not character or not canVanish then
		return
	end
	local hiddenSeconds = getSecondsLeft(character, "VanishedUntil")
	if hiddenSeconds > 0 then
		hud.Vanish.Text = `Hidden!\n{hiddenSeconds}`
		hud.Vanish.BackgroundTransparency = 0
	else
		showCooldown(hud.Vanish, "Vanish", character, { Attribute = "VanishReadyAt", Key = "C" })
	end
end

local function updateUltimate(
	button: TextButton,
	skill: SkillCatalog.Skill?,
	source: Instance?,
	key: string
)
	button.Visible = source ~= nil and skill ~= nil
	if not source or not skill then
		return
	end
	local clock = { Attribute = "UltimateReadyAt", Key = key }
	showCooldown(button, skill.ButtonName or skill.Name, source, clock)
end

local function updateRunner(hud: Hud, character: Model?, humanoid: Humanoid?)
	hud.Health.Visible = humanoid ~= nil
	local hasTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if not character or not humanoid then
		hud.Attack.Visible = false
		return
	end
	local share = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
	hud.HealthFill.Size = UDim2.fromScale(share, 1)
	hud.HealthFill.BackgroundColor3 = if share > 0.4 then GREEN else RED
	local health = math.ceil(humanoid.Health)
	local wait = getSecondsLeft(character, "NextHealAt")
	hud.HealthNumber.Text = if wait > 0 then `{health}   Next heal in {wait}` else tostring(health)

	local action = RunnerClientService:GetMainAction()
	local text = getActionText(character, action)
	hud.Attack.Visible = text ~= nil
	if text then
		local hint = if action == "Banana" then "(Hold)" else "(Click)"
		hud.Attack.Text = if hasTouch and action ~= "Banana" then text else `{text}\n{hint}`
	end
end

-- Two buttons at most on a phone: drift, and whichever other one matters now.
local function updateDriver(hud: Hud, isDriving: boolean, isLive: boolean)
	local hasTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local truck = workspace:FindFirstChild("Truck")
	local chassis = truck and truck:FindFirstChild("Chassis")
	local isMoving = not isDriving
		or chassis ~= nil
			and chassis:IsA("BasePart")
			and chassis.AssemblyLinearVelocity.Magnitude > 6
	if isMoving or not isLive then
		movedAt = os.clock()
	end
	local isStuck = os.clock() - movedAt > STUCK_SECONDS
	local isOnFoot = VehicleClientService:IsOnFoot()
	local canSit = isDriving and truck ~= nil and truck:GetAttribute("CanExit") == true
		or isOnFoot and truck ~= nil

	hud.Seat.Visible = isLive and canSit
	local seatText = if isOnFoot then "Get in" else "Get out"
	hud.Seat.Text = if hasTouch then seatText else seatText .. "\n(E)"
	hud.Drift.Visible = isDriving and hasTouch
	hud.Reset.Visible = isDriving and isLive and isStuck
	hud.Reset.Text = if hasTouch then "Back to top" else "Back to top\n(R)"
	local readyAt = truck and truck:GetAttribute("CannonReadyAt")
	local hasCannon = isDriving and isLive and typeof(readyAt) == "number"
	hud.Fire.Visible = hasCannon
	if hasCannon then
		local wait = math.ceil((readyAt :: number) - workspace:GetServerTimeNow())
		hud.Fire.BackgroundTransparency = if wait > 0 then 0.5 else 0
		if wait > 0 then
			hud.Fire.Text = `Reload\n{wait}`
		else
			hud.Fire.Text = if hasTouch then "Fire!" else "Fire!\n(F)"
		end
	end
	local water = truck and truck:GetAttribute("Water")
	local hasHose = isDriving and typeof(water) == "number"
	hud.Water.Visible = hasHose
	if hasHose then
		local share = water :: number
		local goal = HudView.GaugeSweep * (share * 2 - 1)
		-- The needle swings to its mark like a real one.
		hud.WaterNeedle.Rotation += (goal - hud.WaterNeedle.Rotation) * NEEDLE_RESPONSE
		hud.Fire.Visible = isLive
		hud.Fire.BackgroundTransparency = if share > 0 then 0 else 0.5
		local sprayText = if hasTouch then "Spray" else "Spray\n(Hold F)"
		hud.Fire.Text = if share > 0 then sprayText else "Empty!"
	end
	local ultimate = if isDriving and isLive then getUltimate("Driver") else nil
	updateUltimate(hud.DriverUltimate, ultimate, truck, "Shift")
	local isCrowded = canSit or isStuck or hasCannon or hasHose or ultimate ~= nil
	hud.Honk.Visible = isDriving and not (hasTouch and isCrowded)
	hud.Honk.Text = if hasTouch then "Honk" else "Honk\n(H)"
	local isQuiet = truck ~= nil and truck:GetAttribute("IsQuiet") == true
	local quietText = if isQuiet then "Play music" else "Go quiet"
	hud.Quiet.Visible = isDriving
	hud.Quiet.Text = if hasTouch then quietText else quietText .. "\n(T)"
end

local function getScale(bar: Frame): number
	local scale = bar:FindFirstChildOfClass("UIScale")
	return if scale then scale.Scale else 1
end

local function update(hud: Hud)
	local state = ReplicatedStorage.RoundState
	local phase = state:GetAttribute("Phase")
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local isRunner = character ~= nil
		and character:GetAttribute("IsRunner") == true
		and humanoid ~= nil
		and humanoid.Health > 0
	local isDriving = VehicleClientService:IsDriving()
	local isPlaying = (phase == "HeadStart" or phase == "Live")
		and (not isInHub() or SpectateClientService:IsWatching())

	updateTimer(hud, phase)
	hud.Goal.Text = getGoalText(phase, isDriving, isRunner)
	-- In the hub the ring's own sign does the talking.
	-- The guide says the same thing in more words.
	hud.Goal.Visible = hud.Goal.Text ~= "" and not player:GetAttribute("HasGuideTip")
	updateRunner(hud, character, if isRunner then humanoid else nil)
	local isInTown = isInHub()
		and not SpectateClientService:IsWatching()
		and not player:GetAttribute("IsOpeningBox")
	hud.Items.Visible = isRunner or isInTown and not ModalPanel.isOpen()
	if hud.Items.Visible then
		Hotbar.update(if isInTown then "Town" else "Round")
	end
	-- In town the bar sits on top of the menu.
	hud.Bottom.Position = UDim2.new(
		0.5,
		0,
		1,
		if isInTown then -HudView.DockHeight * getScale(hud.Bottom) else -ROUND_BOTTOM
	)
	local ultimate = if isRunner and phase == "Live" then getUltimate("Runner") else nil
	updateUltimate(hud.RunnerUltimate, ultimate, character, "V")
	updateVanish(hud, character, isRunner and phase == "Live")
	updateRoll(hud, isRunner or isInTown)

	hud.Status.Visible = isPlaying
	if isPlaying then
		local alive = state:GetAttribute("RunnersAlive") or 0
		local total = state:GetAttribute("RunnersTotal") or 0
		local truck = workspace:FindFirstChild("Truck")
		local armor = truck and truck:GetAttribute("Armor") or 0
		hud.Status.Text = `Runners {alive}/{total}   Truck {string.rep("\u{2665}", armor)}`
	end

	updateDriver(hud, isDriving, phase == "Live" and isPlaying)
	updateChoices(hud, phase)
end

function Module:Start()
	task.spawn(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		local hud = build()
		connect(hud)
		RunService.Heartbeat:Connect(function()
			update(hud)
		end)
	end)
end

return Module

--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const StarterGui = game:GetService("StarterGui")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const ActionIcons = require("../SystemPackage/ActionIcons")
const Hotbar = require("./_Hotbar")
const HudView = require("../SystemPackage/HudView")
const ModalPanel = require("../SystemPackage/ModalPanel")
const RoundButton = require("../SystemPackage/RoundButton")
const TouchButtons = require("./_TouchButtons")
const VitalsView = require("../SystemPackage/VitalsView")
const BossBarView = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossBarView"
)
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
const RunnerItems = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerItems"
)
const KnockoutClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/KnockoutClientService"
)
const SkillCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillCatalog"
)
const SkillIcons = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/Implementation/SkillIcons"
)
const TouchMoveClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/TouchMoveSystem/SystemPackage/TouchMoveClientService"
)
const VehicleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleClientService"
)
const WeaponCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponCatalog"
)
const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

const MINT = Color3.fromRGB(146, 219, 205)
const PINK = Color3.fromRGB(255, 160, 185)
const GOLD = Color3.fromRGB(255, 205, 84)
const ORANGE = Color3.fromRGB(255, 166, 92)
const GREEN = Color3.fromRGB(90, 230, 120)
const RED = Color3.fromRGB(235, 80, 90)

const TOUCH_BUTTON_SIZE = UDim2.fromOffset(104, 60)
const LAST_WORDS_HEIGHT = 62
const CHOICE_BUTTON_SIZE = UDim2.fromOffset(176, 60)

const ROUND_BOTTOM = 16
const EDGE = 12
const TOUCH_SCALE = 0.75
-- Roblox draws a bigger jump button on a screen taller than this.
const SMALL_SCREEN_HEIGHT = 500
const SMALL_JUMP_HEIGHT = 94
const LARGE_JUMP_HEIGHT = 218
-- Below the mute button, the coins, and the message of what paid them.
const TOUCH_LEFT_TOP = 92
-- Below the boss's speech bubble.
const BOSS_LEFT_TOP = 124
-- The tiles for the truck and pet sit in this corner in town.
const TRAY_HEIGHT = 74
const NEWS_SECONDS = 2.5
const CLIMB_NEWS_SECONDS = 6
const RAY_CHARGE_SECONDS = 1.2
const NEEDLE_RESPONSE = 0.2 -- share of the gap closed each frame

const OUTCOME_TEXT: { [string]: string? } = {
	GoldenScoop = "Runners win! They stole the Golden Scoop!",
	DriverDefeated = "Runners win! The driver got splatted!",
	DriverLeft = "Runners win! The driver left.",
	RunnersDown = "Driver wins! The Golden Scoop is safe.",
	TimeUp = "Driver wins! The castle held.",
}

const DENIED_NEWS_SECONDS = 1.5
const DENIED_NEWS: { [string]: string? } = {
	TripMines = "No room for mines here!",
	HomingMissile = "No runner in sight!",
}

local Module = {}

local player = Players.LocalPlayer
local wasRageFull = false
local bestClimb = 0

type Hud = {
	Side: Frame,
	Fight: Frame, -- the buttons of a weapon, beside the others
	Runner: VitalsView.Vitals,
	Truck: VitalsView.Vitals,
	WeaponHeavy: TextButton,
	WeaponUltimate: TextButton,
	Left: Frame,
	Top: Frame,
	Timer: TextLabel,
	Goal: TextLabel,
	Status: TextLabel,
	Items: Frame,
	Bottom: Frame,
	Attack: TextButton,
	Roll: TextButton,
	Honk: TextButton,
	Quiet: TextButton,
	Song: TextButton,
	Fire: TextButton,
	RunnerUltimate: TextButton,
	DriverUltimate: TextButton,
	Water: Frame,
	WaterNeedle: Frame,
	News: TextLabel,
	PlayNext: TextButton,
	GoToHub: TextButton,
	NextView: TextButton,
}

type Clock = { Attribute: string, Key: string }

local function addTouchScale(target: GuiObject)
	local scale = Instance.new("UIScale")
	scale.Parent = target
	HudView.observeTouch(function(hasTouch)
		scale.Scale = if hasTouch then TOUCH_SCALE else 1
	end)
end

local function addTouchButtons(gui: ScreenGui)
	TouchButtons.build(gui)
	TouchButtons.add({
		Name = "Attack",
		Place = "Main",
		Color = MINT,
		Sound = "PadPop",
		Press = function()
			RunnerClientService:SetTriggerHeld(true)
		end,
		Release = function()
			RunnerClientService:SetTriggerHeld(false)
		end,
	})
	TouchButtons.add({
		Name = "Jump",
		Place = "Main",
		Color = MINT,
		Sound = "PadJump",
		Press = function()
			TouchMoveClientService:SetJumpHeld(true)
		end,
		Release = function()
			TouchMoveClientService:SetJumpHeld(false)
		end,
	})
	TouchButtons.add({
		Name = "Roll",
		Place = "Left",
		Color = GOLD,
		Sound = "PadRoll",
		Press = function()
			RollClientService:TryRoll()
		end,
	})
	-- Both aim while the thumb is down.
	for name, place in { WeaponHeavy = "Corner", WeaponUltimate = "Above" } do
		TouchButtons.add({
			Name = name :: string,
			Place = place :: TouchButtons.Place,
			Color = if name == "WeaponHeavy" then ORANGE else RED,
			Sound = if name == "WeaponHeavy" then "PadClick" else "PadSuper",
			Press = function()
				RunnerClientService:HoldAim(name :: RunnerClientService.Action)
			end,
			Release = function()
				RunnerClientService:ReleaseAim()
			end,
			Cancel = function()
				RunnerClientService:CancelAim()
			end,
		})
	end
	TouchButtons.add({
		Name = "RunnerUltimate",
		Place = "FarCorner",
		Color = PINK,
		Sound = "PadSuper",
		Press = function()
			RunnerClientService:Act("Ultimate")
		end,
	})
	TouchButtons.add({
		Name = "Fire",
		Place = "Main",
		Color = GOLD,
		Sound = "PadPop",
		Press = function()
			VehicleClientService:FireCannon()
			VehicleClientService:SetHoseHeld("Touch", true)
		end,
		Release = function()
			VehicleClientService:SetHoseHeld("Touch", false)
		end,
	})
	local function setDrifting(isHeld: boolean)
		VehicleClientService:SetDriftHeld(isHeld)
	end
	-- The biggest one in a truck that has nothing to fire.
	for name, place in { DriftMain = "Main", Drift = "Left" } do
		TouchButtons.add({
			Name = name :: string,
			Place = place :: TouchButtons.Place,
			Color = MINT,
			Sound = "PadSquish",
			Press = function()
				setDrifting(true)
			end,
			Release = function()
				setDrifting(false)
			end,
		})
	end
	TouchButtons.add({
		Name = "DriverUltimate",
		Place = "Corner",
		Color = PINK,
		Sound = "PadSuper",
		Press = function()
			ReplicatedStorage.Remotes.DriverUltimate:FireServer()
		end,
	})
	TouchButtons.add({
		Name = "Honk",
		Place = "Above",
		Color = PINK,
		Sound = "PadJump",
		Press = function()
			VehicleClientService:Honk()
		end,
	})
end

local function build(): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local top = HudView.createStack("Top", UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0), gui)
	local bottom =
		HudView.createStack("Bottom", UDim2.new(0.5, 0, 1, -16), Vector2.new(0.5, 1), gui)
	local side = HudView.createStack("Side", UDim2.new(), Vector2.one, gui)
	local left = HudView.createStack("Left", UDim2.new(), Vector2.zero, gui)
	local fight = HudView.createStack("Fight", UDim2.new(), Vector2.one, gui)
	addTouchScale(fight)
	addTouchScale(top)
	addTouchScale(side)
	addTouchScale(left)

	local timer = HudView.createLabel("Timer", 30, top)
	timer.LayoutOrder = 1
	local goal = HudView.createLabel("Goal", 20, top)
	goal.LayoutOrder = 2
	local news = HudView.createLabel("News", 26, top)
	news.LayoutOrder = 4
	news.Visible = false
	local water, waterNeedle = HudView.createWaterGauge(left)
	water.LayoutOrder = 4
	local status = HudView.createLabel("Status", 18, left)
	status.LayoutOrder = 1
	-- Each side only sees its own health, right above what its hands are on.
	local runner = VitalsView.build("Runner", "Heart", bottom)
	runner.Panel.LayoutOrder = 1
	local truck = VitalsView.build("Truck", "Truck", bottom)
	truck.Panel.LayoutOrder = 1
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
		order: number,
		stack: Frame?
	): TextButton
		return HudView.createButton({
			Name = name,
			Text = text,
			Size = TOUCH_BUTTON_SIZE,
			Color = color,
			LayoutOrder = order,
		}, stack or side)
	end
	-- The main action is lowest, nearest the thumb.
	local hud: Hud = {
		Side = side,
		Fight = fight,
		Runner = runner,
		Truck = truck,
		WeaponHeavy = createSideButton("WeaponHeavy", "", GOLD, 2, fight),
		WeaponUltimate = createSideButton("WeaponUltimate", "", RED, 1, fight),
		Left = left,
		Top = top,
		Timer = timer,
		Goal = goal,
		Status = status,
		Items = items,
		Bottom = bottom,
		Attack = createSideButton("Attack", "", MINT, 6),
		Roll = createSideButton("Roll", "", GOLD, 2),
		Honk = createSideButton("Honk", "Honk", PINK, 3),
		Quiet = createSideButton("Quiet", "", MINT, 5),
		Song = createSideButton("Song", "", GOLD, 4),
		Fire = createSideButton("Fire", "", GOLD, 6),
		RunnerUltimate = createSideButton("RunnerUltimate", "", PINK, 3),
		DriverUltimate = createSideButton("DriverUltimate", "", PINK, 1),
		Water = water,
		WaterNeedle = waterNeedle,
		News = news,
		PlayNext = playNext,
		GoToHub = goToHub,
		NextView = nextView,
	}
	-- The right is full on a phone.
	HudView.observeTouch(function(hasTouch)
		hud.Quiet.Parent = if hasTouch then left else side
		hud.Song.Parent = hud.Quiet.Parent
	end)
	addTouchButtons(gui)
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
	hud.Fire.Activated:Connect(function()
		VehicleClientService:FireCannon()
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
			showNews(`{leader} reached the castle!`)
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
	hud.Song.Activated:Connect(function()
		VehicleClientService:PlayNextSong()
	end)
	hud.Roll.Activated:Connect(function()
		RollClientService:TryRoll()
	end)
	hud.RunnerUltimate.Activated:Connect(function()
		RunnerClientService:Act("Ultimate")
	end)
	hud.WeaponHeavy.Activated:Connect(function()
		RunnerClientService:Act("WeaponHeavy")
	end)
	hud.WeaponUltimate.Activated:Connect(function()
		RunnerClientService:Act("WeaponUltimate")
	end)
	hud.DriverUltimate.Activated:Connect(function()
		ReplicatedStorage.Remotes.DriverUltimate:FireServer()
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

-- Seconds until a driver whose truck blew up gets a new one, or nil for anybody else.
local function getTruckWait(): number?
	local returnsAt = ReplicatedStorage.RoundState:GetAttribute("DriverReturnsAt")
	if
		typeof(returnsAt) ~= "number"
		or player:GetAttribute("Activity") ~= "Round"
		or player:GetAttribute("Side") ~= "Driver"
	then
		return nil
	end
	return math.max(math.ceil(returnsAt - workspace:GetServerTimeNow()), 0)
end

local function getGoalText(phase: unknown, isDriving: boolean, isRunner: boolean): string
	local state = ReplicatedStorage.RoundState
	if SpectateClientService:IsWatching() and phase ~= "Results" then
		local name = SpectateClientService:GetTargetName()
		local watching = if name then `Watching {name}` else "Watching"
		local wait = getTruckWait()
		return if wait then `New truck in {wait}\n{watching}` else watching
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
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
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
	if isRunner and character and character:GetAttribute("IsInBrush") then
		return "The bushes slow you down!"
	end
	if phase == "HeadStart" and (isDriving or isRunner) then
		return if isDriving
			then "Your engine is warming up..."
			else "Run! The truck is still asleep!"
	end
	local stage = state:GetAttribute("BossStage")
	if stage == "Falling" or stage == "Scoop" then
		return if isRunner then "Grab the Golden Scoop!" else "They got the Golden Scoop!"
	end
	local wait = getTruckWait()
	if wait then
		return `New truck in {wait}`
	end
	local hunter = state:GetAttribute("HuntLeader")
	if isDriving then
		local truck = workspace:FindFirstChild("Truck")
		if truck and truck:GetAttribute("IsAtDoor") then
			return "Move on! No camping at the doors!"
		end
		local opensAt = state:GetAttribute("CastleOpensAt")
		if typeof(opensAt) == "number" then
			local left = math.max(math.ceil(opensAt - workspace:GetServerTimeNow()), 0)
			return `The castle opens to you in {left}`
		end
		return if hunter
			then "Protect the boss and the Golden Scoop!"
			else "Guard the castle! Run them over!"
	end
	if not isRunner then
		return ""
	end
	if character and character:GetAttribute("HasLauncher") then
		return if stage then "Beat the boss! It has the Golden Scoop!" else "Blow up the driver!"
	end
	local hasWeapon = WeaponCatalog.find(player:GetAttribute("WeaponId")) ~= nil
	return if hunter
		then `Grab {if hasWeapon then "your weapon" else "a rocket launcher"} at the castle!`
		else "Break into the castle! Steal the Golden Scoop!"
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
	-- A driver between two trucks is still in this one.
	local isWaiting = getTruckWait() ~= nil
	hud.PlayNext.Visible = isWatching and not isWaiting or isOver
	hud.PlayNext.Text = if isSignedUp then "Playing next!" else "Play next game"
	hud.PlayNext.BackgroundColor3 = if isSignedUp then GREEN else GOLD
	hud.GoToHub.Visible = isWatching and not isWaiting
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
	elseif action == "WeaponBasic" then
		return "Attack!"
	elseif action == "DrawBow" then
		local drawnSince = character:GetAttribute("DrawnSince")
		if typeof(drawnSince) ~= "number" then
			return "Hold to draw"
		end
		local seconds = workspace:GetServerTimeNow() - drawnSince
		return if seconds < WeaponCatalog.DrawSeconds then "Drawing..." else "Let go!"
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

-- Only the driver knows how the truck holds up.
local function updateTruckHealth(hud: Hud, isDriving: boolean, deltaTime: number)
	local truck = if isDriving then workspace:FindFirstChild("Truck") else nil
	local health = truck and truck:GetAttribute("Health")
	local most = truck and truck:GetAttribute("MaxHealth")
	local isKnown = typeof(health) == "number" and typeof(most) == "number"
	hud.Truck.Panel.Visible = isKnown
	if isKnown then
		VitalsView.setHealth(hud.Truck, health :: number, most :: number, deltaTime)
	end
end

local function updateRunner(hud: Hud, character: Model?, humanoid: Humanoid?, deltaTime: number)
	hud.Runner.Panel.Visible = humanoid ~= nil
	local hasTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if not character or not humanoid then
		hud.Attack.Visible = false
		return
	end
	VitalsView.setHealth(hud.Runner, humanoid.Health, humanoid.MaxHealth, deltaTime)
	local wait = getSecondsLeft(character, "NextHealAt")
	hud.Runner.Health.Label.Text = if wait > 0 then `Next heal {wait}` else ""

	local action = RunnerClientService:GetMainAction()
	local text = getActionText(character, action)
	hud.Attack.Visible = text ~= nil
	if text then
		local hint = if action == "Banana" then "(Hold)" else "(Click)"
		hud.Attack.Text = if hasTouch and action ~= "Banana" then text else `{text}\n{hint}`
	end
end

-- The rage of a weapon, and the attacks besides its main one.
local function popIn(button: GuiObject)
	if GuiService.ReducedMotionEnabled then
		return
	end
	local scale = button:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Scale = 1.5
	scale.Parent = button
	TweenService
		:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		})
		:Play()
end

local function updateWeapon(hud: Hud, character: Model?)
	local weapon = if character
		then WeaponCatalog.find(character:GetAttribute("HeldWeapon"))
		else nil
	local hasRockets = character ~= nil and character:GetAttribute("HoldsRockets") == true
	hud.WeaponHeavy.Visible = weapon ~= nil
	hud.WeaponUltimate.Visible = false
	if not character or not weapon and not hasRockets then
		VitalsView.setRage(hud.Runner, nil)
		wasRageFull = false
		return
	end
	local rage = character:GetAttribute("Rage")
	local share = if typeof(rage) == "number" then rage / WeaponCatalog.FullRage else 0
	local isFull = share >= 1
	local launcher = WeaponCatalog.Launcher
	VitalsView.setRage(hud.Runner, share, if weapon then weapon.RightColor else launcher.Color)
	if isFull and not wasRageFull then
		playLocalSound("RageReady")
		popIn(hud.WeaponUltimate)
	end
	wasRageFull = isFull
	if weapon then
		const heavyClock = { Attribute = "WeaponHeavyReadyAt", Key = "Right click" }
		showCooldown(hud.WeaponHeavy, weapon.HeavyName, character, heavyClock)
	end
	hud.WeaponUltimate.Visible = isFull
	if isFull then
		local hasGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		const ultimateClock = {
			Attribute = "WeaponUltimateReadyAt",
			Key = if hasGamepad then "R3" else "R",
		}
		local name = if weapon then weapon.UltimateName else launcher.UltimateName
		showCooldown(hud.WeaponUltimate, name, character, ultimateClock)
	end
end

local function updateDriver(hud: Hud, isDriving: boolean, isLive: boolean)
	local hasTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local truck = workspace:FindFirstChild("Truck")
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
	hud.Honk.Visible = isDriving
	hud.Honk.Text = if hasTouch then "Honk" else "Honk\n(H)"
	local isQuiet = truck ~= nil and truck:GetAttribute("IsQuiet") == true
	local quietText = if isQuiet then "Play music" else "Go quiet"
	-- The truck plays no tune while the boss has the music.
	const hasBoss = ReplicatedStorage.RoundState:GetAttribute("BossStage") ~= nil
	hud.Quiet.Visible = isDriving and not hasBoss
	hud.Quiet.Text = if hasTouch then quietText else quietText .. "\n(T)"
	local song = if hud.Quiet.Visible and not isQuiet then VehicleClientService:GetSong() else nil
	hud.Song.Visible = song ~= nil
	if song then
		hud.Song.Text = if hasTouch then `Song:\n{song.Name}` else `Song (Y)\n{song.Name}`
	end
end

local function getWait(source: Instance, attribute: string): number
	local readyAt = source:GetAttribute(attribute)
	return if typeof(readyAt) == "number"
		then math.max(readyAt - workspace:GetServerTimeNow(), 0)
		else 0
end

-- What the main button says, and how far along whatever it charges is.
local function getMainState(character: Model, action: string): RoundButton.State?
	local now = workspace:GetServerTimeNow()
	local function getCharge(attribute: string, seconds: number): number?
		local since = character:GetAttribute(attribute)
		return if typeof(since) == "number" then math.clamp((now - since) / seconds, 0, 1) else nil
	end
	local charge = getCharge("ChargingSince", RAY_CHARGE_SECONDS)
	if action == "FireRocket" then
		return { Word = "Rocket", Wait = getWait(character, "RocketReadyAt") }
	elseif action == "WeaponBasic" then
		return { Word = "Attack", Wait = 0 }
	elseif action == "DrawBow" then
		local draw = getCharge("DrawnSince", WeaponCatalog.DrawSeconds)
		return { Word = if draw == 1 then "Let go!" else "Hold", Wait = 0, Charge = draw }
	elseif action == "ChargeRay" then
		return {
			Word = if charge == 1 then "Let go!" else "Hold",
			Wait = getWait(character, "RayReadyAt"),
			Charge = charge,
		}
	elseif action == "Attack" then
		return { Word = "Squeak", Wait = 0 }
	elseif action == "Grapple" then
		return { Word = "Grapple", Wait = 0 }
	elseif action == "Banana" then
		return { Word = "Throw", Wait = 0 }
	end
	return nil
end

local function addActionIcon(icon: ActionIcons.ActionIcon): (parent: Instance) -> GuiObject?
	return function(parent)
		return ActionIcons.add(icon, parent)
	end
end

local function setAction(name: string, icon: ActionIcons.ActionIcon, state: RoundButton.State?)
	TouchButtons.set(name, state, icon, addActionIcon(icon))
end

local function setSkill(
	name: string,
	isShown: boolean,
	skill: SkillCatalog.Skill?,
	source: Instance?
)
	if not isShown or not skill or not source then
		TouchButtons.set(name, nil)
		return
	end
	local state = {
		Word = skill.ButtonName or skill.Name,
		Wait = getWait(source, "UltimateReadyAt"),
	}
	TouchButtons.set(name, state, skill.Id, function(parent)
		return SkillIcons.addIcon(skill.Id, parent)
	end)
end

-- The buttons at the side say the same things on a computer, and decide what shows.
local function updateTouchButtons(hud: Hud, character: Model?, isRunner: boolean, isInTown: boolean)
	local hasTouch = TouchMoveClientService:IsShown()
	hud.Side.Visible = not hasTouch
	hud.Fight.Visible = not hasTouch
	local function showIf(isShown: boolean, state: RoundButton.State): RoundButton.State?
		return if hasTouch and isShown then state else nil
	end

	local held = RunnerClientService:GetItems()
	local action = if isRunner then RunnerClientService:GetMainAction() else nil
	local main = if hasTouch
			and character
			and action
			and hud.Attack.Visible
		then getMainState(character, action :: string)
		else nil
	local weaponId = player:GetAttribute("WeaponId")
	TouchButtons.set("Attack", main, `{held}{weaponId}`, function(parent)
		return if held then Hotbar.addPicture(held :: RunnerItems.ItemName, parent) else nil
	end)
	setAction("Jump", "Jump", showIf(isInTown, { Word = "Jump", Wait = 0 }))
	local rollState = { Word = "Roll", Wait = RollClientService:GetWait() }
	setAction("Roll", "Roll", showIf(hud.Roll.Visible, rollState))
	local source: Instance = character or player
	setAction(
		"WeaponHeavy",
		"Heavy",
		showIf(
			hud.WeaponHeavy.Visible,
			{ Word = "Heavy", Wait = getWait(source, "WeaponHeavyReadyAt") }
		)
	)
	setAction(
		"WeaponUltimate",
		"Super",
		showIf(hud.WeaponUltimate.Visible, {
			Word = "Super!",
			Wait = getWait(source, "WeaponUltimateReadyAt"),
			IsSpecial = true,
		})
	)
	setSkill(
		"RunnerUltimate",
		hasTouch and hud.RunnerUltimate.Visible,
		getUltimate("Runner"),
		character
	)

	local truck = workspace:FindFirstChild("Truck")
	local water = truck and truck:GetAttribute("Water")
	local hasHose = typeof(water) == "number"
	local fireState = {
		Word = if hasHose then "Spray" else "Fire",
		Wait = if truck and not hasHose then getWait(truck, "CannonReadyAt") else 0,
		IsEmpty = typeof(water) == "number" and water <= 0,
	}
	local isDriving = VehicleClientService:IsDriving()
	local hasFire = isDriving and hud.Fire.Visible
	setAction("Fire", if hasHose then "Spray" else "Cannon", showIf(hasFire, fireState))
	setAction("DriftMain", "Drift", showIf(isDriving and not hasFire, { Word = "Drift", Wait = 0 }))
	setAction("Drift", "Drift", showIf(hasFire, { Word = "Drift", Wait = 0 }))
	setAction("Honk", "Honk", showIf(isDriving, { Word = "Honk", Wait = 0 }))
	setSkill(
		"DriverUltimate",
		hasTouch and hud.DriverUltimate.Visible,
		getUltimate("Driver"),
		truck
	)
end

local function getScale(bar: Frame): number
	local scale = bar:FindFirstChildOfClass("UIScale")
	return if scale then scale.Scale else 1
end

local function isInTownNow(): boolean
	return isInHub() and not SpectateClientService:IsWatching()
end

-- With a touch screen the bottom corner belongs to the jump button.
local function placeSides(hud: Hud, isInTown: boolean, hasBossBar: boolean)
	local below = EDGE
	local leftTop = EDGE
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		local screen = workspace.CurrentCamera.ViewportSize
		below = if math.min(screen.X, screen.Y) <= SMALL_SCREEN_HEIGHT
			then SMALL_JUMP_HEIGHT
			else LARGE_JUMP_HEIGHT
		leftTop = if hasBossBar then BOSS_LEFT_TOP else TOUCH_LEFT_TOP
	elseif isInTown then
		below += TRAY_HEIGHT
	end
	hud.Left.Position = UDim2.fromOffset(EDGE, leftTop)
	hud.Side.Position = UDim2.new(1, -EDGE, 1, -below)
	local across = EDGE + (TOUCH_BUTTON_SIZE.X.Offset + 8) * getScale(hud.Fight)
	hud.Fight.Position = UDim2.new(1, -across, 1, -below)
end

local function update(hud: Hud, deltaTime: number)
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
	-- The boss's health bar goes above everything else.
	local stage = state:GetAttribute("BossStage")
	local hasBar = not isInTownNow() and (stage == "Fighting" or stage == "Falling")
	local below = if hasBar then BossBarView.Height + 8 else 8
	-- Without the timer, the goal would sit on the boss's last words.
	if stage == "Falling" then
		below += LAST_WORDS_HEIGHT
	end
	hud.Top.Position = UDim2.new(0.5, 0, 0, below)
	hud.Goal.Text = getGoalText(phase, isDriving, isRunner)
	-- In the hub the ring's own sign does the talking.
	-- The guide says the same thing in more words.
	-- On a phone it would cover the boss, whose own bar says enough.
	local isCovering = hasBar and TouchMoveClientService:IsShown()
	hud.Goal.Visible = hud.Goal.Text ~= ""
		and not isCovering
		and not player:GetAttribute("HasGuideTip")
	updateRunner(hud, character, if isRunner then humanoid else nil, deltaTime)
	local isInTown = isInTownNow() and not player:GetAttribute("IsOpeningBox")
	hud.Items.Visible = isRunner or isInTown and not ModalPanel.isOpen()
	if hud.Items.Visible then
		Hotbar.update(if isInTown then "Town" else "Round")
	end
	placeSides(hud, isInTown, hasBar)
	-- In town the bar sits on top of the Play button.
	hud.Bottom.Position = UDim2.new(
		0.5,
		0,
		1,
		if isInTown then -HudView.DockHeight * getScale(hud.Bottom) else -ROUND_BOTTOM
	)
	local ultimate = if isRunner and phase == "Live" then getUltimate("Runner") else nil
	updateUltimate(hud.RunnerUltimate, ultimate, character, "V")
	updateWeapon(hud, if isRunner then character else nil)
	updateRoll(hud, isRunner or isInTown)

	hud.Status.Visible = isPlaying
	if isPlaying then
		local alive = state:GetAttribute("RunnersAlive") or 0
		local total = state:GetAttribute("RunnersTotal") or 0
		hud.Status.Text = `Runners {alive}/{total}`
	end
	updateTruckHealth(hud, isDriving and isPlaying, deltaTime)

	updateDriver(hud, isDriving, phase == "Live" and isPlaying)
	updateChoices(hud, phase)
	updateTouchButtons(hud, character, isRunner, isInTown)
end

function Module:Start()
	task.spawn(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		local hud = build()
		connect(hud)
		RunService.Heartbeat:Connect(function(deltaTime: number)
			update(hud, deltaTime)
		end)
	end)
end

return Module

--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const LoadoutPanel = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/Implementation/LoadoutPanel"
)
const FreeBoxRules = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/FreeBoxRules"
)
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const MenuIcons = require("./MenuIcons")
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const RewardsPanel = require("./RewardsPanel")
const SettingsPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsPanel"
)
const ShopPanel = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/Implementation/ShopPanel"
)
const SkillPanel = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/Implementation/SkillPanel"
)
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)
const WheelPanel = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WheelSystem/Implementation/WheelPanel"
)

const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(150, 240, 150)
const MINT = Color3.fromRGB(146, 219, 205)
const SKY = Color3.fromRGB(150, 200, 250)
const RED = Color3.fromRGB(226, 60, 74)
const PINK = Color3.fromRGB(255, 160, 185)
const CREAM = Color3.fromRGB(250, 232, 206)

const BUTTON_WIDTH = 88
const PLAY_WIDTH = 140
const GEAR_SIZE = 46
const GAP = 10

local Module = {}

local player = Players.LocalPlayer

local function isInHub(): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Hub" or activity == "Queued"
end

-- A red dot for something to collect right now, never just for news.
local function addBadge(button: TextButton, width: number): TextLabel
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -5, 0, 5)
	badge.Size = UDim2.fromOffset(width, 24)
	badge.BackgroundColor3 = RED
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.FredokaOne
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.TextSize = 15
	badge.ZIndex = 3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge
	badge.Parent = button
	return badge
end

local function hasFreeBox(): boolean
	local openedAt = player:GetAttribute("Mark_" .. FreeBoxRules.Mark)
	return player:GetAttribute("IsWalletLoaded") == true
		and FreeBoxRules.getWait(
				if typeof(openedAt) == "number" then openedAt else nil,
				workspace:GetServerTimeNow()
			)
			<= 0
end

local function countBoxes(): number
	local boxes = player:GetAttribute("Boxes")
	return if typeof(boxes) == "number" then boxes else 0
end

-- Hardly anybody needs settings, so they are a small gear by the mute button.
local function addGear(gui: ScreenGui)
	local gear = HudView.createButton({
		Name = "Settings",
		Text = "",
		Size = UDim2.fromOffset(GEAR_SIZE, GEAR_SIZE),
		Color = CREAM,
	}, gui)
	local icon = MenuIcons.add("Settings", gear)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.72, 0.72)
	HudView.observeTouch(function(hasTouch)
		gear.AnchorPoint = Vector2.new(0, if hasTouch then 0 else 1)
		gear.Position = if hasTouch then UDim2.fromOffset(64, 6) else UDim2.new(0, 12, 1, -64)
	end)
	gear.Visible = true
	gear.Activated:Connect(SettingsPanel.open)
end

-- The menu runs down the left edge. On a phone it is two short columns, which end
-- above the thumbstick.
local function createMenu(gui: ScreenGui): Frame
	local menu = Instance.new("Frame")
	menu.Name = "Menu"
	menu.BackgroundTransparency = 1
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(BUTTON_WIDTH, HudView.DockButtonHeight)
	grid.CellPadding = UDim2.fromOffset(GAP, GAP)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = menu
	HudView.observeTouch(function(hasTouch)
		local columns = if hasTouch then 2 else 1
		local rows = 4 / columns
		grid.FillDirectionMaxCells = columns
		menu.Size = UDim2.fromOffset(
			columns * (BUTTON_WIDTH + GAP) - GAP,
			rows * (HudView.DockButtonHeight + GAP) - GAP
		)
		menu.AnchorPoint = Vector2.new(0, if hasTouch then 0 else 0.5)
		menu.Position = if hasTouch then UDim2.fromOffset(12, 62) else UDim2.new(0, 12, 0.42, 0)
	end)
	HudView.fitTownBar(gui, menu)
	menu.Parent = gui
	return menu
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HubMenu"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local menu = createMenu(gui)

	local order = 0
	local function add(
		name: MenuIcons.IconName,
		text: string,
		color: Color3,
		onPressed: () -> ()
	): (TextButton, TextLabel)
		order += 1
		local button, word = HudView.createDockButton({
			Name = name,
			Text = text,
			Size = UDim2.fromOffset(if name == "Play" then PLAY_WIDTH else BUTTON_WIDTH, 0),
			Color = color,
			LayoutOrder = order,
		}, function(parent)
			return MenuIcons.add(name, parent)
		end)
		button.Activated:Connect(onPressed)
		button.Parent = menu
		return button, word
	end
	local shop = add("Shop", "Shop", MINT, function()
		-- The badge is about boxes, so while it shows, the shop opens on them.
		ShopPanel.open(if hasFreeBox() or countBoxes() > 0 then "Boxes" else "Trucks")
	end)
	add("Loadout", "Loadout", CREAM, LoadoutPanel.toggle)
	local play, playWord = add("Play", "Play", GOLD, function()
		ModalPanel.close()
		if player:GetAttribute("Activity") == "Hub" then
			ReplicatedStorage.Remotes.HubAction:FireServer("PlayNext")
		end
	end)
	playWord.TextSize = 19
	-- The one big button has the bottom of the screen to itself.
	play.AnchorPoint = Vector2.new(0.5, 1)
	play.Position = UDim2.new(0.5, 0, 1, -10)
	HudView.fitTownBar(gui, play)
	play.Parent = gui
	local rewards = add("Rewards", "Rewards", PINK, function()
		RewardsPanel.open("Wheel")
	end)
	local skills = add("Skills", "Skills", SKY, SkillPanel.open)
	addGear(gui)
	local skillBadge = addBadge(skills, 24)
	local shopBadge = addBadge(shop, 44)
	local rewardBadge = addBadge(rewards, 24)
	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		gui.Enabled = isInHub()
			and not SpectateClientService:IsWatching()
			and not ModalPanel.isOpen()
			and not player:GetAttribute("IsOpeningBox")
		local isQueued = player:GetAttribute("Activity") == "Queued"
		playWord.Text = if isQueued then "You're in!" else "Play"
		play.BackgroundColor3 = if isQueued then GREEN else GOLD
		local boxCount = countBoxes()
		local spins = WheelPanel.countSpins()
		rewardBadge.Visible = spins > 0
		rewardBadge.Text = tostring(spins)
		local isFree = hasFreeBox()
		shopBadge.Visible = isFree or boxCount > 0
		shopBadge.Text = if isFree then "Free!" else tostring(boxCount)
		shopBadge.Size = UDim2.fromOffset(if isFree or boxCount > 9 then 44 else 24, 24)
	end)
	local function refreshBadge()
		local unspent = SkillPanel.countUnspent()
		skillBadge.Text = tostring(unspent)
		skillBadge.Visible = unspent > 0
	end
	player.AttributeChanged:Connect(refreshBadge)
	refreshBadge()
	-- A game that starts must not open behind the shop.
	player:GetAttributeChangedSignal("Activity"):Connect(function()
		if not isInHub() then
			ModalPanel.close()
		end
	end)
end

function Module:Start()
	task.spawn(build)
end

return Module

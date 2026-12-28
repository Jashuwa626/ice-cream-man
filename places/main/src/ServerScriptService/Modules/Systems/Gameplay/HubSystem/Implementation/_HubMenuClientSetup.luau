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
		gear.Position = if hasTouch then UDim2.fromOffset(12, 60) else UDim2.new(0, 12, 1, -64)
	end)
	gear.Visible = true
	gear.Activated:Connect(SettingsPanel.open)
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HubMenu"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local row = HudView.createRow("Menu", gui)
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -10)
	HudView.fitTownBar(gui, row)

	local order = 0
	local function add(
		name: MenuIcons.IconName,
		text: string,
		color: Color3,
		onPressed: () -> ()
	): (TextButton, TextLabel)
		order += 1
		local width = if name == "Play" then PLAY_WIDTH else BUTTON_WIDTH
		local button, word = HudView.createDockButton({
			Name = name,
			Text = text,
			Size = UDim2.fromOffset(width, 0),
			Color = color,
			LayoutOrder = order,
		}, function(parent)
			return MenuIcons.add(name, parent)
		end)
		button.Activated:Connect(onPressed)
		button.Parent = row
		return button, word
	end
	-- Few buttons, with the big one in the middle, so there is nothing to search.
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

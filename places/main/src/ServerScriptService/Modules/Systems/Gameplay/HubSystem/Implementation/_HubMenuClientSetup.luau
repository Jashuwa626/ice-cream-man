--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const CollectionPanel = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/Implementation/CollectionPanel"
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
const QuestPanel = require(
	"@game/ServerScriptService/Modules/Systems/Progression/QuestSystem/Implementation/QuestPanel"
)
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
const LILAC = Color3.fromRGB(200, 176, 250)
const SKY = Color3.fromRGB(150, 200, 250)
const RED = Color3.fromRGB(226, 60, 74)
const PINK = Color3.fromRGB(255, 160, 185)
const PEACH = Color3.fromRGB(255, 190, 150)
const CREAM = Color3.fromRGB(250, 232, 206)

const BUTTON_WIDTH = 74
const PLAY_WIDTH = 116

local Module = {}

local player = Players.LocalPlayer

local function isInHub(): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Hub" or activity == "Queued"
end

local function toggle(name: string, open: () -> ())
	if ModalPanel.isOpen(name) then
		ModalPanel.close()
	else
		open()
	end
end

-- A red dot for something that waits: skill points to spend, or boxes to open.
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
	add("Shop", "Shop", MINT, function()
		toggle("Shop", function()
			ShopPanel.open("Trucks")
		end)
	end)
	local boxes = add("Boxes", "Boxes", LILAC, function()
		toggle("Shop", function()
			ShopPanel.open("Boxes")
		end)
	end)
	local wheel = add("Wheel", "Spin", PINK, function()
		toggle("Wheel", WheelPanel.open)
	end)
	add("MyStuff", "My stuff", CREAM, CollectionPanel.toggle)
	local play, playWord = add("Play", "Play", GOLD, function()
		ModalPanel.close()
		if player:GetAttribute("Activity") == "Hub" then
			ReplicatedStorage.Remotes.HubAction:FireServer("PlayNext")
		end
	end)
	playWord.TextSize = 19
	local quests = add("Quests", "Quests", PEACH, function()
		toggle("Quests", QuestPanel.open)
	end)
	local skills = add("Skills", "Skills", SKY, function()
		toggle("Skills", SkillPanel.open)
	end)
	add("Settings", "Settings", PINK, function()
		toggle("Settings", SettingsPanel.open)
	end)
	local skillBadge = addBadge(skills, 24)
	local questBadge = addBadge(quests, 24)
	local boxBadge = addBadge(boxes, 44)
	local wheelBadge = addBadge(wheel, 24)
	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		gui.Enabled = isInHub()
			and not SpectateClientService:IsWatching()
			and not ModalPanel.isOpen()
			and not player:GetAttribute("IsOpeningBox")
		local isQueued = player:GetAttribute("Activity") == "Queued"
		playWord.Text = if isQueued then "You're in!" else "Play"
		play.BackgroundColor3 = if isQueued then GREEN else GOLD
		local savedBoxes = player:GetAttribute("Boxes")
		local boxCount = if typeof(savedBoxes) == "number" then savedBoxes else 0
		local spins = WheelPanel.countSpins()
		wheelBadge.Visible = spins > 0
		wheelBadge.Text = tostring(spins)
		local isFree = hasFreeBox()
		boxBadge.Visible = isFree or boxCount > 0
		boxBadge.Text = if isFree then "Free!" else tostring(boxCount)
		boxBadge.Size = UDim2.fromOffset(if isFree or boxCount > 9 then 44 else 24, 24)
	end)
	local function refreshBadge()
		local unspent = SkillPanel.countUnspent()
		skillBadge.Text = tostring(unspent)
		skillBadge.Visible = unspent > 0
		local open = QuestPanel.countOpen()
		questBadge.Text = tostring(open)
		questBadge.Visible = open > 0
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

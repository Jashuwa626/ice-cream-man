--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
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

const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(150, 240, 150)
const MINT = Color3.fromRGB(146, 219, 205)
const LILAC = Color3.fromRGB(200, 176, 250)
const SKY = Color3.fromRGB(150, 200, 250)
const RED = Color3.fromRGB(226, 60, 74)
const PINK = Color3.fromRGB(255, 160, 185)

-- The mute button and the coins take this much of the left side.
const COINS_WIDTH = 206
const MENU_WIDTH = 516
const EDGE = 8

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

-- A red dot with the number of skill points that wait to be spent.
local function addBadge(button: TextButton): TextLabel
	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -5, 0, 5)
	badge.Size = UDim2.fromOffset(26, 26)
	badge.BackgroundColor3 = RED
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.FredokaOne
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.TextSize = 16
	badge.ZIndex = 3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge
	badge.Parent = button
	return badge
end

-- On a phone the middle of the screen starts under the coins, so there the menu
-- moves to the right edge, and shrinks if it still does not fit.
local function keepClearOfCoins(gui: ScreenGui, stack: Frame)
	local scale = Instance.new("UIScale")
	scale.Parent = stack
	local function fit()
		local width = gui.AbsoluteSize.X
		local isNarrow = (width - MENU_WIDTH) / 2 < COINS_WIDTH
		scale.Scale = math.clamp((width - COINS_WIDTH - EDGE) / MENU_WIDTH, 0.6, 1)
		stack.AnchorPoint = Vector2.new(if isNarrow then 1 else 0.5, 0)
		stack.Position = if isNarrow then UDim2.new(1, -EDGE, 0, 6) else UDim2.new(0.5, 0, 0, 6)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HubMenu"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local stack = HudView.createStack("Menu", UDim2.new(0.5, 0, 0, 6), Vector2.new(0.5, 0), gui)
	local row = HudView.createRow("Buttons", stack)
	local function add(name: string, width: number, color: Color3, order: number): TextButton
		local button = HudView.createButton({
			Name = name,
			Text = name,
			Size = UDim2.fromOffset(width, 50),
			Color = color,
			LayoutOrder = order,
		}, row)
		button.Visible = true
		return button
	end
	local play = add("Play", 128, GOLD, 1)
	play.TextSize = 26
	play.Activated:Connect(function()
		ModalPanel.close()
		if player:GetAttribute("Activity") == "Hub" then
			ReplicatedStorage.Remotes.HubAction:FireServer("PlayNext")
		end
	end)
	add("Shop", 84, MINT, 2).Activated:Connect(function()
		toggle("Shop", function()
			ShopPanel.open("Trucks")
		end)
	end)
	local skills = add("Skills", 84, SKY, 3)
	skills.Activated:Connect(function()
		toggle("Skills", SkillPanel.open)
	end)
	local badge = addBadge(skills)
	add("Boxes", 84, LILAC, 4).Activated:Connect(function()
		toggle("Shop", function()
			ShopPanel.open("Boxes")
		end)
	end)
	add("Settings", 96, PINK, 5).Activated:Connect(function()
		toggle("Settings", SettingsPanel.open)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	keepClearOfCoins(gui, stack)

	RunService.Heartbeat:Connect(function()
		gui.Enabled = isInHub() and not SpectateClientService:IsWatching()
		local isQueued = player:GetAttribute("Activity") == "Queued"
		play.Text = if isQueued then "You're in!" else "Play"
		play.TextSize = if isQueued then 21 else 26
		play.BackgroundColor3 = if isQueued then GREEN else GOLD
	end)
	local function refreshBadge()
		local unspent = SkillPanel.countUnspent()
		badge.Text = tostring(unspent)
		badge.Visible = unspent > 0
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

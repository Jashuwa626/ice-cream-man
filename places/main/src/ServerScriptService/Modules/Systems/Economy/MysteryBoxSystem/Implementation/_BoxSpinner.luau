--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const SoundService = game:GetService("SoundService")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const BoxPrizes = require("./BoxPrizes")
const BoxRules = require("../SystemPackage/BoxRules")
const ItemCard = require("./_ItemCard")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

const CELL = 124
const CELL_GAP = 8
const CELLS = 38
const WINNING_CELL = 33
const SPIN_SECONDS = 5.5
const CALM_SECONDS = 0.6
const PANEL_SIZE = Vector2.new(660, 330)
const PANEL_COLOR = Color3.fromRGB(52, 36, 48)
const GOLD = Color3.fromRGB(255, 205, 84)
const MINT = Color3.fromRGB(146, 219, 205)
const TICK_ID = "rbxasset://sounds/electronicpingshort.wav"

local Module = {}

local random = Random.new()
local isOpen = false

local function addButton(parent: Instance, text: string, color: Color3, x: number): TextButton
	local button = Instance.new("TextButton")
	button.Text = text
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 20
	button.TextColor3 = PANEL_COLOR
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, x, 1, -12)
	button.Size = UDim2.fromOffset(168, 52)
	ItemCard.addCorner(button, 14)
	button.Parent = parent
	return button
end

local function buildPanel(): (ScreenGui, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "MysteryBox"
	gui.DisplayOrder = 20
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.06
	panel.BorderSizePixel = 0
	ItemCard.addCorner(panel, 20)
	panel.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ItemCard.fitToScreen(gui, panel, PANEL_SIZE, 1.35)
	return gui, panel
end

local function addOdds(panel: Frame)
	for index, tier in BoxRules.Tiers do
		ItemCard.addText(
			panel,
			`{tier.Name}\n{tier.Chance}%`,
			16,
			UDim2.new((index - 1) / #BoxRules.Tiers, 0, 1, -70),
			UDim2.new(1 / #BoxRules.Tiers, 0, 0, 44),
			tier.Color
		)
	end
end

-- The cells around the prize are drawn with the box's real odds, so a near miss
-- is never staged.
local function fillReel(strip: Frame, prize: LoadoutCatalog.Item)
	for cell = 1, CELLS do
		local item = prize
		if cell ~= WINNING_CELL then
			item = LoadoutCatalog.find(BoxRules.pickPrize(BoxPrizes, random).Id) or prize
		end
		local card = ItemCard.build(item, tostring(item.Rarity), strip)
		card.Active = false
		card.Selectable = false
		card.AutoButtonColor = false
		card.Size = UDim2.fromOffset(CELL, CELL + 26)
		card.Position = UDim2.fromOffset((cell - 1) * (CELL + CELL_GAP), 0)
	end
end

local function spinAsync(panel: Frame, prize: LoadoutCatalog.Item)
	local window = Instance.new("Frame")
	window.Name = "Window"
	window.BackgroundColor3 = Color3.fromRGB(34, 24, 36)
	window.BorderSizePixel = 0
	window.ClipsDescendants = true
	window.Position = UDim2.fromOffset(20, 64)
	window.Size = UDim2.new(1, -40, 0, CELL + 46)
	ItemCard.addCorner(window, 14)
	window.Parent = panel
	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromScale(1, 1)
	strip.Parent = window
	fillReel(strip, prize)
	local needle = Instance.new("Frame")
	needle.AnchorPoint = Vector2.new(0.5, 0)
	needle.BackgroundColor3 = GOLD
	needle.BorderSizePixel = 0
	needle.Position = UDim2.fromScale(0.5, 0)
	needle.Size = UDim2.new(0, 5, 1, 0)
	needle.ZIndex = 5
	needle.Parent = window

	local tick = Instance.new("Sound")
	tick.SoundId = TICK_ID
	tick.Volume = 0.22
	tick.PlaybackSpeed = 1.7
	tick.Parent = panel

	local step = CELL + CELL_GAP
	local middle = (PANEL_SIZE.X - 40) / 2
	local landing = random:NextNumber(0.2, 0.8) * CELL
	local travel = (WINNING_CELL - 1) * step + landing - middle
	local seconds = if GuiService.ReducedMotionEnabled then CALM_SECONDS else SPIN_SECONDS
	local startedAt = os.clock()
	local lastCell = 0
	while panel.Parent do
		local share = math.min((os.clock() - startedAt) / seconds, 1)
		local moved = travel
			* TweenService:GetValue(share, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		strip.Position = UDim2.fromOffset(-moved, 10)
		local cell = math.floor((moved + middle) / step)
		if cell ~= lastCell then
			lastCell = cell
			SoundService:PlayLocalSound(tick)
		end
		if share >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	task.wait(0.5)
	window:Destroy()
end

local function showPrize(
	panel: Frame,
	prize: LoadoutCatalog.Item,
	duplicateCoins: number,
	close: () -> ()
)
	local color = ItemCard.getColor(prize)
	for _, child in panel:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 5
	stroke.Parent = panel
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.new(0.5, 0, 0, 108)
	glow.Size = UDim2.fromOffset(176, 176)
	glow.BackgroundColor3 = color
	glow.BackgroundTransparency = 0.6
	ItemCard.addCorner(glow, 88)
	glow.Parent = panel
	local picture = ItemCard.addPicture(prize, glow)
	picture.Size = UDim2.fromScale(1, 1)
	ItemCard.addText(panel, prize.Name, 30, UDim2.fromOffset(0, 198), UDim2.new(1, 0, 0, 34), color)
	local rarity = tostring(prize.Rarity)
	local note = if duplicateCoins > 0
		then `{rarity}. You had it already, so +{formatNumber(duplicateCoins)} coins!`
		else `{rarity}! {prize.Perk}`
	ItemCard.addText(panel, note, 18, UDim2.fromOffset(0, 232), UDim2.new(1, 0, 0, 24))

	local pop = Instance.new("UIScale")
	pop.Scale = 0.5
	pop.Parent = glow
	TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()

	local canEquip = prize.Kind ~= "Move"
		and Players.LocalPlayer:GetAttribute(prize.Kind .. "Id") ~= prize.Id
	local done = addButton(panel, "Nice!", GOLD, if canEquip then 92 else 0)
	done.Activated:Connect(close)
	if canEquip then
		local equip = addButton(panel, "Use it now", MINT, -92)
		equip.Activated:Connect(function()
			ReplicatedStorage.Remotes.Equip:FireServer(prize.Id)
			close()
		end)
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = done
	end
end

--[[
	Opens one box in front of the player and waits until they close it, or until
	isAllowed says they are needed elsewhere.
]]
function Module.openAsync(itemId: string, duplicateCoins: number, isAllowed: () -> boolean)
	local prize = LoadoutCatalog.find(itemId)
	if not prize or not prize.Rarity then
		return
	end
	while isOpen do
		task.wait(0.2)
	end
	if not isAllowed() then
		return
	end
	isOpen = true
	local gui, panel = buildPanel()
	ItemCard.addText(
		panel,
		"Mystery box!",
		28,
		UDim2.fromOffset(0, 14),
		UDim2.new(1, 0, 0, 38),
		GOLD
	)
	addOdds(panel)
	task.spawn(function()
		spinAsync(panel, prize)
		if panel.Parent then
			showPrize(panel, prize, duplicateCoins, function()
				gui:Destroy()
			end)
		end
	end)
	while gui.Parent do
		if not isAllowed() then
			gui:Destroy()
		end
		task.wait(0.2)
	end
	isOpen = false
end

return Module

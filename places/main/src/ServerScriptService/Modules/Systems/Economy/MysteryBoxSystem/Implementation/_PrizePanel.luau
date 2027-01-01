--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const BoxSceneClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/BoxSceneClientService"
)
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const ItemCard = require("./_ItemCard")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

-- Low and wide, so the prize in the player's hand shows above it.
const PANEL_SIZE = Vector2.new(600, 172)
const PANEL_COLOR = Color3.fromRGB(34, 26, 52)
const GOLD = Color3.fromRGB(255, 205, 84)
const MINT = Color3.fromRGB(146, 219, 205)
const LILAC = Color3.fromRGB(200, 176, 250)
const LONGEST_WAIT = 4

local Module = {}

local player = Players.LocalPlayer
local current: ScreenGui? = nil

local function addButton(row: Frame, text: string, color: Color3, order: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = text
	button.Text = text
	button.LayoutOrder = order
	button.Font = Enum.Font.PermanentMarker
	button.TextSize = 18
	button.TextColor3 = PANEL_COLOR
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Size = UDim2.fromOffset(132, 48)
	ItemCard.addCorner(button, 14)
	HudView.addRim(button, color, 14)
	button.Parent = row
	return button
end

function Module.close()
	if current then
		current:Destroy()
		current = nil
	end
end

local function openAnother()
	Module.close()
	-- The box before has to be cleared away first.
	local askedAt = os.clock()
	while BoxSceneClientService:IsPlaying() and os.clock() - askedAt < LONGEST_WAIT do
		task.wait()
	end
	ReplicatedStorage.Remotes.Shop:FireServer("OpenBox")
end

--[[
	Shows what was in a box, with what to do next.
]]
function Module.open(prize: LoadoutCatalog.Item, duplicateCoins: number)
	Module.close()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MysteryBox"
	gui.DisplayOrder = 20
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	current = gui
	local color = ItemCard.getColor(prize)
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -16)
	panel.Size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BorderSizePixel = 0
	ItemCard.addCorner(panel, 20)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 5
	stroke.Parent = panel
	panel.Parent = gui

	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.new(0, 84, 0.5, 0)
	glow.Size = UDim2.fromOffset(136, 136)
	glow.BackgroundColor3 = color
	glow.BackgroundTransparency = 0.6
	ItemCard.addCorner(glow, 68)
	glow.Parent = panel
	local picture = ItemCard.addPicture(prize, glow)
	picture.Size = UDim2.fromScale(1, 1)

	local function addLine(
		text: string,
		size: number,
		y: number,
		height: number,
		tint: Color3?
	): TextLabel
		local label = ItemCard.addText(
			panel,
			text,
			size,
			UDim2.fromOffset(170, y),
			UDim2.new(1, -186, 0, height),
			tint
		)
		label.TextXAlignment = Enum.TextXAlignment.Left
		return label
	end
	addLine(`{tostring(prize.Rarity)}!`, 18, 12, 22, color)
	addLine(prize.Name, 28, 32, 34).Font = Enum.Font.PermanentMarker
	addLine(
		if duplicateCoins > 0
			then `You had it already, so +{formatNumber(duplicateCoins)} OPN Coins!`
			else prize.Perk,
		17,
		68,
		24
	)

	local row = Instance.new("Frame")
	row.Name = "Buttons"
	row.BackgroundTransparency = 1
	row.Position = UDim2.new(0, 170, 1, -64)
	row.Size = UDim2.new(1, -186, 0, 48)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	row.Parent = panel
	local done = addButton(row, "Nice!", GOLD, 1)
	done.Activated:Connect(Module.close)
	if prize.Kind ~= "Move" and player:GetAttribute(prize.Kind .. "Id") ~= prize.Id then
		addButton(row, "Use it now", MINT, 2).Activated:Connect(function()
			ReplicatedStorage.Remotes.Equip:FireServer(prize.Id)
			Module.close()
		end)
	end
	local boxes = player:GetAttribute("Boxes")
	if typeof(boxes) == "number" and boxes > 0 then
		addButton(row, `Open next ({boxes})`, LILAC, 3).Activated:Connect(openAnother)
	end

	ItemCard.fitToScreen(gui, panel, PANEL_SIZE, 1.35)
	gui.Parent = player:WaitForChild("PlayerGui")
	if not GuiService.ReducedMotionEnabled then
		local pop = Instance.new("UIScale")
		pop.Scale = 0.5
		pop.Parent = glow
		TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = done
	end
end

return Module

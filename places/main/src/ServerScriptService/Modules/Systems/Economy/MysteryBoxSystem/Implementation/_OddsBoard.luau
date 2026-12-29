--!strict

const Players = game:GetService("Players")

const BoxPrizes = require("./BoxPrizes")
const BoxRules = require("../SystemPackage/BoxRules")
const HubLayout =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubLayout")
const ItemCard = require("./_ItemCard")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const SIZE = Vector3.new(13, 7.5, 0.5)
const TRIM = 0.5
const LIFT = 1.6 -- studs under the board
-- From the box, as seen from the middle of town, so the box hides no odds.
const BESIDE = 11.5
const BUYER = 8 -- studs from the box to whoever reads the board
const COLUMNS = 3
const PIXELS_PER_STUD = 60
const TITLE_SHARE = 0.17
const DARK = Color3.fromRGB(52, 38, 50)
const GOLD = Color3.fromRGB(255, 206, 84)

local Module = {}

local player = Players.LocalPlayer

local function addText(parent: Instance, text: string, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.Parent = parent
	return label
end

local function getPrizesByChance(): { LoadoutCatalog.Item }
	local prizes: { LoadoutCatalog.Item } = {}
	local chances: { [string]: number } = {}
	for _, prize in BoxPrizes do
		local item = LoadoutCatalog.find(prize.Id)
		if item then
			chances[item.Id] = BoxRules.getChance(BoxPrizes, prize)
			table.insert(prizes, item)
		end
	end
	table.sort(prizes, function(left, right)
		return chances[left.Id] > chances[right.Id]
	end)
	return prizes
end

--[[
	Puts up the board that says what a box can hold. Roblox wants every chance
	shown before anybody pays Robux for a random item.
]]
function Module.build()
	local stand = HubLayout.BoxStand
	local away = (stand - HubLayout.Center).Unit
	local spot = stand - away:Cross(Vector3.yAxis) * BESIDE
	local frame = CFrame.lookAt(spot, stand - away * BUYER) + Vector3.yAxis * (LIFT + SIZE.Y / 2)
	local model = Instance.new("Model")
	model.Name = "OddsBoard"
	local trim = Vector3.new(TRIM, TRIM, 0)
	Shapes.block("Trim", SIZE + trim, frame * CFrame.new(0, 0, 0.1), GOLD).Parent = model
	local board = Shapes.block("Board", SIZE, frame, DARK)
	board.Parent = model
	for _, side in { -1, 1 } do
		local foot = frame * CFrame.new(side * SIZE.X * 0.36, -(SIZE.Y + LIFT) / 2, 0.1)
		Shapes.block("Leg", Vector3.new(0.6, LIFT, 0.6), foot, GOLD).Parent = model
	end

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.LightInfluence = 0
	gui.Parent = board
	local title = addText(gui, "", GOLD)
	title.Position = UDim2.fromScale(0, 0.03)
	title.Size = UDim2.fromScale(1, TITLE_SHARE - 0.05)

	local prizes = getPrizesByChance()
	local rows = math.ceil(#prizes / COLUMNS)
	local rowShare = (1 - TITLE_SHARE - 0.03) / rows
	local chanceLabels: { [LoadoutCatalog.Item]: TextLabel } = {}
	for index, item in prizes do
		local column = (index - 1) // rows
		local top = TITLE_SHARE + (index - 1) % rows * rowShare
		local color = ItemCard.getColor(item)
		local name = addText(gui, item.Name, color)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Position = UDim2.fromScale(column / COLUMNS + 0.02, top)
		name.Size = UDim2.fromScale(0.2, rowShare * 0.7)
		local chance = addText(gui, "", color)
		chance.TextXAlignment = Enum.TextXAlignment.Right
		chance.Position = UDim2.fromScale(column / COLUMNS + 0.225, top)
		chance.Size = UDim2.fromScale(0.09, rowShare * 0.7)
		chanceLabels[item] = chance
	end
	-- The first box of a visit has better odds.
	local function refresh()
		local isLucky = player:GetAttribute("HasLuckyBox") == true
		title.Text = if isLucky then "What's inside? Lucky first box!" else "What's inside?"
		for item, label in chanceLabels do
			label.Text = ItemCard.getChanceText(item, isLucky) or ""
		end
	end
	player:GetAttributeChangedSignal("HasLuckyBox"):Connect(refresh)
	refresh()
	model.Parent = workspace
end

return Module

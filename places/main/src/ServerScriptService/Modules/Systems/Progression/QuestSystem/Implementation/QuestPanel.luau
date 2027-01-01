--!strict

const Players = game:GetService("Players")

const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const QuestRules = require("../SystemPackage/QuestRules")
const ShopParts =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/ShopParts")
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

type Quest = QuestRules.Quest

const PANEL_SIZE = Vector2.new(560, 400)
const ROW_HEIGHT = 74
const ROW_COLOR = Color3.fromRGB(56, 44, 82)
const TRACK_COLOR = Color3.fromRGB(22, 17, 36)
const CREAM = Color3.fromRGB(255, 250, 240)
const PLUM = Color3.fromRGB(34, 26, 52)
const GOLD = Color3.fromRGB(255, 205, 84)
const MINT = Color3.fromRGB(146, 219, 205)
const GREEN = Color3.fromRGB(150, 240, 150)

local Module = {}

local player = Players.LocalPlayer

local function getDone(quest: Quest, day: number): number
	return QuestRules.getDone(
		quest,
		player:GetAttribute("Mark_" .. QuestRules.getMarkName(quest)),
		day
	)
end

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addText(parent: Instance, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function addRow(list: Frame, quest: Quest, done: number, order: number)
	local isDone = done >= quest.Goal
	local row = Instance.new("Frame")
	row.Name = quest.Id
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	row.BackgroundColor3 = ROW_COLOR
	addCorner(row, 14)

	local title = addText(row, 20, CREAM)
	title.Name = "Title"
	title.Text = quest.Text
	title.TextScaled = true
	title.Position = UDim2.fromOffset(16, 7)
	title.Size = UDim2.new(1, -152, 0, 30)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 20
	limit.Parent = title

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BackgroundColor3 = TRACK_COLOR
	track.Position = UDim2.fromOffset(16, 42)
	track.Size = UDim2.new(1, -152, 0, 20)
	addCorner(track, 10)
	track.Parent = row
	if done > 0 then
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BackgroundColor3 = if isDone then GREEN else MINT
		fill.Size = UDim2.fromScale(math.max(done / quest.Goal, 0.1), 1)
		addCorner(fill, 10)
		fill.Parent = track
	end
	local count = addText(track, 15, if isDone then PLUM else CREAM)
	count.Name = "Count"
	count.Size = UDim2.fromScale(1, 1)
	count.TextXAlignment = Enum.TextXAlignment.Center
	count.Text = `{done} / {quest.Goal}`

	local reward = Instance.new("TextLabel")
	reward.Name = "Reward"
	reward.AnchorPoint = Vector2.new(1, 0.5)
	reward.Position = UDim2.new(1, -14, 0.5, 0)
	reward.Size = UDim2.fromOffset(108, 46)
	reward.BackgroundColor3 = if isDone then GREEN else GOLD
	reward.Font = Enum.Font.FredokaOne
	reward.TextSize = 17
	reward.TextColor3 = PLUM
	reward.Text = if isDone then "Done!" else formatNumber(quest.Coins)
	if not isDone then
		local icon = ShopParts.addCoinIcon(reward, 24)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 14, 0.5, 0)
	end
	addCorner(reward, 12)
	HudView.addRim(reward, reward.BackgroundColor3, 12)
	reward.Parent = row
	row.Parent = list
end

local function getTimeText(seconds: number): string
	local minutes = math.ceil(seconds / 60)
	return if minutes >= 60
		then `New quests in {minutes // 60}h {minutes % 60}m`
		else `New quests in {minutes}m`
end

--[[
	Opens today's quests and returns their panel.
]]
function Module.open(): Frame
	local panel = ModalPanel.open("Quests", "Daily quests", PANEL_SIZE)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(20, 64)
	list.Size = UDim2.new(1, -40, 1, -104)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	const layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = panel
	local footer = addText(panel, 16, CREAM)
	footer.Name = "TimeLeft"
	footer.TextXAlignment = Enum.TextXAlignment.Center
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 0, 1, -8)
	footer.Size = UDim2.new(1, 0, 0, 24)

	local shown = ""
	local function refresh()
		local now = workspace:GetServerTimeNow()
		local day = QuestRules.getDay(now)
		-- All OPN games share one amount a day.
		const isPaidOut = player:GetAttribute("OpnQuestCoinsLeft") == 0
		footer.Text = (if isPaidOut then "You have all of today's quest coins!  " else "")
			.. getTimeText(QuestRules.getSecondsLeft(now))
		local quests = QuestRules.getQuests(day)
		local state = tostring(day)
		for _, quest in quests do
			state ..= `,{getDone(quest, day)}`
		end
		if state == shown then
			return
		end
		shown = state
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for order, quest in quests do
			addRow(list :: any, quest, getDone(quest, day), order)
		end
	end
	refresh()
	task.spawn(function()
		while panel.Parent do
			refresh()
			task.wait(1)
		end
	end)
	return panel
end

return Module

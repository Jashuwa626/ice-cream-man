--!strict

const FriendsPanel = require("./FriendsPanel")
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const QuestPanel = require(
	"@game/ServerScriptService/Modules/Systems/Progression/QuestSystem/Implementation/QuestPanel"
)
const WheelPanel = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WheelSystem/Implementation/WheelPanel"
)

export type Tab = "Wheel" | "Quests" | "Friends"

const TABS: { { Id: Tab, Text: string } } = {
	{ Id = "Wheel", Text = "Wheel" },
	{ Id = "Quests", Text = "Quests" },
	{ Id = "Friends", Text = "Friends" },
}
const TAB_SIZE = UDim2.fromOffset(100, 44)
const FIRST_TAB_X = 160
const GOLD = Color3.fromRGB(255, 205, 84)
const TAB_COLOR = Color3.fromRGB(56, 44, 82)
const CREAM = Color3.fromRGB(255, 250, 240)

const OPENERS: { [Tab]: () -> Frame } = {
	Wheel = WheelPanel.open,
	Quests = QuestPanel.open,
	Friends = FriendsPanel.open,
}

local Module = {}

--[[
	Opens everything there is to collect: the wheel, the daily quests, and what
	friends bring, one tab each.
]]
function Module.open(tab: Tab)
	local panel = OPENERS[tab]()
	local title = panel:FindFirstChild("Title")
	if title and title:IsA("TextLabel") then
		title.Text = "Rewards"
	end
	for index, entry in TABS do
		local isOpen = entry.Id == tab
		local button = HudView.createButton({
			Name = entry.Id,
			Text = entry.Text,
			Size = TAB_SIZE,
			Color = if isOpen then GOLD else TAB_COLOR,
		}, panel)
		button.Font = Enum.Font.PermanentMarker
		button.Position = UDim2.fromOffset(FIRST_TAB_X + (index - 1) * 106, 9)
		if not isOpen then
			button.TextColor3 = CREAM
			button.Activated:Connect(function()
				Module.open(entry.Id)
			end)
		end
		button.Visible = true
	end
end

return Module

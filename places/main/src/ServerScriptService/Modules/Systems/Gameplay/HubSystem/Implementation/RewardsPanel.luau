--!strict

const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const QuestPanel = require(
	"@game/ServerScriptService/Modules/Systems/Progression/QuestSystem/Implementation/QuestPanel"
)
const WheelPanel = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WheelSystem/Implementation/WheelPanel"
)

export type Tab = "Wheel" | "Quests"

const TABS: { { Id: Tab, Text: string } } = {
	{ Id = "Wheel", Text = "Lucky wheel" },
	{ Id = "Quests", Text = "Quests" },
}
const TAB_SIZE = UDim2.fromOffset(142, 44)
const FIRST_TAB_X = 176
const GOLD = Color3.fromRGB(255, 205, 84)
const TAB_COLOR = Color3.fromRGB(78, 58, 78)
const CREAM = Color3.fromRGB(255, 250, 240)

local Module = {}

--[[
	Opens everything there is to collect: the wheel and the daily quests, one tab
	each.
]]
function Module.open(tab: Tab)
	local panel = if tab == "Wheel" then WheelPanel.open() else QuestPanel.open()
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
		button.Position = UDim2.fromOffset(FIRST_TAB_X + (index - 1) * 150, 9)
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

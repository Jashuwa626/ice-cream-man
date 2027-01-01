--!strict

const Players = game:GetService("Players")

const GroupGiftClientService = require(
	"@game/ServerScriptService/Modules/Systems/Social/GroupGiftSystem/SystemPackage/GroupGiftClientService"
)
const GroupGiftRules = require(
	"@game/ServerScriptService/Modules/Systems/Social/GroupGiftSystem/SystemPackage/GroupGiftRules"
)
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const InviteClientService = require(
	"@game/ServerScriptService/Modules/Systems/Social/InviteSystem/SystemPackage/InviteClientService"
)
const InviteRules = require(
	"@game/ServerScriptService/Modules/Systems/Social/InviteSystem/SystemPackage/InviteRules"
)
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)

type Row = { Button: TextButton, Line: TextLabel }

const PANEL_SIZE = Vector2.new(560, 400)
const ROW_HEIGHT = 92
const ROW_COLOR = Color3.fromRGB(56, 44, 82)
const CREAM = Color3.fromRGB(255, 250, 240)
const PALE = Color3.fromRGB(226, 208, 214)
const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(150, 240, 150)
const BUTTON_SIZE = UDim2.fromOffset(112, 52)

local Module = {}

local player = Players.LocalPlayer

local function addText(parent: Instance, text: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function addRow(panel: Frame, order: number, name: string, title: string, line: string): Row
	local row = Instance.new("Frame")
	row.Name = name
	row.Position = UDim2.fromOffset(20, 68 + (order - 1) * (ROW_HEIGHT + 10))
	row.Size = UDim2.new(1, -40, 0, ROW_HEIGHT)
	row.BackgroundColor3 = ROW_COLOR
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = row
	local heading = addText(row, title, 22, CREAM)
	heading.Position = UDim2.fromOffset(16, 10)
	heading.Size = UDim2.new(1, -160, 0, 26)
	local detail = addText(row, line, 16, PALE)
	detail.Name = "Line"
	detail.TextYAlignment = Enum.TextYAlignment.Top
	detail.Position = UDim2.fromOffset(16, 40)
	detail.Size = UDim2.new(1, -160, 0, 42)
	local button = HudView.createButton({
		Name = "Go",
		Text = "",
		Size = BUTTON_SIZE,
		Color = GOLD,
	}, row)
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -14, 0.5, 0)
	button.Visible = true
	row.Parent = panel
	return { Button = button, Line = detail }
end

--[[
	Opens what friends and the group bring, and returns the panel.
]]
function Module.open(): Frame
	local panel = ModalPanel.open("Friends", "Friends", PANEL_SIZE)
	local invite = addRow(panel, 1, "Invite", "Bring a friend", InviteRules.Offer)
	local group = addRow(
		panel,
		2,
		"Group",
		"Join our group",
		`{GroupGiftRules.Coins} OPN Coins, a pet, and a mystery box`
	)
	invite.Button.Activated:Connect(function()
		invite.Button.Text = "..."
		local hasOpened = InviteClientService:PromptAsync()
		if invite.Button.Parent then
			invite.Button.Text = "Invite"
			if not hasOpened then
				invite.Line.Text = "Roblox can't send invites from here right now."
			end
		end
	end)
	invite.Button.Text = "Invite"
	group.Button.Activated:Connect(function()
		if player:GetAttribute("Mark_" .. GroupGiftRules.Mark) == nil then
			GroupGiftClientService:JoinAsync()
		end
	end)
	local function refresh()
		local isTaken = player:GetAttribute("Mark_" .. GroupGiftRules.Mark) ~= nil
		group.Button.Text = if isTaken then "Done!" else "Join"
		group.Button.BackgroundColor3 = if isTaken then GREEN else GOLD
	end
	local connection = player.AttributeChanged:Connect(refresh)
	panel.Destroying:Connect(function()
		connection:Disconnect()
	end)
	refresh()
	local footer = addText(panel, "Having fun? A thumbs up on our page helps a lot!", 16, CREAM)
	footer.TextXAlignment = Enum.TextXAlignment.Center
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 0, 1, -14)
	footer.Size = UDim2.new(1, 0, 0, 24)
	return panel
end

return Module

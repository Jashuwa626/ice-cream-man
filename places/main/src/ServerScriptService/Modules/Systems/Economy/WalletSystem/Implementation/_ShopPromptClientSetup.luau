--!strict

const Players = game:GetService("Players")
const ProximityPromptService = game:GetService("ProximityPromptService")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)

const PressFeelClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/PressFeelClientService"
)

const STAND_TAG = "ShopStand"
const MINT = Color3.fromRGB(146, 219, 205)
const GOLD = Color3.fromRGB(255, 205, 84)
const HELD_SHADE = Color3.fromRGB(150, 150, 150)
const BUTTON_SIZE = UDim2.fromOffset(190, 60)
const PANEL_BOTTOM = HudView.DockHeight + 104
const TITLE_TEXT_SIZE = 24
const LINE_TEXT_SIZE = 17

type Choice = {
	Button: TextButton,
	Shade: UIGradient,
	Prompt: ProximityPrompt?,
	HeldSince: number?,
}

local Module = {}

local panel: Frame
local title: TextLabel
local line: TextLabel
local choices: { [string]: Choice? } = {}
local openStand: BasePart? = nil

-- The part of the button already held fills up darker.
local function shade(choice: Choice, share: number)
	local edge = math.clamp(share, 0.001, 0.997)
	choice.Shade.Enabled = share > 0
	choice.Shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, HELD_SHADE),
		ColorSequenceKeypoint.new(edge, HELD_SHADE),
		ColorSequenceKeypoint.new(edge + 0.002, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
	})
end

local function getKeyText(prompt: ProximityPrompt): string?
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		return if prompt.HoldDuration > 0 then "(Hold)" else nil
	end
	local key = if preferred == Enum.PreferredInput.Gamepad
		then string.gsub(prompt.GamepadKeyCode.Name, "Button", "")
		else prompt.KeyboardKeyCode.Name
	return if prompt.HoldDuration > 0 then `(Hold {key})` else `({key})`
end

local function getBoard(stand: BasePart): BillboardGui?
	return stand:FindFirstChildWhichIsA("BillboardGui", true)
end

local function getText(board: BillboardGui?, name: string): string
	local label = board and board:FindFirstChild(name)
	return if label and label:IsA("TextLabel") then label.Text else ""
end

-- The floating sign covers the item from up close, so the panel takes over what
-- it says.
local function setOpenStand(stand: BasePart?)
	if stand == openStand then
		return
	end
	local oldBoard = openStand and getBoard(openStand)
	if oldBoard then
		oldBoard.Enabled = true
	end
	openStand = stand
	local board = stand and getBoard(stand)
	if board then
		title.Text = getText(board, "Title")
		line.Text = getText(board, "Line")
		board.Enabled = false
	end
end

local function update()
	local stand: BasePart? = nil
	for _, choice in pairs(choices) do
		local shown = choice :: Choice
		local prompt = shown.Prompt
		shown.Button.Visible = prompt ~= nil
		if not prompt then
			continue
		end
		stand = prompt.Parent :: BasePart
		local keyText = getKeyText(prompt)
		shown.Button.Text = if keyText then `{prompt.ActionText}\n{keyText}` else prompt.ActionText
		local heldSince = shown.HeldSince
		shade(
			shown,
			if heldSince and prompt.HoldDuration > 0
				then (os.clock() - heldSince) / prompt.HoldDuration
				else 0
		)
	end
	setOpenStand(stand)
	panel.Visible = stand ~= nil
end

local function addChoice(name: string, color: Color3, order: number, row: Frame)
	local button = HudView.createButton({
		Name = name,
		Text = "",
		Size = BUTTON_SIZE,
		Color = color,
		LayoutOrder = order,
	}, row)
	local gradient = Instance.new("UIGradient")
	gradient.Enabled = false
	gradient.Parent = button
	local choice: Choice = { Button = button, Shade = gradient }
	choices[name] = choice

	button.InputBegan:Connect(function(input: InputObject)
		local isPress = input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		local prompt = choice.Prompt
		if not isPress or not prompt then
			return
		end
		prompt:InputHoldBegin()
		-- Follows the press itself, which can end after sliding off the button.
		local connection: RBXScriptConnection
		connection = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				connection:Disconnect()
				prompt:InputHoldEnd()
			end
		end)
	end)
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ShopPanel"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	panel = HudView.createStack("Panel", UDim2.new(), Vector2.new(0.5, 1), gui)
	-- Above the menu and the hotbar.
	HudView.fitTownBar(gui, panel, function(scale)
		panel.Position = UDim2.new(0.5, 0, 1, -PANEL_BOTTOM * scale)
	end)
	panel.Visible = false
	title = HudView.createLabel("Title", TITLE_TEXT_SIZE, panel)
	title.LayoutOrder = 1
	line = HudView.createLabel("Line", LINE_TEXT_SIZE, panel)
	line.LayoutOrder = 2
	local row = HudView.createRow("Choices", panel)
	row.LayoutOrder = 3
	addChoice("MainPrompt", MINT, 1, row)
	addChoice("RobuxPrompt", GOLD, 2, row)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function getChoice(prompt: ProximityPrompt): Choice?
	local stand = prompt.Parent
	return if stand and stand:HasTag(STAND_TAG) then choices[prompt.Name] else nil
end

function Module:Start()
	task.spawn(function()
		build()
		ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
			local choice = getChoice(prompt)
			if choice then
				choice.Prompt = prompt
				choice.HeldSince = nil
			end
		end)
		ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
			local choice = getChoice(prompt)
			-- The next stand's prompt can show before this one hides.
			if choice and choice.Prompt == prompt then
				choice.Prompt = nil
				choice.HeldSince = nil
			end
		end)
		ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt: ProximityPrompt)
			local choice = getChoice(prompt)
			if choice and choice.Prompt == prompt then
				choice.HeldSince = os.clock()
			end
		end)
		ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt: ProximityPrompt)
			local choice = getChoice(prompt)
			if choice and choice.Prompt == prompt then
				choice.HeldSince = nil
			end
		end)
		-- The stand's key counts as a press of its button.
		ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
			local choice = getChoice(prompt)
			if choice then
				PressFeelClientService:Mark(choice.Button)
			end
		end)
		RunService.Heartbeat:Connect(update)
	end)
end

return Module

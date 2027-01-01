--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const MascotBuilder = require("./MascotBuilder")
const ModelPicture = require("@game/ServerScriptService/Modules/Utilities/ModelPicture")
const TalkBeeps = require("@game/ServerScriptService/Modules/Utilities/TalkBeeps")
const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

export type Place = "Top" | "Middle" | "Bottom"

export type Line = {
	Text: string,
	Place: Place?, -- in the middle unless something there has to be seen
	HasSkip: boolean,
	SkipText: string?, -- in place of the usual words on that button
	NextText: string?, -- nil hides the button, for when the player taps elsewhere
}

const SIZE = Vector2.new(560, 188)
const MARGIN = 20
const LEAST_SCALE = 0.5
const MOST_SCALE = 1.25
-- The window never takes more of a low screen than this.
const MOST_HEIGHT = 0.42
const LETTERS_PER_SECOND = 40
-- Small, round, and a little too excited.
const VOICE: TalkBeeps.Voice = {
	Tone = "Bloop",
	Pitch = 560,
	Range = 0.22,
	Speed = LETTERS_PER_SECOND,
}
const FRAME = Color3.fromRGB(92, 150, 206)
const FRAME_DARK = Color3.fromRGB(44, 82, 130)
const PAPER = Color3.fromRGB(253, 252, 246)
const SKY = Color3.fromRGB(206, 232, 250)
const INK = Color3.fromRGB(58, 48, 66)
const GOLD = Color3.fromRGB(255, 205, 84)
const GRAY = Color3.fromRGB(214, 222, 232)
const FACE = Vector3.new(0.14, 0.05, -1)

local Module = {}

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addFrame(
	name: string,
	parent: Instance,
	position: UDim2,
	size: UDim2,
	color: Color3
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

--[[
	Draws the guide from the front, without a frame around it.
]]
function Module.addPortrait(parent: Instance): ViewportFrame
	return ModelPicture.add(MascotBuilder.build(), FACE, 1.02, parent)
end

--[[
	Creates the guide's talking window: a portrait with a name plate, a page with
	the words, and a row of buttons, like the ones in old storybook adventures.
	Returns a function that says a line, one that hides the window, and one that
	removes it.
]]
function Module.create(skipText: string, onNext: () -> (), onSkip: () -> ())
	TalkBeeps.prepare({ VOICE })
	local gui = Instance.new("ScreenGui")
	gui.Name = "Guide"
	gui.DisplayOrder = 40
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local window = addFrame("Window", gui, UDim2.new(), UDim2.fromOffset(SIZE.X, SIZE.Y), FRAME)
	window.Active = true
	addCorner(window, 16)
	local edge = Instance.new("UIStroke")
	edge.Color = FRAME_DARK
	edge.Thickness = 3
	edge.Parent = window
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 210, 230))
	shine.Parent = window

	local stage =
		addFrame("Stage", window, UDim2.fromOffset(10, 10), UDim2.new(0, 136, 1, -20), SKY)
	addCorner(stage, 10)
	local portrait = Module.addPortrait(stage)
	portrait.AnchorPoint = Vector2.new(0.5, 1)
	portrait.Size = UDim2.new(1, 0, 1, -24)
	local plate =
		addFrame("NamePlate", stage, UDim2.new(0, 8, 1, -30), UDim2.new(1, -16, 0, 24), FRAME_DARK)
	addCorner(plate, 12)
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(1, 1)
	name.Font = Enum.Font.FredokaOne
	name.Text = MascotBuilder.Name
	name.TextColor3 = PAPER
	name.TextSize = 17
	name.Parent = plate

	local page =
		addFrame("Page", window, UDim2.fromOffset(154, 10), UDim2.new(1, -164, 1, -72), PAPER)
	addCorner(page, 10)
	local words = Instance.new("TextLabel")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.Position = UDim2.fromOffset(16, 8)
	words.Size = UDim2.new(1, -32, 1, -16)
	words.Font = Enum.Font.FredokaOne
	words.TextColor3 = INK
	words.TextSize = 23
	words.TextWrapped = true
	words.TextXAlignment = Enum.TextXAlignment.Left
	words.Parent = page

	local function addButton(buttonName: string, text: string, color: Color3): TextButton
		local button = HudView.createButton({
			Name = buttonName,
			Text = text,
			Size = UDim2.fromOffset(150, 44),
			Color = color,
		}, window)
		button.Position = UDim2.new(1, -10, 1, -10)
		button.AnchorPoint = Vector2.new(1, 1)
		button.Visible = true
		return button
	end
	local nextButton = addButton("Next", "Next", GOLD)
	nextButton.TextSize = 22
	nextButton.Activated:Connect(function()
		playLocalSound("Tap")
		onNext()
	end)
	local skip = addButton("Skip", skipText, GRAY)
	skip.AnchorPoint = Vector2.new(0, 1)
	skip.Position = UDim2.new(0, 154, 1, -10)
	skip.TextSize = 17
	skip.Activated:Connect(onSkip)

	local scale = Instance.new("UIScale")
	scale.Parent = window
	local place: Place = "Middle"
	local function fit()
		local space = gui.AbsoluteSize
		scale.Scale = math.clamp(
			math.min(space.X / (SIZE.X + MARGIN * 2), space.Y * MOST_HEIGHT / SIZE.Y),
			LEAST_SCALE,
			MOST_SCALE
		)
		if place == "Top" then
			window.AnchorPoint = Vector2.new(0.5, 0)
			window.Position = UDim2.new(0.5, 0, 0, 4)
		elseif place == "Bottom" then
			window.AnchorPoint = Vector2.new(0.5, 1)
			window.Position = UDim2.new(0.5, 0, 1, -8)
		else
			window.AnchorPoint = Vector2.new(0.5, 0.5)
			window.Position = UDim2.fromScale(0.5, 0.46)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local shownText = ""
	local startedAt = 0
	-- Letters come one by one while the guide bobs along with them.
	local connection = RunService.RenderStepped:Connect(function()
		if not gui.Enabled then
			return
		end
		local letters = (os.clock() - startedAt) * LETTERS_PER_SECOND
		local length = utf8.len(shownText) or #shownText
		local isTalking = letters < length and not GuiService.ReducedMotionEnabled
		words.MaxVisibleGraphemes = if isTalking then math.floor(letters) else -1
		local bob = if isTalking then math.abs(math.sin(os.clock() * 11)) * 5 else 0
		portrait.Position = UDim2.new(0.5, 0, 1, -22 - bob)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local function say(line: Line)
		place = line.Place or "Middle"
		skip.Visible = line.HasSkip
		skip.Text = line.SkipText or skipText
		nextButton.Visible = line.NextText ~= nil
		nextButton.Text = line.NextText or ""
		if line.Text ~= shownText or not gui.Enabled then
			shownText = line.Text
			startedAt = os.clock()
			words.MaxVisibleGraphemes = 0
			words.Text = line.Text
			TalkBeeps.say(VOICE, line.Text, {
				Seconds = (utf8.len(line.Text) or #line.Text) / LETTERS_PER_SECOND,
			})
		end
		gui.Enabled = true
		fit()
		if
			nextButton.Visible
			and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		then
			GuiService.SelectedObject = nextButton
		end
	end
	return {
		Say = say,
		Hide = function()
			if gui.Enabled then
				TalkBeeps.stop()
			end
			gui.Enabled = false
		end,
		Destroy = function()
			connection:Disconnect()
			TalkBeeps.stop()
			gui:Destroy()
		end,
	}
end

return Module

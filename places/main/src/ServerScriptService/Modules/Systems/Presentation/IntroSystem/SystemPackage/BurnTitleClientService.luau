--!strict

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

type Letter = {
	Shadow: UIGradient,
	Ember: UIGradient,
	Face: UIGradient,
	Holder: Frame,
	Delay: number,
}
type Spark = { Dot: Frame, Letter: Letter, StartsAt: number, Drift: number, Height: number }

-- The nearest thing Roblox has to the brush-script Rage.
const FONT = Font.fromEnum(Enum.Font.PermanentMarker)
const FACE = Color3.fromRGB(255, 246, 224)
const SHADOW = Color3.fromRGB(28, 14, 20)
const LARGEST_TEXT = 170
const LETTER_SHARE = 0.52 -- of the text size, for an average letter
-- Dark enough for the pale letters to read over a white sky.
const PLATE_TRANSPARENCY = 0.3

const BURN_SECONDS = 1.1
const SPREAD_SECONDS = 0.8
const LEAVE_SECONDS = 0.7
const EDGE = 0.16 -- the share of a letter that is on fire at once
const SPARKS = 46
const SPARK_SECONDS = 0.9

const FIRE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 150)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 140, 30)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 40, 10)),
})

local Module = {}

local shown: ScreenGui? = nil

local random = Random.new()

local function addKey(keys: { NumberSequenceKeypoint }, time: number, value: number)
	local last = keys[#keys]
	if time > last.Time + 0.002 and time < 0.998 then
		table.insert(keys, NumberSequenceKeypoint.new(time, value))
	end
end

-- Shows the part of a letter between two shares of its height.
local function getWindow(from: number, to: number): NumberSequence
	local soft = 0.03
	local function valueAt(time: number): number
		return if time >= from and time <= to then 0 else 1
	end
	local keys = { NumberSequenceKeypoint.new(0, valueAt(0)) }
	addKey(keys, from - soft, 1)
	addKey(keys, from, 0)
	addKey(keys, to, 0)
	addKey(keys, to + soft, 1)
	table.insert(keys, NumberSequenceKeypoint.new(1, valueAt(1)))
	return NumberSequence.new(keys)
end

local function addLayer(
	holder: Frame,
	character: string,
	color: Color3,
	turn: number,
	order: number
): (TextLabel, UIGradient)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = FONT
	label.Text = character
	label.TextColor3 = color
	label.TextSize = holder.Size.Y.Offset / 1.3
	label.ZIndex = order
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = turn
	gradient.Transparency = NumberSequence.new(1)
	gradient.Parent = label
	label.Parent = holder
	return label, gradient
end

local function buildLetter(character: string, size: number, order: number, row: Frame): Letter
	local ruler = Instance.new("TextLabel")
	ruler.FontFace = FONT
	ruler.TextSize = size
	ruler.Text = character
	ruler.Size = UDim2.fromOffset(1000, 1000)
	ruler.Parent = row.Parent
	local width = if character == " " then size * 0.35 else ruler.TextBounds.X
	ruler:Destroy()

	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = order
	holder.Size = UDim2.fromOffset(width, size * 1.3)
	-- Each letter burns at its own slant, so the edge looks ragged.
	local turn = 90 + random:NextNumber(-40, 40)
	local shadow, shadowGradient = addLayer(holder, character, SHADOW, turn, 1)
	shadow.Position = UDim2.fromOffset(size * 0.045, size * 0.055)
	local _, face = addLayer(holder, character, FACE, turn, 2)
	local _, ember = addLayer(holder, character, Color3.new(1, 1, 1), turn, 3)
	ember.Color = FIRE
	holder.Parent = row
	return {
		Shadow = shadowGradient,
		Ember = ember,
		Face = face,
		Holder = holder,
		Delay = random:NextNumber(0, SPREAD_SECONDS),
	}
end

local function setBurn(letter: Letter, share: number)
	-- Runs past both ends, so the fire starts and finishes off the letter.
	local front = share * (1 + EDGE * 2) - EDGE
	local solid = getWindow(-1, front)
	letter.Face.Transparency = solid
	letter.Shadow.Transparency = solid
	letter.Ember.Transparency = getWindow(front - EDGE, front + EDGE / 3)
end

local function buildPlate(parent: Instance, height: number): Frame
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Position = UDim2.fromScale(0.5, 0.5)
	plate.Size = UDim2.new(1, 0, 0, height)
	plate.BackgroundColor3 = SHADOW
	plate.BackgroundTransparency = 1
	plate.BorderSizePixel = 0
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.28, 0),
		NumberSequenceKeypoint.new(0.72, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = plate
	plate.Parent = parent
	return plate
end

local function buildSparks(letters: { Letter }): { Spark }
	local sparks: { Spark } = {}
	for _ = 1, SPARKS do
		local letter = letters[random:NextInteger(1, #letters)]
		local dot = Instance.new("Frame")
		local size = random:NextInteger(3, 7)
		dot.Size = UDim2.fromOffset(size, size)
		dot.Rotation = 45
		dot.BorderSizePixel = 0
		dot.BackgroundColor3 = Color3.fromRGB(255, random:NextInteger(120, 220), 50)
		dot.BackgroundTransparency = 1
		dot.ZIndex = 4
		dot.Parent = letter.Holder
		table.insert(sparks, {
			Dot = dot,
			Letter = letter,
			StartsAt = letter.Delay + random:NextNumber(0, BURN_SECONDS),
			Drift = random:NextNumber(-0.5, 0.5),
			Height = random:NextNumber(0.5, 1.2),
		})
	end
	return sparks
end

local function updateSpark(spark: Spark, time: number)
	local age = (time - spark.StartsAt) / SPARK_SECONDS
	if age < 0 or age > 1 then
		spark.Dot.BackgroundTransparency = 1
		return
	end
	local burn = (spark.StartsAt - spark.Letter.Delay) / BURN_SECONDS
	spark.Dot.BackgroundTransparency = age * age
	spark.Dot.Position = UDim2.fromScale(0.5 + spark.Drift * (0.6 + age), burn - age * spark.Height)
end

--[[
	Burns a title onto the middle of the screen the wrong way around, holds it,
	and burns it away. Plain fades the whole title instead.
]]
function Module:ShowAsync(text: string, seconds: number, isPlain: boolean)
	local gui = Instance.new("ScreenGui")
	gui.Name = "BurnTitle"
	shown = gui
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local screen = workspace.CurrentCamera.ViewportSize
	local count = utf8.len(text) or #text
	local size = math.min(LARGEST_TEXT, screen.X * 0.9 / (count * LETTER_SHARE), screen.Y * 0.24)
	local plate = buildPlate(gui, size * 2.6)
	local row = Instance.new("Frame")
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.fromScale(0.5, 0.5)
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.BackgroundTransparency = 1
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	row.Parent = gui

	local letters: { Letter } = {}
	for _, code in utf8.codes(text) do
		table.insert(letters, buildLetter(utf8.char(code), size, #letters + 1, row))
	end
	local sparks: { Spark } = if isPlain then {} :: { Spark } else buildSparks(letters)
	local startedAt = os.clock()
	local connection = RunService.RenderStepped:Connect(function()
		local time = os.clock() - startedAt
		local left = math.max(seconds - time, 0)
		local plateShare = math.min(time / 0.4, left / LEAVE_SECONDS, 1)
		plate.BackgroundTransparency = 1 - (1 - PLATE_TRANSPARENCY) * plateShare
		for _, letter in letters do
			if isPlain then
				local fade = NumberSequence.new(1 - plateShare)
				letter.Face.Transparency = fade
				letter.Shadow.Transparency = fade
				continue
			end
			local coming = (time - letter.Delay) / BURN_SECONDS
			local going = left / LEAVE_SECONDS
			setBurn(letter, math.clamp(math.min(coming, going), 0, 1))
		end
		for _, spark in sparks do
			updateSpark(spark, time)
		end
	end)
	task.wait(seconds)
	connection:Disconnect()
	gui:Destroy()
end

--[[
	Takes the title down early, such as when the opening is skipped.
]]
function Module:Hide()
	if shown then
		shown:Destroy()
		shown = nil
	end
end

return Module

--!strict

const Debris = game:GetService("Debris")
const TweenService = game:GetService("TweenService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const FONT = Enum.Font.FredokaOne

local Module = {}

local random = Random.new()

local function show(part: Part, seconds: number)
	part.CastShadow = false
	part.Parent = workspace
	Debris:AddItem(part, seconds + 0.1)
end

--[[
	Pops a ring of blobs that swell, fly outward, and shrink away.
]]
function Module:Pop(position: Vector3, colors: { Color3 }, count: number, reach: number)
	for index = 1, count do
		local direction = (random:NextUnitVector() + Vector3.yAxis * 0.6).Unit
		local size = reach * random:NextNumber(0.16, 0.34)
		local seconds = random:NextNumber(0.4, 0.75)
		local blob = Shapes.puff(
			"Blob",
			Vector3.one * size * 0.4,
			CFrame.new(position),
			colors[index % #colors + 1]
		)
		show(blob, seconds)
		TweenService:Create(
			blob,
			TweenInfo.new(seconds * 0.4, Enum.EasingStyle.Back),
			{ Size = Vector3.one * size }
		):Play()
		TweenService:Create(
			blob,
			TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = position + direction * reach }
		):Play()
		task.delay(seconds * 0.5, function()
			TweenService:Create(blob, TweenInfo.new(seconds * 0.5), { Size = Vector3.one * 0.05 })
				:Play()
		end)
	end
end

--[[
	Throws paper confetti up in the air and lets it flutter down.
]]
function Module:Confetti(position: Vector3, count: number)
	for index = 1, count do
		local color = Color3.fromHSV(index / count, 0.65, 1)
		local size = Vector3.new(random:NextNumber(0.5, 0.9), 0.08, random:NextNumber(0.3, 0.6))
		local start = CFrame.new(position) * CFrame.Angles(random:NextNumber(0, 6), 0, index)
		local paper = Shapes.block("Confetti", size, start, color)
		show(paper, 2.4)
		local spread = Vector3.new(random:NextNumber(-15, 15), 0, random:NextNumber(-15, 15))
		local peak = position + spread * 0.7 + Vector3.yAxis * random:NextNumber(5, 17)
		local rise = random:NextNumber(0.3, 0.55)
		TweenService:Create(paper, TweenInfo.new(rise, Enum.EasingStyle.Quad), {
			CFrame = CFrame.new(peak) * CFrame.Angles(index, index * 2, 0),
		}):Play()
		task.delay(rise, function()
			TweenService
				:Create(paper, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
					CFrame = CFrame.new(position + spread * 1.2 - Vector3.yAxis * 4)
						* CFrame.Angles(index * 3, index, index * 2),
				})
				:Play()
		end)
	end
end

--[[
	Shows a comic-book word that springs up and fades.
]]
function Module:Word(position: Vector3, text: string, color: Color3, scale: number)
	local anchor =
		Shapes.block("Word", Vector3.one * 0.1, CFrame.new(position), color, { Transparency = 1 })
	show(anchor, 1.3)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromScale(1, 0.4)
	billboard.LightInfluence = 0
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	label.Rotation = random:NextNumber(-14, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(52, 36, 48)
	stroke.Parent = label
	label.Parent = billboard
	billboard.Parent = anchor

	TweenService:Create(billboard, TweenInfo.new(0.35, Enum.EasingStyle.Elastic), {
		Size = UDim2.fromScale(14 * scale, 5 * scale),
		StudsOffset = Vector3.new(0, 4 * scale, 0),
	}):Play()
	task.delay(0.8, function()
		TweenService:Create(label, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.35), { Transparency = 1 }):Play()
	end)
end

--[[
	Draws a beam as a string of beads, so it reads as a toy and not a laser.
]]
function Module:Beam(from: Vector3, to: Vector3, colors: { Color3 }, width: number)
	local length = (to - from).Magnitude
	local count = math.clamp(math.floor(length / 5), 3, 60)
	for index = 1, count do
		local position = from:Lerp(to, index / count)
		local bead = Shapes.puff(
			"Bead",
			Vector3.one * width,
			CFrame.new(position),
			colors[index % #colors + 1],
			{ Material = Enum.Material.Neon }
		)
		show(bead, 0.6)
		TweenService:Create(
			bead,
			TweenInfo.new(0.5 + index / count * 0.1, Enum.EasingStyle.Back, Enum.EasingDirection.In),
			{
				Size = Vector3.one * 0.05,
			}
		):Play()
	end
end

return Module

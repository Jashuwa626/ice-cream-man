--!strict

const Debris = game:GetService("Debris")
const TweenService = game:GetService("TweenService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const FONT = Enum.Font.FredokaOne
const RAGE_FONT = Enum.Font.PermanentMarker
const DOZE_SECONDS = 2.4
const SAY_SECONDS = 2.6
const SAY_RANGE = 170
const SMOKE = Color3.fromRGB(255, 255, 255)
const SMOKE_SHADE = Color3.fromRGB(214, 220, 236)
const SMOKE_PUFFS = 13
const SMOKE_SECONDS = 0.85
const HOT = Color3.fromRGB(255, 252, 226)
const SOOT = Color3.fromRGB(150, 138, 152)
const SPIKES = 11
const FIRE_PUFFS = 16
const EMBERS = 9
const EXPLOSION_SECONDS = 0.95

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

local function addSpikes(position: Vector3, color: Color3, reach: number)
	for index = 1, SPIKES do
		local direction = (random:NextUnitVector() + Vector3.yAxis * 0.35).Unit
		local length = reach * random:NextNumber(0.9, 1.7)
		local spike = Shapes.block(
			"Spike",
			Vector3.new(reach * 0.11, reach * 0.11, reach * 0.4),
			CFrame.lookAlong(position + direction * reach * 0.3, direction),
			if index % 3 == 0 then color else HOT,
			{ Material = Enum.Material.Neon }
		)
		show(spike, 0.24)
		TweenService:Create(spike, TweenInfo.new(0.22, Enum.EasingStyle.Quart), {
			Size = Vector3.new(0.04, 0.04, length),
			Position = position + direction * reach * 1.15,
		}):Play()
	end
end

-- Each ball of fire goes from white-hot through its color to soot.
local function addFire(position: Vector3, colors: { Color3 }, reach: number)
	for index = 1, FIRE_PUFFS do
		local direction = (random:NextUnitVector() + Vector3.yAxis * 0.45).Unit
		local size = reach * random:NextNumber(0.5, 0.85)
		local seconds = EXPLOSION_SECONDS * random:NextNumber(0.75, 1)
		local middle = position + direction * reach * random:NextNumber(0.25, 0.5)
		local puff = Shapes.puff("Fire", Vector3.one * size * 0.4, CFrame.new(position), HOT)
		show(puff, seconds)
		TweenService:Create(puff, TweenInfo.new(0.14, Enum.EasingStyle.Back), {
			Size = Vector3.one * size,
			Position = middle,
			Color = colors[index % #colors + 1],
		}):Play()
		task.delay(0.2, function()
			TweenService
				:Create(puff, TweenInfo.new(seconds * 0.35), { Color = SOOT, Transparency = 0.25 })
				:Play()
		end)
		task.delay(seconds * 0.45, function()
			TweenService:Create(puff, TweenInfo.new(seconds * 0.55, Enum.EasingStyle.Quad), {
				Size = Vector3.one * size * 0.5,
				Transparency = 1,
				Position = middle + direction * reach * 0.3 + Vector3.yAxis * reach * 0.6,
			}):Play()
		end)
	end
end

local function addEmbers(position: Vector3, color: Color3, reach: number)
	for _ = 1, EMBERS do
		local side = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * reach
		local peak = position + side * 1.1 + Vector3.yAxis * reach * random:NextNumber(0.8, 1.6)
		local ember = Shapes.block(
			"Ember",
			Vector3.new(0.35, 0.35, 0.9) * math.clamp(reach / 12, 0.6, 1.8),
			CFrame.lookAt(position, peak),
			color,
			{ Material = Enum.Material.Neon }
		)
		show(ember, 0.95)
		TweenService:Create(ember, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
			CFrame = CFrame.lookAlong(peak, side - Vector3.yAxis),
		}):Play()
		task.delay(0.4, function()
			local fall = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(ember, fall, {
				Position = position + side * 1.8,
				Size = Vector3.one * 0.05,
			}):Play()
		end)
	end
end

--[[
	Blows up the way anime does: a white flash with spikes of light, a ring that races
	outward, and fat fire that cools into smoke. The first color is the main one.
]]
function Module:Explode(position: Vector3, colors: { Color3 }, reach: number)
	local neon = { Material = Enum.Material.Neon }
	local flash = Shapes.puff("Flash", Vector3.one * reach, CFrame.new(position), HOT, neon)
	show(flash, 0.13)
	TweenService:Create(flash, TweenInfo.new(0.12), { Size = Vector3.one * reach * 1.7 }):Play()
	local wave = Shapes.puff(
		"Shockwave",
		Vector3.new(reach, reach * 0.12, reach),
		CFrame.new(position),
		HOT,
		{ Material = Enum.Material.Neon, Transparency = 0.45 }
	)
	show(wave, 0.36)
	TweenService:Create(wave, TweenInfo.new(0.35, Enum.EasingStyle.Quart), {
		Size = Vector3.new(reach * 4.2, 0.1, reach * 4.2),
		Transparency = 1,
	}):Play()
	addSpikes(position, colors[1], reach)
	addFire(position, colors, reach)
	addEmbers(position, colors[1], reach)
end

--[[
	Flashes a small star of light where something got hit.
]]
function Module:Impact(position: Vector3, color: Color3, reach: number)
	addSpikes(position, color, reach)
end

--[[
	Puffs up a white cloud of smoke that hides whatever comes or goes inside it.
]]
function Module:Smoke(position: Vector3, reach: number)
	for index = 1, SMOKE_PUFFS do
		local direction = random:NextUnitVector()
		local size = reach * random:NextNumber(0.7, 1.15)
		local shade = SMOKE:Lerp(SMOKE_SHADE, (index % 3) / 2)
		local start = position + direction * reach * 0.15
		local puff = Shapes.puff("Smoke", Vector3.one * size * 0.5, CFrame.new(start), shade)
		show(puff, SMOKE_SECONDS)
		TweenService:Create(
			puff,
			TweenInfo.new(0.18, Enum.EasingStyle.Back),
			{ Size = Vector3.one * size, Position = position + direction * reach * 0.55 }
		):Play()
		task.delay(0.22, function()
			TweenService
				:Create(
					puff,
					TweenInfo.new(
						SMOKE_SECONDS - 0.22,
						Enum.EasingStyle.Quad,
						Enum.EasingDirection.Out
					),
					{
						Size = Vector3.one * size * 0.3,
						Position = position
							+ direction * reach * 1.15
							+ Vector3.yAxis * reach * 0.4,
						Transparency = 1,
					}
				)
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
	Slams a word into the air, brushed like the title of an anime attack.
]]
function Module:Word(position: Vector3, text: string, color: Color3, scale: number)
	local anchor =
		Shapes.block("Word", Vector3.one * 0.1, CFrame.new(position), color, { Transparency = 1 })
	show(anchor, 1.3)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromScale(26 * scale, 9.3 * scale)
	billboard.LightInfluence = 0
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = RAGE_FONT
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Rotation = random:NextNumber(-14, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 5
	stroke.Color = Color3.fromRGB(52, 36, 48)
	stroke.Parent = label
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	gradient.Rotation = 90
	gradient.Parent = label
	label.Parent = billboard
	billboard.Parent = anchor

	-- It slams in from close up instead of growing out of nothing.
	TweenService:Create(billboard, TweenInfo.new(0.16, Enum.EasingStyle.Back), {
		Size = UDim2.fromScale(14 * scale, 5 * scale),
		StudsOffset = Vector3.new(0, 4 * scale, 0),
	}):Play()
	task.delay(0.8, function()
		TweenService:Create(label, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.35), { Transparency = 1 }):Play()
	end)
end

-- A line of text that floats at a spot. Its size is in studs.
local function addText(anchor: BasePart, text: string, color: Color3, size: UDim2): TextLabel
	local billboard = Instance.new("BillboardGui")
	billboard.Size = size
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(52, 36, 48)
	stroke.Parent = label
	label.Parent = billboard
	billboard.Parent = anchor
	return label
end

local function fade(label: TextLabel, seconds: number)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	TweenService:Create(label, TweenInfo.new(seconds), { TextTransparency = 1 }):Play()
	if stroke then
		TweenService:Create(stroke, TweenInfo.new(seconds), { Transparency = 1 }):Play()
	end
end

local function addZ(position: Vector3, color: Color3, scale: number, step: number)
	local anchor =
		Shapes.block("Z", Vector3.one * 0.1, CFrame.new(position), color, { Transparency = 1 })
	show(anchor, DOZE_SECONDS)
	local size = scale * (1.3 + step * 0.7)
	local label =
		addText(anchor, if step == 0 then "z" else "Z", color, UDim2.fromScale(size, size))
	label.Rotation = -16
	-- Each one swings the other way as it climbs, like smoke.
	local side = if step % 2 == 0 then 1 else -1
	local peak = position + Vector3.new(side * scale * 0.9, scale * (3.4 + step * 1.3), 0)
	TweenService
		:Create(anchor, TweenInfo.new(DOZE_SECONDS, Enum.EasingStyle.Sine), { Position = peak })
		:Play()
	TweenService:Create(label, TweenInfo.new(DOZE_SECONDS), { Rotation = 16 }):Play()
	task.delay(DOZE_SECONDS * 0.6, fade, label, DOZE_SECONDS * 0.4)
end

--[[
	Lets three Zs drift up from a sleeper, each bigger than the last.
]]
function Module:Doze(position: Vector3, color: Color3, scale: number)
	for step = 0, 2 do
		task.delay(step * 0.45, addZ, position, color, scale, step)
	end
end

--[[
	Shows something said out loud, over a part or at a spot in the world. A new
	line on the same part replaces the last one.
]]
function Module:Say(source: BasePart | Vector3, text: string, color: Color3, scale: number)
	local anchor: BasePart
	if typeof(source) == "Vector3" then
		local spot =
			Shapes.block("Say", Vector3.one * 0.1, CFrame.new(source), color, { Transparency = 1 })
		show(spot, SAY_SECONDS)
		anchor = spot
	else
		anchor = source
		local last = anchor:FindFirstChild("Say")
		if last then
			last:Destroy()
		end
	end
	local label = addText(anchor, text, color, UDim2.fromScale(1, 0.2))
	local billboard = label.Parent :: BillboardGui
	billboard.Name = "Say"
	billboard.MaxDistance = SAY_RANGE
	if typeof(source) ~= "Vector3" then
		billboard.StudsOffsetWorldSpace = Vector3.yAxis * (anchor.Size.Y / 2 + 8)
	end
	TweenService:Create(billboard, TweenInfo.new(0.25, Enum.EasingStyle.Back), {
		Size = UDim2.fromScale(15 * scale, 2.2 * scale),
	}):Play()
	task.delay(SAY_SECONDS - 0.4, fade, label, 0.35)
	Debris:AddItem(billboard, SAY_SECONDS)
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

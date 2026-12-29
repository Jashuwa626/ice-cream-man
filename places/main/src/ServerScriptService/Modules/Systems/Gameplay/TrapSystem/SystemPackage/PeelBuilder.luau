--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

-- Plain parts rather than a union, which Studio sometimes never draws.
const SKIN = Color3.fromRGB(255, 214, 40)
const SHADED_SKIN = Color3.fromRGB(240, 190, 30)
const FLESH = Color3.fromRGB(255, 244, 206)
const TIP = Color3.fromRGB(110, 82, 40)

const SCALE = 0.8
const FLAP_COUNT = 4
const THICKNESS = 0.26

type Joint = {
	Out: number, -- from the middle of the peel
	Up: number,
	Width: number,
}

-- One flap of skin, from under the stem to where its tip curls off the ground.
const FLAP: { Joint } = {
	{ Out = 0.3, Up = 3.5, Width = 1.1 },
	{ Out = 1.3, Up = 3.05, Width = 1.55 },
	{ Out = 2.25, Up = 1.9, Width = 1.65 },
	{ Out = 3.05, Up = 0.5, Width = 1.45 },
	{ Out = 4.1, Up = 0.3, Width = 1.1 },
	{ Out = 4.75, Up = 0.75, Width = 0.6 },
}

local Module = {}

local template: Model? = nil

local function addFlap(model: Model, turn: CFrame)
	for index = 2, #FLAP do
		local from = FLAP[index - 1]
		local to = FLAP[index]
		local start = Vector3.new(0, from.Up, -from.Out)
		local finish = Vector3.new(0, to.Up, -to.Out)
		local width = (from.Width + to.Width) / 2
		-- Overlapping ends leave no gap where the skin bends.
		local length = (finish - start).Magnitude + THICKNESS * 0.8
		local middle = turn * CFrame.lookAt((start + finish) / 2, finish)
		local color = if index % 2 == 0 then SKIN else SHADED_SKIN
		Shapes.block("Skin", Vector3.new(width, THICKNESS, length), middle, color).Parent = model
		if index >= 4 then
			-- The curled end shows its inside.
			local side = if index == #FLAP then 1 else -1
			local inside = middle * CFrame.new(0, THICKNESS * 0.7 * side, 0)
			local size = Vector3.new(width * 0.8, THICKNESS * 0.6, length * 0.96)
			Shapes.block("Flesh", size, inside, FLESH).Parent = model
		end
	end
	local last = FLAP[#FLAP]
	local tip = turn * CFrame.new(0, last.Up + 0.05, -last.Out - 0.05)
	Shapes.block("Tip", Vector3.new(0.5, 0.4, 0.4), tip, TIP).Parent = model
end

local function buildTemplate(): Model
	local model = Instance.new("Model")
	model.Name = "Banana"
	-- The model is placed by this part, so it sits on the ground.
	local base = Shapes.block("Base", Vector3.one * 0.2, CFrame.identity, FLESH, {
		Transparency = 1,
	})
	base.Parent = model
	model.PrimaryPart = base
	for flap = 1, FLAP_COUNT do
		addFlap(model, CFrame.Angles(0, math.rad(360 / FLAP_COUNT * flap + 20), 0))
	end
	Shapes.column("Neck", 1.15, 0.9, CFrame.new(0, 3.65, 0), SKIN).Parent = model
	Shapes.column("Stem", 0.7, 1, CFrame.new(0, 4.4, 0), SHADED_SKIN).Parent = model
	Shapes.column("Tip", 0.78, 0.3, CFrame.new(0, 4.95, 0), TIP).Parent = model
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	model:ScaleTo(SCALE)
	return model
end

--[[
	Builds a banana peel lying on the ground, stem up.
]]
function Module.build(ground: CFrame): Model
	local source = template or buildTemplate()
	template = source
	local model = source:Clone()
	model:PivotTo(ground)
	return model
end

return Module

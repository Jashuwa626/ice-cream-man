--!strict

const GuiService = game:GetService("GuiService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const GOLD = Color3.fromRGB(255, 208, 84)
const BEAM_HEIGHT = 60
const ARROW_HEIGHT = 11
const BOB = 1.2

local Module = {}

local model: Model? = nil
local arrow: BasePart? = nil
local foot = Vector3.zero

function Module.hide()
	if model then
		model:Destroy()
		model = nil
		arrow = nil
	end
end

--[[
	Stands a shaft of light with an arrow over a spot, for this player alone.
]]
function Module.show(position: Vector3)
	Module.hide()
	foot = position
	local newModel = Instance.new("Model")
	newModel.Name = "GuideBeacon"
	local neon: Shapes.ShapeOptions = { Material = Enum.Material.Neon, Transparency = 0.72 }
	local base = CFrame.new(position)
	Shapes.column("Beam", 3, BEAM_HEIGHT, base * CFrame.new(0, BEAM_HEIGHT / 2, 0), GOLD, neon).Parent =
		newModel
	Shapes.column("Pool", 7, 0.3, base * CFrame.new(0, 0.3, 0), GOLD, neon).Parent = newModel
	local newArrow = Shapes.cone(
		"Arrow",
		4,
		4.4,
		base * CFrame.new(0, ARROW_HEIGHT, 0) * CFrame.Angles(math.pi, 0, 0),
		GOLD,
		{ Material = Enum.Material.Neon }
	)
	newArrow.Parent = newModel
	for _, part in newModel:GetChildren() do
		(part :: BasePart).CastShadow = false
	end
	newModel.Parent = workspace
	model = newModel
	arrow = newArrow
end

--[[
	Bobs the arrow. Call it every frame.
]]
function Module.update()
	if arrow then
		local lift = if GuiService.ReducedMotionEnabled then 0 else math.sin(os.clock() * 4) * BOB
		arrow.CFrame = CFrame.new(foot + Vector3.yAxis * (ARROW_HEIGHT + lift))
			* CFrame.Angles(math.pi, 0, 0)
	end
end

return Module

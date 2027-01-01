--!strict

--[[
	Builds the sack of coins that stands in the world.
]]

const OpnCoin =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnCoin")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const GOLD = Color3.fromRGB(255, 200, 50)
-- Seen over the trees, so somebody far away knows where to go.
const RAY_HEIGHT = 34

local Module = {}

--[[
	Returns a sack of coins, about as tall as a runner, that stands on a spot.
]]
function Module.createSack(name: string, foot: Vector3): Model
	local model = Instance.new("Model")
	model.Name = name
	local base = CFrame.new(foot)
	model.WorldPivot = base
	OpnCoin.createSack("Coins", base * CFrame.Angles(0, math.pi, 0)).Parent = model
	local ray = Shapes.column(
		"Ray",
		1.1,
		RAY_HEIGHT,
		base * CFrame.new(0, RAY_HEIGHT / 2 + 4, 0),
		GOLD,
		{ Material = Enum.Material.Neon, Transparency = 0.6 }
	)
	ray.CastShadow = false
	ray.Parent = model
	return model
end

return Module

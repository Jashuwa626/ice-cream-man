--!strict

--[[
	Builds the sack of coins that stands in the world.
]]

const OpnCoin =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnCoin")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const GOLD = Color3.fromRGB(255, 200, 50)
const BURLAP = Color3.fromRGB(214, 172, 112)
const ROPE = Color3.fromRGB(150, 62, 48)
-- Seen over the trees, so somebody far away knows where to go.
const RAY_HEIGHT = 34
-- The coins on top of the sack, by where they stick out and how far they lean.
const TOP_COINS = {
	{ Spot = Vector3.new(-0.55, 4.15, 0.1), Lean = 24 },
	{ Spot = Vector3.new(0.5, 4.25, -0.25), Lean = -18 },
	{ Spot = Vector3.new(0.05, 4.5, 0.35), Lean = 6 },
}

local Module = {}

--[[
	Returns a sack of coins, about as tall as a runner, that stands on a spot.
]]
function Module.createSack(name: string, foot: Vector3): Model
	local model = Instance.new("Model")
	model.Name = name
	local base = CFrame.new(foot)
	model.WorldPivot = base
	-- Fabric turns nearly black at this size.
	local cloth = { Material = Enum.Material.Carpet }
	local function add(part: BasePart)
		part.Parent = model
	end
	add(
		Shapes.puff(
			"Belly",
			Vector3.new(4.4, 3.5, 4.1),
			base * CFrame.new(0, 1.6, 0),
			BURLAP,
			cloth
		)
	)
	add(Shapes.puff("Chest", Vector3.new(3, 2.8, 2.8), base * CFrame.new(0, 2.5, 0), BURLAP, cloth))
	add(Shapes.column("Rope", 1.75, 0.4, base * CFrame.new(0, 3.6, 0), ROPE, cloth))
	add(Shapes.puff("Lip", Vector3.new(2.7, 0.9, 2.5), base * CFrame.new(0, 4, 0), BURLAP, cloth))
	-- On both sides, so it reads as coins from wherever somebody comes.
	for _, side in { -1, 1 } do
		local face = base
			* CFrame.new(0, 1.75, side * 1.98)
			* CFrame.Angles(0, math.rad(90), math.rad(side * 4))
		add(OpnCoin.createCoin("Badge", 1.7, face))
	end
	for _, coin in TOP_COINS do
		local stand = base
			* CFrame.new(coin.Spot)
			* CFrame.Angles(0, math.rad(90), 0)
			* CFrame.Angles(math.rad(coin.Lean), 0, 0)
		add(OpnCoin.createCoin("TopCoin", 1.5, stand))
	end
	local ray = Shapes.column(
		"Ray",
		1.1,
		RAY_HEIGHT,
		base * CFrame.new(0, RAY_HEIGHT / 2 + 4, 0),
		GOLD,
		{ Material = Enum.Material.Neon, Transparency = 0.6 }
	)
	ray.CastShadow = false
	add(ray)
	return model
end

return Module

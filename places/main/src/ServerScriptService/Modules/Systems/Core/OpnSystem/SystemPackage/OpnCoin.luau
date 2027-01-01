--!strict

--[[
	The OPN Coin: its pictures, and the coin that lies or floats in a world. Every game
	draws it through here, so it looks the same everywhere. tools/opn/coin has the
	scripts that cut the pictures out of the artwork.
]]

const EDGE = Color3.fromRGB(240, 160, 24)
const DEPTH = 0.14 -- of its diameter
-- Brighter than the picture, or its dark golds look muddy in the shade.
const BRIGHTNESS = 1.35

local Module = {}

Module.FrontImage = "rbxassetid://108347383431631"
Module.BackImage = "rbxassetid://124891492199020"

local function addFace(coin: Part, face: Enum.NormalId, image: string)
	local decal = Instance.new("Decal")
	decal.Name = face.Name
	decal.Face = face
	decal.Texture = image
	decal.Color3 = Color3.new(BRIGHTNESS, BRIGHTNESS, BRIGHTNESS)
	decal.Parent = coin
end

--[[
	Returns a coin that nothing bumps into. Like every cylinder it lies along its X axis:
	the front looks to its right, the back to its left, and Y is up in both pictures.
]]
function Module.createCoin(name: string, diameter: number, cframe: CFrame): Part
	local coin = Instance.new("Part")
	coin.Name = name
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(diameter * DEPTH, diameter, diameter)
	coin.CFrame = cframe
	coin.Color = EDGE
	coin.Material = Enum.Material.SmoothPlastic
	coin.TopSurface = Enum.SurfaceType.Smooth
	coin.BottomSurface = Enum.SurfaceType.Smooth
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanQuery = false
	coin.CanTouch = false
	coin.CastShadow = false
	addFace(coin, Enum.NormalId.Right, Module.FrontImage)
	addFace(coin, Enum.NormalId.Left, Module.BackImage)
	return coin
end

return Module

--!strict

--[[
	The OPN Coin and the sack of them: their pictures, and the ones that stand or float in
	a world. Every game draws them through here, so they look the same everywhere.
	tools/opn/coin has the scripts that made them from the artwork.
]]

const EDGE = Color3.fromRGB(240, 160, 24)
const SACK_HEIGHT = 5.5
const DEPTH = 0.14 -- of its diameter
-- Brighter than the picture, or its dark golds look muddy in the shade.
const BRIGHTNESS = 1.35

local Module = {}

Module.FrontImage = "rbxassetid://108347383431631"
Module.BackImage = "rbxassetid://124891492199020"
Module.SackImage = "rbxassetid://108269213242975"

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

--[[
	Returns a sack of coins that nothing bumps into. Its pivot is the spot it stands on,
	and its front looks the way the frame does.
]]
function Module.createSack(name: string, foot: CFrame, height: number?): MeshPart
	local sack = (script :: any).CoinSack:Clone() :: MeshPart
	sack.Name = name
	sack.Size *= (height or SACK_HEIGHT) / sack.Size.Y
	sack.PivotOffset = CFrame.new(0, -sack.Size.Y / 2, 0)
	sack:PivotTo(foot)
	return sack
end

return Module

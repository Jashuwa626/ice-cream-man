--!strict

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)

--[[
	Whether something planted beside the road would stand in a hut, given how
	much room it needs around it.
]]
local function isOverHut(across: number, distance: number, clearance: number): boolean
	for _, cubby in HillLayout.getCubbies() do
		local depth = HillLayout.getHavenDepth(cubby)
		local isBeside = math.abs(across) < HillLayout.getRampWidth() / 2 + depth + clearance
		local isLevel = math.abs(cubby.Distance - distance)
			< HillLayout.CubbyHalfLength + clearance + 2
		if cubby.Side == math.sign(across) and isBeside and isLevel then
			return true
		end
	end
	return false
end

return isOverHut

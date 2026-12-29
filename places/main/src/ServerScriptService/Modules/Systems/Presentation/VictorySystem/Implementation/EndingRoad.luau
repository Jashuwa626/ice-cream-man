--!strict

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)

local Module = {}

function Module.findGround(position: Vector3): number
	local hill = workspace:FindFirstChild("Hill")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = if hill then { hill } else {}
	params.RespectCanCollide = true
	local hit = workspace:Raycast(position + Vector3.yAxis * 12, -Vector3.yAxis * 40, params)
	return if hit then hit.Position.Y else position.Y
end

--[[
	Returns the road at a distance down from the castle gate.
]]
function Module.get(across: number, down: number): Vector3
	return HillLayout.toWorld(across, 0, HillLayout.RampLength - down)
end

return Module

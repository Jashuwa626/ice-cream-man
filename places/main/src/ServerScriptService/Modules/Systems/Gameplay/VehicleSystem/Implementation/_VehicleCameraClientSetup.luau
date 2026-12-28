--!strict

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const VehicleClientService = require("../SystemPackage/VehicleClientService")

const EDGE_MARGIN = 2

local Module = {}

-- Trees and havens stand right past the road's edge, and a camera out there
-- would look at the back of them instead of the truck.
local function keepOverRoad(position: Vector3): Vector3
	local halfWidth = HillLayout.getRampWidth() / 2
	if position.Z > 0 then
		halfWidth = HillLayout.BaseHalfWidth
	elseif HillLayout.hasCrossed(position) then
		halfWidth = HillLayout.SummitWidth / 2
	end
	local limit = halfWidth - EDGE_MARGIN
	local across = math.clamp(position.X, -limit, limit)
	-- What the camera loses in distance it gains in height, so the whole truck
	-- stays in view.
	local lost = math.abs(position.X - across)
	return Vector3.new(across, position.Y + lost * 0.6, position.Z)
end

function Module:Init()
	VehicleClientService:SetCameraLimit(keepOverRoad)
end

return Module

--!strict

const SkillCatalog = require("../SystemPackage/SkillCatalog")
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)

type VehicleStats = VehicleCatalog.VehicleStats

local Module = {}

--[[
	Returns a truck's stats with its driver's skills on top. The original stays
	as it is, since every truck of that kind shares it.
]]
function Module.tune(stats: VehicleStats, getPoints: (id: string) -> number): VehicleStats
	local function getShare(id: string): number
		return SkillCatalog.getAmount(id, getPoints(id)) / 100
	end
	local tuned = table.clone(stats)
	local control = 1 + getShare("VehicleControl")
	tuned.ControlShare = (stats.ControlShare or 1) * control
	tuned.DriftGrip *= control
	local lightness = 1 + getShare("WeightReduction")
	tuned.Acceleration *= lightness
	tuned.Braking *= lightness
	local turning = 1 + getShare("Turning")
	tuned.TurnRadius /= turning
	tuned.TurnRate *= turning
	tuned.HighSpeedTurnRate *= turning
	tuned.Grip *= 1 + getShare("Traction")
	tuned.UnsettledShare = (stats.UnsettledShare or 1) * (1 - getShare("Suspension"))
	return tuned
end

return Module

--!strict

const VehicleCatalog = require("./VehicleCatalog")

export type Rating = { Name: string, Share: number }

-- The slowest of all still gets a bit of a bar.
const LEAST_SHARE = 0.25

type Measure = { Name: string, Get: (stats: VehicleCatalog.VehicleStats) -> number }

const MEASURES: { Measure } = {
	{
		Name = "Acceleration",
		Get = function(stats)
			return stats.Acceleration
		end,
	},
	{
		Name = "Top speed",
		Get = function(stats)
			return stats.DownhillSpeed
		end,
	},
	{
		Name = "Turning",
		Get = function(stats)
			return stats.HighSpeedTurnRate
		end,
	},
	{
		Name = "Handling",
		Get = function(stats)
			return stats.Grip * (stats.ControlShare or 1)
		end,
	},
}

local Module = {}

--[[
	Returns how a vehicle compares to all the others, where a share of 1 is the
	best there is. The order is always the same.
]]
function Module.rate(vehicle: VehicleCatalog.Vehicle): { Rating }
	local ratings: { Rating } = {}
	for _, measure in MEASURES do
		local least, most = math.huge, -math.huge
		for _, other in VehicleCatalog.Vehicles do
			local value = measure.Get(other.Stats)
			least = math.min(least, value)
			most = math.max(most, value)
		end
		local place = (measure.Get(vehicle.Stats) - least) / (most - least)
		table.insert(ratings, {
			Name = measure.Name,
			Share = LEAST_SHARE + place * (1 - LEAST_SHARE),
		})
	end
	return ratings
end

return Module

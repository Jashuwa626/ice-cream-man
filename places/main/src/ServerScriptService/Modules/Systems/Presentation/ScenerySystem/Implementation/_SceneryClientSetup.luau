--!strict

const BeachScenery = require("./BeachScenery")
const CityScenery = require("./CityScenery")
const ForestScenery = require("./ForestScenery")
const HubScenery = require("./HubScenery")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const SummitScenery = require("./SummitScenery")
const Sweets = require("./Sweets")
const TownScenery = require("./TownScenery")
const VolcanoScenery = require("./VolcanoScenery")

const BUILDERS: { [string]: ((group: SceneryClientService.Group) -> ())? } = {
	StorybookForest = ForestScenery.buildAsync,
	SunnyPier = BeachScenery.buildAsync,
	SanFrancisco = CityScenery.buildAsync,
	MountKaboom = VolcanoScenery.buildAsync,
	StarfallSteps = TownScenery.buildAsync,
	SundaeSummit = SummitScenery.buildAsync,
}

local Module = {}

local mapGroup: SceneryClientService.Group? = nil
local mapHill: Instance? = nil
local dressed: { [BasePart]: boolean? } = {}

-- A new hill and its hedges can be announced in either order, so both paths
-- lead here.
local function dress(hedge: BasePart)
	if mapGroup and mapHill and not dressed[hedge] and hedge:IsDescendantOf(mapHill) then
		dressed[hedge] = true
		SceneryClientService:DressHedge(mapGroup, hedge, ForestScenery.HedgeColors)
	end
end

local function onHillAdded(hill: Instance)
	local group = SceneryClientService:OpenGroup("Map")
	mapGroup = group
	mapHill = hill
	table.clear(dressed)
	for _, child in hill:GetChildren() do
		if child:IsA("BasePart") and child:HasTag("Hedge") then
			dress(child)
		end
	end
	local mapId = hill:GetAttribute("MapId")
	local build = if typeof(mapId) == "string" then BUILDERS[mapId] else nil
	if build then
		task.spawn(build, group)
		task.spawn(Sweets.buildAsync, group, mapId :: string)
	end
end

function Module:Start()
	task.spawn(function()
		HubScenery.buildAsync(SceneryClientService:OpenGroup("Hub"))
	end)
	workspace.ChildAdded:Connect(function(child)
		if child.Name == "Hill" then
			onHillAdded(child)
		end
	end)
	local hill = workspace:FindFirstChild("Hill")
	if hill then
		onHillAdded(hill)
	end
	SceneryClientService:ForEachTagged("Hedge", dress)
end

return Module

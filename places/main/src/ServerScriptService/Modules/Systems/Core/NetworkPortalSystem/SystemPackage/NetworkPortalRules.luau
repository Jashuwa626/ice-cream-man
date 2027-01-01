--!strict

--[[
	The way back to OPN Hub, where every game of the network has its portal. The
	hub's own list of games is in its repo, opn-hub.
]]

const STAGING_HUB_PLACE_ID = 81577799480736
const PRODUCTION_HUB_PLACE_ID = 73666847236551

local Module = {}

-- On a player: true while they leave for the hub.
Module.LeavingAttribute = "IsLeavingForHub"
-- On a player: how many trips have failed, so each one can be told.
Module.FailuresAttribute = "FailedHubTrips"
-- On a player: true while what they carry has to be saved before they can go.
Module.SavingAttribute = "IsSavingForHub"
-- On a player: whether the last trip failed because that didn't work.
Module.NotSavedAttribute = "WasNotSavedForHub"
-- On a player: true while they are asked to leave a server that is out of date.
Module.UpdateAttribute = "HasUpdateNotice"
-- On a player: the server time at which they leave without having said yes. Missing once
-- that was tried, so a trip that fails is not tried over and over.
Module.UpdateLeavesAtAttribute = "UpdateLeavesAt"
-- In ReplicatedStorage: what a player fires to say yes to that.
Module.AcceptUpdateRemote = "AcceptUpdate"

--[[
	The live game leads to the live hub, and any other copy to the staging one.
]]
function Module.getHubPlaceId(universeId: number, productionUniverseId: number): number
	return if universeId == productionUniverseId
		then PRODUCTION_HUB_PLACE_ID
		else STAGING_HUB_PLACE_ID
end

return Module

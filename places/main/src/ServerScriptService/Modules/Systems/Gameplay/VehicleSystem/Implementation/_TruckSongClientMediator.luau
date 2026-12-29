--!strict

const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const VehicleClientService = require("../SystemPackage/VehicleClientService")

local Module = {}

-- Songs picked at the wheel stay picked for the next game.
function Module:Init()
	VehicleClientService:OnSongPicked(function(id)
		SettingsClientService:Change({ TruckSong = id })
	end)
end

return Module

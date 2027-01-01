--!strict

const HubLayout =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubLayout")
const NetworkPortalServerService = require("../SystemPackage/NetworkPortalServerService")
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

-- The production universe in places.json.
const PRODUCTION_UNIVERSE_ID = 10796109898
-- Behind the spawn, turned to it, so nobody runs into it on the way to the ring.
const PORTAL_FRAME = CFrame.new(HubLayout.Center + Vector3.new(0, 0, 76))

local Module = {}

function Module:Init()
	-- The hub reads this game's save for the balance and the pets.
	NetworkPortalServerService:SetBeforeTrip(function(player)
		return WalletServerService:SaveAsync(player)
	end)
end

function Module:Start()
	NetworkPortalServerService:Place(PORTAL_FRAME, PRODUCTION_UNIVERSE_ID)
end

return Module

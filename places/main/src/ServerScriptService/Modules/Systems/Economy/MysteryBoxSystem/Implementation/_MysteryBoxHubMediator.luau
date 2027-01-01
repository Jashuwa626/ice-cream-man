--!strict

const BoxRules = require("../SystemPackage/BoxRules")
const HubBuilder =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubBuilder")
const HubLayout =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubLayout")
const HubServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubServerService"
)
const MysteryBoxModel = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/MysteryBoxModel"
)
const MysteryBoxServerService = require("../SystemPackage/MysteryBoxServerService")
const ShopServerService = require("../../WalletSystem/SystemPackage/ShopServerService")
const WalletServerService = require("../../WalletSystem/SystemPackage/WalletServerService")

const STAND_COLOR = Color3.fromRGB(150, 112, 246)
const SCALE = 1.5
const FLOAT_HEIGHT = 2.6

local Module = {}

-- Opens a box right here, and buys one first for whoever has none.
local function onMainAsync(player: Player)
	if MysteryBoxServerService:IsOpening(player) then
		return
	end
	local hasBox = (player:GetAttribute("Boxes") or 0) > 0
	if hasBox or MysteryBoxServerService:BuyAsync(player) then
		MysteryBoxServerService:Open(player)
	end
end

local function onRobux(player: Player)
	-- Some countries do not allow paid random items.
	if player:GetAttribute("CanBuyBoxes") == true then
		ShopServerService:BuyProduct(player, BoxRules.ProductId)
	else
		WalletServerService:Tell(player, "Win a game to get a box!")
	end
end

function Module:Start()
	local folder = HubServerService:GetFolder()
	local position = HubLayout.BoxStand
	local stand = HubBuilder.addStand(folder, position, 8, STAND_COLOR)
	HubBuilder.addShop(stand, {
		Id = "MysteryBox",
		Kind = "Box",
		Name = "Mystery box",
		Coins = BoxRules.Price,
		Robux = BoxRules.Robux,
		Reach = 11,
		OnMain = onMainAsync,
		OnRobux = onRobux,
	})
	HubBuilder.addLabel(stand, "Mystery box", "What's inside?", 9.5, true)
	local box = MysteryBoxModel.build(SCALE)
	MysteryBoxModel.place(box, CFrame.identity, 0)
	box.Model:PivotTo(
		CFrame.lookAlong(position + Vector3.yAxis * FLOAT_HEIGHT, HubLayout.Center - position)
	)
	-- Clients make it float and turn.
	box.Model:AddTag("HubBox")
	box.Model.Parent = folder
end

return Module

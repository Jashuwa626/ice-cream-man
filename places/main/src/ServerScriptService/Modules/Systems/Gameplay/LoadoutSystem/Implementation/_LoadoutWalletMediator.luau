--!strict

const Players = game:GetService("Players")

const StartingLoadout = require("./StartingLoadout")
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

const CHECK_SECONDS = 0.1
-- A suit lasts one game, so it is not here.
const SLOTS = { "PetId", "GadgetId", "WeaponId", "VehicleId" }

local Module = {}

local function restore(player: Player)
	local function isOwned(id: string): boolean
		return WalletServerService:Owns(player, id)
	end
	local pet =
		StartingLoadout.pick("Pet", WalletServerService:GetSavedSlot(player, "PetId"), isOwned)
	local gadget = StartingLoadout.pick(
		"Gadget",
		WalletServerService:GetSavedSlot(player, "GadgetId"),
		isOwned
	)
	local weapon = StartingLoadout.pick(
		"Weapon",
		WalletServerService:GetSavedSlot(player, "WeaponId"),
		isOwned
	)
	local vehicle = VehicleCatalog.find(WalletServerService:GetSavedSlot(player, "VehicleId"))
	local start: { [string]: string? } = {
		PetId = if pet then pet.Id else nil,
		GadgetId = if gadget then gadget.Id else nil,
		WeaponId = if weapon then weapon.Id else nil,
		VehicleId = if vehicle and isOwned(vehicle.Id) then vehicle.Id else nil,
	}
	for slot, id in start do
		-- Somebody who was gone for a moment has theirs on again already.
		if player:GetAttribute(slot) == nil then
			player:SetAttribute(slot, id)
		end
	end
end

local function onPlayerAddedAsync(player: Player)
	while player.Parent and not WalletServerService:IsLoaded(player) do
		task.wait(CHECK_SECONDS)
	end
	if not player.Parent then
		return
	end
	restore(player)
	for _, slot in SLOTS do
		player:GetAttributeChangedSignal(slot):Connect(function()
			local id = player:GetAttribute(slot)
			WalletServerService:SetSavedSlot(
				player,
				slot,
				if typeof(id) == "string" then id else ""
			)
		end)
	end
end

function Module:Start()
	Players.PlayerAdded:Connect(onPlayerAddedAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAddedAsync, player)
	end
end

return Module

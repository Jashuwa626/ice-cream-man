--!strict

const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const WeaponCatalog = require("../SystemPackage/WeaponCatalog")

type Runner = RunnerServerService.Runner

-- Some runners without a player bring one too, so everybody gets to see them.
const BOT_CHANCE = 0.3

local Module = {}

local function equip(runner: Runner)
	local player = runner.Player
	if not player then
		if math.random() < BOT_CHANCE then
			local weapon = WeaponCatalog.Weapons[math.random(#WeaponCatalog.Weapons)]
			RunnerServerService:SetWeapon(runner, weapon.Id)
		end
		return
	end
	local function refresh()
		if runner.IsAlive then
			local weapon = WeaponCatalog.find(player:GetAttribute("WeaponId"))
			RunnerServerService:SetWeapon(runner, if weapon then weapon.Id else nil)
		end
	end
	refresh()
	local connection = player:GetAttributeChangedSignal("WeaponId"):Connect(refresh)
	runner.Character.Destroying:Once(function()
		connection:Disconnect()
	end)
end

function Module:Init()
	RunnerServerService:OnAdded(equip)
end

return Module

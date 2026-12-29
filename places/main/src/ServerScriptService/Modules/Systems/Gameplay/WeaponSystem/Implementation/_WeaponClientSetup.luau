--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const ImpactClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/ImpactClientService"
)
const ShotLooks = require("../SystemPackage/ShotLooks")
const WeaponClientService = require("../SystemPackage/WeaponClientService")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type Hit = { Reach: number, Sound: string, Word: string?, Rocks: number?, IsBlast: boolean? }

const HITS: { [string]: Hit? } = {
	FireSlash = { Reach = 5, Sound = "SlashHit" },
	IceSlash = { Reach = 5, Sound = "SlashHit" },
	TwinSlash = { Reach = 11, Sound = "SlashHeavyHit", Word = "SLASH!", Rocks = 9, IsBlast = true },
	ChainBlade = { Reach = 5, Sound = "SlashHit" },
	SoulBlade = { Reach = 6, Sound = "SlashHit" },
	SoulSkull = {
		Reach = 13,
		Sound = "SlashHeavyHit",
		Word = "REAPED!",
		Rocks = 11,
		IsBlast = true,
	},
	ThunderArrow = { Reach = 8, Sound = "ArrowBoom", Rocks = 6, IsBlast = true },
}

local Module = {}

local function onEffect(name: string, position: Vector3)
	local look = string.match(name, "^(%a+)Hit$")
	local hit = if look then HITS[look] else nil
	if not look or not hit then
		return
	end
	playSound(hit.Sound, position)
	ShotLooks.cut(position, look, hit.Reach)
	if hit.IsBlast then
		BurstClientService:Explode(position, ShotLooks.getColors(look), hit.Reach * 0.6)
	else
		BurstClientService:Pop(position, ShotLooks.getColors(look), 5, hit.Reach)
	end
	if hit.Rocks then
		ImpactClientService:Chip(position, hit.Rocks)
	end
	if hit.Word then
		local color = ShotLooks.getColors(look)[1]
		BurstClientService:Word(position + Vector3.yAxis * 5, hit.Word, color, 1.5)
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.Effect.OnClientEvent:Connect(onEffect)
	WeaponClientService:OnUltimate(function(character, weapon)
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local above = root.Position + Vector3.yAxis * 7
			local words = string.upper(weapon.UltimateName) .. "!"
			BurstClientService:Word(above, words, weapon.RightColor, 1.6)
		end
		if character == Players.LocalPlayer.Character then
			WeaponClientService:Punch()
		end
	end)
end

return Module

--!strict

const Debris = game:GetService("Debris")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const TweenService = game:GetService("TweenService")

const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const ImpactClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/ImpactClientService"
)
const ShakeClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/ShakeClientService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const ShotLooks = require("../SystemPackage/ShotLooks")
const WeaponCatalog = require("../SystemPackage/WeaponCatalog")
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
	ThunderStrike = { Reach = 15, Sound = "ArrowBoom", Word = "KRAKOOM!", IsBlast = true },
	SundaeScoop = { Reach = 6, Sound = "Squish" },
	GiantScoop = { Reach = 17, Sound = "Squish", Word = "SPLAT!", IsBlast = true },
}

const FLAVORS = {
	Color3.fromRGB(244, 128, 162),
	Color3.fromRGB(255, 236, 196),
	Color3.fromRGB(140, 224, 190),
}
const LOB_COUNT = 6
const LOB_GAP = 0.09
const LOB_HEIGHT = 70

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

-- Energy pulls in toward whoever is about to let it all out.
local function gather(root: BasePart, color: Color3)
	playSound("UltimateWindup", root)
	local ring = Shapes.column(
		"Gather",
		26,
		0.3,
		CFrame.new(root.Position - Vector3.yAxis * 2.6),
		color,
		{ Material = Enum.Material.Neon, Transparency = 0.9 }
	)
	ring.CastShadow = false
	ring.Parent = workspace
	Debris:AddItem(ring, 0.4)
	TweenService
		:Create(ring, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.new(0.3, 3, 3),
			Transparency = 0.2,
		})
		:Play()
end

local function showUltimate(character: Model, name: string, color: Color3)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		gather(root, color)
		local above = root.Position + Vector3.yAxis * 7
		BurstClientService:Word(above, string.upper(name) .. "!", color, 1.6)
	end
	if character == Players.LocalPlayer.Character then
		WeaponClientService:Punch()
		ShakeClientService:Shake(0.35)
	end
end

-- The launcher fires scoops into the sky before they rain down.
local function lobScoops(root: BasePart, direction: Vector3)
	for index = 1, LOB_COUNT do
		task.delay(0.2 + index * LOB_GAP, function()
			if not root:IsDescendantOf(workspace) then
				return
			end
			local start = root.Position + Vector3.yAxis * 3 + direction * 2
			local flavor = FLAVORS[index % #FLAVORS + 1]
			playSound("Launch", root)
			BurstClientService:Pop(start, { flavor }, 4, 5)
			local scoop = Shapes.puff("Lob", Vector3.one * 2.4, CFrame.new(start), flavor)
			scoop.Parent = workspace
			Debris:AddItem(scoop, 0.6)
			local top = start + direction * 18 + Vector3.yAxis * LOB_HEIGHT
			TweenService
				:Create(scoop, TweenInfo.new(0.55, Enum.EasingStyle.Linear), { Position = top })
				:Play()
		end)
	end
end

-- Only weapons that show their own clips are drawn by WeaponClientService.
local function onMotion(character: Model?, name: string, _index: number, direction: Vector3)
	if not character or name ~= "Ultimate" or character:GetAttribute("HeldWeapon") then
		return
	end
	showUltimate(character, WeaponCatalog.Launcher.UltimateName, WeaponCatalog.Launcher.Color)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		lobScoops(root, direction)
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.Effect.OnClientEvent:Connect(onEffect)
	WeaponClientService:OnUltimate(function(character, weapon)
		showUltimate(character, weapon.UltimateName, weapon.RightColor)
	end)
	ReplicatedStorage.Remotes.WeaponMotion.OnClientEvent:Connect(onMotion)
end

return Module

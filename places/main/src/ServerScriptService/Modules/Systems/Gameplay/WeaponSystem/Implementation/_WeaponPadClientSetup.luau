--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")

const WeaponCatalog = require("../SystemPackage/WeaponCatalog")
const WeaponModelBuilder = require("../SystemPackage/WeaponModelBuilder")

const DISPLAY_NAME = "LauncherDisplay"
const OWN_NAME = "OwnWeapon"
const SCALE = 0.95

local Module = {}

local player = Players.LocalPlayer
local watched: { [Model]: boolean? } = setmetatable({}, { __mode = "k" }) :: any

-- Everybody sees what they are about to pick up themself.
local function dressDisplay(display: Instance)
	if not display:IsA("Model") or display.Name ~= DISPLAY_NAME then
		return
	end
	local own = display:FindFirstChild(OWN_NAME)
	if own then
		own:Destroy()
	end
	local weapon = WeaponCatalog.find(player:GetAttribute("WeaponId"))
	for _, part in display:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if weapon then 1 else 0
		end
	end
	if not watched[display] then
		watched[display] = true
		-- The parts of a model can arrive after it does.
		display.DescendantAdded:Connect(function(part)
			local isOwn = part:FindFirstAncestor(OWN_NAME) ~= nil
			if part:IsA("BasePart") and not isOwn and player:GetAttribute("WeaponId") then
				part.LocalTransparencyModifier = 1
			end
		end)
	end
	if weapon then
		local model = WeaponModelBuilder.buildDisplay(weapon.Id)
		model.Name = OWN_NAME
		model:ScaleTo(SCALE)
		model:PivotTo(display:GetPivot())
		model.Parent = display
	end
end

local function dressLabel(orb: Instance)
	local label = orb:FindFirstChildWhichIsA("TextLabel", true)
	local weapon = WeaponCatalog.find(player:GetAttribute("WeaponId"))
	if label then
		label.Text = if weapon then weapon.Name else "Rocket Launcher"
	end
end

local function refresh()
	for _, display in CollectionService:GetTagged("PickupDisplay") do
		dressDisplay(display)
	end
	for _, orb in CollectionService:GetTagged("WeaponPickup") do
		dressLabel(orb)
	end
end

function Module:Init()
	CollectionService:GetInstanceAddedSignal("PickupDisplay"):Connect(function(display)
		task.defer(dressDisplay, display)
	end)
	CollectionService:GetInstanceAddedSignal("WeaponPickup"):Connect(function(orb)
		task.defer(dressLabel, orb)
	end)
	player:GetAttributeChangedSignal("WeaponId"):Connect(refresh)
	refresh()
end

return Module

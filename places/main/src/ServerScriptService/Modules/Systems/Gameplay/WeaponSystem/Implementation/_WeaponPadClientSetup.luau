--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")

const WeaponCatalog = require("../SystemPackage/WeaponCatalog")
const WeaponModelBuilder = require("../SystemPackage/WeaponModelBuilder")

const DISPLAY_NAME = "LauncherDisplay"
const OWN_NAME = "OwnWeapon"
const SCALE = 0.95
const ROCKET_COLOR = Color3.fromRGB(255, 120, 100)

local Module = {}

local player = Players.LocalPlayer
local watched: { [Model]: boolean? } = setmetatable({}, { __mode = "k" }) :: any

-- Whoever holds a weapon sees no more of the stands.
local function hasTaken(): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("HasLauncher") == true
end

-- Until its first part is there, a model stands at the middle of the world. The
-- weapon must not count, since it is where it was put before.
local function getSpot(display: Model): CFrame
	for _, part in display:GetDescendants() do
		if part:IsA("BasePart") and not part:FindFirstAncestor(OWN_NAME) then
			return display:GetPivot()
		end
	end
	return CFrame.identity
end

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
			part.LocalTransparencyModifier = if weapon or hasTaken() then 1 else 0
		end
	end
	if not watched[display] then
		watched[display] = true
		-- The parts of a model can arrive after it does.
		display.DescendantAdded:Connect(function(part)
			if not part:IsA("BasePart") or part:FindFirstAncestor(OWN_NAME) then
				return
			end
			if hasTaken() then
				part.LocalTransparencyModifier = 1
			end
			local current = display:FindFirstChild(OWN_NAME)
			if current and current:IsA("Model") then
				part.LocalTransparencyModifier = 1
				current:PivotTo(getSpot(display))
			end
		end)
	end
	if weapon and not hasTaken() then
		local model = WeaponModelBuilder.buildDisplay(weapon.Id)
		model.Name = OWN_NAME
		model:ScaleTo(SCALE)
		model:PivotTo(getSpot(display))
		model.Parent = display
	end
end

-- The orb around it glows and is named for the same weapon.
local function dressOrb(orb: Instance)
	local weapon = WeaponCatalog.find(player:GetAttribute("WeaponId"))
	local label = orb:FindFirstChildWhichIsA("TextLabel", true)
	if label then
		label.Text = if weapon then weapon.Name else "Rocket Launcher"
		label.Visible = not hasTaken()
	end
	local color = if weapon then weapon.RightColor else ROCKET_COLOR
	local light = orb:FindFirstChildWhichIsA("PointLight")
	if light then
		light.Color = color
		light.Brightness = if hasTaken() then 0 else 1
	end
	if orb:IsA("BasePart") then
		orb.Color = color
		orb.LocalTransparencyModifier = if hasTaken() then 1 else 0
	end
end

local function refresh()
	for _, display in CollectionService:GetTagged("PickupDisplay") do
		dressDisplay(display)
	end
	for _, orb in CollectionService:GetTagged("WeaponPickup") do
		dressOrb(orb)
	end
end

function Module:Init()
	CollectionService:GetInstanceAddedSignal("PickupDisplay"):Connect(function(display)
		task.defer(dressDisplay, display)
	end)
	CollectionService:GetInstanceAddedSignal("WeaponPickup"):Connect(function(orb)
		task.defer(dressOrb, orb)
	end)
	player:GetAttributeChangedSignal("WeaponId"):Connect(refresh)
	local function watchCharacter(character: Model)
		character:GetAttributeChangedSignal("HasLauncher"):Connect(refresh)
		refresh()
	end
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
	refresh()
end

return Module

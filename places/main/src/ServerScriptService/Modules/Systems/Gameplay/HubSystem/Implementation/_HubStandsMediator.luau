--!strict

const Players = game:GetService("Players")

const HubBuilder = require("../SystemPackage/HubBuilder")
const HubLayout = require("../SystemPackage/HubLayout")
const HubServerService = require("../SystemPackage/HubServerService")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const ShopServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/ShopServerService"
)
const SuitBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/SuitBuilder"
)
const ToyBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/ToyBuilder"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const VehicleModelBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleModelBuilder"
)
const WalletTypes = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletTypes"
)
const WeaponModelBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponModelBuilder"
)

const TRUCK_SCALE = 0.75
const GADGET_SCALE = 1.7
const WEAPON_SCALE = 0.95
const GOLD = Color3.fromRGB(178, 140, 74)
const SHOWCASE_SHIRT = Color3.fromRGB(84, 112, 128)
const SHOWCASE_PANTS = Color3.fromRGB(54, 58, 70)
const STAND_TOP = 1.8

type StandItem = {
	Id: string,
	Kind: string,
	Name: string,
	Price: WalletTypes.Price?,
	Reach: number,
}

local Module = {}

-- The prompts carry their final words on the client, which knows what its
-- player owns.
local function addShop(stand: BasePart, item: StandItem)
	local price = item.Price
	stand:SetAttribute("ItemId", item.Id)
	stand:SetAttribute("Kind", item.Kind)
	local prompt = HubBuilder.addPrompt(stand, item.Name, "Pick", item.Reach, function(player)
		ShopServerService:BuyWithCoins(player, item.Id)
	end)
	prompt.Name = "MainPrompt"
	-- The shop panel at the bottom of the screen draws these.
	prompt.Style = Enum.ProximityPromptStyle.Custom
	if price then
		stand:SetAttribute("Coins", price.Coins)
		stand:SetAttribute("Robux", price.Robux)
		local paid = HubBuilder.addPrompt(
			stand,
			item.Name,
			`Buy for {utf8.char(0xE002)}{price.Robux}`,
			item.Reach,
			function(player)
				ShopServerService:BuyWithRobux(player, item.Id)
			end
		)
		paid.Name = "RobuxPrompt"
		paid.KeyboardKeyCode = Enum.KeyCode.R
		paid.GamepadKeyCode = Enum.KeyCode.ButtonY
		paid.Style = Enum.ProximityPromptStyle.Custom
	end
	stand:AddTag("ShopStand")
end

local function addTruckStand(vehicle: VehicleCatalog.Vehicle, position: Vector3, folder: Folder)
	local stand = HubBuilder.addStand(folder, position, 17, vehicle.TrimColor)
	local toRing = (HubLayout.Center - position) * Vector3.new(1, 0, 1)
	local model = VehicleModelBuilder.build(vehicle, CFrame.identity)
	model.Name = "TruckDisplay"
	model:AddTag("TruckDisplay")
	model:ScaleTo(TRUCK_SCALE)
	local lift = vehicle.Size.Y / 2 * TRUCK_SCALE + 3.4
	model:PivotTo(CFrame.lookAlong(position + Vector3.yAxis * lift, toRing))
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Seat") then
			descendant.Disabled = true
		end
	end
	model.Parent = folder
	addShop(stand, {
		Id = vehicle.Id,
		Kind = "Truck",
		Name = vehicle.Name,
		Price = vehicle.Price,
		Reach = 14,
	})
	HubBuilder.addLabel(stand, vehicle.Name, vehicle.Tagline, 13, vehicle.Price ~= nil)
end

local function addItemStand(item: LoadoutCatalog.Item, position: Vector3, folder: Folder)
	local stand = HubBuilder.addStand(folder, position, 7, if item.Price then GOLD else item.Color)
	-- Clients put the living pet on top of any stand with this tag.
	if item.Kind == "Pet" or item.Kind == "Gadget" then
		stand:AddTag(if item.Kind == "Pet" then "PetStand" else "GadgetStand")
	end
	addShop(stand, {
		Id = item.Id,
		Kind = item.Kind,
		Name = item.Name,
		Price = item.Price,
		Reach = 10,
	})
	HubBuilder.addLabel(stand, item.Name, item.Perk, 8.5, item.Price ~= nil)
	if item.Kind == "Suit" then
		local suit = SuitBuilder.buildDisplay()
		local toWalk = Vector3.new(-1, 0, 0.35)
		suit:PivotTo(CFrame.lookAlong(position + Vector3.yAxis * (STAND_TOP + 3.4), toWalk))
		suit.Parent = folder
	end
	if item.Kind == "Weapon" then
		local weapon = WeaponModelBuilder.buildDisplay(item.Id)
		weapon:ScaleTo(WEAPON_SCALE)
		weapon:PivotTo(
			CFrame.lookAlong(position + Vector3.yAxis * (STAND_TOP + 3.4), Vector3.zAxis)
		)
		weapon.Parent = folder
	end
	if item.Kind == "Gadget" then
		local toy = ToyBuilder.buildDisplay(item.Id)
		if toy then
			toy:ScaleTo(GADGET_SCALE)
			toy:PivotTo(
				CFrame.lookAlong(position + Vector3.yAxis * 4.6, Vector3.xAxis)
					* CFrame.Angles(math.rad(12), 0, 0)
			)
			toy.Parent = folder
		end
	end
end

-- A little figure that shows the move off, over and over.
local function addShowcaseAsync(position: Vector3, folder: Folder)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = Color3.fromRGB(245, 205, 160)
	description.LeftArmColor = SHOWCASE_SHIRT
	description.RightArmColor = SHOWCASE_SHIRT
	description.TorsoColor = SHOWCASE_SHIRT
	description.LeftLegColor = SHOWCASE_PANTS
	description.RightLegColor = SHOWCASE_PANTS
	-- Building an avatar can fail when Roblox's avatar service is down.
	local isLoaded, result = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(
			description,
			Enum.HumanoidRigType.R15
		)
	end)
	if not isLoaded then
		warn(`The roll showcase did not load: {result}`)
		return
	end
	local figure = result :: Model
	figure.Name = "RollShowcase"
	for _, child in figure:GetChildren() do
		if child:IsA("BaseScript") then
			child:Destroy()
		end
	end
	local humanoid = figure:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root then
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	root.Anchored = true
	local height = STAND_TOP + humanoid.HipHeight + root.Size.Y / 2
	local toRing = (HubLayout.Center - position) * Vector3.new(1, 0, 1)
	local side = toRing:Cross(Vector3.yAxis)
	figure:PivotTo(CFrame.lookAlong(position + Vector3.yAxis * height, side))
	figure:AddTag("RollShowcase")
	figure.Parent = folder
end

function Module:Start()
	local folder = HubServerService:GetFolder()
	for index, vehicle in VehicleCatalog.Vehicles do
		local position = HubLayout.TruckStands[index]
		if position then
			addTruckStand(vehicle, position, folder)
		end
	end
	local used = { Pet = 0, Gadget = 0, Move = 0, Suit = 0, Weapon = 0, Truck = 0 }
	local standsByKind = {
		Pet = HubLayout.PetStands,
		Gadget = HubLayout.GadgetStands,
		Move = HubLayout.MoveStands,
		Suit = HubLayout.SuitStands,
		Weapon = HubLayout.WeaponStands,
		Truck = HubLayout.TruckStands,
	}
	for _, item in LoadoutCatalog.Items do
		if item.IsBoxOnly then
			continue
		end
		used[item.Kind] += 1
		local position = standsByKind[item.Kind][used[item.Kind]]
		if position then
			addItemStand(item, position, folder)
			if item.Kind == "Move" then
				task.spawn(addShowcaseAsync, position, folder)
			end
		end
	end
end

return Module

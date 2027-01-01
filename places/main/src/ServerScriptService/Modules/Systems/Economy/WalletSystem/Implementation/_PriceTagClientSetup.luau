--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")

const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

const STAND_TAG = "ShopStand"
const GREEN = Color3.fromRGB(150, 240, 150)
const GOLD = Color3.fromRGB(255, 214, 90)
const COIN_HOLD_SECONDS = 0.7
const ROBUX_ICON = utf8.char(0xE002)

local Module = {}

local player = Players.LocalPlayer

local function isEquipped(stand: Instance): boolean
	local id = stand:GetAttribute("ItemId")
	local kind = stand:GetAttribute("Kind")
	if kind == "Truck" then
		return (player:GetAttribute("VehicleId") or VehicleCatalog.Default.Id) == id
	end
	return kind ~= "Move" and player:GetAttribute(`{kind}Id`) == id
end

-- How many boxes this player can open at a box stand.
local function countBoxes(stand: Instance): number
	return if stand:GetAttribute("Kind") == "Box" then player:GetAttribute("Boxes") or 0 else 0
end

local function getTagText(stand: Instance): string
	local boxes = countBoxes(stand)
	if boxes > 0 then
		return `{boxes} to open!`
	end
	return if isEquipped(stand) then "Equipped!" else "Yours!"
end

local function getEquipText(stand: Instance): string
	local kind = stand:GetAttribute("Kind")
	if kind == "Box" then
		return if countBoxes(stand) > 0 then "Open your box" else "Get a free box"
	elseif kind == "Move" then
		return "Show me how"
	elseif isEquipped(stand) then
		return if kind == "Truck" then "Equipped" else "Put away"
	end
	return "Equip"
end

-- One stand serves everybody, so each player's own screen decides what its
-- tag and buttons say.
local function refresh(stand: Instance)
	local coins = stand:GetAttribute("Coins")
	local robux = stand:GetAttribute("Robux")
	local isOwned = typeof(coins) ~= "number"
		or player:GetAttribute(`Owns_{stand:GetAttribute("ItemId")}`) == true
	local tag = stand:FindFirstChild("Price", true)
	if tag and tag:IsA("TextLabel") and typeof(coins) == "number" then
		tag.Text = if isOwned
			then getTagText(stand)
			elseif typeof(robux) == "number" then `{ROBUX_ICON}{robux}  or  {formatNumber(
				coins
			)} OPN Coins`
			else `{formatNumber(coins)} OPN Coins`
		tag.TextColor3 = if isOwned then GREEN else GOLD
	end
	if tag and tag:IsA("TextLabel") and stand:GetAttribute("Kind") == "Box" then
		local boxes = countBoxes(stand)
		tag.Text = if boxes > 0 then `You have {boxes}!` else "Free from games"
		tag.TextColor3 = if boxes > 0 then GREEN else GOLD
	end
	local main = stand:FindFirstChild("MainPrompt")
	if main and main:IsA("ProximityPrompt") then
		main.ActionText = if isOwned
			then getEquipText(stand)
			else `Buy for {formatNumber(coins :: number)} OPN Coins`
		-- A hold, so nobody spends a week of coins on a stray tap.
		main.HoldDuration = if isOwned then 0 else COIN_HOLD_SECONDS
	end
	local paid = stand:FindFirstChild("RobuxPrompt")
	if paid and paid:IsA("ProximityPrompt") then
		paid.Enabled = not isOwned
	end
end

function Module:Start()
	for _, stand in CollectionService:GetTagged(STAND_TAG) do
		refresh(stand)
	end
	CollectionService:GetInstanceAddedSignal(STAND_TAG):Connect(function(stand: Instance)
		-- The tag can arrive before the label and prompts do.
		task.defer(refresh, stand)
	end)
	player.AttributeChanged:Connect(function(name: string)
		if name == "OpnCoins" or name == "Activity" then
			return
		end
		for _, stand in CollectionService:GetTagged(STAND_TAG) do
			refresh(stand)
		end
	end)
end

return Module

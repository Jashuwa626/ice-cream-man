--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const UserInputService = game:GetService("UserInputService")

const HudView = require("../SystemPackage/HudView")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const ModelPicture = require("@game/ServerScriptService/Modules/Utilities/ModelPicture")
const RunnerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerClientService"
)
const RunnerItems = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerItems"
)
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const ToyBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/ToyBuilder"
)
const WeaponCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponCatalog"
)
const WeaponModelBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponModelBuilder"
)

type ItemName = RunnerItems.ItemName
type Press = { Item: ItemName, StartX: number }

export type Place = "Round" | "Town"

-- A press that moves farther than this drags the slot instead of tapping it.
const DRAG_DISTANCE = 14
const WEAPON_VIEW = Vector3.new(-0.25, 0.1, -1).Unit
const FIRST_KEY = Enum.KeyCode.One.Value

local Module = {}

local player = Players.LocalPlayer
local place: Place? = nil
local slots: { [ItemName]: TextButton? } = {}
local order = RunnerItems.readOrder("")
local press: Press? = nil
local hasDragged = false
local caption: TextLabel

-- A weapon takes the rocket launcher's place.
local function getWeapon(): WeaponCatalog.Weapon?
	return WeaponCatalog.find(player:GetAttribute("WeaponId"))
end

local function buildPicture(item: RunnerItems.Item): Model?
	if item.Name == "Launcher" then
		local weapon = getWeapon()
		if weapon then
			return WeaponModelBuilder.buildDisplay(weapon.Id)
		end
		return ToyBuilder.buildLauncherDisplay()
	elseif item.Name == "Banana" then
		return ToyBuilder.buildBananaDisplay()
	end
	return if item.GadgetId then ToyBuilder.buildDisplay(item.GadgetId) else nil
end

-- In town the bar shows what the player can bring along.
local function hasInTown(item: RunnerItems.Item): boolean
	if item.Name == "Banana" then
		return true
	end
	local gadget = LoadoutCatalog.find(item.GadgetId)
	return gadget ~= nil
		and (LoadoutCatalog.isFree(gadget) or player:GetAttribute("Owns_" .. gadget.Id) == true)
end

local function getHeldInTown(): ItemName?
	if player:GetAttribute("IsShowingBanana") then
		return "Banana"
	end
	local gadgetId = player:GetAttribute("GadgetId")
	for _, item in RunnerItems.Items do
		if item.GadgetId and item.GadgetId == gadgetId then
			return item.Name
		end
	end
	return nil
end

local function selectItem(name: ItemName)
	if place == "Town" then
		ReplicatedStorage.Remotes.ItemSelect:FireServer(name)
	else
		RunnerClientService:SelectItem(name)
	end
end

local function setOrder(newOrder: { ItemName })
	order = newOrder
	RunnerClientService:SetOrder(newOrder)
	for index, name in newOrder do
		(slots[name :: ItemName] :: TextButton).LayoutOrder = index
	end
end

-- Slots trade places as soon as the pointer reaches the next one.
local function drag(x: number)
	local current = press
	if not current then
		return
	end
	if math.abs(x - current.StartX) > DRAG_DISTANCE then
		hasDragged = true
	end
	if not hasDragged then
		return
	end
	for name, found in slots do
		local slot = found :: TextButton
		local left = slot.AbsolutePosition.X
		local isOver = slot.Visible and x > left and x < left + slot.AbsoluteSize.X
		if isOver and name ~= current.Item then
			setOrder(RunnerItems.move(order, current.Item, name :: ItemName))
			SettingsClientService:Change({ Hotbar = table.concat(order, ",") })
			return
		end
	end
end

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

--[[
	Draws an item the player carries. Returns the view for the caller to place.
]]
function Module.addPicture(name: ItemName, parent: Instance): ViewportFrame?
	local item = RunnerItems.find(name)
	local model = if item then buildPicture(item) else nil
	if not model then
		return nil
	end
	local isWeapon = name == "Launcher" and getWeapon() ~= nil
	local view = if isWeapon then WEAPON_VIEW else ToyBuilder.BestView
	return ModelPicture.add(model, view, 1.05, parent)
end

local function drawPicture(item: RunnerItems.Item, slot: TextButton)
	local old = slot:FindFirstChild("Picture")
	if old then
		old:Destroy()
	end
	local picture = Module.addPicture(item.Name, slot)
	if picture then
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.5)
		picture.Size = UDim2.new(1, -14, 1, -14)
	end
end

local function addSlot(item: RunnerItems.Item, index: number, row: Frame)
	local slot = HudView.createSlot(item.Name, index, row)
	drawPicture(item, slot)
	if item.Name == "Launcher" then
		player:GetAttributeChangedSignal("WeaponId"):Connect(function()
			drawPicture(item, slot)
		end)
	end
	slot.InputBegan:Connect(function(input: InputObject)
		if isPointer(input) then
			hasDragged = false
			press = { Item = item.Name, StartX = input.Position.X }
		end
	end)
	slot.Activated:Connect(function()
		if not hasDragged then
			selectItem(item.Name)
		end
		hasDragged = false
	end)
	slots[item.Name] = slot
end

local function selectByKey(key: number)
	local count = 0
	for _, name in order do
		if (slots[name :: ItemName] :: TextButton).Visible then
			count += 1
			if count == key then
				selectItem(name :: ItemName)
				return
			end
		end
	end
end

--[[
	Builds the bar: one slot for each item, which a tap holds and a drag moves.
]]
function Module.build(parent: Instance): Frame
	local bar = HudView.createStack("Hotbar", UDim2.new(), Vector2.new(0.5, 1), parent)
	caption = HudView.createLabel("Caption", 16, bar)
	caption.LayoutOrder = 1
	local row = HudView.createRow("Slots", bar)
	row.LayoutOrder = 2
	for index, item in RunnerItems.Items do
		addSlot(item, index, row)
	end
	SettingsClientService:Observe(function(settings)
		setOrder(RunnerItems.readOrder(settings.Hotbar))
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		then
			drag(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isPointer(input) then
			press = nil
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, isHandled: boolean)
		local key = input.KeyCode.Value - FIRST_KEY + 1
		-- In a game the runner's own controls listen for these keys.
		if place == "Town" and not isHandled and key >= 1 and key <= #RunnerItems.Items then
			selectByKey(key)
		end
	end)
	return bar
end

--[[
	Shows what the player carries, in a game or in town.
]]
function Module.update(newPlace: Place)
	place = newPlace
	local isTown = newPlace == "Town"
	local held: ItemName?, counts: RunnerItems.Counts = RunnerClientService:GetItems()
	if isTown then
		held = getHeldInTown()
	end
	local hasKeys = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local index = 0
	local title = ""
	for _, name in order do
		local item = RunnerItems.find(name) :: RunnerItems.Item
		local slot = slots[name :: ItemName] :: any
		local count = counts[name] or 0
		slot.Visible = if isTown then hasInTown(item) else count > 0
		if not slot.Visible then
			continue
		end
		index += 1
		slot.Key.Text = if hasKeys then tostring(index) else ""
		slot.Count.Text = if isTown or name == "Launcher" then "" else tostring(count)
		HudView.lightSlot(slot, name == held)
		if name == held then
			local weapon = if name == "Launcher" then getWeapon() else nil
			title = if weapon then weapon.Name else item.Title
		end
	end
	caption.Text = title
	caption.Visible = title ~= ""
end

return Module

--!strict

--[[
	A list of items with a big preview of the one in the middle, its name, what it does,
	and the buttons to buy it, put it on, or raise its level. The shop and the loadout
	both use it.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const EquippedItems = require("./EquippedItems")
const ItemCard = require("./_ItemCard")
const ItemLevelRules = require(
	"@game/ServerScriptService/Modules/Systems/Progression/ItemLevelSystem/SystemPackage/ItemLevelRules"
)
const ShopParts =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/ShopParts")
const SongPicker = require("./_SongPicker")
const TruckTuneClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/TruckTuneClientService"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const WalletTypes = require("../../WalletSystem/SystemPackage/WalletTypes")
const getBalance = require("../../WalletSystem/SystemPackage/getBalance")

type Item = EquippedItems.Item
export type Options = {
	Items: { Item },
	-- Whether the list says what is on instead of prices, for items already owned.
	IsLoadout: boolean?,
	-- The last row, which leads somewhere else.
	More: { Name: string, Note: string, Button: string, OnPicked: () -> () }?,
}

const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(120, 220, 130)
const QUIET = Color3.fromRGB(150, 140, 175)
const CREAM = Color3.fromRGB(255, 250, 240)
const ROBUX = utf8.char(0xE002)
const MORE = "More"

const LIST_SIZE = UDim2.fromOffset(350, 300)
const RIGHT = 385
const WIDTH = 355
const PREVIEW_HEIGHT = 166
const BUTTON_HEIGHT = 56

local Module = {}

local player = Players.LocalPlayer

local function getMark(name: string): number
	local value = player:GetAttribute("Mark_" .. name)
	return if typeof(value) == "number" then value else 0
end

-- Returns the level, and the next step with the games played toward it.
local function getLevel(item: Item): (number, ItemLevelRules.Step?, number)
	local gamesMark, levelMark = ItemLevelRules.getMarkNames(item.Id)
	local level = ItemLevelRules.getLevel(getMark(levelMark))
	return level, ItemLevelRules.getNextStep(level), getMark(gamesMark)
end

local function getLevelText(item: Item): string
	local level, step, games = getLevel(item)
	return if step
		then `Level {level}  ·  {math.min(games, step.Games)}/{step.Games} games  ·  1 more use at {ItemLevelRules.HighestLevel}`
		else `Level {level}, the highest: 1 more use`
end

local function getRowPrice(item: Item, isLoadout: boolean?): ShopParts.Price
	if isLoadout then
		return { Note = if EquippedItems.isEquipped(player, item) then "Comes along" else "" }
	elseif EquippedItems.isOwned(player, item) then
		return { IsOwned = true }
	end
	return { Coins = item.Price and item.Price.Coins, Robux = WalletTypes.getRobux(item.Price) }
end

local function getEquipText(item: Item): string
	if item.Kind == "Move" then
		return "ALWAYS ON"
	elseif not EquippedItems.isEquipped(player, item) then
		return if item.Kind == "Pet" then "TAKE ALONG" else "EQUIP"
	elseif item.Kind == "Truck" then
		return "EQUIPPED"
	end
	return if item.Kind == "Pet" then "LEAVE HOME" else "TAKE OFF"
end

local function paint(button: TextButton, text: string, color: Color3?)
	button.Text = text
	button.BackgroundColor3 = color or QUIET
	button.Active = color ~= nil
end

--[[
	Fills a page. Returns what refreshes it after something changed.
]]
function Module.build(page: Frame, options: Options): () -> ()
	local items: { [string]: Item? } = {}
	local rows: { ShopParts.Row } = {}
	local first: string? = nil
	for _, item in options.Items do
		items[item.Id] = item
		if not first or EquippedItems.isEquipped(player, item) then
			first = item.Id
		end
		table.insert(rows, {
			Id = item.Id,
			Name = item.Name,
			Color = ItemCard.getColor(item),
			Price = getRowPrice(item, options.IsLoadout),
			Model = ItemCard.buildModel(item),
		})
	end
	local more = options.More
	if more then
		table.insert(
			rows,
			{ Id = MORE, Name = more.Name, Color = GOLD, Price = { Note = more.Note } }
		)
		first = first or MORE
	end

	local preview = ShopParts.addPreview(page, UDim2.fromOffset(RIGHT, 0), UDim2.new())
	local details = Instance.new("Frame")
	details.Name = "Details"
	details.BackgroundTransparency = 1
	details.Size = UDim2.fromOffset(WIDTH, 134)
	details.Parent = page
	local name = ShopParts.addTitle(details, "", 30, UDim2.new(), UDim2.fromOffset(WIDTH, 34))
	local line =
		ShopParts.addText(details, "", 18, UDim2.fromOffset(0, 34), UDim2.fromOffset(WIDTH, 22))
	local note =
		ShopParts.addText(details, "", 16, UDim2.fromOffset(0, 56), UDim2.fromOffset(WIDTH, 20))
	for _, label in { name, line, note } do
		label.TextXAlignment = Enum.TextXAlignment.Center
	end
	line.TextWrapped = true
	local main = ShopParts.addButton(details, "", GOLD, UDim2.fromOffset(0, 78), UDim2.new())
	main.Name = "Main"
	main.TextSize = 22
	local side = ShopParts.addButton(
		details,
		"",
		GREEN,
		UDim2.new(0.62, 4, 0, 78),
		UDim2.new(0.38, -4, 0, BUTTON_HEIGHT)
	)
	side.Name = "Side"
	side.TextSize = 22
	local songs: Frame?

	local selected: Item? = nil
	local list: ShopParts.List

	local function layOut(hasSongs: boolean)
		local height = if hasSongs then PREVIEW_HEIGHT - SongPicker.Height - 6 else PREVIEW_HEIGHT
		preview.View.Size = UDim2.fromOffset(WIDTH, height)
		details.Position = UDim2.fromOffset(RIGHT, height)
		local current = songs
		if hasSongs and not current then
			local picker = SongPicker.build(page)
			picker.Position = UDim2.fromOffset(RIGHT, 300 - SongPicker.Height)
			picker.Size = UDim2.fromOffset(WIDTH, SongPicker.Height)
			songs = picker
		elseif not hasSongs and current then
			current:Destroy()
			songs = nil
			TruckTuneClientService:StopPreview()
		end
	end

	local function refreshButtons(item: Item)
		local isOwned = EquippedItems.isOwned(player, item)
		local price = item.Price
		local canLevel = ItemLevelRules.canLevel(item.Kind)
		note.Text = if isOwned and canLevel then getLevelText(item) else ""
		-- A long line takes the place of the level when there is none.
		line.Size = UDim2.fromOffset(WIDTH, if note.Text == "" then 42 else 22)
		side.Visible = false
		if isOwned then
			local isAlways = item.Kind == "Move"
				or item.Kind == "Truck" and EquippedItems.isEquipped(player, item)
			paint(main, getEquipText(item), if isAlways then nil else GOLD)
			local _, step, games = getLevel(item)
			if canLevel and step and games >= step.Games then
				side.Visible = true
				paint(side, `LEVEL UP {step.Coins}`, GREEN)
				side.TextSize = 17
			end
		elseif price then
			local balance = getBalance(player)
			if not balance then
				paint(main, "ONE MOMENT")
			elseif balance < price.Coins then
				paint(main, `{ShopParts.formatNumber(price.Coins - balance)} SHORT`)
			else
				paint(main, `BUY FOR {ShopParts.formatNumber(price.Coins)}`, GOLD)
			end
			local robux = WalletTypes.getRobux(price)
			if robux then
				side.Visible = true
				paint(side, `{ROBUX}{ShopParts.formatNumber(robux)}`, GREEN)
				side.TextSize = 24
			end
		end
		main.Size = if side.Visible
			then UDim2.new(0.62, -4, 0, BUTTON_HEIGHT)
			else UDim2.new(1, 0, 0, BUTTON_HEIGHT)
	end

	local function refresh()
		for id, item in items do
			list.SetPrice(id, getRowPrice(item :: Item, options.IsLoadout))
		end
		if selected then
			refreshButtons(selected)
		elseif more then
			paint(main, more.Button, GOLD)
			main.Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT)
			side.Visible = false
			note.Text = ""
		end
	end

	list = ShopParts.addList(page, rows, UDim2.fromOffset(20, 0), LIST_SIZE, function(id)
		selected = items[id]
		local item = selected
		preview.Show(if item then ItemCard.buildModel(item) else nil)
		name.Text = if item then item.Name elseif more then more.Name else ""
		name.TextColor3 = if item then ItemCard.getColor(item) else CREAM
		line.Text = if item then item.Perk elseif more then more.Note else ""
		-- Only the free truck changes its song.
		layOut(
			item ~= nil
				and item.Id == VehicleCatalog.Default.Id
				and EquippedItems.isEquipped(player, item)
		)
		refresh()
	end)

	main.Activated:Connect(function()
		local item = selected
		if not main.Active then
			return
		elseif not item then
			if more then
				more.OnPicked()
			end
		elseif EquippedItems.isOwned(player, item) then
			ReplicatedStorage.Remotes.Equip:FireServer(item.Id)
		else
			ReplicatedStorage.Remotes.Shop:FireServer("Coins", item.Id)
		end
	end)
	side.Activated:Connect(function()
		local item = selected
		if not item then
			return
		elseif EquippedItems.isOwned(player, item) then
			ReplicatedStorage.Remotes.ItemLevel:FireServer(item.Id)
		else
			ReplicatedStorage.Remotes.Shop:FireServer("Robux", item.Id)
		end
	end)
	layOut(false)
	if first then
		task.spawn(list.Select, first)
	end
	return refresh
end

return Module

--!strict

--[[
	The mystery boxes: everything one can hold with its exact chance, and the buttons to
	get and open them.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxPrizes = require("./BoxPrizes")
const BoxRules = require("../SystemPackage/BoxRules")
const FreeBoxRules = require("../SystemPackage/FreeBoxRules")
const ItemCard = require("./_ItemCard")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const ShopParts =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/ShopParts")
const getBalance = require("../../WalletSystem/SystemPackage/getBalance")

const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(120, 220, 130)
const MINT = Color3.fromRGB(146, 219, 205)
const QUIET = Color3.fromRGB(150, 140, 175)
const ROBUX = utf8.char(0xE002)
const LIST_SIZE = UDim2.fromOffset(350, 300)
const RIGHT = 385
const WIDTH = 355

local Module = {}

local player = Players.LocalPlayer

local function send(action: string)
	ReplicatedStorage.Remotes.Shop:FireServer(action)
end

local function getPrizes(): { LoadoutCatalog.Item }
	local prizes: { LoadoutCatalog.Item } = {}
	local chances: { [string]: number } = {}
	for _, prize in BoxPrizes do
		local item = LoadoutCatalog.find(prize.Id)
		if item then
			chances[item.Id] = BoxRules.getChance(BoxPrizes, prize)
			table.insert(prizes, item)
		end
	end
	table.sort(prizes, function(left, right)
		if chances[left.Id] == chances[right.Id] then
			return left.Name < right.Name
		end
		return chances[left.Id] > chances[right.Id]
	end)
	return prizes
end

local function getTierText(rarity: string?, isLucky: boolean): string
	if not rarity then
		return ""
	end
	local tier = BoxRules.getTier(rarity)
	return `{rarity}: {string.format("%.3g", BoxRules.getTierChance(tier, isLucky))}% of boxes`
end

--[[
	Fills a page. Returns what refreshes it after something changed.
]]
function Module.build(page: Frame): () -> ()
	local prizes = getPrizes()
	local selected = prizes[1]
	local isLucky = player:GetAttribute("HasLuckyBox") == true
	local preview =
		ShopParts.addPreview(page, UDim2.fromOffset(RIGHT, 0), UDim2.fromOffset(WIDTH, 104))
	local name =
		ShopParts.addTitle(page, "", 28, UDim2.fromOffset(RIGHT, 104), UDim2.fromOffset(WIDTH, 32))
	local tierLine =
		ShopParts.addText(page, "", 18, UDim2.fromOffset(RIGHT, 136), UDim2.fromOffset(WIDTH, 22))
	local rule = ShopParts.addText(
		page,
		"One prize a box. Had it already? You get OPN Coins back.",
		14,
		UDim2.fromOffset(RIGHT, 158),
		UDim2.fromOffset(WIDTH, 20)
	)
	for _, label in { name, tierLine, rule } do
		label.TextXAlignment = Enum.TextXAlignment.Center
	end

	local function addButton(
		id: string,
		action: string,
		color: Color3,
		position: UDim2,
		width: number
	): TextButton
		local button = ShopParts.addButton(page, "", color, position, UDim2.fromOffset(width, 54))
		button.Name = id
		button.TextSize = 20
		button.Activated:Connect(function()
			if button.Active then
				send(action)
			end
		end)
		return button
	end
	local open = addButton("OpenBox", "OpenBox", GREEN, UDim2.fromOffset(RIGHT, 182), 174)
	local free = addButton("FreeBox", "FreeBox", MINT, UDim2.fromOffset(RIGHT + 181, 182), 174)
	local buy = addButton("BuyBox", "BuyBox", GOLD, UDim2.fromOffset(RIGHT, 244), 220)
	local pay = addButton("PayBox", "PayBox", GREEN, UDim2.fromOffset(RIGHT + 227, 244), 128)
	pay.Text = `{ROBUX}{BoxRules.Robux}`
	pay.TextSize = 24

	local function paint(button: TextButton, text: string, color: Color3?)
		button.Text = text
		button.BackgroundColor3 = color or QUIET
		button.Active = color ~= nil
	end

	local function refreshBuying()
		-- Some countries do not allow paid random items.
		local canBuy = player:GetAttribute("CanBuyBoxes") == true
		local balance = getBalance(player)
		pay.Visible = canBuy
		buy.Size = UDim2.fromOffset(if canBuy then 220 else WIDTH, 54)
		if not canBuy then
			paint(buy, "WIN A GAME TO GET A BOX")
		elseif not balance then
			paint(buy, "ONE MOMENT")
		elseif balance < BoxRules.Price then
			paint(buy, `{ShopParts.formatNumber(BoxRules.Price - balance)} SHORT`)
		else
			paint(buy, `BUY FOR {ShopParts.formatNumber(BoxRules.Price)}`, GOLD)
		end
	end

	local function showSelected()
		name.Text = selected.Name
		name.TextColor3 = ItemCard.getColor(selected)
		tierLine.Text = getTierText(selected.Rarity, isLucky)
			.. (if isLucky then ", lucky first box!" else "")
	end

	local rows: { ShopParts.Row } = {}
	for _, item in prizes do
		table.insert(rows, {
			Id = item.Id,
			Name = item.Name,
			Color = ItemCard.getColor(item),
			Price = { Note = ItemCard.getChanceText(item, isLucky) },
			Model = ItemCard.buildModel(item),
		})
	end
	local list = ShopParts.addList(page, rows, UDim2.fromOffset(20, 0), LIST_SIZE, function(id)
		selected = LoadoutCatalog.find(id) or selected
		preview.Show(ItemCard.buildModel(selected))
		showSelected()
	end)
	task.spawn(list.Select, selected.Id)

	return function()
		-- The first box of a visit has better odds.
		local isLuckyNow = player:GetAttribute("HasLuckyBox") == true
		if isLuckyNow ~= isLucky then
			isLucky = isLuckyNow
			for _, item in prizes do
				list.SetPrice(item.Id, { Note = ItemCard.getChanceText(item, isLucky) })
			end
			showSelected()
		end
		local boxes = player:GetAttribute("Boxes")
		local count = if typeof(boxes) == "number" then boxes else 0
		paint(
			open,
			if count > 0 then `OPEN ({count})` else "NO BOXES",
			if count > 0 then GREEN else nil
		)
		local mark = player:GetAttribute("Mark_" .. FreeBoxRules.Mark)
		local openedAt = if typeof(mark) == "number" then mark else nil
		local wait = math.ceil(FreeBoxRules.getWait(openedAt, workspace:GetServerTimeNow()))
		local isReady = wait <= 0 and player:GetAttribute("IsWalletLoaded") == true
		paint(
			free,
			if isReady then "FREE BOX" else string.format("FREE IN %d:%02d", wait // 60, wait % 60),
			if isReady then MINT else nil
		)
		refreshBuying()
	end
end

return Module

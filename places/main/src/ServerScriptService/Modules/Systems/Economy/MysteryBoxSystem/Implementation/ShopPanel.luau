--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxRules = require("../SystemPackage/BoxRules")
const CoinPacks = require("../../WalletSystem/SystemPackage/CoinPacks")
const FreeBoxRules = require("../SystemPackage/FreeBoxRules")
const EquippedItems = require("./EquippedItems")
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const ItemCard = require("./_ItemCard")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

type Item = EquippedItems.Item
export type Tab = "Trucks" | "Pets" | "Gear" | "Weapons" | "Boxes" | "Coins"

const PANEL_SIZE = Vector2.new(712, 376)
const PANEL_COLOR = Color3.fromRGB(52, 36, 48)
const CARD_COLOR = Color3.fromRGB(78, 58, 78)
const GOLD = Color3.fromRGB(255, 205, 84)
const MINT = Color3.fromRGB(146, 219, 205)
const GREEN = Color3.fromRGB(150, 240, 150)
const LILAC = Color3.fromRGB(200, 176, 250)
const FAINT = Color3.fromRGB(214, 202, 214)
const ROBUX_ICON = utf8.char(0xE002)
const CARD_SIZE = Vector2.new(214, 146)
const SURE_SECONDS = 3
const MESSAGE_SECONDS = 2.5

const TABS: { Tab } = { "Trucks", "Pets", "Gear", "Weapons", "Boxes", "Coins" }
const TAB_KINDS: { [string]: { string }? } = {
	Trucks = { "Truck" },
	Pets = { "Pet" },
	Gear = { "Gadget", "Move", "Suit" },
	Weapons = { "Weapon" },
}

local Module = {}

local player = Players.LocalPlayer

local function send(action: string, id: string?)
	ReplicatedStorage.Remotes.Shop:FireServer(action, id)
end

local function addButton(parent: Instance, text: string, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Text = text
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 17
	button.TextColor3 = PANEL_COLOR
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	ItemCard.addCorner(button, 12)
	HudView.addRim(button, color, 12)
	button.Parent = parent
	return button
end

-- Coins leave at once, so the button asks once more before it spends them.
local function connectCoinButton(button: TextButton, getText: () -> string, spend: () -> ())
	local askedAt = 0
	button.Activated:Connect(function()
		if os.clock() - askedAt < SURE_SECONDS then
			askedAt = 0
			button.Text = getText()
			spend()
			return
		end
		askedAt = os.clock()
		local thisAsk = askedAt
		button.Text = "Sure? Tap again"
		task.delay(SURE_SECONDS, function()
			if askedAt == thisAsk then
				button.Text = getText()
			end
		end)
	end)
end

local function addList(page: Frame, cell: Vector2, position: UDim2, size: UDim2): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = position
	list.Size = size
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 10
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list
	list.Parent = page
	return list
end

local function addItemCard(item: Item, order: number, list: ScrollingFrame): () -> ()
	local card = Instance.new("Frame")
	card.Name = item.Id
	card.LayoutOrder = order
	card.BackgroundColor3 = CARD_COLOR
	card.BorderSizePixel = 0
	ItemCard.addCorner(card, 14)
	local picture = ItemCard.addPicture(item, card)
	picture.Position = UDim2.fromOffset(4, 4)
	picture.Size = UDim2.fromOffset(84, 84)
	local name =
		ItemCard.addText(card, item.Name, 17, UDim2.fromOffset(90, 8), UDim2.new(1, -96, 0, 36))
	name.TextXAlignment = Enum.TextXAlignment.Left
	local perk = ItemCard.addText(
		card,
		item.Perk,
		14,
		UDim2.fromOffset(90, 44),
		UDim2.new(1, -96, 0, 46),
		if item.HasPower then GOLD else FAINT
	)
	perk.TextXAlignment = Enum.TextXAlignment.Left
	perk.TextYAlignment = Enum.TextYAlignment.Top

	local price = item.Price
	local coinText = if price then `{formatNumber(price.Coins)} coins` else ""
	local equip = addButton(card, "", MINT)
	equip.AnchorPoint = Vector2.new(0, 1)
	equip.Position = UDim2.new(0, 6, 1, -6)
	equip.Size = UDim2.new(1, -12, 0, 46)
	equip.Activated:Connect(function()
		if item.Kind ~= "Move" then
			ReplicatedStorage.Remotes.Equip:FireServer(item.Id)
		end
	end)
	local coins = addButton(card, coinText, GOLD)
	coins.TextSize = 15
	coins.TextWrapped = true
	coins.AnchorPoint = Vector2.new(0, 1)
	coins.Position = UDim2.new(0, 6, 1, -6)
	coins.Size = UDim2.new(0.56, -9, 0, 46)
	connectCoinButton(coins, function()
		return coinText
	end, function()
		send("Coins", item.Id)
	end)
	local robux = addButton(card, if price then `{ROBUX_ICON}{price.Robux}` else "", GREEN)
	robux.AnchorPoint = Vector2.new(1, 1)
	robux.Position = UDim2.new(1, -6, 1, -6)
	robux.Size = UDim2.new(0.44, -9, 0, 46)
	robux.Activated:Connect(function()
		send("Robux", item.Id)
	end)
	card.Parent = list

	return function()
		local isOwned = EquippedItems.isOwned(player, item)
		local isEquipped = EquippedItems.isEquipped(player, item)
		equip.Visible = isOwned
		coins.Visible = not isOwned
		robux.Visible = not isOwned
		equip.BackgroundColor3 = if isEquipped then GREEN else MINT
		if item.Kind == "Move" then
			equip.Text = "Always on"
		else
			equip.Text = if isEquipped then "Equipped" else "Equip"
		end
	end
end

local function getCost(item: Item): number
	return if item.Price then item.Price.Coins else 0
end

local function fillItems(page: Frame, kinds: { string }): () -> ()
	local list = addList(page, CARD_SIZE, UDim2.new(), UDim2.fromScale(1, 1))
	local items: { Item } = {}
	for _, item in EquippedItems.Items do
		if table.find(kinds, item.Kind) and not item.IsBoxOnly then
			table.insert(items, item)
		end
	end
	table.sort(items, function(a, b)
		return getCost(a) < getCost(b)
	end)
	local refreshers: { () -> () } = {}
	for order, item in items do
		table.insert(refreshers, addItemCard(item, order, list))
	end
	return function()
		for _, refresh in refreshers do
			refresh()
		end
	end
end

-- Roblox asks for the exact odds of everything in a box before it is bought.
local function fillBoxes(page: Frame): () -> ()
	local title =
		ItemCard.addText(page, "", 22, UDim2.fromOffset(0, 0), UDim2.fromOffset(210, 26), LILAC)
	local lines: { [string]: TextLabel } = {}
	for index, tier in BoxRules.Tiers do
		local line = ItemCard.addText(
			page,
			"",
			17,
			UDim2.fromOffset(0, 8 + index * 19),
			UDim2.fromOffset(210, 19),
			tier.Color
		)
		line.Name = tier.Name
		lines[tier.Name] = line
	end
	ItemCard.addText(
		page,
		"One prize in each box. Had it already? You get coins back.",
		14,
		UDim2.fromOffset(4, 146),
		UDim2.fromOffset(202, 36),
		FAINT
	)
	local price = `Buy one\n{formatNumber(BoxRules.Price)} coins`
	local buy = addButton(page, price, GOLD)
	buy.Name = "BuyBox"
	buy.TextSize = 15
	buy.TextWrapped = true
	buy.AnchorPoint = Vector2.new(0, 1)
	buy.Position = UDim2.new(0, 4, 1, 0)
	buy.Size = UDim2.fromOffset(98, 46)
	connectCoinButton(buy, function()
		return price
	end, function()
		send("BuyBox")
	end)
	local free = ItemCard.addText(
		page,
		"Win a game to get a box!",
		15,
		UDim2.new(0, 4, 1, -46),
		UDim2.fromOffset(98, 46),
		GOLD
	)

	local takeFree = addButton(page, "", MINT)
	takeFree.Name = "FreeBox"
	takeFree.TextSize = 15
	takeFree.TextWrapped = true
	takeFree.AnchorPoint = Vector2.new(0, 1)
	takeFree.Position = UDim2.new(0, 108, 1, 0)
	takeFree.Size = UDim2.fromOffset(98, 46)
	takeFree.Activated:Connect(function()
		send("FreeBox")
	end)
	local openBox = addButton(page, "", GREEN)
	openBox.Name = "OpenBox"
	openBox.TextSize = 20
	openBox.AnchorPoint = Vector2.new(0, 1)
	openBox.Position = UDim2.new(0, 4, 1, -54)
	openBox.Size = UDim2.fromOffset(202, 48)
	openBox.Activated:Connect(function()
		send("OpenBox")
	end)

	local list =
		addList(page, Vector2.new(104, 126), UDim2.fromOffset(220, 0), UDim2.new(1, -220, 1, 0))
	local cards: { [Item]: TextButton } = {}
	for _, item in LoadoutCatalog.Items do
		local rarity = item.Rarity
		if not rarity then
			continue
		end
		local card = ItemCard.build(item, `{ItemCard.getChanceText(item) or ""}`, list)
		card.Active = false
		card.AutoButtonColor = false
		-- The most likely prizes come first.
		card.LayoutOrder = -BoxRules.getTier(rarity :: string).Chance * 100
		cards[item] = card
	end
	local wasLucky: boolean? = nil
	-- The first box of a visit has better odds, so the page shows those.
	local function refreshOdds()
		local isLucky = player:GetAttribute("HasLuckyBox") == true
		if isLucky == wasLucky then
			return
		end
		wasLucky = isLucky
		title.Text = if isLucky then "Lucky first box!" else "Mystery box"
		for _, tier in BoxRules.Tiers do
			local chance = BoxRules.getTierChance(tier, isLucky)
			lines[tier.Name].Text = `{tier.Name}  {string.format("%.3g", chance)}%`
		end
		for item, card in cards do
			local detail = card:FindFirstChild("Detail")
			if detail and detail:IsA("TextLabel") then
				detail.Text = ItemCard.getChanceText(item, isLucky) or ""
			end
		end
	end
	local function refreshFreeBox()
		local mark = player:GetAttribute("Mark_" .. FreeBoxRules.Mark)
		local openedAt = if typeof(mark) == "number" then mark else nil
		local wait = math.ceil(FreeBoxRules.getWait(openedAt, workspace:GetServerTimeNow()))
		local isReady = wait <= 0 and player:GetAttribute("IsWalletLoaded") == true
		takeFree.Active = isReady
		takeFree.AutoButtonColor = isReady
		takeFree.BackgroundColor3 = if isReady then MINT else FAINT
		takeFree.Text = if isReady
			then "Free box!"
			else string.format("Next free one\n%d:%02d", wait // 60, wait % 60)
	end
	local function refreshOpenBox()
		local boxes = player:GetAttribute("Boxes")
		local count = if typeof(boxes) == "number" then boxes else 0
		openBox.Active = count > 0
		openBox.AutoButtonColor = count > 0
		openBox.BackgroundColor3 = if count > 0 then GREEN else FAINT
		openBox.Text = if count > 0 then `Open a box ({count})` else "No boxes yet"
	end
	return function()
		local canBuy = player:GetAttribute("CanBuyBoxes") == true
		buy.Visible = canBuy
		free.Visible = not canBuy
		refreshOdds()
		refreshFreeBox()
		refreshOpenBox()
	end
end

local function fillCoins(page: Frame): () -> ()
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.fromScale(1, 1)
	list.CanvasSize = UDim2.fromOffset(0, 278)
	list.ScrollBarThickness = 10
	list.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	list.Parent = page
	for index, pack in CoinPacks.Packs do
		local row = Instance.new("Frame")
		row.Name = pack.Id
		row.BackgroundColor3 = CARD_COLOR
		row.BorderSizePixel = 0
		row.Position = UDim2.fromOffset(0, (index - 1) * 51)
		row.Size = UDim2.new(1, 0, 0, 47)
		ItemCard.addCorner(row, 12)
		local amount = ItemCard.addText(
			row,
			`{formatNumber(pack.Coins)} coins`,
			22,
			UDim2.fromOffset(18, 0),
			UDim2.new(0, 230, 1, 0),
			GOLD
		)
		amount.TextXAlignment = Enum.TextXAlignment.Left
		local bonus = CoinPacks.getBonus(pack)
		if bonus > 0 then
			ItemCard.addText(
				row,
				`{bonus}% extra`,
				17,
				UDim2.fromOffset(260, 0),
				UDim2.new(0, 140, 1, 0),
				GREEN
			)
		end
		local buy = addButton(row, `{ROBUX_ICON}{formatNumber(pack.Robux)}`, GREEN)
		buy.TextSize = 20
		buy.AnchorPoint = Vector2.new(1, 0)
		buy.Position = UDim2.fromScale(1, 0)
		buy.Size = UDim2.new(0, 180, 1, 0)
		buy.Activated:Connect(function()
			send("Pack", pack.Id)
		end)
		row.Parent = list
	end
	ItemCard.addText(
		list,
		"Want one item? Buying it with Robux costs less than buying the coins for it.",
		14,
		UDim2.fromOffset(0, 256),
		UDim2.new(1, 0, 0, 20),
		FAINT
	)
	return function() end
end

local function fill(page: Frame, tab: Tab): () -> ()
	local kinds = TAB_KINDS[tab]
	if kinds then
		return fillItems(page, kinds)
	end
	return if tab == "Boxes" then fillBoxes(page) else fillCoins(page)
end

-- The shop covers the coins and their messages, so it shows its own.
local function addMessages(panel: Frame): RBXScriptConnection
	local message = ItemCard.addText(
		panel,
		"",
		19,
		UDim2.new(0.5, 0, 1, -14),
		UDim2.fromOffset(420, 44),
		PANEL_COLOR
	)
	message.Name = "Message"
	message.AnchorPoint = Vector2.new(0.5, 1)
	message.BackgroundTransparency = 0
	message.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
	message.ZIndex = 10
	message.Visible = false
	ItemCard.addCorner(message, 14)
	local shownAt = 0
	return ReplicatedStorage.Remotes.Coins.OnClientEvent:Connect(
		function(amount: number, reason: string)
			message.Text = if amount > 0 then `+{formatNumber(amount)}  {reason}` else reason
			message.Visible = true
			shownAt = os.clock()
			local thisShow = shownAt
			task.delay(MESSAGE_SECONDS, function()
				if shownAt == thisShow then
					message.Visible = false
				end
			end)
		end
	)
end

local function refreshBalance(panel: Frame)
	local title = panel:FindFirstChild("Title")
	local coins = player:GetAttribute("Coins")
	if title and title:IsA("TextLabel") and typeof(coins) == "number" then
		title.RichText = true
		title.TextSize = 24
		title.Size = UDim2.fromOffset(92, 48)
		title.Position = UDim2.fromOffset(18, 7)
		title.Text = `Shop\n<font size="17" color="#FFFAF0">{formatNumber(coins)}</font>`
	end
end

--[[
	Opens the shop on one of its tabs.
]]
function Module.open(firstTab: Tab)
	local panel = ModalPanel.open("Shop", "Shop", PANEL_SIZE)
	local buttons: { [string]: TextButton } = {}
	local page: Frame? = nil
	local refresh = function() end

	local function show(tab: Tab)
		if page then
			page:Destroy()
		end
		local newPage = Instance.new("Frame")
		newPage.Name = "Page"
		newPage.BackgroundTransparency = 1
		newPage.Position = UDim2.fromOffset(18, 64)
		newPage.Size = UDim2.new(1, -28, 1, -78)
		newPage.Parent = panel
		page = newPage
		refresh = fill(newPage, tab)
		refresh()
		for name, button in buttons do
			button.BackgroundColor3 = if name == tab then GOLD else CARD_COLOR
			button.TextColor3 = if name == tab then PANEL_COLOR else Color3.new(1, 1, 1)
			button:SetAttribute("IsOpen", name == tab)
		end
	end
	for index, tab in TABS do
		local button = addButton(panel, tab, CARD_COLOR)
		button.Name = tab
		-- Its hover shade would fight with the color of the open tab.
		button.AutoButtonColor = false
		button.Position = UDim2.fromOffset(110 + (index - 1) * 88, 8)
		button.Size = UDim2.fromOffset(83, 46)
		button.Activated:Connect(function()
			show(tab :: Tab)
		end)
		buttons[tab] = button
	end
	show(firstTab)
	-- The wait for a free box counts down.
	task.spawn(function()
		while panel.Parent do
			refresh()
			task.wait(1)
		end
	end)
	refreshBalance(panel)
	local messages = addMessages(panel)
	local connection = player.AttributeChanged:Connect(function()
		refresh()
		refreshBalance(panel)
	end)
	panel.Destroying:Connect(function()
		connection:Disconnect()
		messages:Disconnect()
	end)
end

return Module

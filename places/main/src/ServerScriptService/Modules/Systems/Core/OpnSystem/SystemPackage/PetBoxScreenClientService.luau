--!strict

--[[
	The screen of the mystery box: every pet in it with its exact chance, the button to open
	a box the player won, and a price for whoever wants one pet and no luck.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxSceneClientService = require("./BoxSceneClientService")
const MysteryBoxModel = require("./MysteryBoxModel")
const OpnEconomy = require("./OpnEconomy")
const OpnPetCatalog = require("./OpnPetCatalog")
const PetBoxRules = require("./PetBoxRules")
const PetModelBuilder = require("./PetModelBuilder")
const PurchaseSoundClientService = require("./PurchaseSoundClientService")
const ShopParts = require("./ShopParts")

const GOLD = Color3.fromRGB(255, 205, 84)
const QUIET = Color3.fromRGB(150, 140, 175)
const CREAM = Color3.fromRGB(255, 250, 240)
const LIST_WIDTH = 350
const BOX_ID = "MysteryBox"
const PROBLEMS: { [string]: string? } = {
	NotReady = "One moment. Try again!",
	NotSaved = "That didn't save. Nothing was lost. Try again!",
	TooExpensive = "Not enough OPN Coins yet.",
	NoBox = "Finish a round to win a box.",
}

local Module = {}

const player = Players.LocalPlayer

local function owns(petId: string): boolean
	local owned = player:GetAttribute("OpnPets")
	return typeof(owned) == "string" and table.find(string.split(owned, ","), petId) ~= nil
end

local function buildModel(id: string): Model?
	if id == BOX_ID then
		return MysteryBoxModel.build().Model
	end
	local pet = PetModelBuilder.build(id)
	return if pet then pet.Model else nil
end

local function getBalance(): number?
	local coins = player:GetAttribute("OpnCoins")
	local isKnown = player:GetAttribute("OpnState") ~= "Loading"
	return if isKnown and typeof(coins) == "number" then coins else nil
end

local function getPrice(pet: OpnPetCatalog.Pet): ShopParts.Price
	local chance = PetBoxRules.getChanceText(pet)
	return { Note = if owns(pet.Id) then `{chance}, yours already` else chance }
end

local function getBoxes(): number
	local boxes = player:GetAttribute("OpnBoxes")
	return if typeof(boxes) == "number" then boxes else 0
end

local function getBoxNote(): string
	local boxes = getBoxes()
	return if boxes > 0 then `You have {boxes}` else "Free, from rounds"
end

local function getAction(pet: OpnPetCatalog.Pet?, isWaiting: boolean): (string, boolean)
	local balance = getBalance()
	if isWaiting or not balance or BoxSceneClientService:IsPlaying() then
		return "ONE MOMENT", false
	elseif not pet then
		local boxes = getBoxes()
		return if boxes > 0 then `OPEN ({boxes} LEFT)` else "WIN ONE IN A ROUND", boxes > 0
	end
	local price = OpnPetCatalog.getPrice(pet)
	if owns(pet.Id) or not price then
		return "YOURS ALREADY", false
	elseif balance < price then
		return `{ShopParts.formatNumber(price - balance)} SHORT`, false
	end
	return `BUY FOR {ShopParts.formatNumber(price)}`, true
end

function Module:Open()
	local connections: { RBXScriptConnection } = {}
	local screen = ShopParts.open("MYSTERY BOX", function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)
	local body = screen.Body
	local right = LIST_WIDTH + 40
	local preview =
		ShopParts.addPreview(body, UDim2.fromOffset(right, 0), UDim2.fromOffset(340, 176))
	local function addLine(top: number, height: number, textSize: number, isTitle: boolean)
		local position, size = UDim2.fromOffset(right, top), UDim2.fromOffset(340, height)
		local label = if isTitle
			then ShopParts.addTitle(body, "", textSize, position, size)
			else ShopParts.addText(body, "", textSize, position, size)
		label.TextXAlignment = Enum.TextXAlignment.Center
		return label
	end
	local name = addLine(178, 38, 32, true)
	local line = addLine(216, 24, 19, false)
	local note = addLine(242, 24, 17, false)
	local action = ShopParts.addButton(
		body,
		"",
		GOLD,
		UDim2.fromOffset(right + 20, 274),
		UDim2.fromOffset(300, 68)
	)
	action.Name = "Action"
	local isWaiting = false
	local selected: OpnPetCatalog.Pet? = nil
	local list: ShopParts.List

	local function refresh()
		screen.SetCoins(getBalance())
		for _, pet in OpnPetCatalog.Pets do
			list.SetPrice(pet.Id, getPrice(pet))
		end
		list.SetPrice(BOX_ID, { Note = getBoxNote() })
		local text, canPress = getAction(selected, isWaiting)
		action.Text = text
		action.BackgroundColor3 = if canPress then GOLD else QUIET
		action.Active = canPress
	end

	local function select(id: string)
		preview.Show(buildModel(id))
		local pet = OpnPetCatalog.find(id)
		selected = pet
		refresh()
		if not pet then
			name.Text = "Mystery box"
			line.Text = "Finish rounds to win boxes, never for sale"
			note.Text = "A pet you already have pays coins"
			note.TextColor3 = CREAM
			return
		end
		local tier = OpnEconomy.getTier(pet.Rarity)
		name.Text = pet.Name
		line.Text = `{pet.Rarity}: {PetBoxRules.getChanceText(pet)} of all boxes`
		note.Text = if owns(pet.Id)
			then `Yours already, so it pays {ShopParts.formatNumber(tier.DuplicateCoins)} coins`
			else pet.Line
		note.TextColor3 = tier.Color
	end

	local rows: { ShopParts.Row } = {
		{
			Id = BOX_ID,
			Name = "Mystery box",
			Color = GOLD,
			Price = { Note = getBoxNote() },
			Model = buildModel(BOX_ID),
		},
	}
	for _, pet in OpnPetCatalog.Pets do
		table.insert(rows, {
			Id = pet.Id,
			Name = pet.Name,
			Color = OpnEconomy.getTier(pet.Rarity).Color,
			Price = getPrice(pet),
			Model = buildModel(pet.Id),
		})
	end
	list = ShopParts.addList(
		body,
		rows,
		UDim2.fromOffset(20, 4),
		UDim2.fromOffset(LIST_WIDTH, 336),
		select
	)

	local function pressAsync()
		if isWaiting or not action.Active then
			return
		end
		local pet = selected
		isWaiting = true
		refresh()
		if not pet then
			BoxSceneClientService:Hold()
		end
		-- Throws when the server goes away while answering.
		local hasAnswer, result = pcall(function(): any
			local remotes = (ReplicatedStorage :: any).OpnBox
			return if pet then remotes.BuyPet:InvokeServer(pet.Id) else remotes.Open:InvokeServer()
		end)
		isWaiting = false
		if hasAnswer and result == "Done" then
			PurchaseSoundClientService:Play()
			if pet then
				if screen.Gui.Parent then
					refresh()
				end
			else
				screen.Close()
			end
			return
		end
		if not pet then
			BoxSceneClientService:Release()
		end
		-- The screen may have closed in the meantime.
		if screen.Gui.Parent then
			refresh()
			note.Text = if hasAnswer then PROBLEMS[result] or "" else PROBLEMS.NotReady or ""
			note.TextColor3 = GOLD
		end
	end
	action.Activated:Connect(pressAsync)
	for _, attribute in { "OpnState", "OpnCoins", "OpnPets", "OpnBoxes" } do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	refresh()
	list.Select(BOX_ID)
end

return Module

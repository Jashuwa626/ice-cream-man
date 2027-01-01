--!strict

--[[
	The packs of OPN Coins for Robux.
]]

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const CoinPacks = require("../../WalletSystem/SystemPackage/CoinPacks")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const ShopParts =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/ShopParts")

const GOLD = Color3.fromRGB(255, 205, 84)
const EDGE = Color3.fromRGB(214, 150, 40)
const GREEN = Color3.fromRGB(120, 220, 130)
const ROBUX = utf8.char(0xE002)
const LIST_SIZE = UDim2.fromOffset(350, 300)
const RIGHT = 385
const WIDTH = 355
const STACK_RADIUS = 1.5

local Module = {}

-- A stack for the smallest pack, and one more around it for every bigger one.
local function buildStacks(count: number): Model
	local model = Instance.new("Model")
	for stack = 1, count do
		local angle = (stack - 2) / math.max(count - 1, 1) * math.pi * 2
		local reach = if stack == 1 then 0 else STACK_RADIUS * 2.1
		local coins = 4 + (stack * 3 + count) % 5
		for index = 1, coins do
			local spot = Vector3.new(math.cos(angle) * reach, index * 0.42, math.sin(angle) * reach)
			local coin = Shapes.block(
				"Coin",
				Vector3.new(0.38, STACK_RADIUS * 2, STACK_RADIUS * 2),
				CFrame.new(spot) * CFrame.Angles(0, 0, math.pi / 2),
				if index % 2 == 0 then GOLD else EDGE
			)
			coin.Shape = Enum.PartType.Cylinder
			coin.Parent = model
		end
	end
	return model
end

function Module.build(page: Frame)
	local selected = CoinPacks.Packs[1]
	local preview =
		ShopParts.addPreview(page, UDim2.fromOffset(RIGHT, 0), UDim2.fromOffset(WIDTH, 166))
	local function addLine(top: number, height: number, textSize: number): TextLabel
		local label = ShopParts.addText(
			page,
			"",
			textSize,
			UDim2.fromOffset(RIGHT, top),
			UDim2.fromOffset(WIDTH, height)
		)
		label.TextXAlignment = Enum.TextXAlignment.Center
		return label
	end
	local name = addLine(166, 34, 30)
	name.Font = Enum.Font.PermanentMarker
	name.TextColor3 = GOLD
	local bonus = addLine(200, 20, 18)
	bonus.TextColor3 = GREEN
	addLine(220, 20, 14).Text = "They work in every OPN game. Items cost less in Robux."
	local buy = ShopParts.addButton(
		page,
		"",
		GREEN,
		UDim2.fromOffset(RIGHT, 244),
		UDim2.fromOffset(WIDTH, 56)
	)
	buy.Name = "BuyPack"
	buy.Activated:Connect(function()
		ReplicatedStorage.Remotes.Shop:FireServer("Pack", selected.Id)
	end)

	local rows: { ShopParts.Row } = {}
	for index, pack in CoinPacks.Packs do
		table.insert(rows, {
			Id = pack.Id,
			Name = `{ShopParts.formatNumber(pack.Coins)} OPN Coins`,
			Color = GOLD,
			Price = { Robux = pack.Robux },
			Model = buildStacks(index),
		})
	end
	local list = ShopParts.addList(page, rows, UDim2.fromOffset(20, 0), LIST_SIZE, function(id)
		selected = CoinPacks.find(id) or selected
		preview.Show(buildStacks(table.find(CoinPacks.Packs, selected) or 1))
		name.Text = `{ShopParts.formatNumber(selected.Coins)} OPN Coins`
		local share = CoinPacks.getBonus(selected)
		bonus.Text = if share > 0 then `{share}% extra` else ""
		buy.Text = `{ROBUX}{ShopParts.formatNumber(selected.Robux)}`
	end)
	task.spawn(list.Select, selected.Id)
end

return Module

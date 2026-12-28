--!strict

const HillLayout = require("./HillLayout")
const HillTypes = require("./HillTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type ShopKind = HillTypes.ShopKind

const WHITE = Color3.fromRGB(255, 252, 244)
const DARK = Color3.fromRGB(56, 44, 62)
const WOOD = Color3.fromRGB(150, 104, 72)
const CRUST = Color3.fromRGB(206, 142, 78)
const CRAB = Color3.fromRGB(226, 84, 62)
const FISH = Color3.fromRGB(120, 176, 206)
const ICE = Color3.fromRGB(216, 238, 248)
const COOKIE = Color3.fromRGB(238, 186, 104)
const COCOA = Color3.fromRGB(104, 62, 46)
const GOLD = Color3.fromRGB(246, 196, 84)
const LANTERN = Color3.fromRGB(226, 70, 62)
const BRIGHT = {
	Color3.fromRGB(230, 96, 84),
	Color3.fromRGB(246, 190, 80),
	Color3.fromRGB(104, 172, 112),
	Color3.fromRGB(86, 142, 200),
	Color3.fromRGB(166, 120, 200),
}

const WALL_X = HillLayout.CubbyHalfLength - 1
const SHELF_LENGTH = 7.5
const SHELF_Z = 6.8
const SHELF_HEIGHTS = { 2.6, 4.8, 7 }

local Module = {}

local function pick(index: number): Color3
	return BRIGHT[index % #BRIGHT + 1]
end

local function addPuff(parent: Instance, spot: CFrame, size: Vector3, color: Color3): Part
	local puff = Shapes.puff("Good", size, spot, color)
	puff.Parent = parent
	return puff
end

local function addBlock(parent: Instance, spot: CFrame, size: Vector3, color: Color3): Part
	local block = Shapes.block("Good", size, spot, color)
	block.Parent = parent
	return block
end

-- Standing on its tail or lying down, its wheels are on the +Y side.
local function addSkateboard(parent: Instance, spot: CFrame, color: Color3)
	addPuff(parent, spot, Vector3.new(1, 0.25, 3.4), color)
	addPuff(parent, spot * CFrame.new(0, 0.05, 0), Vector3.new(0.4, 0.28, 2.6), WHITE)
	for _, z in { -0.95, 0.95 } do
		for _, x in { -0.35, 0.35 } do
			addPuff(parent, spot * CFrame.new(x, 0.26, z), Vector3.one * 0.36, GOLD)
		end
	end
end

local function addCrab(parent: Instance, spot: CFrame)
	addPuff(parent, spot * CFrame.new(0, 0.6, 0), Vector3.new(1.7, 0.9, 1.2), CRAB)
	for _, side in { -1, 1 } do
		addPuff(parent, spot * CFrame.new(side * 1.1, 0.95, -0.4), Vector3.new(0.7, 0.8, 0.5), CRAB)
		addPuff(parent, spot * CFrame.new(side * 0.3, 1.15, -0.4), Vector3.one * 0.32, WHITE)
		addPuff(parent, spot * CFrame.new(side * 0.3, 1.15, -0.54), Vector3.one * 0.16, DARK)
		for leg = -1, 1 do
			addPuff(
				parent,
				spot * CFrame.new(side * 0.9, 0.25, leg * 0.35),
				Vector3.new(0.7, 0.2, 0.2),
				CRAB
			)
		end
	end
end

local function addFish(parent: Instance, spot: CFrame, color: Color3)
	addPuff(parent, spot, Vector3.new(1.8, 0.8, 0.45), color)
	addPuff(
		parent,
		spot * CFrame.new(1, 0, 0) * CFrame.Angles(0, 0, 0.8),
		Vector3.new(0.6, 0.6, 0.2),
		color:Lerp(WHITE, 0.3)
	)
	addPuff(parent, spot * CFrame.new(-0.55, 0.12, -0.2), Vector3.one * 0.18, DARK)
end

local function addLoaf(parent: Instance, spot: CFrame)
	addPuff(parent, spot * CFrame.new(0, 0.55, 0), Vector3.new(2.1, 1.2, 1.4), CRUST)
	for slash = -1, 1 do
		addPuff(
			parent,
			spot * CFrame.new(slash * 0.5, 1.02, 0) * CFrame.Angles(0, 0.4, 0),
			Vector3.new(0.18, 0.2, 0.9),
			WHITE
		)
	end
end

local function addFortuneCookie(parent: Instance, spot: CFrame)
	for _, side in { -1, 1 } do
		addPuff(
			parent,
			spot * CFrame.new(side * 0.42, 0.5, 0) * CFrame.Angles(0, 0, side * 0.55),
			Vector3.new(0.9, 1.3, 0.8),
			COOKIE
		)
	end
	addBlock(
		parent,
		spot * CFrame.new(0.9, 0.3, -0.3) * CFrame.Angles(0, 0.3, 0.1),
		Vector3.new(1.3, 0.06, 0.32),
		WHITE
	)
end

local function addCableCar(parent: Instance, spot: CFrame, color: Color3)
	addBlock(parent, spot * CFrame.new(0, 0.55, 0), Vector3.new(2.4, 0.7, 1), color)
	addBlock(parent, spot * CFrame.new(0, 1.1, 0), Vector3.new(1.4, 0.6, 0.9), WHITE)
	addBlock(parent, spot * CFrame.new(0, 1.5, 0), Vector3.new(2.6, 0.2, 1.1), color)
	for _, x in { -0.8, 0.8 } do
		addPuff(parent, spot * CFrame.new(x, 0.2, 0), Vector3.new(0.4, 0.4, 1.1), DARK)
	end
end

--[[
	Puts one thing a city shop sells on a counter or table. Returns false for a
	shop from another map.
]]
function Module.addGoods(
	parent: Instance,
	spot: CFrame,
	kind: ShopKind,
	index: number,
	accent: Color3
): boolean
	if kind == "Skate" then
		addSkateboard(
			parent,
			spot * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 1.2, math.pi),
			pick(index)
		)
	elseif kind == "Seafood" then
		if index % 2 == 0 then
			addCrab(parent, spot)
		else
			addPuff(parent, spot * CFrame.new(0, 0.2, 0), Vector3.new(2.8, 0.7, 1.8), ICE)
			addFish(parent, spot * CFrame.new(0, 0.75, 0) * CFrame.Angles(0, 0.3, 0), FISH)
		end
	elseif kind == "Market" then
		addBlock(parent, spot * CFrame.new(0, 0.35, 0), Vector3.new(2.2, 0.7, 1.7), WOOD)
		for fruit = 0, 5 do
			local x = (fruit % 3 - 1) * 0.62
			local z = if fruit < 3 then -0.35 else 0.35
			addPuff(parent, spot * CFrame.new(x, 0.85, z), Vector3.one * 0.72, pick(index))
		end
	elseif kind == "Sourdough" then
		addLoaf(parent, spot)
	elseif kind == "Fortune" then
		addFortuneCookie(parent, spot)
	elseif kind == "Chocolate" then
		addBlock(parent, spot * CFrame.new(0, 0.2, 0), Vector3.new(2, 0.4, 2), accent)
		for truffle = 0, 3 do
			addPuff(
				parent,
				spot * CFrame.new(truffle % 2 - 0.5, 0.6, truffle // 2 - 0.5),
				Vector3.one * 0.8,
				if truffle % 3 == 0 then COCOA else WHITE
			)
		end
	elseif kind == "Books" then
		for book = 0, 2 do
			addBlock(
				parent,
				spot * CFrame.new(0, 0.2 + book * 0.4, 0) * CFrame.Angles(0, book * 0.35, 0),
				Vector3.new(1.9, 0.36, 1.4),
				pick(index + book)
			)
		end
	elseif kind == "Trolley" then
		addCableCar(parent, spot, pick(index))
	else
		return false
	end
	return true
end

-- Three boards along a side wall, with things standing on them.
local function addShelves(parent: Instance, front: CFrame, side: number, kind: ShopKind)
	for row, height in SHELF_HEIGHTS do
		local shelf = front * CFrame.new(side * (WALL_X - 0.6), height, SHELF_Z)
		addBlock(parent, shelf, Vector3.new(1.3, 0.25, SHELF_LENGTH), WOOD)
		local count = if kind == "Books" then 12 elseif kind == "Sourdough" then 4 else 6
		for item = 1, count do
			local z = -SHELF_LENGTH / 2 + SHELF_LENGTH * (item - 0.5) / count
			local spot = shelf * CFrame.new(0, 0.12, z)
			local color = pick(item + row * 2)
			if kind == "Books" then
				local tall = 1.2 + (item * 7 + row) % 4 * 0.12
				addBlock(
					parent,
					spot * CFrame.new(0, tall / 2, 0),
					Vector3.new(0.9, tall, 0.52),
					color
				)
			elseif kind == "Sourdough" then
				addPuff(parent, spot * CFrame.new(0, 0.5, 0), Vector3.new(1.1, 1, 1.6), CRUST)
			elseif kind == "Chocolate" then
				addBlock(parent, spot * CFrame.new(0, 0.6, 0), Vector3.new(0.5, 1.2, 0.95), COCOA)
				addBlock(
					parent,
					spot * CFrame.new(0, 0.35, 0),
					Vector3.new(0.56, 0.7, 1),
					if item % 2 == 0 then GOLD else color
				)
			else
				Shapes.column("Can", 0.8, 1.1, spot * CFrame.new(0, 0.55, 0), color).Parent = parent
				Shapes.column("Label", 0.84, 0.4, spot * CFrame.new(0, 0.55, 0), WHITE).Parent =
					parent
			end
		end
	end
end

local function addFishTank(parent: Instance, front: CFrame, side: number)
	local tank = front * CFrame.new(side * (WALL_X - 0.8), 4.6, SHELF_Z)
	addBlock(parent, tank * CFrame.new(0, -3, 0), Vector3.new(1.8, 3, SHELF_LENGTH), WOOD)
	local water = addBlock(parent, tank, Vector3.new(1.6, 3.4, SHELF_LENGTH - 0.2), FISH)
	water.Material = Enum.Material.Glass
	water.Transparency = 0.45
	addBlock(parent, tank * CFrame.new(0, 1.8, 0), Vector3.new(1.8, 0.3, SHELF_LENGTH), WOOD)
	for index = 0, 3 do
		addFish(
			parent,
			tank
				* CFrame.new(-side * 0.3, index % 2 * 1.4 - 0.7, index * 1.6 - 2.4)
				* CFrame.Angles(0, math.rad(90), 0),
			pick(index)
		)
	end
end

--[[
	Dresses both side walls of a city shop. Returns false for a shop from another
	map.
]]
function Module.addWallDecor(
	parent: Instance,
	front: CFrame,
	kind: ShopKind,
	accent: Color3
): boolean
	for _, side in { -1, 1 } do
		if kind == "Skate" then
			for board = 0, 3 do
				addSkateboard(
					parent,
					front
						* CFrame.new(side * (WALL_X - 0.4), 5.6, 4 + board * 1.9)
						* CFrame.Angles(math.rad(90), 0, 0)
						* CFrame.Angles(0, 0, math.rad(side * 90)),
					pick(board + side)
				)
			end
		elseif kind == "Seafood" then
			addFishTank(parent, front, side)
		elseif
			kind == "Market"
			or kind == "Sourdough"
			or kind == "Chocolate"
			or kind == "Books"
		then
			addShelves(parent, front, side, kind)
		elseif kind == "Fortune" then
			for lantern = 0, 2 do
				local spot = front * CFrame.new(side * (WALL_X - 1.6), 8.6, 3.6 + lantern * 3)
				addPuff(parent, spot, Vector3.new(1.9, 1.7, 1.9), LANTERN)
				Shapes.column("LanternCap", 0.9, 1.9, spot, GOLD).Parent = parent
				addPuff(parent, spot * CFrame.new(0, -1.4, 0), Vector3.new(0.3, 1, 0.3), GOLD)
			end
		elseif kind == "Trolley" then
			local hub = front
				* CFrame.new(side * (WALL_X - 0.3), 5.4, SHELF_Z)
				* CFrame.Angles(0, 0, math.rad(90))
			Shapes.column("Wheel", 6, 0.5, hub, DARK).Parent = parent
			Shapes.column("WheelFace", 5, 0.6, hub, accent).Parent = parent
			for spoke = 0, 2 do
				addBlock(
					parent,
					hub * CFrame.Angles(0, spoke * math.pi / 3, 0),
					Vector3.new(5, 0.7, 0.4),
					GOLD
				)
			end
			addPuff(parent, hub, Vector3.new(1.4, 0.9, 1.4), GOLD)
		else
			return false
		end
	end
	return true
end

return Module

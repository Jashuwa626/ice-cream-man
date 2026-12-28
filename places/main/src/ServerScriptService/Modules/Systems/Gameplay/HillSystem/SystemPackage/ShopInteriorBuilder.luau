--!strict

const CityShopBuilder = require("./CityShopBuilder")
const HillLayout = require("./HillLayout")
const HillTypes = require("./HillTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

type HillTheme = HillTypes.HillTheme
type ShopKind = HillTypes.ShopKind

const COUNTER_Z = 13
const COUNTER_HEIGHT = 3.4
-- Room to slip past the counter, where the back wall hides a secret.
const EXIT_GAP = 6
const TILE_COLUMNS = 6
const TILE_ROWS = 4
const TABLE_X = 7.2
const TABLE_Z = 6

const WHITE = Color3.fromRGB(255, 252, 244)
const CREAM = Color3.fromRGB(255, 232, 184)
const DOUGH = Color3.fromRGB(236, 176, 100)
const CHEESE = Color3.fromRGB(255, 214, 92)
const TOMATO = Color3.fromRGB(222, 64, 52)
const FROSTING = Color3.fromRGB(255, 132, 180)
const CHOCOLATE = Color3.fromRGB(112, 66, 46)
const STEEL = Color3.fromRGB(196, 206, 222)
const GREEN = Color3.fromRGB(84, 170, 84)
const SCREEN = Color3.fromRGB(120, 226, 236)
const DARK = Color3.fromRGB(56, 44, 62)

const MENUS: { [ShopKind]: string } = {
	Pizza = "TODAY: PIZZA\nTOMORROW: PIZZA",
	Bakery = "DONUTS\nCUPCAKES\nMORE DONUTS",
	Surf = "BOARDS\nWAX\nGOOFY SHORTS",
	Toys = "BEARS\nBALLS\nBIGGER BEARS",
	Arcade = "HIGH SCORE\nMOM 999999",
	Flowers = "ROSES\nDAISIES\nONE CACTUS",
	Records = "ROCK\nPOP\nSEAGULL NOISES",
	Smoothies = "MANGO\nBERRY\nMYSTERY",
	Skate = "BOARDS\nHELMETS\nBAND-AIDS",
	Seafood = "CRAB\nCLAMS\nFISH STICKS",
	Market = "APPLES\nSOUP\n1 PICKLE",
	Sourdough = "BREAD\nMORE BREAD\nTOAST",
	Fortune = "YOU WILL\nRUN UP A HILL",
	Chocolate = "DARK\nMILK\nEVEN MORE",
	Books = "PLEASE\nHIDE QUIETLY",
	Trolley = "NEXT CAR:\nDING DING",
}

local Module = {}

local function addSolid(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Shapes.block("Furniture", size, cframe, color)
	part.CanCollide = true
	part.CanQuery = true
	part.Parent = parent
	return part
end

local function addPizza(parent: Instance, spot: CFrame)
	Shapes.column("Crust", 3, 0.3, spot * CFrame.new(0, 0.15, 0), DOUGH).Parent = parent
	Shapes.column("Cheese", 2.5, 0.12, spot * CFrame.new(0, 0.34, 0), CHEESE).Parent = parent
	for slice = 1, 6 do
		local offset = CFrame.Angles(0, slice * math.pi / 3, 0) * CFrame.new(0.8, 0.42, 0)
		Shapes.column("Topping", 0.5, 0.08, spot * offset, TOMATO).Parent = parent
	end
end

local function addDonut(parent: Instance, spot: CFrame, icing: Color3)
	for piece = 1, 8 do
		local offset = CFrame.Angles(0, piece * math.pi / 4, 0) * CFrame.new(0.7, 0.35, 0)
		Shapes.puff("Dough", Vector3.new(0.9, 0.7, 0.9), spot * offset, DOUGH).Parent = parent
		Shapes.puff(
			"Icing",
			Vector3.new(0.86, 0.5, 0.86),
			spot * offset * CFrame.new(0, 0.18, 0),
			icing
		).Parent =
			parent
	end
end

local function addCupcake(parent: Instance, spot: CFrame, icing: Color3)
	Shapes.column("Cup", 0.9, 0.8, spot * CFrame.new(0, 0.4, 0), CHOCOLATE).Parent = parent
	Shapes.puff("Icing", Vector3.new(1.3, 1, 1.3), spot * CFrame.new(0, 1, 0), icing).Parent =
		parent
	Shapes.puff("Cherry", Vector3.one * 0.4, spot * CFrame.new(0, 1.6, 0), TOMATO).Parent = parent
end

local function addBear(parent: Instance, spot: CFrame, fur: Color3)
	local function addPuff(size: Vector3, offset: Vector3, color: Color3)
		Shapes.puff("Bear", size, spot * CFrame.new(offset), color).Parent = parent
	end
	addPuff(Vector3.new(1.5, 1.6, 1.3), Vector3.new(0, 0.8, 0), fur)
	addPuff(Vector3.new(1.4, 1.3, 1.2), Vector3.new(0, 2, 0), fur)
	addPuff(Vector3.new(0.7, 0.5, 0.4), Vector3.new(0, 1.8, -0.55), CREAM)
	for _, side in { -1, 1 } do
		addPuff(Vector3.one * 0.55, Vector3.new(side * 0.55, 2.6, 0), fur)
		addPuff(Vector3.new(0.6, 0.6, 1), Vector3.new(side * 0.5, 0.25, -0.6), fur)
		addPuff(Vector3.one * 0.18, Vector3.new(side * 0.28, 2.2, -0.58), DARK)
	end
end

local function addBouquet(parent: Instance, spot: CFrame, index: number)
	Shapes.column("Bucket", 1.5, 1.4, spot * CFrame.new(0, 0.7, 0), STEEL).Parent = parent
	for flower = 1, 6 do
		local lean = spot * CFrame.Angles(0, flower * math.pi / 3, 0)
		local color = Color3.fromHSV((index * 0.23 + flower * 0.09) % 1, 0.55, 1)
		Shapes.column("Stalk", 0.15, 1.6, lean * CFrame.new(0.45, 1.8, 0), GREEN).Parent = parent
		Shapes.puff("Petals", Vector3.new(0.9, 0.6, 0.9), lean * CFrame.new(0.55, 2.6, 0), color).Parent =
			parent
		Shapes.puff("Eye", Vector3.one * 0.35, lean * CFrame.new(0.55, 2.9, 0), CHEESE).Parent =
			parent
	end
end

-- An arcade cabinet with a glowing screen, facing the middle of the room.
local function addCabinet(parent: Instance, spot: CFrame, color: Color3)
	Shapes.block("Cabinet", Vector3.new(2.6, 6.4, 2.4), spot * CFrame.new(0, 3.2, 0), color).Parent =
		parent
	Shapes.block("Panel", Vector3.new(2.6, 0.5, 1.4), spot * CFrame.new(0, 3, -1.5), DARK).Parent =
		parent
	Shapes.puff("Stick", Vector3.new(0.4, 0.9, 0.4), spot * CFrame.new(-0.6, 3.6, -1.5), TOMATO).Parent =
		parent
	local screen = Shapes.block(
		"Screen",
		Vector3.new(2.1, 1.7, 0.2),
		spot * CFrame.new(0, 4.5, -1.2) * CFrame.Angles(math.rad(12), 0, 0),
		SCREEN
	)
	screen.Material = Enum.Material.Neon
	screen.Parent = parent
	Shapes.block("Marquee", Vector3.new(2.8, 0.9, 0.6), spot * CFrame.new(0, 6.1, -1.2), CHEESE).Parent =
		parent
end

local function addGoods(
	parent: Instance,
	spot: CFrame,
	kind: ShopKind,
	index: number,
	accent: Color3
)
	if CityShopBuilder.addGoods(parent, spot, kind, index, accent) then
		return
	elseif kind == "Pizza" then
		addPizza(parent, spot)
	elseif kind == "Bakery" and index % 2 == 0 then
		addCupcake(parent, spot, if index % 4 == 0 then FROSTING else WHITE)
	elseif kind == "Bakery" then
		addDonut(parent, spot, if index % 4 == 1 then FROSTING else CHOCOLATE)
	elseif kind == "Toys" and index % 2 == 0 then
		Shapes.puff("Ball", Vector3.one * 1.6, spot * CFrame.new(0, 0.8, 0), accent).Parent = parent
		Shapes.puff("Stripe", Vector3.new(1.65, 0.5, 1.65), spot * CFrame.new(0, 0.8, 0), WHITE).Parent =
			parent
	elseif kind == "Toys" then
		addBear(parent, spot, if index % 4 == 1 then DOUGH else FROSTING)
	elseif kind == "Flowers" then
		addBouquet(parent, spot, index)
	elseif kind == "Records" then
		for disc, color in { DARK, accent } do
			Shapes.column(
				"Record",
				2.6 - disc * 0.9,
				0.12 + disc * 0.04,
				spot * CFrame.new(0, 0.1, 0),
				color
			).Parent =
				parent
		end
	elseif kind == "Smoothies" or kind == "Arcade" then
		Shapes.column(
			"Cup",
			0.9,
			1.6,
			spot * CFrame.new(0, 0.8, 0),
			if index % 2 == 0 then FROSTING else CHEESE
		).Parent =
			parent
		Shapes.puff("Foam", Vector3.new(1.1, 0.7, 1.1), spot * CFrame.new(0, 1.6, 0), WHITE).Parent =
			parent
		Shapes.column(
			"Straw",
			0.18,
			1.6,
			spot * CFrame.new(0.2, 2.2, 0) * CFrame.Angles(0, 0, -0.25),
			TOMATO
		).Parent =
			parent
	else
		Shapes.puff("Shell", Vector3.new(1.3, 0.6, 1.1), spot * CFrame.new(0, 0.3, 0), FROSTING).Parent =
			parent
		Shapes.column("Wax", 0.8, 0.6, spot * CFrame.new(1.2, 0.3, 0.3), accent).Parent = parent
	end
end

local function addFloorTiles(parent: Instance, front: CFrame, color: Color3)
	local width = HillLayout.CubbyHalfLength * 2 - 2
	local tile = Vector3.new(width / TILE_COLUMNS, 0.1, (COUNTER_Z - 2) / TILE_ROWS)
	for column = 1, TILE_COLUMNS do
		for row = 1, TILE_ROWS do
			if (column + row) % 2 == 0 then
				local x = -width / 2 + tile.X * (column - 0.5)
				local z = 2 + tile.Z * (row - 0.5)
				Shapes.block("Tile", tile, front * CFrame.new(x, 0.02, z), color).Parent = parent
			end
		end
	end
end

local function addTable(
	parent: Instance,
	spot: CFrame,
	kind: ShopKind,
	index: number,
	accent: Color3
)
	local stem = Shapes.column("TableStem", 0.7, 2.6, spot * CFrame.new(0, 1.3, 0), STEEL)
	stem.Parent = parent
	Shapes.column("TableFoot", 2, 0.25, spot * CFrame.new(0, 0.13, 0), STEEL).Parent = parent
	local top = Shapes.column("TableTop", 4.4, 0.4, spot * CFrame.new(0, 2.75, 0), WHITE)
	top.CanCollide = true
	top.CanQuery = true
	top.Parent = parent
	Shapes.column("TableRim", 4.7, 0.22, spot * CFrame.new(0, 2.7, 0), accent).Parent = parent
	for _, side in { -1, 1 } do
		local stool = spot * CFrame.new(0, 0, side * 3)
		Shapes.column("StoolLeg", 0.4, 1.6, stool * CFrame.new(0, 0.8, 0), STEEL).Parent = parent
		Shapes.block("StoolSeat", Vector3.new(1.7, 0.4, 1.7), stool * CFrame.new(0, 1.8, 0), accent).Parent =
			parent
	end
	addGoods(parent, spot * CFrame.new(0, 2.95, 0), kind, index, accent)
end

local function addCounter(
	parent: Instance,
	front: CFrame,
	kind: ShopKind,
	accent: Color3,
	exitSide: number
)
	local half = HillLayout.CubbyHalfLength - 1
	local left = if exitSide < 0 then EXIT_GAP - half else -half
	local right = if exitSide > 0 then half - EXIT_GAP else half
	local middle = (left + right) / 2
	local width = right - left
	addSolid(
		parent,
		Vector3.new(width, COUNTER_HEIGHT, 2),
		front * CFrame.new(middle, COUNTER_HEIGHT / 2, COUNTER_Z),
		accent
	)
	Shapes.block(
		"CounterTop",
		Vector3.new(width + 0.2, 0.4, 2.8),
		front * CFrame.new(middle, COUNTER_HEIGHT + 0.2, COUNTER_Z - 0.2),
		WHITE
	).Parent =
		parent
	Shapes.block(
		"CounterKick",
		Vector3.new(width, 0.5, 2.2),
		front * CFrame.new(middle, 0.25, COUNTER_Z),
		DARK
	).Parent =
		parent
	-- Nobody hops over into the kitchen.
	local guard = addSolid(
		parent,
		Vector3.new(width, 9, 0.4),
		front * CFrame.new(middle, COUNTER_HEIGHT + 4.5, COUNTER_Z + 0.6),
		WHITE
	)
	guard.Transparency = 1
	guard.CastShadow = false

	for good = 0, 2 do
		local x = left + 2.4 + good * (width - 7.5) / 2
		addGoods(
			parent,
			front * CFrame.new(x, COUNTER_HEIGHT + 0.4, COUNTER_Z - 0.3),
			kind,
			good + 1,
			accent
		)
	end
	local till = front * CFrame.new(right - 1.8, COUNTER_HEIGHT + 0.4, COUNTER_Z)
	Shapes.block("Till", Vector3.new(2, 0.9, 1.6), till * CFrame.new(0, 0.45, 0), DARK).Parent =
		parent
	Shapes.block(
		"TillScreen",
		Vector3.new(1.4, 0.9, 0.25),
		till * CFrame.new(0, 1.4, 0) * CFrame.Angles(math.rad(-15), 0, 0),
		Color3.fromRGB(150, 236, 190)
	).Parent =
		parent
end

local function addBackWall(
	parent: Instance,
	front: CFrame,
	kind: ShopKind,
	accent: Color3,
	exitSide: number,
	hasKitchenDoors: boolean
)
	local wall = front * CFrame.new(0, 0, HillLayout.CubbyDepth - 1)
	Trim.sign(
		parent,
		wall,
		Vector2.new(exitSide * -4.5, 7.6),
		Vector2.new(8, 4),
		MENUS[kind],
		DARK,
		WHITE
	)
	if not hasKitchenDoors then
		return
	end
	-- Kitchen doors, which runners push right through.
	for _, side in { -1, 1 } do
		local x = exitSide * HillLayout.BackExitOffset + side * 1.35
		Trim.strip(parent, wall, Vector2.new(x, 3.6), Vector3.new(2.6, 7.2, 0.35), STEEL)
		local porthole = Shapes.block(
			"Porthole",
			Vector3.new(0.5, 1.5, 1.5),
			wall * CFrame.new(x, 5, -0.2) * CFrame.Angles(0, math.rad(90), 0),
			CHEESE
		)
		porthole.Shape = Enum.PartType.Cylinder
		porthole.Parent = parent
	end
	Trim.strip(
		parent,
		wall,
		Vector2.new(exitSide * HillLayout.BackExitOffset, 7.6),
		Vector3.new(6.2, 0.6, 0.7),
		accent
	)
end

local function addWallDecor(parent: Instance, front: CFrame, kind: ShopKind, accent: Color3)
	local half = HillLayout.CubbyHalfLength - 1
	local isDressed = CityShopBuilder.addWallDecor(parent, front, kind, accent)
	for _, side in { -1, 1 } do
		if isDressed then
			break
		elseif kind == "Surf" then
			for board = 0, 1 do
				local spot = front
					* CFrame.new(side * (half - 0.5), 4.6, 9 + board * 2.4)
					* CFrame.Angles(0, 0, math.rad(side * -6))
				local color = if board == 0 then accent else CHEESE
				Shapes.block("Surfboard", Vector3.new(0.35, 8, 1.9), spot, color).Parent = parent
				Shapes.block("Stripe", Vector3.new(0.45, 8, 0.35), spot, WHITE).Parent = parent
			end
		else
			for frame = 0, 1 do
				local spot = front * CFrame.new(side * (half - 0.05), 6.4, 5 + frame * 5)
				Shapes.block("Frame", Vector3.new(0.3, 3, 2.6), spot, WHITE).Parent = parent
				Shapes.block("Picture", Vector3.new(0.4, 2.4, 2), spot, accent).Parent = parent
				Shapes.puff("Scoop", Vector3.new(0.6, 1.2, 1.2), spot, CREAM).Parent = parent
			end
		end
	end
	for _, x in { -5, 5 } do
		local lamp = front * CFrame.new(x, 10, 6.5)
		Shapes.column("Cord", 0.15, 3, lamp * CFrame.new(0, 1.2, 0), DARK).Parent = parent
		Shapes.cone("Shade", 2.6, 1.3, lamp, accent).Parent = parent
		local bulb = Shapes.block("Bulb", Vector3.one * 0.7, lamp * CFrame.new(0, -0.6, 0), CREAM)
		bulb.Material = Enum.Material.Neon
		local light = Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 0.7
		light.Color = CREAM
		light.Parent = bulb
		bulb.Parent = parent
	end
end

--[[
	Furnishes the front room of a shop. Its middle stays clear, so nobody snags
	on a chair with the truck behind them.
]]
function Module.furnish(
	parent: Instance,
	front: CFrame,
	kind: ShopKind,
	accent: Color3,
	exitSide: number,
	hasKitchenDoors: boolean,
	theme: HillTheme
)
	addFloorTiles(parent, front, theme.HutFloor.Color:Lerp(WHITE, 0.55))
	addCounter(parent, front, kind, accent, exitSide)
	addBackWall(parent, front, kind, accent, exitSide, hasKitchenDoors)
	addWallDecor(parent, front, kind, accent)
	if kind == "Arcade" then
		for _, side in { -1, 1 } do
			for machine = 0, 2 do
				local spot = front * CFrame.new(side * 8.6, 0, 4 + machine * 2.9)
				addCabinet(
					parent,
					spot * CFrame.Angles(0, math.rad(side * 90), 0),
					if machine % 2 == 0 then accent else FROSTING
				)
			end
		end
		return
	end
	for index, side in { -1, 1 } do
		addTable(parent, front * CFrame.new(side * TABLE_X, 0, TABLE_Z), kind, index, accent)
	end
end

return Module

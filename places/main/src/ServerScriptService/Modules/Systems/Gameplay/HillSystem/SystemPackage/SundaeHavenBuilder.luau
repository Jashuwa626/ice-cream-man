--!strict

const HavenKit = require("./HavenKit")
const HavenShell = require("./HavenShell")
const HavenTreats = require("./HavenTreats")
const HillLayout = require("./HillLayout")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const TreatBuilder = require("./TreatBuilder")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

type Kit = HavenKit.Kit

type Facade = "Lattice" | "Stripes" | "Bars" | "Sprinkles" | "Panels"
type Roof = "Gable" | "Tiers" | "Scoop" | "Slab"

-- A shop made of what it serves: dark walls, with bright icing over them.
type Plan = {
	Name: string,
	Wall: Color3,
	Detail: Color3,
	Icing: Color3,
	Facade: Facade,
	Roof: Roof,
}

const CREAM = Color3.fromRGB(255, 244, 226)
const WAFFLE = Color3.fromRGB(214, 154, 92)
const WAFFLE_DARK = Color3.fromRGB(164, 106, 62)
const COCOA = Color3.fromRGB(84, 50, 44)
const COCOA_LIGHT = Color3.fromRGB(116, 72, 58)
const GLOW = Color3.fromRGB(255, 214, 150)
const ROSE = Color3.fromRGB(240, 132, 168)
const MINT = Color3.fromRGB(142, 220, 196)
const LILAC = Color3.fromRGB(182, 156, 232)

const PLANS: { Plan } = {
	{
		Name = "THE COZY CONE",
		Wall = WAFFLE,
		Detail = WAFFLE_DARK,
		Icing = Color3.fromRGB(250, 176, 200),
		Facade = "Lattice",
		Roof = "Scoop",
	},
	{
		Name = "POPSICLE PARLOR",
		Wall = Color3.fromRGB(46, 104, 108),
		Detail = MINT,
		Icing = CREAM,
		Facade = "Stripes",
		Roof = "Slab",
	},
	{
		Name = "PUDDING PANTRY",
		Wall = COCOA,
		Detail = COCOA_LIGHT,
		Icing = Color3.fromRGB(236, 176, 96),
		Facade = "Bars",
		Roof = "Tiers",
	},
	{
		Name = "HOLE LOTTA DONUTS",
		Wall = Color3.fromRGB(122, 52, 82),
		Detail = CREAM,
		Icing = ROSE,
		Facade = "Sprinkles",
		Roof = "Slab",
	},
	{
		Name = "LAYER CAKE LODGE",
		Wall = Color3.fromRGB(246, 222, 200),
		Detail = Color3.fromRGB(206, 78, 116),
		Icing = Color3.fromRGB(206, 78, 116),
		Facade = "Panels",
		Roof = "Tiers",
	},
	{
		Name = "SHAKE SHACKLE",
		Wall = Color3.fromRGB(72, 54, 112),
		Detail = LILAC,
		Icing = Color3.fromRGB(240, 232, 255),
		Facade = "Stripes",
		Roof = "Gable",
	},
	{
		Name = "MACARON MANOR",
		Wall = Color3.fromRGB(92, 64, 84),
		Detail = MINT,
		Icing = ROSE,
		Facade = "Panels",
		Roof = "Gable",
	},
	{
		Name = "LAST SPOON INN",
		Wall = Color3.fromRGB(58, 40, 46),
		Detail = Color3.fromRGB(226, 176, 84),
		Icing = CREAM,
		Facade = "Bars",
		Roof = "Scoop",
	},
}
const TOP = HavenShell.WallHeight
const LENGTH = HillLayout.CubbyHalfLength * 2
const DEPTH = HillLayout.CubbyDepth
const PILLARS = 8
const PILLAR_WIDTH = 1.5
const ISLAND_HEIGHT = 9

local Module = {}

local block = HavenKit.block

-- Pieces on the front, clear of the windows and the door.
local function addFacade(kit: Kit, plan: Plan)
	local parent, front = kit.Parent, kit.Front
	local middle = (HillLayout.DoorWidth + HavenShell.PanelWidth) / 2
	for _, side in { -1, 1 } do
		if plan.Facade == "Lattice" then
			for slat = -2, 2 do
				for _, lean in { -1, 1 } do
					block(
						kit,
						Vector3.new(0.35, 4.4, 0.4),
						CFrame.new(side * middle + slat * 1.7, 9.9, -0.1)
							* CFrame.Angles(0, 0, lean * 0.7),
						plan.Detail
					)
				end
			end
		elseif plan.Facade == "Stripes" then
			for stripe = 0, 3 do
				local x = side * middle + (stripe - 1.5) * 2.1
				Trim.strip(parent, front, Vector2.new(x, 10), Vector3.new(1, 4, 0.3), plan.Detail)
				Trim.strip(
					parent,
					front,
					Vector2.new(x, 1.3),
					Vector3.new(1, 2.6, 0.3),
					plan.Detail
				)
			end
		elseif plan.Facade == "Bars" then
			for column = 0, 2 do
				for row = 0, 1 do
					local center = Vector2.new(side * middle + (column - 1) * 2.6, 8.9 + row * 1.9)
					Trim.strip(parent, front, center, Vector3.new(2.3, 1.6, 0.5), plan.Detail)
				end
				Trim.strip(
					parent,
					front,
					Vector2.new(side * middle + (column - 1) * 2.6, 1.2),
					Vector3.new(2.3, 2, 0.5),
					plan.Detail
				)
			end
		elseif plan.Facade == "Sprinkles" then
			for sprinkle = 1, 14 do
				local isHigh = sprinkle % 2 == 0
				local x = side * middle + (sprinkle * 0.618 % 1 - 0.5) * 7
				local y = if isHigh
					then 8.6 + sprinkle * 0.37 % 1 * 2.6
					else 0.6 + sprinkle * 0.37 % 1 * 1.6
				block(
					kit,
					Vector3.new(0.3, 0.95, 0.3),
					CFrame.new(x, y, -0.1) * CFrame.Angles(0, 0, sprinkle * 1.9),
					({ CREAM, MINT, ROSE, GLOW })[sprinkle % 4 + 1]
				)
			end
		else
			for _, y in { 0.5, 2.3, 8.6, 10.6 } do
				Trim.strip(
					parent,
					front,
					Vector2.new(side * middle, y),
					Vector3.new(HavenShell.PanelWidth, 0.6, 0.5),
					plan.Detail
				)
			end
		end
		for _, height in { HavenShell.SillHeight, HavenShell.WindowTop } do
			Trim.strip(
				parent,
				front,
				Vector2.new(side * middle, height),
				Vector3.new(HavenShell.PanelWidth, 0.5, 0.8),
				CREAM
			)
		end
		for band = 0, 5 do
			block(
				kit,
				Vector3.new(1.3, TOP / 6, 1.3),
				CFrame.new(side * (LENGTH / 2 - 0.2), (band + 0.5) * TOP / 6, 0),
				if band % 2 == 0 then plan.Icing else CREAM
			)
		end
	end
end

-- Returns how high the roof's middle is, for the treat on top.
local function addRoof(kit: Kit, plan: Plan): number
	local parent = kit.Parent
	Trim.icing(parent, kit.Front * CFrame.new(0, TOP + 0.6, -0.5), LENGTH, 3, plan.Icing)
	block(
		kit,
		Vector3.new(LENGTH + 1.6, 1, DEPTH + 1.4),
		CFrame.new(0, TOP + 1.3, DEPTH / 2 - 0.4),
		plan.Icing
	)
	if plan.Roof == "Gable" then
		for _, side in { -1, 1 } do
			local slope = Shapes.wedge(
				"Decor",
				Vector3.new(DEPTH, 6, LENGTH / 2),
				kit.Front
					* CFrame.new(side * LENGTH / 4, TOP + 4.8, DEPTH / 2)
					* CFrame.Angles(0, -side * math.pi / 2, 0)
					* CFrame.Angles(0, math.pi, 0),
				plan.Wall
			)
			slope.Parent = parent
			block(
				kit,
				Vector3.new(13, 0.7, DEPTH + 2),
				CFrame.new(side * (LENGTH / 4 + 0.2), TOP + 5.1, DEPTH / 2)
					* CFrame.Angles(0, 0, -side * 0.5),
				plan.Icing
			)
		end
		return TOP + 7.4
	elseif plan.Roof == "Tiers" then
		for tier = 1, 2 do
			local shrink = tier * 4.4
			block(
				kit,
				Vector3.new(LENGTH - shrink, 2.4, DEPTH - shrink),
				CFrame.new(0, TOP + tier * 2.9, DEPTH / 2),
				plan.Wall
			)
			Trim.icing(
				parent,
				kit.Front * CFrame.new(0, TOP + tier * 2.9 + 1.3, shrink / 2 - 0.3),
				LENGTH - shrink,
				1.6,
				plan.Icing
			)
			block(
				kit,
				Vector3.new(LENGTH - shrink + 0.8, 0.6, DEPTH - shrink + 0.8),
				CFrame.new(0, TOP + tier * 2.9 + 1.5, DEPTH / 2),
				plan.Icing
			)
		end
		return TOP + 7.5
	elseif plan.Roof == "Scoop" then
		Shapes.puff(
			"Decor",
			Vector3.new(LENGTH - 5, 11, DEPTH - 3),
			kit.Front * CFrame.new(0, TOP + 1.8, DEPTH / 2),
			plan.Icing
		).Parent =
			parent
		return TOP + 6.6
	end
	return TOP + 1.8
end

-- The same few pieces of a parlor, arranged and colored by the shop.
local function furnish(kit: Kit, plan: Plan)
	local index = kit.Cubby.Index
	local treat = HavenTreats.getTreat("SundaeSummit", index)
	-- The counter stands on the side without the way out.
	local side = -math.sign(HillLayout.getBackExitX(kit.Cubby))
	local counter = CFrame.new(side * 7.4, 0, 9)
	block(kit, Vector3.new(2.6, 3, 9), counter * CFrame.new(0, 1.5, 0), plan.Detail)
	block(kit, Vector3.new(3.2, 0.4, 9.6), counter * CFrame.new(0, 3.2, 0), CREAM)
	for tub = -1, 1 do
		local spot = counter * CFrame.new(0, 3.6, tub * 2.8)
		HavenKit.column(kit, 2, 0.7, spot, WAFFLE)
		TreatBuilder.build(
			kit.Parent,
			kit.Front * spot * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, side * math.pi / 2, 0),
			0.34,
			treat.Kind,
			treat.Colors
		)
	end
	for shelf = 0, 1 do
		block(kit, Vector3.new(1, 0.3, 8), CFrame.new(side * 9.4, 6 + shelf * 2.2, 9), WAFFLE_DARK)
		for jar = 0, 3 do
			HavenKit.column(
				kit,
				0.9,
				1.2,
				CFrame.new(side * 9.3, 6.7 + shelf * 2.2, 6 + jar * 2),
				({ ROSE, MINT, LILAC, GLOW })[(jar + shelf + index) % 4 + 1]
			)
		end
	end
	for seat = 0, 1 do
		local spot = CFrame.new(-side * 7.6, 0, 5.6 + seat * 5.4)
		HavenKit.column(kit, 0.5, 2.4, spot * CFrame.new(0, 1.2, 0), CREAM)
		HavenKit.column(kit, 3, 0.35, spot * CFrame.new(0, 2.5, 0), plan.Detail)
		for _, z in { -2.1, 2.1 } do
			HavenKit.column(kit, 1.5, 1.4, spot * CFrame.new(0, 0.7, z), WAFFLE)
			HavenKit.column(kit, 1.7, 0.35, spot * CFrame.new(0, 1.5, z), plan.Icing)
		end
	end
	for tile = 0, 7 do
		block(
			kit,
			Vector3.new(2.6, 0.08, 2.1),
			CFrame.new((tile % 2 - 0.5) * 2.6, 0.03, 1.2 + tile * 2.1),
			plan.Icing
		)
	end
	local lamp = HavenKit.column(kit, 2.2, 0.8, CFrame.new(0, 11, 9), GLOW)
	HavenKit.addLight(lamp, GLOW, 20)
	HavenKit.column(kit, 2.8, 0.3, CFrame.new(0, 11.5, 9), plan.Detail)
end

--[[
	Builds one of the ice cream shops of the summit. Each is made of what it sells.
]]
function Module.build(parent: Instance, cubby: HillLayout.Cubby)
	local plan = PLANS[(cubby.Index - 1) % #PLANS + 1]
	local kit: Kit = {
		Parent = parent,
		Front = HillLayout.getShopFront(cubby),
		Cubby = cubby,
		Random = Random.new(cubby.Index * 7),
	}
	HavenShell.buildRoom(parent, cubby, {
		WallColor = plan.Wall,
		FloorColor = COCOA_LIGHT,
		GlassColor = Color3.fromRGB(255, 214, 214),
		SecretColor = plan.Wall:Lerp(plan.Icing, 0.18),
		ExitColor = plan.Icing,
	})
	addFacade(kit, plan)
	Trim.arch(parent, kit.Front, {
		Width = HillLayout.DoorWidth,
		SpringHeight = 5.5,
		WallTop = TOP,
		Depth = 2,
		WallColor = plan.Wall,
		TrimColor = CREAM,
	})
	local top = addRoof(kit, plan)
	local treat = HavenTreats.getTreat("SundaeSummit", cubby.Index)
	TreatBuilder.build(
		parent,
		kit.Front * CFrame.new(0, top, DEPTH / 2 - 1),
		1.9,
		treat.Kind,
		treat.Colors
	)
	Trim.sign(
		parent,
		kit.Front * CFrame.new(0, 0, -1.6),
		Vector2.new(0, TOP + 1.2),
		Vector2.new(13, 2.4),
		plan.Name,
		COCOA,
		CREAM
	)
	furnish(kit, plan)
end

--[[
	Builds the haven in the middle of the road: a giant sundae on a table of
	striped canes. Runners slip in between them. The caller keeps trucks out.
]]
function Module.buildIsland(parent: Instance, island: HillLayout.Island)
	local middle = CFrame.new(HillLayout.toWorld(0, 0, island.Distance))
	local ring = island.Reach - PILLAR_WIDTH / 2
	local slope = HillLayout.HillCFrame * CFrame.new(0, 0, -island.Distance)
	Shapes.column("Table", island.Reach * 2.1, 0.5, slope * CFrame.new(0, 0.02, 0), ROSE).Parent =
		parent
	Shapes.column("Table", island.Reach * 1.8, 0.5, slope * CFrame.new(0, 0.05, 0), CREAM).Parent =
		parent
	for index = 1, PILLARS do
		local turn = CFrame.Angles(0, (index - 1) / PILLARS * math.pi * 2, 0)
		local pillar = Shapes.block(
			"Cane",
			Vector3.new(PILLAR_WIDTH, ISLAND_HEIGHT + 4, PILLAR_WIDTH),
			middle * turn * CFrame.new(ring, ISLAND_HEIGHT / 2 - 2, 0),
			CREAM
		)
		pillar.CanCollide = true
		pillar.CanQuery = true
		pillar.Parent = parent
		for band = 0, 3 do
			Shapes.block(
				"Stripe",
				Vector3.new(PILLAR_WIDTH + 0.14, 1.1, PILLAR_WIDTH + 0.14),
				middle * turn * CFrame.new(ring, 1 + band * 2.3, 0),
				Color3.fromRGB(206, 52, 84)
			).Parent =
				parent
		end
	end
	Shapes.column("Table", 18.6, 1.4, middle * CFrame.new(0, ISLAND_HEIGHT, 0), WAFFLE).Parent =
		parent
	Shapes.column("Table", 19.6, 0.6, middle * CFrame.new(0, ISLAND_HEIGHT + 0.9, 0), ROSE).Parent =
		parent
	for drip = 0, 13 do
		local length = 1 + drip * 0.618 % 1 * 2
		Shapes.block(
			"Drip",
			Vector3.new(2.4, length, 0.5),
			middle
				* CFrame.Angles(0, drip * math.pi / 7, 0)
				* CFrame.new(0, ISLAND_HEIGHT + 0.9 - length / 2, 9.6),
			ROSE
		).Parent =
			parent
	end
	TreatBuilder.build(
		parent,
		middle * CFrame.new(0, ISLAND_HEIGHT + 1.2, 0),
		2.7,
		"Sundae",
		{ ROSE, MINT, COCOA }
	)
	-- A glow on the floor shows from far down the road that somebody fits inside.
	local hearth = Shapes.column("Table", 4, 0.3, slope * CFrame.new(0, 0.25, 0), GLOW, {
		Material = Enum.Material.Neon,
	})
	hearth.Parent = parent
end

return Module

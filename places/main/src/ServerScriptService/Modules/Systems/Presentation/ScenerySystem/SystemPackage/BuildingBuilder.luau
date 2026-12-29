--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

export type BuildingPlan = {
	-- At the foot of the front door, looking out at the street.
	Front: CFrame,
	Width: number,
	Floors: number,
	Kind: "Shop" | "House",
	Wall: Color3,
	Trim: Color3,
	Accent: Color3,
	Sign: string?,
	Roof: "Flat" | "Tile" | "Gable",
	Icing: Color3?, -- melts over the top of the front
	WallMaterial: Enum.Material?, -- plaster unless told otherwise
	-- A column of windows that leans out over the street.
	HasBay: boolean?,
	-- Which end the door is at, left (-1) or right (1). On a slope, the higher one.
	DoorSide: number?,
	-- Leaves out the details nobody sees from the street.
	IsBackdrop: boolean?,
}

const DEPTH = 24
const GROUND_FLOOR_HEIGHT = 12
const UPPER_FLOOR_HEIGHT = 10
-- Reaches below the street, so a hill never shows the underside.
const FOUNDATION_DEPTH = 16
const BAY_REACH = 2.6
const BAY_WIDTH = 7

const GLASS = Color3.fromRGB(78, 98, 112)
const DARK = Color3.fromRGB(62, 56, 54)
const STONE = Color3.fromRGB(150, 144, 136)
const TILE = Color3.fromRGB(204, 116, 86)
const CREAM = Color3.fromRGB(226, 218, 202)
const BRASS = Color3.fromRGB(168, 138, 84)
const PLANTER = Color3.fromRGB(112, 134, 78)

local Module = {}

local function getHeight(plan: BuildingPlan): number
	return GROUND_FLOOR_HEIGHT + (plan.Floors - 1) * UPPER_FLOOR_HEIGHT
end

local function addShell(plan: BuildingPlan, parent: Instance)
	local height = getHeight(plan)
	local width = plan.Width
	Shapes.block(
		"Shell",
		Vector3.new(width, height + FOUNDATION_DEPTH, DEPTH),
		plan.Front * CFrame.new(0, (height - FOUNDATION_DEPTH) / 2, DEPTH / 2),
		plan.Wall,
		{ Material = plan.WallMaterial or Enum.Material.Plaster }
	).Parent =
		parent
	Trim.strip(
		parent,
		plan.Front,
		Vector2.new(0, 0.9 - FOUNDATION_DEPTH / 2),
		Vector3.new(width + 0.8, 1.8 + FOUNDATION_DEPTH, 0.5),
		STONE
	).Material =
		Enum.Material.Slate
	-- Square pilasters give every corner a clean edge.
	for _, side in { -1, 1 } do
		Shapes.block(
			"Corner",
			Vector3.new(1.4, height + FOUNDATION_DEPTH, 1.2),
			plan.Front * CFrame.new(side * width / 2, (height - FOUNDATION_DEPTH) / 2, 0.2),
			plan.Trim
		).Parent =
			parent
	end
	for floor = 1, plan.Floors - 1 do
		local y = GROUND_FLOOR_HEIGHT + (floor - 1) * UPPER_FLOOR_HEIGHT
		Trim.strip(parent, plan.Front, Vector2.new(0, y), Vector3.new(width, 0.7, 0.6), plan.Trim)
	end
end

local function addTileRoof(plan: BuildingPlan, height: number, parent: Instance)
	local width = plan.Width + 4
	local rise = 6
	local run = DEPTH / 2 + 2.5
	for _, side in { -1, 1 } do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "Roof"
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.Material = Enum.Material.ClayRoofTiles
		wedge.Color = TILE
		wedge.Size = Vector3.new(width, rise, run)
		wedge.CFrame = plan.Front
			* CFrame.new(0, height + rise / 2, DEPTH / 2 + side * run / 2)
			* CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
		wedge.Parent = parent
	end
	if plan.IsBackdrop then
		return
	end
	Trim.strip(
		parent,
		plan.Front,
		Vector2.new(0, height - 0.2),
		Vector3.new(plan.Width + 2, 1, 1.6),
		plan.Trim
	)
end

-- The pointed front of a painted lady, with a square attic window.
local function addGableRoof(plan: BuildingPlan, height: number, parent: Instance)
	local rise = plan.Width * 0.36
	if not plan.IsBackdrop then
		Trim.cornice(parent, plan.Front, plan.Width, height - 1.6, plan.Trim)
	end
	Trim.gable(
		parent,
		plan.Front,
		Vector3.new(plan.Width, rise, DEPTH),
		height,
		plan.Accent,
		plan.Trim
	)
	if plan.IsBackdrop then
		return
	end
	local center = Vector2.new(0, height + rise * 0.36)
	Trim.strip(parent, plan.Front, center, Vector3.new(rise * 0.46, rise * 0.4, 0.4), plan.Trim)
	Trim.strip(parent, plan.Front, center, Vector3.new(rise * 0.34, rise * 0.28, 0.6), GLASS)
end

local function addRoof(plan: BuildingPlan, parent: Instance)
	local height = getHeight(plan)
	if plan.Roof == "Tile" then
		addTileRoof(plan, height, parent)
		return
	end
	if plan.Roof == "Gable" then
		addGableRoof(plan, height, parent)
		return
	end
	Trim.cornice(parent, plan.Front, plan.Width, height, plan.Trim)
	if plan.IsBackdrop then
		return
	end
	-- A stepped block in the middle of the flat parapet.
	for step, width in { 0.42, 0.26 } do
		Trim.strip(
			parent,
			plan.Front,
			Vector2.new(0, height + 1.4 + step * 1.3),
			Vector3.new(plan.Width * width, 1.4, 1.2),
			if step == 1 then plan.Accent else plan.Trim
		)
	end
end

local function addPlanter(front: CFrame, center: Vector2, width: number, parent: Instance)
	Trim.strip(parent, front, center, Vector3.new(width, 0.9, 1.3), DARK)
	Trim.strip(
		parent,
		front,
		center + Vector2.new(0, 0.75),
		Vector3.new(width - 0.3, 0.8, 1.1),
		PLANTER
	).Material =
		Enum.Material.SmoothPlastic
end

local function addBay(plan: BuildingPlan, x: number, parent: Instance)
	local tall = getHeight(plan) - GROUND_FLOOR_HEIGHT
	Shapes.block(
		"Bay",
		Vector3.new(BAY_WIDTH, tall, BAY_REACH),
		plan.Front * CFrame.new(x, GROUND_FLOOR_HEIGHT + tall / 2, -BAY_REACH / 2),
		plan.Wall:Lerp(plan.Trim, 0.25)
	).Parent =
		parent
	for _, side in { -1, 1 } do
		Shapes.block(
			"BayCorner",
			Vector3.new(0.8, tall, 0.8),
			plan.Front
				* CFrame.new(x + side * BAY_WIDTH / 2, GROUND_FLOOR_HEIGHT + tall / 2, -BAY_REACH),
			plan.Trim
		).Parent =
			parent
	end
	local face = plan.Front * CFrame.new(0, 0, -BAY_REACH)
	for floor = 0, plan.Floors - 1 do
		Trim.strip(
			parent,
			face,
			Vector2.new(x, GROUND_FLOOR_HEIGHT + floor * UPPER_FLOOR_HEIGHT),
			Vector3.new(BAY_WIDTH + 0.8, 0.9, 0.7),
			plan.Accent
		)
	end
end

local function addUpperFloors(plan: BuildingPlan, parent: Instance)
	local columns = math.max(math.floor(plan.Width / 8), 2)
	local bayX = -plan.Width / 2 + plan.Width * 0.5 / columns
	if plan.HasBay then
		addBay(plan, bayX, parent)
	end
	for floor = 1, plan.Floors - 1 do
		local base = GROUND_FLOOR_HEIGHT + (floor - 1) * UPPER_FLOOR_HEIGHT
		for column = 1, columns do
			local x = -plan.Width / 2 + plan.Width * (column - 0.5) / columns
			local isBay = plan.HasBay == true and column == 1
			local face = if isBay then plan.Front * CFrame.new(0, 0, -BAY_REACH) else plan.Front
			Trim.window(parent, face, Vector2.new(x, base + 4.4), {
				Width = 3.4,
				Height = 4,
				IsArched = false,
				FrameColor = plan.Trim,
				GlassColor = GLASS,
			})
			if floor == 1 and plan.Kind == "Shop" and not isBay and not plan.IsBackdrop then
				addPlanter(plan.Front, Vector2.new(x, base + 1.7), 4.6, parent)
			end
		end
	end
end

local function addDoor(plan: BuildingPlan, x: number, parent: Instance)
	local front = plan.Front * CFrame.new(x, 0, 0)
	Trim.strip(parent, front, Vector2.new(0, 4), Vector3.new(5.8, 8, 0.35), plan.Trim)
	Trim.strip(parent, front, Vector2.new(0, 3), Vector3.new(4.4, 6, 0.5), plan.Accent)
	Trim.strip(parent, front, Vector2.new(0, 6.9), Vector3.new(4.4, 1.1, 0.5), GLASS)
	for _, height in { 1.6, 4 } do
		Trim.strip(
			parent,
			front,
			Vector2.new(0, height),
			Vector3.new(3, 1.7, 0.6),
			plan.Accent:Lerp(DARK, 0.25)
		)
	end
	Trim.strip(parent, front, Vector2.new(1.7, 3), Vector3.new(0.25, 0.9, 0.8), BRASS)
	Trim.strip(parent, front, Vector2.new(0, 0.2), Vector3.new(6.4, 0.5, 2.4), STONE)
end

local function addShopFront(plan: BuildingPlan, parent: Instance)
	local side = plan.DoorSide or 1
	local doorX = side * (plan.Width / 2 - 5)
	local windowWidth = plan.Width - 11
	local windowX = side * (1.8 + windowWidth / 2 - plan.Width / 2)
	addDoor(plan, doorX, parent)
	Trim.window(parent, plan.Front, Vector2.new(windowX, 4.6), {
		Width = windowWidth,
		Height = 4.6,
		IsArched = false,
		FrameColor = plan.Trim,
		GlassColor = GLASS,
	})
	Trim.awning(parent, plan.Front, Vector2.new(windowX, 8.6), windowWidth + 1.5, {
		plan.Accent,
		CREAM,
	})
	addPlanter(plan.Front, Vector2.new(windowX, 1.4), windowWidth, parent)
	if plan.Sign then
		Trim.sign(
			parent,
			plan.Front,
			Vector2.new(0, GROUND_FLOOR_HEIGHT - 1.4),
			Vector2.new(plan.Width - 6, 2.3),
			plan.Sign,
			plan.Accent,
			CREAM
		)
	end
end

local function addBalcony(plan: BuildingPlan, parent: Instance)
	local width = plan.Width - 4
	local y = GROUND_FLOOR_HEIGHT + 0.3
	local reach = 4
	Trim.strip(parent, plan.Front, Vector2.new(0, y), Vector3.new(width, 0.7, reach), plan.Trim)
	local edge = plan.Front * CFrame.new(0, 0, -reach + 0.4)
	Trim.strip(parent, edge, Vector2.new(0, y + 3), Vector3.new(width, 0.4, 0.5), plan.Trim)
	local posts = math.floor(width / 1.6)
	for post = 0, posts do
		local x = -width / 2 + width * post / posts
		Shapes.block(
			"Baluster",
			if post % 4 == 0 then Vector3.new(0.6, 2.8, 0.6) else Vector3.new(0.22, 2.8, 0.22),
			edge * CFrame.new(x, y + 1.6, -0.2),
			plan.Trim
		).Parent =
			parent
	end
	for _, side in { -1, 1 } do
		Shapes.block(
			"Bracket",
			Vector3.new(0.8, GROUND_FLOOR_HEIGHT + FOUNDATION_DEPTH, 0.8),
			edge
				* CFrame.new(
					side * (width / 2 - 0.5),
					(GROUND_FLOOR_HEIGHT - FOUNDATION_DEPTH) / 2,
					0
				),
			plan.Trim
		).Parent =
			parent
	end
end

local function addHouseFront(plan: BuildingPlan, parent: Instance)
	local garageWidth = plan.Width * 0.42
	local side = plan.DoorSide or 1
	local garageX = side * (2.6 + garageWidth / 2 - plan.Width / 2)
	addDoor(plan, side * (plan.Width / 2 - 5.5), parent)
	Trim.strip(
		parent,
		plan.Front,
		Vector2.new(garageX, 3.6),
		Vector3.new(garageWidth + 1.2, 7.8, 0.25),
		plan.Trim
	)
	for panel = 0, 3 do
		Trim.strip(
			parent,
			plan.Front,
			Vector2.new(garageX, 0.95 + panel * 1.75),
			Vector3.new(garageWidth, 1.55, 0.45),
			if panel == 3 then GLASS else plan.Accent:Lerp(CREAM, 0.55)
		)
	end
	if plan.Floors > 1 then
		addBalcony(plan, parent)
	end
end

-- Gaps between buildings leave their sides in plain view from below.
local function addSideWindows(plan: BuildingPlan, parent: Instance)
	for _, side in { -1, 1 } do
		local wall = plan.Front
			* CFrame.new(side * plan.Width / 2, 0, DEPTH / 2)
			* CFrame.Angles(0, -side * math.pi / 2, 0)
		for floor = 1, plan.Floors do
			local y = if floor == 1
				then GROUND_FLOOR_HEIGHT / 2 + 0.5
				else GROUND_FLOOR_HEIGHT + (floor - 1.5) * UPPER_FLOOR_HEIGHT
			for _, x in { -DEPTH / 4, DEPTH / 4 } do
				Trim.strip(parent, wall, Vector2.new(x, y), Vector3.new(5, 6.4, 0.3), plan.Trim)
				Trim.strip(parent, wall, Vector2.new(x, y), Vector3.new(3.8, 5.2, 0.45), GLASS)
				Trim.strip(
					parent,
					wall,
					Vector2.new(x, y - 3.4),
					Vector3.new(5.8, 0.6, 1),
					plan.Accent
				)
			end
		end
	end
end

--[[
	Builds a town building with square corners, moldings, and real materials. It
	has no collision, so invisible walls keep players out of it.
]]
function Module.build(plan: BuildingPlan, parent: Instance)
	local model = Instance.new("Model")
	model.Name = plan.Sign or plan.Kind
	addShell(plan, model)
	addUpperFloors(plan, model)
	if not plan.IsBackdrop then
		addSideWindows(plan, model)
		if plan.Kind == "Shop" then
			addShopFront(plan, model)
		else
			addHouseFront(plan, model)
		end
	end
	addRoof(plan, model)
	if plan.Icing and not plan.IsBackdrop then
		Trim.icing(
			model,
			plan.Front * CFrame.new(0, getHeight(plan) - 0.4, -1.5),
			plan.Width,
			3.2,
			plan.Icing
		)
	end
	model.Parent = parent
end

Module.Depth = DEPTH

return Module

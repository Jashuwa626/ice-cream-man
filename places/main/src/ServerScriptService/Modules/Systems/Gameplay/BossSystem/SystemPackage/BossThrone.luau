--!strict

const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Look = BossTypes.Look

-- Puts a part around the seat, in the units its boss was sculpted in. The front is
-- along -Z.
type Kit = {
	Block: (size: Vector3, place: CFrame, color: Color3) -> (),
	Puff: (size: Vector3, place: CFrame, color: Color3) -> (),
	Column: (diameter: number, height: number, place: CFrame, color: Color3) -> (),
	Cone: (diameter: number, height: number, place: CFrame, color: Color3) -> (),
}

-- How a seat is cut, before what makes it one boss's own.
type Cut = {
	Back: number, -- how high the back is over the seat
	BackWidth: number,
	HasArms: boolean,
	Depth: number,
}

const GOLD = Color3.fromRGB(240, 190, 76)
const IRON = Color3.fromRGB(70, 70, 82)
const CREAM = Color3.fromRGB(255, 244, 226)
const STEPS = 4
const DAIS = Vector3.new(78, 8, 42) -- studs
const DAIS_DEPTH = 14 -- studs it goes down, past the ice cream of the moat
const TURNED = CFrame.Angles(math.rad(90), 0, 0) -- a column with its flat side forward

const CUTS: { [BossTypes.Stance]: Cut } = {
	Grump = { Back = 50, BackWidth = 58, HasArms = true, Depth = 36 },
	Showman = { Back = 62, BackWidth = 48, HasArms = true, Depth = 34 },
	Regal = { Back = 92, BackWidth = 46, HasArms = true, Depth = 34 },
	Flexer = { Back = 60, BackWidth = 30, HasArms = false, Depth = 40 },
	Enchantress = { Back = 78, BackWidth = 44, HasArms = true, Depth = 36 },
	Stargazer = { Back = 88, BackWidth = 46, HasArms = true, Depth = 36 },
}

local Module = {}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

-- A slab with a light frame around it, like the paneling of the castle.
local function panel(kit: Kit, size: Vector3, place: CFrame, color: Color3, frame: Color3)
	kit.Block(size, place, color)
	local rim = 2.4
	for _, side in { -1, 1 } do
		kit.Block(
			Vector3.new(rim, size.Y + rim, size.Z + 1.4),
			place * at(side * size.X / 2, 0, 0),
			frame
		)
		kit.Block(
			Vector3.new(size.X + rim, rim, size.Z + 1.4),
			place * at(0, side * size.Y / 2, 0),
			frame
		)
	end
end

-- What only this boss would put on its chair, from the middle of the seat's top.
local DECOR: { [BossTypes.Stance]: (kit: Kit, look: Look, cut: Cut, back: number) -> () } = {
	-- An old armchair of chocolate bars, with a scoop of mint on each corner.
	Grump = function(kit: Kit, look: Look, cut: Cut, back: number)
		for row = 0, 2 do
			for column = -1, 1 do
				panel(
					kit,
					Vector3.new(14, 12, 2),
					at(column * 17, 9 + row * 15, back - 3),
					look.Scoops[1]:Lerp(CREAM, 0.08),
					look.Sauce
				)
			end
		end
		for _, side in { -1, 1 } do
			kit.Puff(
				Vector3.new(18, 15, 18),
				at(side * cut.BackWidth / 2, cut.Back + 4, back),
				look.Scoops[3]
			)
		end
	end,
	-- The wheel of a ship, as big as a sun, behind its head.
	Showman = function(kit: Kit, look: Look, cut: Cut, back: number)
		local hub = at(0, cut.Back + 6, back + 2)
		kit.Column(58, 4, hub * TURNED, look.Waffle)
		kit.Column(44, 5, hub * TURNED, look.Sauce)
		kit.Column(16, 7, hub * TURNED, GOLD)
		for spoke = 0, 7 do
			local turn = hub * CFrame.Angles(0, 0, spoke * math.pi / 4)
			kit.Block(Vector3.new(4, 40, 4), turn * at(0, 20, -1), look.Waffle)
			kit.Puff(Vector3.new(7, 9, 7), turn * at(0, 41, -1), GOLD)
		end
	end,
	-- Three flavors side by side, under gold.
	Regal = function(kit: Kit, look: Look, cut: Cut, back: number)
		local width = (cut.BackWidth - 6) / 3
		for stripe = 1, 3 do
			kit.Block(
				Vector3.new(width, cut.Back - 8, 2),
				at((stripe - 2) * width, cut.Back / 2, back - 3),
				look.Scoops[stripe]
			)
		end
		for _, side in { -1, 1 } do
			kit.Cone(9, 22, at(side * cut.BackWidth / 2, cut.Back + 12, back), look.Waffle)
			kit.Puff(Vector3.new(9, 8, 9), at(side * cut.BackWidth / 2, cut.Back + 2, back), GOLD)
		end
	end,
	-- A weight bench, with everything it can lift racked over it.
	Flexer = function(kit: Kit, look: Look, cut: Cut, back: number)
		for _, side in { -1, 1 } do
			kit.Block(Vector3.new(5, cut.Back + 34, 5), at(side * 26, cut.Back / 2, back + 3), IRON)
			for plate, size in { 34, 26, 18 } do
				kit.Column(
					size,
					4,
					at(side * (31 + plate * 4.6), cut.Back + 14, back - 2)
						* CFrame.Angles(0, 0, math.rad(90)),
					if plate % 2 == 1 then look.Waffle else look.Scoops[1]
				)
			end
		end
		kit.Column(
			4,
			100,
			at(0, cut.Back + 14, back - 2) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(190, 192, 204)
		)
	end,
	-- A flower as wide as the seat, that opened just to be leaned on.
	Enchantress = function(kit: Kit, look: Look, cut: Cut, back: number)
		local heart = at(0, cut.Back - 4, back + 1)
		for ring = 1, 2 do
			local count = 5 + ring * 3
			for petal = 1, count do
				local turn = heart * CFrame.Angles(0, 0, (petal + ring / 2) * math.pi * 2 / count)
				kit.Puff(
					Vector3.new(17, 34, 6),
					turn * at(0, 8 + ring * 12, 3 - ring * 2),
					look.Scoops[2]:Lerp(look.Scoops[3], ring - 1)
				)
			end
		end
		kit.Column(20, 5, heart * at(0, 0, -5) * TURNED, look.Eye)
		for _, side in { -1, 1 } do
			for bloom = 1, 3 do
				local spot = at(
					side * (cut.BackWidth / 2 + bloom * 4),
					BossRules.ArmrestHeight + 4 - bloom * 7,
					-cut.Depth / 2 + bloom * 5
				)
				kit.Puff(Vector3.new(11, 9, 11), spot, look.Scoops[bloom])
				kit.Puff(Vector3.one * 4, spot * at(0, 4, -3), look.Eye)
			end
		end
	end,
	-- The night behind its head, and a halo of stars around that.
	Stargazer = function(kit: Kit, look: Look, cut: Cut, back: number)
		local sky = at(0, cut.Back + 2, back + 2)
		kit.Column(66, 3, sky * at(0, 0, 1.4) * TURNED, GOLD)
		kit.Column(60, 4, sky * TURNED, look.Sauce)
		for star = 0, 9 do
			local place = sky * CFrame.Angles(0, 0, star * math.pi / 5) * at(0, 33, -1)
			local size = if star % 2 == 0 then 9 else 5.5
			for turn = 0, 1 do
				kit.Block(
					Vector3.new(size, size, 3.4),
					place * CFrame.Angles(0, 0, turn * math.pi / 4),
					if star % 2 == 0 then GOLD else look.Eye
				)
			end
		end
		for _, side in { -1, 1 } do
			kit.Puff(
				Vector3.new(13, 12, 13),
				at(side * (cut.BackWidth / 2 + 4), BossRules.ArmrestHeight + 7, -cut.Depth / 2),
				look.Scoops[3]
			)
		end
	end,
}

local function addDais(folder: Instance, throne: CFrame, look: Look)
	local function add(size: Vector3, place: CFrame, color: Color3)
		local part = Shapes.block("Dais", size, throne * place, color)
		part.Parent = folder
	end
	for step = 1, STEPS do
		local share = (step - 1) / STEPS
		local top = -share * DAIS.Y
		-- Each step is a tread of waffle over a riser of the boss's own flavor.
		local width = DAIS.X * (0.72 + share * 0.28)
		local depth = DAIS.Z - (STEPS - step) * 2.2
		local height = DAIS_DEPTH + top
		add(
			Vector3.new(width, height, depth),
			at(0, top - height / 2 - 0.5, 1.5),
			look.Sauce:Lerp(look.Scoops[1], 0.4)
		)
		add(Vector3.new(width + 1, 1, depth + 1), at(0, top - 0.5, 1.5), look.Waffle)
	end
end

--[[
	Builds a boss's throne on its steps. The front of the frame it stands on is -Z.
]]
function Module.build(look: Look, throne: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "BossThrone"
	local rig = look.Rig
	local cut = CUTS[rig.Stance]
	local scale = BossRules.Scale
	local top = BossRules.getSeat(rig) - rig.LegWidth / 2
	local function toWorld(place: CFrame): CFrame
		return throne * (place.Rotation + place.Position * scale)
	end
	local seat = at(0, top, 0)
	local kit: Kit = {
		Block = function(size: Vector3, place: CFrame, color: Color3)
			Shapes.block("Throne", size * scale, toWorld(seat * place), color).Parent = model
		end,
		Puff = function(size: Vector3, place: CFrame, color: Color3)
			Shapes.puff("Throne", size * scale, toWorld(seat * place), color).Parent = model
		end,
		Column = function(diameter: number, height: number, place: CFrame, color: Color3)
			Shapes.column("Throne", diameter * scale, height * scale, toWorld(seat * place), color).Parent =
				model
		end,
		Cone = function(diameter: number, height: number, place: CFrame, color: Color3)
			Shapes.cone("Throne", diameter * scale, height * scale, toWorld(seat * place), color).Parent =
				model
		end,
	}
	local width = (rig.Shoulder.X + 5) * 2
	local back = cut.Depth / 2 + 4
	kit.Block(Vector3.new(width, top, cut.Depth), at(0, -top / 2 - 1, -2), look.Sauce)
	kit.Block(Vector3.new(width + 4, 3, cut.Depth + 4), at(0, -top + 1.5, -2), look.Waffle)
	kit.Block(Vector3.new(width - 2, 4, cut.Depth + 1), at(0, -1.4, -3), look.Scoops[2])
	panel(
		kit,
		Vector3.new(cut.BackWidth, cut.Back, 5),
		at(0, cut.Back / 2, back),
		look.Sauce,
		look.Waffle
	)
	if cut.HasArms then
		for _, side in { -1, 1 } do
			local x = side * (width / 2 + 3)
			kit.Block(
				Vector3.new(7, top + BossRules.ArmrestHeight, cut.Depth - 2),
				at(x, (BossRules.ArmrestHeight - top) / 2, -2),
				look.Sauce
			)
			kit.Block(
				Vector3.new(9, 3, cut.Depth + 2),
				at(x, BossRules.ArmrestHeight + 1, -2),
				look.Waffle
			)
		end
	end
	DECOR[rig.Stance](kit, look, cut, back)
	addDais(model, throne, look)
	return model
end

return Module

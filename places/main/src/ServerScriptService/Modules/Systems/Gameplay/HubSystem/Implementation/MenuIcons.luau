--!strict

const IconKit = require("@game/ServerScriptService/Modules/Utilities/IconKit")

const arc = IconKit.arc
const at = IconKit.at
const block = IconKit.block
const disc = IconKit.disc
const puff = IconKit.puff
const triangle = IconKit.triangle

const CREAM = Color3.fromRGB(255, 248, 230)
const PLUM = Color3.fromRGB(96, 68, 92)
const RED = Color3.fromRGB(226, 92, 92)
const PINK = Color3.fromRGB(255, 158, 184)
const WAFFLE = Color3.fromRGB(226, 160, 88)
const WAFFLE_LINE = Color3.fromRGB(188, 118, 60)
const GOLD = Color3.fromRGB(255, 200, 74)
const TEAL = Color3.fromRGB(62, 160, 152)

export type IconName =
	"Play"
	| "Shop"
	| "Skills"
	| "Boxes"
	| "MyStuff"
	| "Quests"
	| "Settings"
	| "Wheel"

const BUILDERS: { [IconName]: (model: Model) -> () } = {
	Play = function(model)
		triangle(model, 2.3, 3, at(0, -1.2, 0, 180), WAFFLE)
		for line = 0, 1 do
			block(
				model,
				Vector3.new(1.5 - line * 0.7, 0.14, 0.76),
				at(0, -0.5 - line * 0.7),
				WAFFLE_LINE
			)
		end
		puff(model, Vector3.new(2.7, 2.3, 1.7), at(0, 0.95), PINK)
		block(model, Vector3.new(2.6, 0.5, 1.1), at(0, 0.3), PINK)
		puff(model, Vector3.one * 0.8, at(0.2, 2.2), RED)
	end,
	Shop = function(model)
		block(model, Vector3.new(3.1, 2.1, 1), at(0, -0.8), CREAM)
		block(model, Vector3.new(1, 1.5, 0.3), at(-0.7, -1.1, 0.5), TEAL)
		block(model, Vector3.new(1, 0.8, 0.3), at(0.7, -0.75, 0.5), PLUM)
		for stripe = 0, 4 do
			local color = if stripe % 2 == 0 then RED else CREAM
			local x = -1.44 + stripe * 0.72
			block(model, Vector3.new(0.72, 1, 1.5), at(x, 0.75, 0.2), color)
			disc(model, 0.72, 1.5, at(x, 0.25, 0.2), color)
		end
	end,
	Wheel = function(model)
		const FLAVORS = { RED, CREAM, GOLD, TEAL }
		disc(model, 4.3, 0.5, at(0, 0, -0.5), WAFFLE_LINE)
		for slice = 0, 7 do
			local turn = CFrame.Angles(0, 0, math.rad(slice * 45))
			triangle(model, 1.65, 2, turn * at(0, 1, 0, 180), FLAVORS[slice % 4 + 1])
		end
		disc(model, 1, 1.2, at(0, 0, 0.2), CREAM)
		triangle(model, 1, 1, at(0, 2.2, 0.6, 180), PLUM)
	end,
	Skills = function(model)
		for point = 0, 4 do
			local turn = CFrame.Angles(0, 0, math.rad(point * 72))
			triangle(model, 1.5, 1.35, turn * at(0, 1.32), GOLD)
			block(model, Vector3.new(1.36, 1.1, 0.7), turn * at(0, 0.38), GOLD)
		end
	end,
	Boxes = function(model)
		-- The same box the hub floor gets, question mark and all.
		block(model, Vector3.new(3.4, 3.4, 1.2), at(0, -0.1), WAFFLE_LINE)
		block(model, Vector3.new(2.8, 2.8, 1.3), at(0, -0.1), GOLD)
		block(model, Vector3.new(1.2, 0.4, 1.5), at(0, 0.9), CREAM)
		block(model, Vector3.new(0.45, 0.5, 1.5), at(-0.62, 0.55), CREAM)
		block(model, Vector3.new(0.45, 0.9, 1.5), at(0.62, 0.35), CREAM)
		block(model, Vector3.new(0.45, 0.75, 1.5), at(0.1, -0.35), CREAM)
		block(model, Vector3.new(0.45, 0.42, 1.5), at(0.1, -1.15), CREAM)
	end,
	MyStuff = function(model)
		arc(model, 0.65, Vector2.new(0.3, 0.4), 0, 180, at(0, 1.5), PLUM)
		block(model, Vector3.new(2.7, 2.9, 1.2), at(0, -0.3), RED)
		block(model, Vector3.new(2.2, 0.6, 1.1), at(0, 1.25), RED)
		block(model, Vector3.new(2, 1.2, 0.5), at(0, -1, 0.7), CREAM)
		block(model, Vector3.new(2, 0.25, 0.6), at(0, -0.4, 0.7), GOLD)
		for _, side in { -1, 1 } do
			block(model, Vector3.new(0.5, 1.4, 0.9), at(side * 1.5, -0.95), PLUM)
		end
	end,
	Quests = function(model)
		block(model, Vector3.new(2.9, 3.5, 0.6), at(0, -0.2), WAFFLE_LINE)
		block(model, Vector3.new(2.4, 2.9, 0.4), at(0, -0.35, 0.3), CREAM)
		block(model, Vector3.new(1.3, 0.6, 0.6), at(0, 1.55, 0.3), PLUM)
		for line = 0, 2 do
			local y = 0.6 - line * 0.9
			block(model, Vector3.new(1.1, 0.24, 0.3), at(0.45, y, 0.5), PLUM)
			block(model, Vector3.new(0.42, 0.22, 0.3), at(-0.72, y - 0.08, 0.5, -45), TEAL)
			block(model, Vector3.new(0.7, 0.22, 0.3), at(-0.46, y + 0.06, 0.5, 50), TEAL)
		end
	end,
	Settings = function(model)
		for tooth = 0, 7 do
			local turn = CFrame.Angles(0, 0, math.rad(tooth * 45))
			block(model, Vector3.new(0.7, 0.8, 0.7), turn * at(0, 1.6), PLUM)
		end
		disc(model, 2.9, 0.7, at(0, 0), PLUM)
		disc(model, 1.3, 0.9, at(0, 0), CREAM)
	end,
}

local Module = {}

--[[
	Draws a menu icon. Returns the view for the caller to place.
]]
function Module.add(name: IconName, parent: Instance): ViewportFrame
	return IconKit.addIcon(BUILDERS[name], parent)
end

return Module

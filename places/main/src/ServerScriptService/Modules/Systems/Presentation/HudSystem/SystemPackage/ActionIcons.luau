--!strict

const IconKit = require("@game/ServerScriptService/Modules/Utilities/IconKit")

export type ActionIcon = "Roll" | "Heavy" | "Super" | "Jump" | "Drift" | "Honk" | "Cannon" | "Spray"

const CREAM = Color3.fromRGB(255, 248, 230)
const DARK = Color3.fromRGB(58, 44, 62)
const RED = Color3.fromRGB(232, 66, 74)
const GOLD = Color3.fromRGB(255, 208, 70)
const ORANGE = Color3.fromRGB(255, 142, 50)
const BLUE = Color3.fromRGB(94, 170, 240)
const PINK = Color3.fromRGB(250, 134, 164)

const arc = IconKit.arc
const at = IconKit.at
const block = IconKit.block
const disc = IconKit.disc
const puff = IconKit.puff
const triangle = IconKit.triangle

local Module = {}

local builders: { [string]: (model: Model) -> () } = {
	-- Somebody curled up, with an arrow around them.
	Roll = function(model)
		arc(model, 1.75, Vector2.new(0.55, 0.6), -40, 215, CFrame.identity, CREAM)
		triangle(model, 1.7, 1.3, at(1.5, -1.2, 0, 195), CREAM)
		disc(model, 1.9, 0.8, at(0, 0), ORANGE)
		disc(model, 0.85, 1, at(0.35, 0.3), CREAM)
	end,
	Heavy = function(model)
		for index = 0, 3 do
			block(
				model,
				Vector3.new(4.2, 0.9, 0.5),
				at(0, 0, 0, index * 45 + 22),
				if index % 2 == 0 then ORANGE else RED
			)
		end
		disc(model, 2, 0.9, at(0, 0, 0.2), GOLD)
		disc(model, 0.95, 1, at(0, 0, 0.4), CREAM)
	end,
	Super = function(model)
		for index = 0, 4 do
			triangle(
				model,
				1.5,
				1.6,
				CFrame.Angles(0, 0, math.rad(index * 72)) * CFrame.new(0, 1.35, 0),
				GOLD
			)
		end
		disc(model, 1.7, 0.7, at(0, 0), GOLD)
		disc(model, 0.9, 0.9, at(0, 0, 0.15), CREAM)
	end,
	Jump = function(model)
		triangle(model, 3, 1.7, at(0, 1), CREAM)
		block(model, Vector3.new(1.2, 1.5, 0.7), at(0, -0.4), CREAM)
		block(model, Vector3.new(2.8, 0.5, 0.7), at(0, -1.8), GOLD)
	end,
	-- Two bent tire tracks.
	Drift = function(model)
		for index, radius in { 1.3, 2.6 } do
			arc(
				model,
				radius,
				Vector2.new(0.6, 0.5),
				95,
				195,
				at(1.5, -1.3, index * 0.01),
				if index == 1 then CREAM else DARK
			)
		end
		triangle(model, 1.5, 1.2, at(1.9, 0.65, 0, -90), GOLD)
	end,
	Honk = function(model)
		puff(model, Vector3.new(1.6, 1.6, 1.2), at(-1.6, 0), RED)
		block(model, Vector3.new(1.5, 0.55, 0.6), at(-0.5, 0), GOLD)
		triangle(model, 2.5, 1.5, at(0.75, 0, 0, 90), GOLD)
		for index = 0, 1 do
			arc(model, 1.1 + index * 0.7, Vector2.new(0.3, 0.4), -35, 35, at(0.9, 0, 0), CREAM)
		end
	end,
	Cannon = function(model)
		block(model, Vector3.new(3, 1.2, 1.1), at(-0.3, -0.3, 0, 32), DARK)
		disc(model, 1.5, 1, at(-1.3, -1.1), GOLD)
		disc(model, 1.5, 0.9, at(1.55, 1.05), PINK)
	end,
	Spray = function(model)
		disc(model, 2.5, 0.8, at(0, -0.55), BLUE)
		triangle(model, 2.15, 2.1, at(0, 1), BLUE)
		disc(model, 0.6, 0.4, at(-0.55, -0.6, 0.4), CREAM)
	end,
}

--[[
	Draws the picture of what a button does. Returns the view for the caller to place.
]]
function Module.add(icon: ActionIcon, parent: Instance): ViewportFrame
	return IconKit.addIcon(builders[icon], parent)
end

return Module

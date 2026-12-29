--!strict

const HillLayout = require("./HillLayout")
const HillTypes = require("./HillTypes")
const TreatBuilder = require("./TreatBuilder")

type Treat = { Kind: TreatBuilder.Kind, Colors: TreatBuilder.Colors }

-- What each haven serves, bottom of the hill first.
const TREATS: { [string]: { Treat } } = {
	StorybookForest = {
		{
			Kind = "Sandwich",
			Colors = {
				Color3.fromHex("F6E8CC"),
				Color3.fromHex("B87A4E"),
				Color3.fromHex("F6E8CC"),
			},
		},
		{
			Kind = "Popsicle",
			Colors = {
				Color3.fromHex("6FA35C"),
				Color3.fromHex("A6CF86"),
				Color3.fromHex("F6E8CC"),
			},
		},
		{
			Kind = "Pudding",
			Colors = {
				Color3.fromHex("8A5A44"),
				Color3.fromHex("5A3A30"),
				Color3.fromHex("F2C9A0"),
			},
		},
		{
			Kind = "Cupcake",
			Colors = {
				Color3.fromHex("F0A0BC"),
				Color3.fromHex("8A6244"),
				Color3.fromHex("8CC79A"),
			},
		},
		{
			Kind = "Popsicle",
			Colors = {
				Color3.fromHex("62A8C4"),
				Color3.fromHex("A9DCE6"),
				Color3.fromHex("FFFFFF"),
			},
		},
		{
			Kind = "Shake",
			Colors = {
				Color3.fromHex("9AD8D8"),
				Color3.fromHex("F6F2E8"),
				Color3.fromHex("4E9FB4"),
			},
		},
		{
			Kind = "Cake",
			Colors = {
				Color3.fromHex("C9C2B4"),
				Color3.fromHex("8FB27A"),
				Color3.fromHex("E08AA4"),
			},
		},
		{
			Kind = "SoftServe",
			Colors = {
				Color3.fromHex("F2C7D8"),
				Color3.fromHex("C75C7C"),
				Color3.fromHex("F6E8CC"),
			},
		},
	},
	SunnyPier = {
		{
			Kind = "Popsicle",
			Colors = {
				Color3.fromHex("FF9A6A"),
				Color3.fromHex("FFD27A"),
				Color3.fromHex("FFF4E0"),
			},
		},
		{
			Kind = "Cake",
			Colors = {
				Color3.fromHex("F2C46C"),
				Color3.fromHex("D8543C"),
				Color3.fromHex("F8E6B8"),
			},
		},
		{
			Kind = "Donut",
			Colors = {
				Color3.fromHex("F49AB4"),
				Color3.fromHex("6FC4C4"),
				Color3.fromHex("FFF0C0"),
			},
		},
		{
			Kind = "Gumballs",
			Colors = {
				Color3.fromHex("D8504C"),
				Color3.fromHex("F4C64E"),
				Color3.fromHex("4FA8C0"),
			},
		},
		{
			Kind = "Cupcake",
			Colors = {
				Color3.fromHex("F6B0C4"),
				Color3.fromHex("8CC08C"),
				Color3.fromHex("F8E08A"),
			},
		},
		{
			Kind = "Sandwich",
			Colors = {
				Color3.fromHex("F6E4B4"),
				Color3.fromHex("E88A6A"),
				Color3.fromHex("F6E4B4"),
			},
		},
		{
			Kind = "Shake",
			Colors = {
				Color3.fromHex("FFB05E"),
				Color3.fromHex("FFE2A6"),
				Color3.fromHex("E0607A"),
			},
		},
		{
			Kind = "Lollipop",
			Colors = {
				Color3.fromHex("58B4C8"),
				Color3.fromHex("FFF2DC"),
				Color3.fromHex("F2766A"),
			},
		},
	},
	StarfallSteps = {
		{
			Kind = "SoftServe",
			Colors = {
				Color3.fromHex("DCD6FF"),
				Color3.fromHex("5C74D0"),
				Color3.fromHex("FFFFFF"),
			},
		},
		{
			Kind = "Pudding",
			Colors = {
				Color3.fromHex("E8E2FF"),
				Color3.fromHex("5468C8"),
				Color3.fromHex("FFFFFF"),
			},
		},
		{
			Kind = "Popsicle",
			Colors = {
				Color3.fromHex("8A4C9C"),
				Color3.fromHex("C08AD0"),
				Color3.fromHex("F0E0FF"),
			},
		},
		{
			Kind = "Shake",
			Colors = {
				Color3.fromHex("5AB8D8"),
				Color3.fromHex("C8F0F8"),
				Color3.fromHex("3A68B4"),
			},
		},
		{
			Kind = "Split",
			Colors = {
				Color3.fromHex("F2EBDC"),
				Color3.fromHex("8CA8F0"),
				Color3.fromHex("E89AC4"),
			},
		},
		{
			Kind = "Macarons",
			Colors = {
				Color3.fromHex("F4EFE6"),
				Color3.fromHex("8FA6E8"),
				Color3.fromHex("C9A4E8"),
			},
		},
		{
			Kind = "Wafers",
			Colors = {
				Color3.fromHex("C87850"),
				Color3.fromHex("F0E4D0"),
				Color3.fromHex("6A4634"),
			},
		},
		{
			Kind = "Sundae",
			Colors = {
				Color3.fromHex("4A58B0"),
				Color3.fromHex("A890F0"),
				Color3.fromHex("FFE08A"),
			},
		},
	},
	SanFrancisco = {
		{
			Kind = "Wafers",
			Colors = {
				Color3.fromHex("E0584C"),
				Color3.fromHex("F8E8D0"),
				Color3.fromHex("5AA4C8"),
			},
		},
		{
			Kind = "SoftServe",
			Colors = {
				Color3.fromHex("F4907C"),
				Color3.fromHex("C8443C"),
				Color3.fromHex("FFF0E0"),
			},
		},
		{
			Kind = "Sundae",
			Colors = {
				Color3.fromHex("F4C8D4"),
				Color3.fromHex("A8D4C0"),
				Color3.fromHex("F0B860"),
			},
		},
		{
			Kind = "Sandwich",
			Colors = {
				Color3.fromHex("F4E6CC"),
				Color3.fromHex("E4B878"),
				Color3.fromHex("F4E6CC"),
			},
		},
		{
			Kind = "Macarons",
			Colors = {
				Color3.fromHex("F2BE62"),
				Color3.fromHex("E27A7A"),
				Color3.fromHex("8CC8B4"),
			},
		},
		{
			Kind = "Popsicle",
			Colors = {
				Color3.fromHex("6A4236"),
				Color3.fromHex("9A6448"),
				Color3.fromHex("F4DCC0"),
			},
		},
		{
			Kind = "Cake",
			Colors = {
				Color3.fromHex("C8B8E4"),
				Color3.fromHex("F6EAF4"),
				Color3.fromHex("8C78B8"),
			},
		},
		{
			Kind = "Lollipop",
			Colors = {
				Color3.fromHex("B8483C"),
				Color3.fromHex("F4DCB0"),
				Color3.fromHex("4C7C94"),
			},
		},
	},
	MountKaboom = {
		{
			Kind = "Cupcake",
			Colors = {
				Color3.fromHex("E88A44"),
				Color3.fromHex("5C3A34"),
				Color3.fromHex("FFD07A"),
			},
		},
		{
			Kind = "Pudding",
			Colors = {
				Color3.fromHex("6A3E32"),
				Color3.fromHex("FF8A3A"),
				Color3.fromHex("F0C49A"),
			},
		},
		{
			Kind = "Macarons",
			Colors = {
				Color3.fromHex("8A5444"),
				Color3.fromHex("E88A44"),
				Color3.fromHex("F0CFA4"),
			},
		},
		{
			Kind = "Split",
			Colors = {
				Color3.fromHex("F0DCBC"),
				Color3.fromHex("B4623C"),
				Color3.fromHex("6A4034"),
			},
		},
		{
			Kind = "Shake",
			Colors = {
				Color3.fromHex("A85A3C"),
				Color3.fromHex("F2D6B0"),
				Color3.fromHex("FF8A3A"),
			},
		},
		{
			Kind = "SoftServe",
			Colors = {
				Color3.fromHex("6A3E32"),
				Color3.fromHex("FF8A3A"),
				Color3.fromHex("F0C49A"),
			},
		},
		{
			Kind = "Lollipop",
			Colors = {
				Color3.fromHex("8C5CC0"),
				Color3.fromHex("E8A8F0"),
				Color3.fromHex("5C3A8C"),
			},
		},
		{
			Kind = "Gumballs",
			Colors = {
				Color3.fromHex("6C5450"),
				Color3.fromHex("FF8A3A"),
				Color3.fromHex("F4C050"),
			},
		},
	},
	SundaeSummit = {
		{
			Kind = "SoftServe",
			Colors = {
				Color3.fromHex("FFB4CC"),
				Color3.fromHex("D8547C"),
				Color3.fromHex("FFF2DC"),
			},
		},
		{
			Kind = "Popsicle",
			Colors = {
				Color3.fromHex("5CC4B0"),
				Color3.fromHex("B8F0DC"),
				Color3.fromHex("FFFFFF"),
			},
		},
		{
			Kind = "Pudding",
			Colors = {
				Color3.fromHex("F2C890"),
				Color3.fromHex("8A4A34"),
				Color3.fromHex("FFF2DC"),
			},
		},
		{
			Kind = "Donut",
			Colors = {
				Color3.fromHex("F07CA4"),
				Color3.fromHex("FFF2DC"),
				Color3.fromHex("78D0C0"),
			},
		},
		{
			Kind = "Cake",
			Colors = {
				Color3.fromHex("FFF2DC"),
				Color3.fromHex("E0567E"),
				Color3.fromHex("8A4A6A"),
			},
		},
		{
			Kind = "Shake",
			Colors = {
				Color3.fromHex("B094E8"),
				Color3.fromHex("F4ECFF"),
				Color3.fromHex("6A4AAC"),
			},
		},
		{
			Kind = "Macarons",
			Colors = {
				Color3.fromHex("F49AB8"),
				Color3.fromHex("9ADCC8"),
				Color3.fromHex("C8A8F0"),
			},
		},
		{
			Kind = "Sundae",
			Colors = {
				Color3.fromHex("FFB0C8"),
				Color3.fromHex("A8E8D0"),
				Color3.fromHex("8A4A34"),
			},
		},
	},
}
const SCALE = 1.15
const SHOP_SCALE = 0.78 -- fits under an awning
-- In front of the walls beside the door, where a runner walks between them.
const ACROSS = 9.3
const AHEAD = -1.6

local Module = {}

--[[
	Returns the treat a haven is known for.
]]
function Module.getTreat(mapId: string, index: number): Treat
	local treats = TREATS[mapId] or TREATS.SundaeSummit
	return treats[(index - 1) % #treats + 1]
end

--[[
	Stands a pair of a haven's treat beside its door, so runners can tell the
	havens of a map apart from far down the road.
]]
function Module.dress(
	parent: Instance,
	cubby: HillLayout.Cubby,
	mapId: string,
	style: HillTypes.Style
)
	local scale = if style == "Beach" or style == "City" then SHOP_SCALE else SCALE
	local treat = Module.getTreat(mapId, cubby.Index)
	local front = HillLayout.getShopFront(cubby)
	for _, side in { -1, 1 } do
		-- The sidewalk climbs past the level doorway.
		local spot = front * Vector3.new(side * ACROSS, 0, AHEAD)
		local rise = -spot.Z * math.tan(HillLayout.SlopeAngle) + HillLayout.CurbHeight - spot.Y
		TreatBuilder.build(
			parent,
			front * CFrame.new(side * ACROSS, rise, AHEAD) * CFrame.Angles(0, side * 0.2, 0),
			scale,
			treat.Kind,
			treat.Colors
		)
	end
end

return Module

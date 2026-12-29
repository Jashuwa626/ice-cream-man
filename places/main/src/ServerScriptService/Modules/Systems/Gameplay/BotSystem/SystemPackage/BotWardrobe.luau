--!strict

export type Outfit = {
	Hair: number,
	Hat: number?,
	Face: number?,
	Neck: number?,
	Back: number?,
	Shirt: number,
	Pants: number,
	Skin: Color3,
	Height: number,
	Width: number,
	Head: number,
	BodyType: number, -- from blocky at 0 to lifelike at 1
}

-- What is left to hand out of each kind. Keep one for as long as the server runs, so
-- nobody wears the same thing again before everything else had its turn.
export type Closet = { [string]: { any }? }

-- All made by Roblox itself.
const HAIRS = {
	451221329,
	2956239660,
	63690008,
	376524487,
	376526888,
	376548738,
	16630147,
	62234425,
	9244148336,
	7193455510,
	7193454569,
	9244150641,
	13745548,
	17877340,
	323476364,
	233615637,
	1360044714,
	846803597,
	1772372988,
	727320877,
	221175027,
	398672920,
	15913837,
	376805560,
	13477818,
	62246484,
	3814450142,
	835065199,
	26658141,
	430062818,
	212961935,
	417457909,
	83013207,
	185812332,
	3814496544,
	1744033107,
	430063008,
	188003563,
	365632597,
	376806770,
	21635620,
	398672568,
	13655562,
	553859958,
	248286896,
	3814456274,
	553918777,
	164482468,
	3814481268,
	1425141074,
	12819292,
	12819326,
	553889635,
	376807895,
	63688835,
	62743701,
	451220849,
}
const HATS = {
	607702162,
	417457461,
	607700713,
	2646473721,
	10467314620,
	10467322128,
	319642784,
	1425126225,
	267174493,
	244159564,
	867847955,
	3237683854,
	90981994,
	2566016707,
	2566017277,
	100930036,
	1046312258,
	226187867,
	1235488,
	188695445,
	236398436,
}
const GLASSES = {
	376527500,
	11884330,
	62690529,
	30331986,
	125369932,
	3210225483,
	15726947,
	68358795,
	22151904,
	28554648,
	14404328,
	121390054,
	26425663,
	2057547975,
	63641685,
	2180187090,
	230767441,
	30391179,
	12579496310,
	119085702,
	12520031,
	1678360019,
}
const SCARVES = {
	99860652,
	562257932,
	323420663,
	1149617482,
	1149615697,
	57781259,
	28505395,
	212961774,
	315550345,
	153027806,
	1241219992,
	753986964,
	402757021,
	493487218,
	158066192,
	376527115,
}
const BACKPACKS = {
	417455866,
	1744222336,
	904510013,
	2222730907,
	2042023834,
	2830399993,
	2566076098,
	2222731361,
	2830391389,
	3064211753,
	1340202860,
	501965064,
	3030366092,
	3399244325,
}
const SHIRTS = {
	3670737444,
	398635081,
	144076358,
	4047884939,
	144076436,
	382537085,
	382537702,
	607785314,
	398633584,
	398634295,
	4047884046,
	382538295,
}
const PANTS = {
	398633812,
	398634487,
	398635338,
	144076760,
	382538503,
	382537950,
	382537569,
	382537806,
	129458426,
}
const SKINS = {
	Color3.fromRGB(255, 219, 188),
	Color3.fromRGB(245, 205, 168),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(204, 142, 105),
	Color3.fromRGB(160, 95, 53),
	Color3.fromRGB(124, 78, 48),
	Color3.fromRGB(88, 54, 38),
}
-- Most players wear a thing or two, and few wear everything.
const HAT_CHANCE = 0.4
const GLASSES_CHANCE = 0.3
const SCARF_CHANCE = 0.25
const BACKPACK_CHANCE = 0.3

local Module = {}

local function draw(closet: Closet, kind: string, items: { any }, random: Random): any
	local left = closet[kind] or {}
	if #left == 0 then
		left = table.clone(items)
		random:Shuffle(left)
		closet[kind] = left
	end
	return table.remove(left)
end

--[[
	Puts an outfit together that nobody has worn lately.
]]
function Module.dress(closet: Closet, random: Random): Outfit
	local function drawSometimes(kind: string, items: { number }, chance: number): number?
		return if random:NextNumber() < chance then draw(closet, kind, items, random) else nil
	end
	return {
		Hair = draw(closet, "Hair", HAIRS, random),
		Hat = drawSometimes("Hat", HATS, HAT_CHANCE),
		Face = drawSometimes("Glasses", GLASSES, GLASSES_CHANCE),
		Neck = drawSometimes("Scarf", SCARVES, SCARF_CHANCE),
		Back = drawSometimes("Backpack", BACKPACKS, BACKPACK_CHANCE),
		Shirt = draw(closet, "Shirt", SHIRTS, random),
		Pants = draw(closet, "Pants", PANTS, random),
		Skin = draw(closet, "Skin", SKINS, random),
		Height = random:NextNumber(0.9, 1.05),
		Width = random:NextNumber(0.75, 1),
		Head = random:NextNumber(0.95, 1),
		BodyType = if random:NextNumber() < 0.35 then random:NextNumber(0.2, 0.8) else 0,
	}
end

--[[
	Returns the avatar of an outfit. A plain one leaves the extras off, for when one of
	them will not load.
]]
function Module.describe(outfit: Outfit, isPlain: boolean): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = outfit.Skin
	description.TorsoColor = outfit.Skin
	description.LeftArmColor = outfit.Skin
	description.RightArmColor = outfit.Skin
	description.LeftLegColor = outfit.Skin
	description.RightLegColor = outfit.Skin
	description.Shirt = outfit.Shirt
	description.Pants = outfit.Pants
	description.HeightScale = outfit.Height
	description.WidthScale = outfit.Width
	description.DepthScale = outfit.Width
	description.HeadScale = outfit.Head
	description.BodyTypeScale = outfit.BodyType
	if not isPlain then
		local function toText(id: number?): string
			return if id then tostring(id) else ""
		end
		description.HairAccessory = toText(outfit.Hair)
		description.HatAccessory = toText(outfit.Hat)
		description.FaceAccessory = toText(outfit.Face)
		description.NeckAccessory = toText(outfit.Neck)
		description.BackAccessory = toText(outfit.Back)
	end
	return description
end

return Module

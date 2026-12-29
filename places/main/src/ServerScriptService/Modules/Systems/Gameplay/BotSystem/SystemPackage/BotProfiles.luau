--!strict

export type SkillName = "Rookie" | "Regular" | "Pro"

-- Hunters race to the top and go after the driver. A straggler takes its time.
export type Role = "Hunter" | "Straggler"

export type Skill = {
	-- On foot
	DodgeChance: number,
	Caution: number, -- above 1 waits for a wider gap than it needs
	Patience: NumberRange, -- seconds in a haven before growing bold
	BananaChance: number, -- each think
	RocketChance: number,
	BossFireSeconds: NumberRange, -- from one rocket at the boss to the next
	RocketSloppiness: number, -- radians it may miss by
	-- At the wheel
	Lead: number, -- share of a runner's movement it aims ahead by
	SteerGain: number,
	MostThrottle: number,
	-- Both
	SkillPoints: NumberRange, -- spent at random in its skill tree
	UltimateChance: number, -- each think with a good moment for it
}

export type Outfit = {
	Hair: number,
	Shirt: number,
	Pants: number,
	Skin: Color3,
	Height: number,
}

export type Profile = { Name: string, Skill: SkillName, Outfit: Outfit }

-- Everybody runs equally fast. Skill is in the choices, so a player can learn
-- to beat a Pro.
const SKILLS: { [SkillName]: Skill } = {
	Rookie = {
		DodgeChance = 0.15,
		Caution = 0.72,
		Patience = NumberRange.new(5, 12),
		BananaChance = 0.012,
		RocketChance = 0.025,
		BossFireSeconds = NumberRange.new(5.5, 8),
		RocketSloppiness = 0.1,
		Lead = 0.1,
		SteerGain = 1.3,
		MostThrottle = 0.8,
		SkillPoints = NumberRange.new(0, 5),
		UltimateChance = 0.03,
	},
	Regular = {
		DodgeChance = 0.5,
		Caution = 1,
		Patience = NumberRange.new(3, 9),
		BananaChance = 0.045,
		RocketChance = 0.05,
		BossFireSeconds = NumberRange.new(4.2, 6.2),
		RocketSloppiness = 0.05,
		Lead = 0.7,
		SteerGain = 1.9,
		MostThrottle = 0.92,
		SkillPoints = NumberRange.new(4, 11),
		UltimateChance = 0.07,
	},
	Pro = {
		DodgeChance = 0.85,
		Caution = 1.08,
		Patience = NumberRange.new(1, 4),
		BananaChance = 0.1,
		RocketChance = 0.09,
		BossFireSeconds = NumberRange.new(3.2, 4.8),
		RocketSloppiness = 0.022,
		Lead = 1,
		SteerGain = 2.4,
		MostThrottle = 1,
		SkillPoints = NumberRange.new(9, 17),
		UltimateChance = 0.15,
	},
}

const FIRST_WORDS = {
	"Turbo",
	"Sneaky",
	"Frosty",
	"Shadow",
	"Lucky",
	"Rapid",
	"Mellow",
	"Pixel",
	"Cosmic",
	"Rusty",
	"Silent",
	"Salty",
	"Wild",
	"Arctic",
	"Neon",
	"Drifty",
	"Quick",
	"Mango",
	"Stormy",
	"Jolly",
}
const LAST_WORDS = {
	"Falcon",
	"Otter",
	"Ninja",
	"Waffle",
	"Comet",
	"Badger",
	"Racer",
	"Panda",
	"Wolf",
	"Biscuit",
	"Raven",
	"Moose",
	"Gecko",
	"Rocket",
	"Fox",
	"Pickle",
	"Yeti",
	"Tiger",
	"Koala",
	"Ranger",
}
const NICKNAMES = {
	"Milo",
	"Zoe",
	"Kai",
	"Nova",
	"Remy",
	"Ivy",
	"Theo",
	"Juno",
	"Max",
	"Luna",
	"Finn",
	"Skye",
	"Leo",
	"Wren",
	"Axel",
	"Mia",
	"Dex",
	"Ruby",
	"Otis",
	"Sage",
}

-- All made by Roblox itself.
const HAIR =
	{ 63690008, 451220849, 376548738, 376524487, 451221329, 62234425, 2956239660, 607702162 }
const SHIRTS = { 607785314, 144076358, 398634295, 382538295 }
const PANTS = { 382537569, 144076760, 398635338, 398633812 }
const SKINS = {
	Color3.fromRGB(255, 219, 188),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(204, 142, 105),
	Color3.fromRGB(160, 95, 53),
	Color3.fromRGB(105, 64, 40),
}

const LONGEST_NAME = 20 -- the most Roblox allows
const EVERY_SKILL: { SkillName } = { "Rookie", "Regular", "Pro" }
-- One set covers the most bots a round has, so a round has one straggler at most.
const ROLE_SET: { Role } = { "Hunter", "Hunter", "Hunter", "Straggler" }

local Module = {}

Module.Skills = SKILLS

local function pick<T>(list: { T }, random: Random): T
	return list[random:NextInteger(1, #list)]
end

local function createName(random: Random): string
	local style = random:NextInteger(1, 5)
	if style == 1 then
		return `{pick(FIRST_WORDS, random)}{pick(LAST_WORDS, random)}{random:NextInteger(2, 99)}`
	elseif style == 2 then
		return `{pick(NICKNAMES, random)}_{pick(LAST_WORDS, random)}`
	elseif style == 3 then
		return `{pick(NICKNAMES, random):lower()}{random:NextInteger(100, 9999)}`
	elseif style == 4 then
		return `x{pick(FIRST_WORDS, random)}{pick(NICKNAMES, random)}x`
	end
	return `{pick(FIRST_WORDS, random):lower()}_{pick(LAST_WORDS, random):lower()}`
end

--[[
	Deals skills in shuffled sets of three, so any three in a row hold one of
	each. Refills the deck when it runs out.
]]
function Module.drawSkill(deck: { SkillName }, random: Random): SkillName
	if #deck == 0 then
		for _, skill in EVERY_SKILL do
			table.insert(deck, random:NextInteger(1, #deck + 1), skill :: SkillName)
		end
	end
	return table.remove(deck) :: SkillName
end

--[[
	Deals roles in shuffled sets of four with one straggler in each. Refills the
	deck when it runs out.
]]
function Module.drawRole(deck: { Role }, random: Random): Role
	if #deck == 0 then
		for _, role in ROLE_SET do
			table.insert(deck, random:NextInteger(1, #deck + 1), role :: Role)
		end
	end
	return table.remove(deck) :: Role
end

--[[
	Makes up a bot. Its name is added to the taken ones, so none repeats.
]]
function Module.create(
	deck: { SkillName },
	takenNames: { [string]: boolean? },
	random: Random
): Profile
	local name = createName(random)
	while takenNames[name] or #name > LONGEST_NAME do
		name = createName(random)
	end
	takenNames[name] = true
	return {
		Name = name,
		Skill = Module.drawSkill(deck, random),
		Outfit = {
			Hair = pick(HAIR, random),
			Shirt = pick(SHIRTS, random),
			Pants = pick(PANTS, random),
			Skin = pick(SKINS, random),
			Height = random:NextNumber(0.92, 1.05),
		},
	}
end

return Module

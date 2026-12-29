--!strict

const BossTypes = require("./BossTypes")

export type Fight = {
	Stage: BossTypes.Stage,
	StageAt: number, -- workspace server time
	Now: number,
	HealthShare: number,
	Attack: BossTypes.Attack?, -- the last one it started
	DownAt: number?, -- shared time a runner last went down
}

export type Line = {
	Text: string,
	StartsAt: number, -- workspace server time
}

const OPENING_SECONDS = 4
const TAUNT_EVERY = 7.5
const HURT_SHARES = { 0.75, 0.5, 0.25 }
const HURT_SECONDS = 4
const ATTACK_SECONDS = 2.6
const DOWN_SECONDS = 2.6

local Module = {}

local function pick(lines: { string }, seed: number): string
	return lines[math.floor(seed) % #lines + 1]
end

--[[
	Follows a fight and says what the boss says at each moment. Lines come from times
	and health everybody shares, so all players hear the same one.
]]
function Module.new(voice: BossTypes.Voice): (Fight) -> Line?
	local hurtsSaid = 0
	local hurt: Line? = nil
	local attackLine: Line? = nil
	local seenAttack: BossTypes.Attack? = nil
	return function(fight: Fight): Line?
		if fight.Stage == "Falling" then
			return { Text = voice.Yell, StartsAt = fight.StageAt }
		elseif fight.Stage ~= "Fighting" then
			return nil
		end
		local age = fight.Now - fight.StageAt
		-- Several marks can go by in one big hit, and only the last one is worth a line.
		local marks = 0
		for _, share in HURT_SHARES do
			if fight.HealthShare <= share then
				marks += 1
			end
		end
		if marks > hurtsSaid then
			hurtsSaid = marks
			hurt = { Text = voice.Hurts[marks], StartsAt = fight.Now }
		end
		if hurt and fight.Now - hurt.StartsAt < HURT_SECONDS then
			return hurt
		end
		if age < OPENING_SECONDS then
			return { Text = voice.Opening, StartsAt = fight.StageAt }
		end
		local downAt = fight.DownAt
		if downAt and fight.Now - downAt < DOWN_SECONDS then
			return { Text = pick(voice.Downs, downAt), StartsAt = downAt }
		end
		local attack = fight.Attack
		if attack and attack ~= seenAttack then
			seenAttack = attack
			local seed = attack.StartsAt * 10
			local lines = voice.Attacks[attack.Kind]
			-- A line for every other attack leaves room for the taunts.
			attackLine = if lines and math.floor(seed) % 2 == 0
				then {
					Text = pick(lines, seed / 2),
					StartsAt = attack.StartsAt,
				}
				else nil
		end
		if attackLine and fight.Now - attackLine.StartsAt < ATTACK_SECONDS then
			return attackLine
		end
		local turn = math.floor((age - OPENING_SECONDS) / TAUNT_EVERY)
		local startsAt = fight.StageAt + OPENING_SECONDS + turn * TAUNT_EVERY + 1.5
		if fight.Now < startsAt or fight.Now > startsAt + 3.5 then
			return nil
		end
		-- Starts at another taunt each fight, and goes around without repeats.
		return { Text = pick(voice.Taunts, fight.StageAt + turn), StartsAt = startsAt }
	end
end

return Module

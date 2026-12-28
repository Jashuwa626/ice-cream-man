--!strict

export type Saved = {
	Exp: { [string]: number? },
	Points: { [string]: number? },
	-- The ultimate picked in each tree.
	Choices: { [string]: string? },
}

local Module = {}

local function readNumbers(value: unknown): { [string]: number? }
	return if typeof(value) == "table" then value :: any else {}
end

--[[
	Turns whatever the store holds into data to change and save again.
]]
function Module.read(value: unknown): Saved
	local saved = if typeof(value) == "table" then value :: any else {}
	return {
		Exp = readNumbers(saved.Exp),
		Points = readNumbers(saved.Points),
		Choices = if typeof(saved.Choices) == "table" then saved.Choices else {},
	}
end

--[[
	Adds the EXP earned since the last save. Points are never taken back out of a
	skill, so the higher count is always the newer one.
]]
function Module.merge(data: Saved, earned: { [string]: number? }, points: { [string]: number? })
	for role, exp in earned do
		data.Exp[role] = (data.Exp[role] or 0) + (exp :: number)
	end
	for id, count in points do
		data.Points[id] = math.max(data.Points[id] or 0, count :: number)
	end
end

return Module

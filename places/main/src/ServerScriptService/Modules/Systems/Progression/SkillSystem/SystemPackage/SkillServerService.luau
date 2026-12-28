--!strict

const DataStoreService = game:GetService("DataStoreService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const SkillCatalog = require("./SkillCatalog")
const SkillData = require("./SkillData")
const SkillRules = require("./SkillRules")

type Role = SkillCatalog.Role
type Progress = {
	Exp: { [string]: number? },
	Points: { [string]: number? },
	Choices: { [string]: string? },
	-- Earned since the last save.
	Unsaved: { [string]: number? },
	HasChanges: boolean,
	IsLoaded: boolean,
	CanSave: boolean,
}

const STORE_NAME = "Skills"
const STUDIO_STORE_NAME = "StudioSkills"
const AUTOSAVE_SECONDS = 90
const LOAD_RETRY_SECONDS = 6
const LAST_SAVE_TRIES = 4
-- Ten points in each tree, which is enough to try an ultimate skill in Studio.
const STUDIO_EXP = 1675

local Module = {}

local progresses: { [Player]: Progress? } = {}
-- For anybody who is not a player: a character, or a truck for its driver.
local taught: { [Instance]: SkillRules.Points? } = {}
local isSaving: { [Player]: boolean? } = {}
local leaving: { [Player]: boolean? } = {}

local function getStore(): DataStore
	return DataStoreService:GetDataStore(
		if RunService:IsStudio() then STUDIO_STORE_NAME else STORE_NAME
	)
end

local function getPoints(progress: Progress, tree: SkillCatalog.Tree): SkillRules.Points
	return SkillRules.shareUltimate(tree, progress.Points, progress.Choices[tree.Role])
end

local function publish(player: Player, progress: Progress)
	for _, tree in SkillCatalog.Trees do
		player:SetAttribute("Exp_" .. tree.Role, progress.Exp[tree.Role] or 0)
		local points = getPoints(progress, tree)
		for _, skill in tree.Skills do
			player:SetAttribute("Skill_" .. skill.Id, points[skill.Id] or 0)
		end
	end
end

local function addExp(progress: Progress, role: string, amount: number)
	progress.Exp[role] = (progress.Exp[role] or 0) + amount
	progress.Unsaved[role] = (progress.Unsaved[role] or 0) + amount
	progress.HasChanges = true
end

local function addStudioExp(progress: Progress)
	for _, tree in SkillCatalog.Trees do
		addExp(progress, tree.Role, STUDIO_EXP)
	end
end

local function loadAsync(player: Player, progress: Progress)
	while player.Parent and not progress.IsLoaded do
		-- Reading throws when Roblox's data service is busy or down.
		local hasRead, saved = pcall(function()
			return getStore():GetAsync(tostring(player.UserId))
		end)
		local isStudio = RunService:IsStudio()
		if hasRead or isStudio then
			-- Studio has no access to saved data until its game settings allow it.
			progress.CanSave = hasRead
			if isStudio and (not hasRead or saved == nil) then
				addStudioExp(progress)
			end
			local data = SkillData.read(if hasRead then saved else nil)
			SkillData.merge(progress, data.Exp, data.Points)
			progress.Choices = data.Choices
			progress.IsLoaded = true
			publish(player, progress)
			return
		end
		task.wait(LOAD_RETRY_SECONDS)
	end
end

local function saveAsync(player: Player, progress: Progress)
	if not progress.CanSave or not progress.HasChanges or isSaving[player] then
		return
	end
	isSaving[player] = true
	local earned = progress.Unsaved
	local points = table.clone(progress.Points)
	local choices = table.clone(progress.Choices)
	progress.Unsaved = {}
	progress.HasChanges = false
	-- Writing throws when Roblox's data service is busy or down.
	local hasSaved = pcall(function()
		getStore():UpdateAsync(tostring(player.UserId), function(saved: any)
			local data = SkillData.read(saved)
			SkillData.merge(data, earned, points)
			data.Choices = choices
			return data
		end)
	end)
	if not hasSaved then
		for role, exp in earned do
			progress.Unsaved[role] = (progress.Unsaved[role] or 0) + (exp :: number)
		end
		progress.HasChanges = true
	end
	isSaving[player] = nil
end

-- Nothing else saves after this, so a failed try is worth repeating.
local function saveLastAsync(player: Player, progress: Progress)
	for try = 1, LAST_SAVE_TRIES do
		while isSaving[player] do
			task.wait()
		end
		saveAsync(player, progress)
		if not progress.CanSave or not progress.HasChanges then
			return
		end
		task.wait(try)
	end
end

local function onPlayerAdded(player: Player)
	if progresses[player] then
		return
	end
	-- A place that is not published has nowhere to save to.
	local canSave = game.GameId ~= 0
	local progress: Progress = {
		Exp = {},
		Points = {},
		Choices = {},
		Unsaved = {},
		HasChanges = false,
		IsLoaded = not canSave,
		CanSave = canSave,
	}
	progresses[player] = progress
	if canSave then
		task.spawn(loadAsync, player, progress)
	else
		addStudioExp(progress)
	end
	publish(player, progress)
end

local function onPlayerRemoving(player: Player)
	local progress = progresses[player]
	progresses[player] = nil
	if progress then
		leaving[player] = true
		saveLastAsync(player, progress)
		leaving[player] = nil
	end
end

local function onSpend(player: Player, id: unknown)
	local progress = progresses[player]
	local skill, tree = SkillCatalog.find(id)
	-- Until the save loads, nobody knows what the player has.
	if not progress or not progress.IsLoaded or not skill or not tree then
		return
	end
	local points = getPoints(progress, tree)
	local answer = SkillRules.check(tree, skill, points, progress.Exp[tree.Role] or 0)
	if answer == "Ready" then
		progress.Points[skill.Id] = (points[skill.Id] or 0) + 1
	elseif answer ~= "Switch" then
		return
	end
	if skill.Tier == SkillCatalog.UltimateTier then
		progress.Choices[tree.Role] = skill.Id
	end
	progress.HasChanges = true
	publish(player, progress)
	task.spawn(saveAsync, player, progress)
end

--[[
	Gives a character or a truck skills of its own, for as long as it exists.
]]
function Module:Teach(owner: Instance, points: SkillRules.Points)
	taught[owner] = points
	owner.Destroying:Once(function()
		taught[owner] = nil
	end)
end

--[[
	Returns how many points somebody has in a skill.
]]
function Module:GetPoints(owner: Instance, id: string): number
	if not owner:IsA("Player") then
		local points = taught[owner]
		return if points then points[id] or 0 else 0
	end
	local progress = progresses[owner]
	local _, tree = SkillCatalog.find(id)
	return if progress and tree then getPoints(progress, tree)[id] or 0 else 0
end

--[[
	Returns what a skill gives somebody, and 0 for an empty skill.
]]
function Module:GetAmount(owner: Instance, id: string): number
	return SkillCatalog.getAmount(id, Module:GetPoints(owner, id))
end

--[[
	Returns the ultimate somebody has in a role, if any.
]]
function Module:GetUltimate(owner: Instance, role: Role): string?
	local tree = SkillCatalog.getTree(role)
	if not tree then
		return nil
	end
	for _, skill in tree.Skills do
		if skill.Tier == SkillCatalog.UltimateTier and Module:GetPoints(owner, skill.Id) > 0 then
			return skill.Id
		end
	end
	return nil
end

--[[
	Gives a player EXP in one role. Returns the level they reach with it, or nil
	when it stays the same.
]]
function Module:AddExp(player: Player, role: Role, amount: number): number?
	local progress = progresses[player]
	local tree = SkillCatalog.getTree(role)
	if not progress or not tree then
		return nil
	end
	local before = SkillRules.getLevel(tree, progress.Exp[role] or 0)
	addExp(progress, role, amount)
	publish(player, progress)
	local after = SkillRules.getLevel(tree, progress.Exp[role] or 0)
	return if after > before then after else nil
end

function Module:Init()
	ReplicatedStorage.Remotes.SkillSpend.OnServerEvent:Connect(onSpend)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player, progress in progresses do
				task.spawn(saveAsync, player, progress :: Progress)
			end
		end
	end)
	game:BindToClose(function()
		local waiting = 0
		for player, progress in progresses do
			waiting += 1
			task.spawn(function()
				saveLastAsync(player, progress :: Progress)
				waiting -= 1
			end)
		end
		while waiting > 0 or next(isSaving) or next(leaving) do
			task.wait()
		end
	end)
end

return Module

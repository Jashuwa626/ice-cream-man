--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const SkillCatalog = require("../SystemPackage/SkillCatalog")
const SkillIcons = require("./SkillIcons")
const SkillRules = require("../SystemPackage/SkillRules")

type Skill = SkillCatalog.Skill
type Tree = SkillCatalog.Tree
type Node = {
	Skill: Skill,
	Button: TextButton,
	Stroke: UIStroke,
	Icon: ViewportFrame,
	Pips: { Frame },
}

const PANEL_SIZE = Vector2.new(720, 400)
const PANEL_COLOR = Color3.fromRGB(52, 36, 48)
const CARD_COLOR = Color3.fromRGB(78, 58, 78)
const LOCKED_COLOR = Color3.fromRGB(92, 82, 96)
const CREAM = Color3.fromRGB(255, 250, 240)
const FAINT = Color3.fromRGB(212, 200, 212)
const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(150, 240, 150)
const OFF_COLOR = Color3.fromRGB(150, 138, 152)

const NODE_SIZE = 54
const ULTIMATE_SIZE = 64
const TREE_WIDTH = 452
-- Where each tier stands across the tree, and the bars that join them.
const TIER_X = { 0.13, 0.5, 0.86 }
const JOINT_X = { 0.315, 0.68 }
const ROWS: { [number]: { number } } = {
	[1] = { 0.5 },
	[2] = { 0.26, 0.74 },
	[3] = { 0.13, 0.47, 0.81 },
}

local Module = {}

local player = Players.LocalPlayer
local lastRole: SkillCatalog.Role = "Runner"

local function getNumber(name: string): number
	local value = player:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

local function readPoints(tree: Tree): SkillRules.Points
	local points: SkillRules.Points = {}
	for _, skill in tree.Skills do
		points[skill.Id] = getNumber("Skill_" .. skill.Id)
	end
	return points
end

--[[
	Returns how many points the player has left to spend in both trees.
]]
function Module.countUnspent(): number
	local count = 0
	for _, tree in SkillCatalog.Trees do
		count += SkillRules.getUnspent(tree, readPoints(tree), getNumber("Exp_" .. tree.Role))
	end
	return count
end

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addFrame(parent: Instance, position: UDim2, size: UDim2, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.Position = position
	frame.Size = size
	frame.Parent = parent
	return frame
end

local function addText(
	parent: Instance,
	size: number,
	position: UDim2,
	area: UDim2,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = ""
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	label.Position = position
	label.Size = area
	label.Parent = parent
	return label
end

local function addButton(parent: Instance, position: UDim2, size: UDim2): TextButton
	local button = Instance.new("TextButton")
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 18
	button.TextColor3 = PANEL_COLOR
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Position = position
	button.Size = size
	addCorner(button, 12)
	button.Parent = parent
	return button
end

local function addNode(skill: Skill, row: number, map: Frame): Node
	local isUltimate = skill.Tier == SkillCatalog.UltimateTier
	local size = if isUltimate then ULTIMATE_SIZE else NODE_SIZE
	local button =
		addButton(map, UDim2.fromScale(TIER_X[skill.Tier], row), UDim2.fromOffset(size, size))
	button.Name = skill.Id
	button.Text = ""
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.ZIndex = 3
	-- Ultimate skills are square, so their shape sets them apart as well.
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = if isUltimate then UDim.new(0, 18) else UDim.new(1, 0)
	end
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Parent = button
	local icon = SkillIcons.addIcon(skill.Id, button)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.47)
	icon.Size = UDim2.fromScale(0.8, 0.8)
	icon.ZIndex = 4
	local pips: { Frame } = {}
	for index = 1, SkillCatalog.MostPoints do
		local pip = addFrame(
			button,
			UDim2.new(0.5, (index - 2) * 14, 1, -1),
			UDim2.fromOffset(11, 11),
			OFF_COLOR
		)
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.ZIndex = 5
		addCorner(pip, 6)
		local rim = Instance.new("UIStroke")
		rim.Color = PANEL_COLOR
		rim.Thickness = 2
		rim.Parent = pip
		table.insert(pips, pip)
	end
	local name = addText(button, 13, UDim2.new(0.5, 0, 1, 6), UDim2.fromOffset(136, 16), CREAM)
	name.Name = "SkillName"
	name.AnchorPoint = Vector2.new(0.5, 0)
	name.Text = skill.Name
	name.ZIndex = 4
	return { Skill = skill, Button = button, Stroke = stroke, Icon = icon, Pips = pips }
end

local function groupByTier(tree: Tree): { { Skill } }
	local tiers: { { Skill } } = { {}, {}, {} }
	for _, skill in tree.Skills do
		table.insert(tiers[skill.Tier], skill)
	end
	return tiers
end

-- Bars from every skill of one tier to every skill of the next, which light up
-- when that next tier opens.
local function addBranches(tiers: { { Skill } }, map: Frame): { { Frame } }
	local branches: { { Frame } } = {}
	for index, x in JOINT_X do
		local bars: { Frame } = {}
		local before = ROWS[#tiers[index]]
		local after = ROWS[#tiers[index + 1]]
		local top = math.min(before[1], after[1])
		local bottom = math.max(before[#before], after[#after])
		local trunk =
			addFrame(map, UDim2.fromScale(x, top), UDim2.new(0, 6, bottom - top, 6), LOCKED_COLOR)
		trunk.AnchorPoint = Vector2.new(0.5, 0)
		trunk.Position += UDim2.fromOffset(0, -3)
		table.insert(bars, trunk)
		for _, row in before do
			local bar = addFrame(
				map,
				UDim2.fromScale(TIER_X[index], row),
				UDim2.new(x - TIER_X[index], 0, 0, 6),
				LOCKED_COLOR
			)
			bar.AnchorPoint = Vector2.new(0, 0.5)
			table.insert(bars, bar)
		end
		for _, row in after do
			local bar = addFrame(
				map,
				UDim2.fromScale(x, row),
				UDim2.new(TIER_X[index + 1] - x, 0, 0, 6),
				LOCKED_COLOR
			)
			bar.AnchorPoint = Vector2.new(0, 0.5)
			table.insert(bars, bar)
		end
		table.insert(branches, bars)
	end
	return branches
end

local function describe(skill: Skill, points: number): string
	local now = if points > 0
		then "Now: " .. string.format(skill.Effect, skill.Amounts[points])
		else ""
	local nextAmount = skill.Amounts[points + 1]
	local later = if nextAmount
		then (if points > 0 then "Next: " else "First point: ") .. string.format(
			skill.Effect,
			nextAmount
		)
		else ""
	return if now ~= "" and later ~= "" then `{now}\n{later}` else now .. later
end

-- Fills the page with one tree and returns what redraws it.
local function fill(page: Frame, tree: Tree): () -> ()
	local levelText =
		addText(page, 20, UDim2.fromOffset(0, 0), UDim2.fromOffset(150, 24), tree.Color)
	levelText.TextXAlignment = Enum.TextXAlignment.Left
	levelText.TextColor3 = tree.Color:Lerp(CREAM, 0.35)
	local bar = addFrame(page, UDim2.fromOffset(152, 2), UDim2.fromOffset(300, 20), CARD_COLOR)
	addCorner(bar, 10)
	local barFill = addFrame(bar, UDim2.new(), UDim2.fromScale(0, 1), tree.Color)
	addCorner(barFill, 10)
	local barText = addText(bar, 14, UDim2.new(), UDim2.fromScale(1, 1), CREAM)
	barText.ZIndex = 2
	local pointText = addText(page, 18, UDim2.fromOffset(464, 0), UDim2.new(1, -464, 0, 24), GOLD)

	local map =
		addFrame(page, UDim2.fromOffset(0, 32), UDim2.new(0, TREE_WIDTH, 1, -32), PANEL_COLOR)
	map.BackgroundTransparency = 1
	local tiers = groupByTier(tree)
	local branches = addBranches(tiers, map)
	local nodes: { Node } = {}
	for _, skills in tiers do
		for index, skill in skills do
			table.insert(nodes, addNode(skill, ROWS[#skills][index], map))
		end
	end

	local card = addFrame(page, UDim2.fromOffset(464, 32), UDim2.new(1, -464, 1, -32), CARD_COLOR)
	addCorner(card, 14)
	local name = addText(card, 20, UDim2.fromOffset(10, 8), UDim2.new(1, -20, 0, 24), CREAM)
	local detail = addText(card, 15, UDim2.fromOffset(10, 36), UDim2.new(1, -20, 0, 66), FAINT)
	detail.TextYAlignment = Enum.TextYAlignment.Top
	local effect = addText(card, 15, UDim2.fromOffset(10, 104), UDim2.new(1, -20, 0, 54), GOLD)
	effect.TextYAlignment = Enum.TextYAlignment.Top
	local spend = addButton(card, UDim2.new(0, 8, 1, -8), UDim2.new(1, -16, 0, 46))
	spend.Name = "Spend"
	spend.AnchorPoint = Vector2.new(0, 1)
	spend.TextWrapped = true

	local selected = tree.Skills[1]
	local function refresh()
		local points = readPoints(tree)
		local exp = getNumber("Exp_" .. tree.Role)
		local level, into, cost = SkillRules.getLevel(tree, exp)
		local unspent = SkillRules.getUnspent(tree, points, exp)
		levelText.Text = `{tree.Role} level {level}`
		barFill.Size = UDim2.fromScale(if cost > 0 then into / cost else 1, 1)
		barText.Text = if cost > 0 then `{into} / {cost} EXP` else "Top level!"
		pointText.Text = if unspent == 1 then "1 skill point!" else `{unspent} skill points`
		pointText.TextColor3 = if unspent > 0 then GOLD else FAINT

		for index, bars in branches do
			local isOpen = SkillRules.getPointsToOpen(tree, points, index + 1) == 0
			for _, frame in bars do
				frame.BackgroundColor3 = if isOpen then tree.Color else LOCKED_COLOR
			end
		end
		local ultimate = SkillRules.getUltimate(tree, points)
		for _, node in nodes do
			local skill = node.Skill
			local count = points[skill.Id] or 0
			local isPassedOver = skill.Tier == SkillCatalog.UltimateTier
				and ultimate ~= nil
				and ultimate ~= skill
			local isOpen = SkillRules.getPointsToOpen(tree, points, skill.Tier) == 0
				and not isPassedOver
			node.Button.BackgroundColor3 = if isOpen then tree.Color else LOCKED_COLOR
			node.Icon.ImageTransparency = if isOpen then 0 else 0.5
			if skill == selected then
				node.Stroke.Color = CREAM
			elseif count == SkillCatalog.MostPoints then
				node.Stroke.Color = GOLD
			else
				node.Stroke.Color = PANEL_COLOR
			end
			for index, pip in node.Pips do
				pip.BackgroundColor3 = if index <= count then GOLD else OFF_COLOR
			end
		end

		name.Text = selected.Name
		detail.Text = selected.Description
		local answer = SkillRules.check(tree, selected, points, exp)
		-- An ultimate picked later takes over the points of the one before.
		local source = if answer == "Switch" and ultimate then ultimate else selected
		effect.Text = describe(selected, points[source.Id] or 0)
		spend.BackgroundColor3 = if answer == "Ready"
			then GREEN
			elseif answer == "Switch" then GOLD
			else OFF_COLOR
		if answer == "Ready" then
			local isFirst = selected.Tier == SkillCatalog.UltimateTier and not ultimate
			spend.Text = if isFirst then "Pick this ultimate" else "Add a point"
		elseif answer == "Switch" then
			spend.Text = "Switch to this one"
		elseif answer == "Full" then
			spend.Text = "All 3 points in!"
		elseif answer == "Locked" then
			local needed = SkillRules.getPointsToOpen(tree, points, selected.Tier)
			spend.Text =
				`Locked: use {needed} more {if needed == 1 then "point" else "points"} here`
		else
			spend.Text = `Play as {string.lower(tree.Role)} to level up`
		end
	end
	for _, node in nodes do
		node.Button.Activated:Connect(function()
			selected = node.Skill
			refresh()
		end)
	end
	spend.Activated:Connect(function()
		ReplicatedStorage.Remotes.SkillSpend:FireServer(selected.Id)
	end)
	return refresh
end

--[[
	Opens the skill trees on the role that was looked at last.
]]
function Module.open()
	local panel = ModalPanel.open("Skills", "Skills", PANEL_SIZE)
	local tabs: { [string]: TextButton } = {}
	local page: Frame? = nil
	local refreshPage = function() end

	local function refresh()
		for _, tree in SkillCatalog.Trees do
			local tab = tabs[tree.Role]
			local unspent =
				SkillRules.getUnspent(tree, readPoints(tree), getNumber("Exp_" .. tree.Role))
			tab.Text = if unspent > 0 then `{tree.Role} (+{unspent})` else tree.Role
			local isOpen = tree.Role == lastRole
			tab.BackgroundColor3 = if isOpen then tree.Color else CARD_COLOR
			tab.TextColor3 = if isOpen then PANEL_COLOR else CREAM
		end
		refreshPage()
	end
	local function show(tree: Tree)
		lastRole = tree.Role
		if page then
			page:Destroy()
		end
		local newPage =
			addFrame(panel, UDim2.fromOffset(18, 62), UDim2.new(1, -32, 1, -74), PANEL_COLOR)
		newPage.Name = "Page"
		page = newPage
		refreshPage = fill(newPage, tree)
		refresh()
	end
	for index, tree in SkillCatalog.Trees do
		local tab = addButton(
			panel,
			UDim2.fromOffset(140 + (index - 1) * 186, 8),
			UDim2.fromOffset(178, 46)
		)
		tab.Name = tree.Role
		tab.TextSize = 20
		tab.Activated:Connect(function()
			show(tree)
		end)
		tabs[tree.Role] = tab
	end
	show(SkillCatalog.getTree(lastRole) or SkillCatalog.Trees[1])
	local connection = player.AttributeChanged:Connect(refresh)
	panel.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

return Module

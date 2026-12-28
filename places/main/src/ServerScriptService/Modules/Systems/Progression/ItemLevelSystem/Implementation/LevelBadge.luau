--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const ItemLevelRules = require("../SystemPackage/ItemLevelRules")
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

const PLUM = Color3.fromRGB(52, 36, 48)
const CREAM = Color3.fromRGB(255, 250, 240)
const GREEN = Color3.fromRGB(150, 240, 150)
const GOLD = Color3.fromRGB(255, 205, 84)

local Module = {}

local player = Players.LocalPlayer

local function getMark(name: string): number
	local value = player:GetAttribute("Mark_" .. name)
	return if typeof(value) == "number" then value else 0
end

--[[
	Adds an item's level to its card. Once the item has played enough games, the
	badge turns into the button that raises it. Returns what refreshes it.
]]
function Module.add(itemId: string, card: Instance): () -> ()
	local badge = Instance.new("TextButton")
	badge.Name = "Level"
	badge.Position = UDim2.fromOffset(6, 6)
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.FredokaOne
	badge.TextSize = 15
	badge.TextColor3 = PLUM
	badge.ZIndex = 4
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = badge
	local gamesMark, levelMark = ItemLevelRules.getMarkNames(itemId)

	local function refresh()
		local level = ItemLevelRules.getLevel(getMark(levelMark))
		local step = ItemLevelRules.getNextStep(level)
		local games = getMark(gamesMark)
		local canRaise = step ~= nil and games >= step.Games
		badge.Active = canRaise
		badge.Interactable = canRaise
		badge.AutoButtonColor = canRaise
		badge.BackgroundColor3 = if canRaise then GREEN elseif step then CREAM else GOLD
		badge.Size = if canRaise then UDim2.new(1, -12, 0, 44) else UDim2.fromOffset(128, 24)
		if step and canRaise then
			badge.Text = `Level {level + 1}!  {formatNumber(step.Coins)} coins`
		elseif step then
			badge.Text = `Lv {level}  {games}/{step.Games} games`
		else
			badge.Text = `Lv {level} max`
		end
	end
	badge.Activated:Connect(function()
		ReplicatedStorage.Remotes.ItemLevel:FireServer(itemId)
	end)
	refresh()
	badge.Parent = card
	return refresh
end

return Module

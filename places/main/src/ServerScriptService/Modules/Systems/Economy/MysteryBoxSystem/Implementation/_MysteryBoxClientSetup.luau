--!strict

const CollectionService = game:GetService("CollectionService")
const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const BoxRules = require("../SystemPackage/BoxRules")
const BoxSceneClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/BoxSceneClientService"
)
const EquippedTray = require("./_EquippedTray")
const ItemCard = require("./_ItemCard")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const OddsBoard = require("./_OddsBoard")
const PrizePanel = require("./_PrizePanel")
const RoundBoxButton = require("./_RoundBoxButton")
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)

const BOB = 0.35
const BOX_TURN = 0.6 -- radians a second

local Module = {}

local player = Players.LocalPlayer

local function isInHub(): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Hub" or activity == "Queued"
end

local function getGrade(rarity: string): number
	for grade, tier in BoxRules.Tiers do
		if tier.Name == rarity then
			return grade
		end
	end
	return 1
end

local function describe(itemId: string): BoxSceneClientService.Prize?
	local item = LoadoutCatalog.find(itemId)
	local rarity = item and item.Rarity
	if not item or not rarity then
		return nil
	end
	return {
		Name = item.Name,
		Line = rarity,
		Color = ItemCard.getColor(item),
		Grade = getGrade(rarity),
		Build = function()
			return ItemCard.buildModel(item)
		end,
	}
end

-- In a game the corner of the screen says it all, and nobody has time for a panel.
local function onRevealed(itemId: string, duplicateCoins: number)
	local prize = LoadoutCatalog.find(itemId)
	if prize and isInHub() then
		PrizePanel.open(prize, duplicateCoins)
	end
end

local function onStarted()
	if isInHub() then
		ModalPanel.close()
		PrizePanel.close()
	end
end

local function floatBox(box: Instance)
	if not box:IsA("Model") then
		return
	end
	local rest = box:GetPivot()
	RunService.PreRender:Connect(function()
		if isInHub() then
			local now = os.clock()
			box:PivotTo(
				rest
					* CFrame.new(0, (1 + math.sin(now * 2)) * BOB, 0)
					* CFrame.Angles(0, now * BOX_TURN, 0)
			)
		end
	end)
end

function Module:Start()
	OddsBoard.build()
	CollectionService:GetInstanceAddedSignal("HubBox"):Connect(floatBox)
	for _, box in CollectionService:GetTagged("HubBox") do
		floatBox(box)
	end
	BoxSceneClientService:SetPrizes(describe)
	BoxSceneClientService:SetReveal(onRevealed)
	BoxSceneClientService:SetStarted(onStarted)
	BoxSceneClientService:SetStill(function()
		return GuiService.ReducedMotionEnabled or SettingsClientService:Get().HasCalmCamera
	end)
	RoundBoxButton.start(isInHub)
	task.spawn(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "MyStuff"
		gui.ResetOnSpawn = false
		gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		gui.Parent = player:WaitForChild("PlayerGui")
		local tray = EquippedTray.build(gui)
		local function refresh()
			tray.Visible = isInHub() and not player:GetAttribute("IsOpeningBox")
			if not isInHub() then
				ModalPanel.close()
				PrizePanel.close()
			end
		end
		player:GetAttributeChangedSignal("Activity"):Connect(refresh)
		player:GetAttributeChangedSignal("IsOpeningBox"):Connect(refresh)
		refresh()
	end)
end

return Module

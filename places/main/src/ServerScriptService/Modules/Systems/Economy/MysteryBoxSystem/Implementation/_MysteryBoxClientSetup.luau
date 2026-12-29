--!strict

const CollectionService = game:GetService("CollectionService")
const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const BoxRules = require("../SystemPackage/BoxRules")
const BoxScene = require("../SystemPackage/BoxScene")
const BoxSceneClientService = require("../SystemPackage/BoxSceneClientService")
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
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)

-- The orb gets a moment to itself before the panel says what it is.
const PANEL_SECONDS = BoxScene.RevealSeconds + 0.7

const BOB = 0.35
const BOX_TURN = 0.6 -- radians a second

local Module = {}

local player = Players.LocalPlayer
local newest = 0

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

local function onBoxOpened(
	opener: Player,
	itemId: string,
	duplicateCoins: number,
	stance: CFrame,
	height: number
)
	local prize = LoadoutCatalog.find(itemId)
	local character = opener.Character
	-- Somebody in a game is too far away to see the hub.
	if not prize or not prize.Rarity or not character or not isInHub() then
		return
	end
	local isOwn = opener == player
	local isStill = GuiService.ReducedMotionEnabled or SettingsClientService:Get().HasCalmCamera
	if isOwn then
		ModalPanel.close()
		PrizePanel.close()
	end
	BoxSceneClientService:Play({
		Character = character,
		Stance = stance,
		Height = height,
		Color = ItemCard.getColor(prize),
		Grade = getGrade(prize.Rarity :: string),
		Camera = if not isOwn then "None" elseif isStill then "Cut" else "Glide",
	})
	if isOwn then
		newest += 1
		local opening = newest
		task.delay(PANEL_SECONDS, function()
			if opening == newest and isInHub() then
				PrizePanel.open(prize, duplicateCoins)
			end
		end)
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
	ReplicatedStorage.Remotes.MysteryBox.OnClientEvent:Connect(onBoxOpened)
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
				if player.Character then
					BoxSceneClientService:Stop(player.Character)
				end
			end
		end
		player:GetAttributeChangedSignal("Activity"):Connect(refresh)
		player:GetAttributeChangedSignal("IsOpeningBox"):Connect(refresh)
		refresh()
	end)
end

return Module

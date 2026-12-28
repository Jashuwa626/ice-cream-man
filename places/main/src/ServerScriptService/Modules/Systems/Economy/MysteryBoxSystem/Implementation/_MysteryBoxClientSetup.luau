--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxSpinner = require("./_BoxSpinner")
const CollectionPanel = require("./_CollectionPanel")
const EquippedTray = require("./_EquippedTray")
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)

const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)

const LILAC = Color3.fromRGB(200, 176, 250)

local Module = {}

local player = Players.LocalPlayer

local function isInHub(): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Hub" or activity == "Queued"
end

function Module:Start()
	ReplicatedStorage.Remotes.MysteryBox.OnClientEvent:Connect(
		function(itemId: string, duplicateCoins: number)
			ModalPanel.close()
			BoxSpinner.openAsync(itemId, duplicateCoins, isInHub)
		end
	)
	task.spawn(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "MyStuff"
		gui.ResetOnSpawn = false
		gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		local button = HudView.createButton({
			Name = "MyStuff",
			Text = "My stuff",
			Size = UDim2.fromOffset(112, 52),
			Color = LILAC,
		}, gui)
		button.Position = UDim2.fromOffset(12, 60)
		button.Activated:Connect(CollectionPanel.toggle)
		gui.Parent = player:WaitForChild("PlayerGui")
		local tray = EquippedTray.build(gui)
		local function refresh()
			button.Visible = isInHub()
			tray.Visible = isInHub()
			if not isInHub() then
				ModalPanel.close()
			end
		end
		player:GetAttributeChangedSignal("Activity"):Connect(refresh)
		refresh()
	end)
end

return Module

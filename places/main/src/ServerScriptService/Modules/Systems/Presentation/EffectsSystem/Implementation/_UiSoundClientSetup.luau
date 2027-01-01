--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const PressFeelClientService = require("../SystemPackage/PressFeelClientService")
const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

-- The buttons of a game in progress have sounds of their own.
const QUIET_GUIS = { Hud = true, TouchGui = true }
const EQUIP_ATTRIBUTES = { "PetId", "GadgetId", "WeaponId", "VehicleId" }

local Module = {}

local player = Players.LocalPlayer

-- What lies behind a screen to catch taps isn't a button to anybody.
local function isBackdrop(button: GuiButton): boolean
	return string.sub(button.Name, 1, 5) == "Shade"
end

local function celebrateEquip()
	-- What was worn last time comes back on joining, without a press.
	if PressFeelClientService:HasFreshMark() then
		PressFeelClientService:Burst()
	end
end

local function onDescendantAdded(descendant: Instance)
	if not descendant:IsA("GuiButton") then
		return
	end
	local isRound = descendant.Parent ~= nil and descendant.Parent.Name == "TouchButtons"
	if not isBackdrop(descendant) and not isRound then
		PressFeelClientService:Watch(descendant)
	end
	descendant.Activated:Connect(function()
		local gui = descendant:FindFirstAncestorWhichIsA("ScreenGui")
		if gui and not QUIET_GUIS[gui.Name] then
			playLocalSound("Tap")
		end
	end)
end

function Module:Init()
	for _, name in EQUIP_ATTRIBUTES do
		player:GetAttributeChangedSignal(name):Connect(function()
			if player:GetAttribute(name) ~= nil then
				playLocalSound("Equip")
				celebrateEquip()
			end
		end)
	end
	player:GetAttributeChangedSignal("SuitId"):Connect(function()
		-- Taken by a truck, the suit pops with a sound of its own.
		if player:GetAttribute("SuitId") ~= nil then
			playLocalSound("Inflate")
			celebrateEquip()
		end
	end)
	ReplicatedStorage.Remotes.Purchase.OnClientEvent:Connect(function(hasBought: boolean)
		if hasBought then
			PressFeelClientService:Burst()
		else
			PressFeelClientService:Shake()
		end
	end)
	task.spawn(function()
		local playerGui = player:WaitForChild("PlayerGui")
		playerGui.DescendantAdded:Connect(onDescendantAdded)
		for _, descendant in playerGui:GetDescendants() do
			onDescendantAdded(descendant)
		end
	end)
end

return Module

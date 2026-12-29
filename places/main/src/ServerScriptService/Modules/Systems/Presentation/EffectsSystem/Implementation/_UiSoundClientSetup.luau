--!strict

const Players = game:GetService("Players")

const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

-- The buttons of a game in progress have sounds of their own.
const QUIET_GUIS = { Hud = true, TouchGui = true }
const EQUIP_ATTRIBUTES = { "PetId", "GadgetId", "WeaponId", "VehicleId" }

local Module = {}

local player = Players.LocalPlayer

local function onDescendantAdded(descendant: Instance)
	if not descendant:IsA("GuiButton") then
		return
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
			end
		end)
	end
	player:GetAttributeChangedSignal("SuitId"):Connect(function()
		-- Taken by a truck, the suit pops with a sound of its own.
		if player:GetAttribute("SuitId") ~= nil then
			playLocalSound("Inflate")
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

--!strict

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)
const TouchMoveClientService = require("../SystemPackage/TouchMoveClientService")
const VehicleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleClientService"
)

local Module = {}

local player = Players.LocalPlayer

local function canMove(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not humanoid or humanoid.Health <= 0 or not camera then
		return false
	end
	-- Cutscenes hold the camera, and so does the truck's own view.
	local isInCutscene = camera.CameraType == Enum.CameraType.Scriptable
		and not VehicleClientService:IsDriving()
	return not isInCutscene
		and not SpectateClientService:IsWatching()
		and not ModalPanel.isOpen()
		and not player:GetAttribute("IsOpeningBox")
end

function Module:Start()
	RunService.Heartbeat:Connect(function()
		local hasTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		TouchMoveClientService:SetShown(hasTouch and canMove())
	end)
end

return Module

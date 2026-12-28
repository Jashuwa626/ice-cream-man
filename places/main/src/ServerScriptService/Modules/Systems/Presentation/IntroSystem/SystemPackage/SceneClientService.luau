--!strict

const Players = game:GetService("Players")

const HIDDEN_GUIS = { "Hud", "Wallet", "BossBar" }
const RUNNER_VIEW = 70

local Module = {}

--[[
	Shows or hides everything on the screen that would cover a scene.
]]
function Module:SetGuisShown(isShown: boolean)
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	for _, name in HIDDEN_GUIS do
		local gui = playerGui and playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") then
			gui.Enabled = isShown
		end
	end
end

--[[
	Gives a runner their camera back after a scene. The truck's own takes over by
	itself.
]]
function Module:ReturnCamera()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if character and character:GetAttribute("IsRunner") and root and root:IsA("BasePart") then
		camera.FieldOfView = RUNNER_VIEW
		camera.CFrame = CFrame.lookAlong(root.Position, Vector3.new(0, -0.15, -1))
		camera.CameraType = Enum.CameraType.Custom
	end
end

return Module

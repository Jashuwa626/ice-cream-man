--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")

const HIDDEN_GUIS = { "Hud", "Wallet", "BossBar", "Elimination" }
const PICKUP_TAG = "Pickup"
const NORMAL_VIEW = 70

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
	for _, pickup in CollectionService:GetTagged(PICKUP_TAG) do
		local label = pickup:FindFirstChildOfClass("BillboardGui")
		if label then
			label.Enabled = isShown and (pickup :: BasePart).Transparency < 1
		end
	end
end

--[[
	Gives a player their camera back after a scene. The truck's own and a
	spectator's take over by themselves.
]]
function Module:ReturnCamera()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	camera.FieldOfView = NORMAL_VIEW
	camera.CameraType = Enum.CameraType.Custom
	if character and character:GetAttribute("IsRunner") and root and root:IsA("BasePart") then
		camera.CFrame = CFrame.lookAlong(root.Position, Vector3.new(0, -0.15, -1))
	end
end

return Module

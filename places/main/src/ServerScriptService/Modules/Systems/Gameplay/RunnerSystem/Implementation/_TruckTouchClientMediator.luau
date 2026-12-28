--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const ImpactRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/ImpactRules"
)
const VehicleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleClientService"
)

const RESEND_SECONDS = 0.2

local Module = {}

local sentAt: { [Model]: number? } = setmetatable({}, { __mode = "k" }) :: any

local function isTouching(chassis: BasePart, root: BasePart): boolean
	return ImpactRules.isTouching({
		LocalPosition = chassis.CFrame:PointToObjectSpace(root.Position),
		LocalVelocity = Vector3.zero,
		TruckSize = chassis.Size,
		TopSpeed = 1,
		IsAirborne = false,
		IsDriven = true,
	})
end

-- Tells the server which runners the truck touches on the driver's own screen.
local function reportTouches()
	local truck = workspace:FindFirstChild("Truck")
	local chassis = truck and truck:FindFirstChild("Chassis")
	if not VehicleClientService:IsDriving() or not chassis or not chassis:IsA("BasePart") then
		return
	end
	local now = os.clock()
	for _, character in workspace:GetChildren() do
		if not character:IsA("Model") or not character:GetAttribute("IsRunner") then
			continue
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if
			root
			and root:IsA("BasePart")
			and now - (sentAt[character] or 0) >= RESEND_SECONDS
			and isTouching(chassis, root)
		then
			sentAt[character] = now
			ReplicatedStorage.Remotes.VehicleTouch:FireServer(character)
		end
	end
end

function Module:Init()
	RunService.Heartbeat:Connect(reportTouches)
end

return Module

--!strict

const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const CannonRules = require("../SystemPackage/CannonRules")
const ShotMarker = require("../SystemPackage/ShotMarker")
const VehicleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleClientService"
)

const DOTS = 12

local Module = {}

local function raycast(origin: Vector3, offset: Vector3): RaycastResult?
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { hill }
	params.RespectCanCollide = true
	return workspace:Raycast(origin, offset, params)
end

local function hasRunnerNear(position: Vector3): boolean
	for _, character in workspace:GetChildren() do
		local root = character:FindFirstChild("HumanoidRootPart")
		if
			character:GetAttribute("IsRunner")
			and root
			and root:IsA("BasePart")
			and (root.Position - position).Magnitude <= CannonRules.Radius
		then
			return true
		end
	end
	return false
end

-- The chassis of a tank that this player drives and that has its shot ready.
local function getLoadedTank(): BasePart?
	local truck = workspace:FindFirstChild("Truck")
	local readyAt = truck and truck:GetAttribute("CannonReadyAt")
	if
		UserInputService.PreferredInput ~= Enum.PreferredInput.Touch
		or not VehicleClientService:IsDriving()
		or typeof(readyAt) ~= "number"
		or readyAt > workspace:GetServerTimeNow()
	then
		return nil
	end
	local chassis = truck and truck:FindFirstChild("Chassis")
	return if chassis and chassis:IsA("BasePart") then chassis else nil
end

function Module:Start()
	local marker = ShotMarker.new(DOTS)
	RunService.PreRender:Connect(function()
		local chassis = getLoadedTank()
		local landing = if chassis then CannonRules.findLanding(chassis.CFrame, raycast) else nil
		if not chassis or not landing then
			ShotMarker.hide(marker)
			return
		end
		local muzzle = CannonRules.getMuzzle(chassis.CFrame)
		ShotMarker.show(
			marker,
			landing.Position,
			landing.Normal,
			CannonRules.Radius,
			hasRunnerNear(landing.Position)
		)
		ShotMarker.showPath(marker, function(share)
			return CannonRules.getPoint(muzzle, landing.Position, CannonRules.Rise, share)
		end)
	end)
end

return Module

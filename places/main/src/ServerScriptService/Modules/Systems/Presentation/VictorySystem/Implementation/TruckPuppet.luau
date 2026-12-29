--!strict

const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const VehicleModelBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleModelBuilder"
)

export type Puppet = {
	Model: Model,
	Lift: number, -- of its middle over the ground
	Length: number,
}

local Module = {}

local lastId: string? = nil

--[[
	Remembers which vehicle is out this round. It may be gone by the end.
]]
function Module.remember()
	local truck = workspace:FindFirstChild("Truck")
	local id = truck and truck:GetAttribute("VehicleId")
	if typeof(id) == "string" then
		lastId = id
	end
end

--[[
	Builds the vehicle that was driven this round for a scene.
]]
function Module.build(size: number, parent: Instance): Puppet
	local vehicle = VehicleCatalog.find(lastId) or VehicleCatalog.Default
	local model = VehicleModelBuilder.build(vehicle, CFrame.identity)
	-- Runtime code looks for a "Truck" of its own, but only right in the workspace.
	for _, descendant in model:GetDescendants() do
		if
			descendant:IsA("Sound")
			or descendant:IsA("ParticleEmitter")
			or descendant.Name == "Shield"
		then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		end
	end
	-- Keeps its face awake.
	model:SetAttribute("IsLive", true)
	model:ScaleTo(size)
	model:PivotTo(CFrame.identity)
	local lowest = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local turn = part.CFrame.Rotation
			local half = part.Size / 2
			local reach = math.abs(turn.RightVector.Y) * half.X
				+ math.abs(turn.UpVector.Y) * half.Y
				+ math.abs(turn.LookVector.Y) * half.Z
			lowest = math.min(lowest, part.Position.Y - reach)
		end
	end
	model.Parent = parent
	return { Model = model, Lift = -lowest, Length = vehicle.Size.Z * size }
end

return Module

--!strict

const RunService = game:GetService("RunService")

const HoseRules = require("./HoseRules")
const loopSound = require("@game/ServerScriptService/Modules/Utilities/loopSound")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const DROPS = 18
const SPLASHES = 6
const FLIGHTS_PER_SECOND = 1.7
const SPLASHES_PER_SECOND = 3
const TURN_RESPONSE = 14
const WALL_CHECKS = 5
-- A column stands along its own X axis.
const UPRIGHT = CFrame.Angles(0, 0, math.rad(90))
const COLORS = {
	Color3.fromRGB(86, 176, 232),
	Color3.fromRGB(142, 208, 246),
	Color3.fromRGB(232, 246, 255),
}

local Module = {}

local folder: Folder? = nil
local drops: { Part } = {}
local splashes: { Part } = {}
local sound: Sound? = nil
local yaw = 0
local ownYaw: number? = nil
local marker: Part? = nil

local function getTruck(): (Model?, BasePart?)
	local model = workspace:FindFirstChild("Truck")
	local chassis = model and model:FindFirstChild("Chassis")
	if not model or not model:IsA("Model") or not chassis or not chassis:IsA("BasePart") then
		return nil, nil
	end
	return model, chassis
end

local function turnGun(deltaTime: number)
	local model = getTruck()
	local pivot = model and model:FindFirstChild("HosePivot")
	local joint = pivot and pivot:FindFirstChild("Hose")
	if not model or not joint or not joint:IsA("Motor6D") then
		yaw = 0
		return
	end
	local aim = model:GetAttribute("HoseYaw")
	local goal = ownYaw or (if typeof(aim) == "number" then aim else 0)
	yaw += (goal - yaw) * (1 - math.exp(-TURN_RESPONSE * deltaTime))
	joint.Transform = CFrame.Angles(0, yaw, 0)
end

-- How much of the jet is left before a wall stops it.
local function getReach(chassis: CFrame): number
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return 1
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { hill }
	params.RespectCanCollide = true
	local from = HoseRules.getPoint(chassis, yaw, 0)
	for check = 1, WALL_CHECKS do
		local to = HoseRules.getPoint(chassis, yaw, check / WALL_CHECKS)
		local hit = workspace:Raycast(from, to - from, params)
		if hit then
			return (check - 1 + hit.Distance / (to - from).Magnitude) / WALL_CHECKS
		end
		from = to
	end
	return 1
end

local function getFolder(): Folder
	if folder then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "HoseWater"
	for index = 1, DROPS do
		local drop = Shapes.block("Drop", Vector3.one, CFrame.identity, COLORS[index % 3 + 1])
		drop.CastShadow = false
		drop.Parent = made
		table.insert(drops, drop)
	end
	for index = 1, SPLASHES do
		local splash = Shapes.block("Splash", Vector3.one, CFrame.identity, COLORS[index % 3 + 1])
		splash.CastShadow = false
		splash.Parent = made
		table.insert(splashes, splash)
	end
	folder = made
	return made
end

local function drawJet(chassis: CFrame)
	local reach = getReach(chassis)
	local now = os.clock()
	for index, drop in drops do
		local share = (now * FLIGHTS_PER_SECOND + index / DROPS) % 1 * reach
		local position = HoseRules.getPoint(chassis, yaw, share)
		local ahead = HoseRules.getPoint(chassis, yaw, share + 0.02)
		local width = 0.7 + share * 1.5
		drop.Size = Vector3.new(width, width, 3.4)
		drop.CFrame = CFrame.lookAt(position, ahead) * CFrame.Angles(0, 0, index * 0.7)
	end
	local landing = HoseRules.getPoint(chassis, yaw, reach)
	for index, splash in splashes do
		local share = (now * SPLASHES_PER_SECOND + index / SPLASHES) % 1
		local angle = index * 2.4
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * share * 5
		splash.Size = Vector3.one * (1.5 - share)
		splash.CFrame = CFrame.new(landing + out + Vector3.yAxis * 14 * share * (1 - share))
			* CFrame.Angles(share * 5, angle, 0)
	end
end

-- Shows the driver where the water lands, before and while they spray.
local function drawMarker(chassis: BasePart?)
	if not chassis or not ownYaw then
		if marker then
			marker.Parent = nil
		end
		return
	end
	local disc = marker
		or Shapes.column("HoseMarker", 7, 0.12, CFrame.identity, COLORS[2], {
			Material = Enum.Material.Neon,
			Transparency = 0.55,
		})
	marker = disc
	disc.CastShadow = false
	local frame = chassis.CFrame
	local landing = HoseRules.getPoint(frame, yaw, getReach(frame))
	disc.CFrame = CFrame.new(landing) * frame.Rotation * CFrame.new(0, 0.3, 0) * UPRIGHT
	disc.Parent = workspace
end

local function playWater(chassis: BasePart, isSpraying: boolean)
	if not isSpraying then
		if sound then
			sound:Destroy()
			sound = nil
		end
		return
	end
	if sound and sound.Parent == chassis then
		return
	end
	sound = loopSound("HoseSpray", chassis)
end

local function update()
	local model, chassis = getTruck()
	local isSpraying = model ~= nil and model:GetAttribute("IsSpraying") == true
	if chassis then
		playWater(chassis, isSpraying)
	end
	drawMarker(chassis)
	if isSpraying and chassis then
		getFolder().Parent = workspace
		drawJet(chassis.CFrame)
	elseif folder then
		folder.Parent = nil
	end
end

--[[
	Turns the gun of this player's own truck right away, and marks where its water
	lands. Nil goes back to what the server says.
]]
function Module:SetOwnYaw(newYaw: number?)
	ownYaw = newYaw
end

function Module:Init()
	RunService.PreAnimation:Connect(turnGun)
	RunService.PreRender:Connect(update)
end

return Module

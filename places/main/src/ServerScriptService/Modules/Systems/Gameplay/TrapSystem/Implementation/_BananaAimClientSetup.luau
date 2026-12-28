--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const PeelBuilder = require("../SystemPackage/PeelBuilder")
const RunnerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerClientService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const SkillCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillCatalog"
)
const ThrowArc = require("../SystemPackage/ThrowArc")

const DOTS = 16
const DOT_COLOR = Color3.fromRGB(255, 250, 225)
const TARGET_COLOR = Color3.fromRGB(255, 205, 50)
const FLOW_SPEED = 1.6
-- Skips the part of the path that runs through the runner's own head.
const FIRST_DOT = 0.14
-- A peel leaves from the throwing hand, or the runner's own head would hide it.
const HAND_OFFSET = 2.2
const TRAIL_SECONDS = 0.28

local Module = {}

local dots: { Part } = {}
local target: Part? = nil
local aimPoint: Vector3? = nil
local isAiming = false

local function getPointAt(points: { Vector3 }, share: number): Vector3
	local place = share * (#points - 1) + 1
	local index = math.clamp(math.floor(place), 1, #points - 1)
	return points[index]:Lerp(points[index + 1], place - index)
end

local function hidePreview()
	for _, dot in dots do
		dot.Parent = nil
	end
	if target then
		target.Parent = nil
	end
end

local function buildPreview()
	for index = 1, DOTS do
		local size = 0.62 - index / DOTS * 0.26
		local dot = Shapes.puff("AimDot", Vector3.one * size, CFrame.identity, DOT_COLOR)
		dot.CastShadow = false
		table.insert(dots, dot)
	end
	local disc = Shapes.column("AimTarget", 5, 0.15, CFrame.identity, TARGET_COLOR)
	disc.Material = Enum.Material.Neon
	disc.Transparency = 0.45
	disc.CastShadow = false
	target = disc
end

local function getReach(): number
	local points = Players.LocalPlayer:GetAttribute("Skill_BananaBag")
	return 1
		+ SkillCatalog.getAmount("BananaBag", if typeof(points) == "number" then points else 0)
			/ 100
end

local function updatePreview()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hill = workspace:FindFirstChild("Hill")
	aimPoint = RunnerClientService:GetAimPoint()
	if not aimPoint or not root or not root:IsA("BasePart") or not hill then
		hidePreview()
		return
	end
	local arc = ThrowArc.trace(root.Position + Vector3.yAxis * 2, aimPoint, hill, getReach())
	local flow = os.clock() * FLOW_SPEED % 1
	for index, dot in dots do
		dot.CFrame = CFrame.new(
			getPointAt(arc.Points, FIRST_DOT + (1 - FIRST_DOT) * (index - 1 + flow) / DOTS)
		)
		dot.Parent = workspace
	end
	local landing = arc.Landing
	if target and landing then
		target.CFrame = landing * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90))
		target.Parent = workspace
	end
end

-- A yellow streak behind the peel makes a quick throw easy to follow.
local function addTrail(peel: Model)
	local root = peel.PrimaryPart
	if not root then
		return
	end
	local trail = Instance.new("Trail")
	for _, side in { -1, 1 } do
		local edge = Instance.new("Attachment")
		edge.Position = Vector3.xAxis * side * 0.9
		edge.Parent = root
		if side == -1 then
			trail.Attachment0 = edge
		else
			trail.Attachment1 = edge
		end
	end
	trail.Color = ColorSequence.new(TARGET_COLOR)
	trail.Transparency = NumberSequence.new(0.25, 1)
	trail.Lifetime = TRAIL_SECONDS
	trail.FaceCamera = true
	trail.LightEmission = 0.4
	trail.Parent = root
end

-- Every client flies its own copy, so the throw is smooth for everybody.
local function flyPeel(origin: Vector3, aimedAt: Vector3, reach: number)
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return
	end
	local arc = ThrowArc.trace(origin, aimedAt, hill, reach)
	local peel = PeelBuilder.build(CFrame.new(origin))
	peel.Name = "FlyingBanana"
	addTrail(peel)
	local flat = (arc.Points[#arc.Points] - origin) * Vector3.new(1, 0, 1)
	local toHand = if flat.Magnitude > 0.1
		then flat.Unit:Cross(Vector3.yAxis) * HAND_OFFSET
		else Vector3.zero
	peel:PivotTo(CFrame.new(origin + toHand))
	peel.Parent = workspace
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local share = (os.clock() - startedAt) / arc.Seconds
		if share >= 1 then
			connection:Disconnect()
			peel:Destroy()
			return
		end
		local spin = CFrame.Angles(share * 9, share * 5, 0)
		local spot = getPointAt(arc.Points, share) + toHand * (1 - share)
		peel:PivotTo(CFrame.new(spot) * spin)
	end)
end

function Module:Init()
	buildPreview()
	RunnerClientService:OnHold("Banana", function(isHeld: boolean)
		isAiming = isHeld
		if isHeld then
			updatePreview()
			return
		end
		hidePreview()
		if aimPoint then
			ReplicatedStorage.Remotes.BananaThrow:FireServer(aimPoint)
		end
	end)
	ReplicatedStorage.Remotes.BananaThrow.OnClientEvent:Connect(flyPeel)
	RunService.RenderStepped:Connect(function()
		if isAiming then
			updatePreview()
		end
	end)
end

return Module

--!strict

const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const MineRules = require("./MineRules")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Mine = {
	Model: Model,
	Ground: CFrame,
	IsArmed: boolean,
	OnTripped: (root: BasePart) -> (),
}

const RED = Color3.fromRGB(236, 60, 56)
const GLOW = Color3.fromRGB(255, 26, 22)
const DARK = Color3.fromRGB(48, 44, 56)
const STEEL = Color3.fromRGB(150, 156, 170)
const TOSS_SECONDS = 0.45
const ARM_SECONDS = 0.35

local Module = {}

local mines: { Mine } = {}
local getWalkers: () -> { BasePart } = function()
	return {}
end

local function build(): Model
	local model = Instance.new("Model")
	model.Name = "TripMine"
	local base = Shapes.column("Base", 3.4, 0.5, CFrame.new(0, 0.25, 0), DARK)
	base.Parent = model
	model.PrimaryPart = base
	Shapes.column("Band", 3.6, 0.2, CFrame.new(0, 0.42, 0), RED).Parent = model
	Shapes.column("Cap", 2.2, 0.5, CFrame.new(0, 0.7, 0), STEEL).Parent = model
	Shapes.column("Post", 0.42, 1, CFrame.new(0, 1.05, 0), DARK).Parent = model
	Shapes.block("Light", Vector3.one * 0.9, CFrame.new(0, 1.6, 0), GLOW, {
		Material = Enum.Material.Neon,
	}).Parent =
		model
	return model
end

local function addWire(mine: Mine)
	local size = Vector3.new(MineRules.Spacing, 0.34, 0.34)
	local cframe = mine.Ground * CFrame.new(0, MineRules.WireHeight, 0)
	local wire = Shapes.block("Wire", size, cframe, GLOW, { Material = Enum.Material.Neon })
	wire.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 9
	light.Parent = wire
	wire.Parent = mine.Model
end

local function remove(mine: Mine)
	local index = table.find(mines, mine)
	if index then
		table.remove(mines, index)
	end
	mine.Model:Destroy()
end

local function toss(mine: Mine, from: CFrame)
	local root = mine.Model.PrimaryPart :: BasePart
	local target = mine.Ground * CFrame.new(0, 0.25, 0) * root.CFrame.Rotation
	for _, part in mine.Model:GetChildren() do
		if part:IsA("BasePart") then
			local goal = target * root.CFrame:ToObjectSpace(part.CFrame)
			part.CFrame = from * part.CFrame
			local info =
				TweenInfo.new(TOSS_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(part, info, { CFrame = goal }):Play()
		end
	end
end

local function check()
	if #mines == 0 then
		return
	end
	for _, root in getWalkers() do
		for _, mine in mines do
			local offset = mine.Ground:PointToObjectSpace(root.Position)
			if mine.IsArmed and MineRules.isTripping(offset) then
				remove(mine)
				mine.OnTripped(root)
				break
			end
		end
	end
end

--[[
	Throws a mine from the truck to a spot on the ground, where a wire goes up to
	either side of it. Its X axis runs along the wire.
]]
function Module:Lay(
	from: CFrame,
	ground: CFrame,
	seconds: number,
	onTripped: (root: BasePart) -> ()
)
	local mine: Mine = {
		Model = build(),
		Ground = ground,
		IsArmed = false,
		OnTripped = onTripped,
	}
	toss(mine, from)
	mine.Model.Parent = workspace
	table.insert(mines, mine)
	task.delay(TOSS_SECONDS + ARM_SECONDS, function()
		if table.find(mines, mine) then
			mine.IsArmed = true
			addWire(mine)
		end
	end)
	task.delay(seconds, remove, mine)
end

--[[
	Returns the ground under every armed mine, for bots to look out for.
]]
function Module:GetArmed(): { CFrame }
	local grounds: { CFrame } = {}
	for _, mine in mines do
		if mine.IsArmed then
			table.insert(grounds, mine.Ground)
		end
	end
	return grounds
end

function Module:Clear()
	for _, mine in mines do
		mine.Model:Destroy()
	end
	table.clear(mines)
end

--[[
	Sets who can trip a wire, by the root part of each.
]]
function Module:SetWalkers(newGetWalkers: () -> { BasePart })
	getWalkers = newGetWalkers
end

function Module:Init()
	RunService.Heartbeat:Connect(check)
end

return Module

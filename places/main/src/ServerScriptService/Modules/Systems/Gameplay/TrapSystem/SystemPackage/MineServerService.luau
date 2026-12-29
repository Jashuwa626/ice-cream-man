--!strict

const RunService = game:GetService("RunService")

const MineRules = require("./MineRules")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Mine = {
	Model: Model,
	Ground: CFrame,
	ArmedAt: number, -- workspace server time
	IsTripped: boolean,
	OnBlast: OnBlast,
}
type OnBlast = (position: Vector3, stepped: BasePart) -> ()

const RED = Color3.fromRGB(236, 60, 56)
const GLOW = Color3.fromRGB(255, 26, 22)
const DARK = Color3.fromRGB(48, 44, 56)
const STEEL = Color3.fromRGB(150, 156, 170)

local Module = {}

local mines: { Mine } = {}
local getWalkers: () -> { BasePart } = function()
	return {}
end

local function build(ground: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "TripMine"
	local base = Shapes.column("Base", 3.4, 0.5, CFrame.new(0, 0.25, 0), DARK)
	base.Parent = model
	model.WorldPivot = CFrame.identity
	Shapes.column("Band", 3.6, 0.2, CFrame.new(0, 0.42, 0), RED).Parent = model
	Shapes.column("Cap", 2.2, 0.5, CFrame.new(0, 0.7, 0), STEEL).Parent = model
	Shapes.block("Light", Vector3.one * 0.9, CFrame.new(0, 1.2, 0), GLOW, {
		Material = Enum.Material.Neon,
	}).Parent =
		model
	-- How close is too close. Clients show it once the mine is armed.
	local ring =
		Shapes.column("Ring", MineRules.StepRadius * 2, 0.12, CFrame.new(0, 0.1, 0), GLOW, {
			Transparency = 1,
		})
	ring.CastShadow = false
	ring.Parent = model
	model:PivotTo(ground)
	return model
end

local function remove(mine: Mine): boolean
	local index = table.find(mines, mine)
	if not index then
		return false
	end
	table.remove(mines, index)
	mine.Model:Destroy()
	return true
end

local function trip(mine: Mine, stepped: BasePart)
	mine.IsTripped = true
	mine.Model:SetAttribute("TrippedAt", workspace:GetServerTimeNow())
	task.delay(MineRules.FuseSeconds, function()
		-- A new round may have cleared it.
		if remove(mine) then
			mine.OnBlast(mine.Ground.Position, stepped)
		end
	end)
end

local function check()
	if #mines == 0 then
		return
	end
	local now = workspace:GetServerTimeNow()
	local walkers = getWalkers()
	for _, mine in mines do
		if mine.IsTripped or now < mine.ArmedAt then
			continue
		end
		for _, root in walkers do
			if MineRules.isStepping(root.Position - mine.Ground.Position) then
				trip(mine, root)
				break
			end
		end
	end
end

--[[
	Pops a mine out of the truck after a wait, to a spot on the ground. Clients draw
	its flight. It goes off by itself, whatever happens to the others.
]]
function Module:Lay(from: Vector3, ground: CFrame, wait: number, seconds: number, onBlast: OnBlast)
	local tossedAt = workspace:GetServerTimeNow() + wait
	local landsAt = tossedAt + MineRules.TossSeconds
	local mine: Mine = {
		Model = build(ground),
		Ground = ground,
		ArmedAt = landsAt + MineRules.ArmSeconds,
		IsTripped = false,
		OnBlast = onBlast,
	}
	mine.Model:SetAttribute("From", from)
	mine.Model:SetAttribute("TossedAt", tossedAt)
	mine.Model:SetAttribute("ArmedAt", mine.ArmedAt)
	mine.Model:AddTag("TripMine")
	mine.Model.Parent = workspace
	table.insert(mines, mine)
	task.delay(mine.ArmedAt - workspace:GetServerTimeNow() + seconds, function()
		if not mine.IsTripped then
			remove(mine)
		end
	end)
end

--[[
	Returns the ground under every armed mine, for bots to look out for.
]]
function Module:GetArmed(): { CFrame }
	local grounds: { CFrame } = {}
	for _, mine in mines do
		if workspace:GetServerTimeNow() >= mine.ArmedAt then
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
	Sets who can set off a mine, by the root part of each.
]]
function Module:SetWalkers(newGetWalkers: () -> { BasePart })
	getWalkers = newGetWalkers
end

function Module:Init()
	RunService.Heartbeat:Connect(check)
end

return Module

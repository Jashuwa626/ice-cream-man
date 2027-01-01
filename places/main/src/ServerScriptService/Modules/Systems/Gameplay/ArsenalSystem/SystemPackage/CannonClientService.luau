--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const CannonRules = require("./CannonRules")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Shot = {
	Scoop: Part,
	Shade: Part,
	Origin: Vector3,
	Landing: Vector3,
	StartedAt: number,
	Seconds: number,
	Rise: number,
}

const SCOOP_SIZE = 3.6
const PINK = Color3.fromRGB(250, 134, 164)
const WARNING = Color3.fromRGB(255, 84, 120)
const PUDDLE_SECONDS = 6

local Module = {}

local shots: { Shot } = {}

local function addPuddle(position: Vector3, normal: Vector3)
	for index = 0, 6 do
		local angle = index / 6 * math.pi * 2
		local reach = if index == 0 then 0 else 3.6
		local size = if index == 0 then 9 else 4 + index % 3
		local puddle = Shapes.block(
			"Puddle",
			Vector3.new(size, 0.3 + index * 0.02, size * 0.8),
			CFrame.lookAt(position, position + normal)
				* CFrame.Angles(math.rad(-90), 0, 0)
				* CFrame.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
				* CFrame.Angles(0, index * 1.1, 0),
			PINK
		)
		puddle.Parent = workspace
		task.delay(PUDDLE_SECONDS, function()
			puddle:Destroy()
		end)
	end
end

local function onFired(
	origin: Vector3,
	landing: Vector3,
	normal: Vector3,
	seconds: number,
	rise: number,
	radius: number
)
	local scoop = Shapes.block("CannonScoop", Vector3.one * SCOOP_SIZE, CFrame.new(origin), PINK)
	scoop.Parent = workspace
	-- The ring shows runners the exact spot to leave.
	local flat = CFrame.lookAt(landing, landing + normal) * CFrame.Angles(math.rad(-90), 0, 0)
	local shade = Shapes.column(
		"CannonShade",
		radius * 2,
		0.3,
		flat * CFrame.new(0, 0.2, 0),
		WARNING,
		{ Transparency = 0.5, Material = Enum.Material.Neon }
	)
	shade.Parent = workspace
	table.insert(shots, {
		Scoop = scoop,
		Shade = shade,
		Origin = origin,
		Landing = landing,
		StartedAt = os.clock(),
		Seconds = seconds,
		Rise = rise,
	})
	task.delay(seconds, addPuddle, landing, normal)
end

local function update()
	for index = #shots, 1, -1 do
		local shot = shots[index]
		local share = (os.clock() - shot.StartedAt) / shot.Seconds
		if share >= 1 then
			shot.Scoop:Destroy()
			shot.Shade:Destroy()
			table.remove(shots, index)
			continue
		end
		local point = CannonRules.getPoint(shot.Origin, shot.Landing, shot.Rise, share)
		shot.Scoop.CFrame = CFrame.new(point) * CFrame.Angles(share * 9, share * 5, 0)
		shot.Shade.Transparency = 0.5 + math.sin(share * 30) * 0.2
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.Cannon.OnClientEvent:Connect(onFired)
	RunService.PreRender:Connect(update)
end

return Module

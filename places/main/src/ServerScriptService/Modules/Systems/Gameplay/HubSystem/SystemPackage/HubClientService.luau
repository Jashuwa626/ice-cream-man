--!strict

const RunService = game:GetService("RunService")

const HubLayout = require("./HubLayout")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

export type RingLook = "Idle" | "Alone" | "Ready"

const COLORS = {
	Idle = Color3.fromRGB(60, 160, 255),
	Alone = Color3.fromRGB(255, 84, 96),
	Ready = Color3.fromRGB(70, 220, 255),
}

const HOOP_COUNT = 5
const HOOP_SEGMENTS = 28
const HOOP_TRAVEL = 46
const HOOP_SPEED = 6
const COLOR_RESPONSE = 7
const SIGN_HEIGHT = 10

local Module = {}

type Ring = {
	Walls: { Part },
	Hoops: { Part },
	Light: PointLight,
	Title: TextLabel,
	Subtitle: TextLabel,
	Sparkles: ParticleEmitter,
}

local ring: Ring? = nil
local targetColor = COLORS.Idle
local color = COLORS.Idle

local function addSignLine(parent: Instance, position: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0, position)
	label.Size = UDim2.fromScale(1, height)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(40, 28, 60)
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function build(): Ring
	local folder = Instance.new("Folder")
	folder.Name = "HubRing"
	local center = HubLayout.Center
	local walls: { Part } = {}
	-- A second, narrower beam makes the light look thicker toward the middle.
	for index, share in { 1, 0.72 } do
		local wall = Shapes.column(
			"Hologram",
			HubLayout.RingRadius * 2 * share,
			HubLayout.RingHeight,
			CFrame.new(center + Vector3.yAxis * HubLayout.RingHeight / 2),
			color,
			{ Material = Enum.Material.Neon, Transparency = if index == 1 then 0.78 else 0.88 }
		)
		wall.CastShadow = false
		wall.Parent = folder
		table.insert(walls, wall)
	end

	local hoops: { Part } = {}
	local length = HubLayout.RingRadius * 2 * math.pi / HOOP_SEGMENTS * 1.04
	for _ = 1, HOOP_COUNT * HOOP_SEGMENTS do
		local piece = Shapes.block(
			"Hoop",
			Vector3.new(length, 0.35, 0.35),
			CFrame.new(center),
			color,
			{ Material = Enum.Material.Neon }
		)
		piece.CastShadow = false
		piece.Parent = folder
		table.insert(hoops, piece)
	end

	local anchor = Shapes.block(
		"Anchor",
		Vector3.new(18, 1, 18),
		CFrame.new(center + Vector3.yAxis),
		color,
		{ Transparency = 1 }
	)
	anchor.Parent = folder
	local light = Instance.new("PointLight")
	light.Range = 44
	light.Brightness = 1.6
	light.Parent = anchor
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Rate = 26
	sparkles.Lifetime = NumberRange.new(2, 4)
	sparkles.Speed = NumberRange.new(6, 12)
	sparkles.EmissionDirection = Enum.NormalId.Top
	sparkles.Size = NumberSequence.new(0.7, 0)
	sparkles.LightEmission = 0.8
	sparkles.Parent = anchor

	local board = Instance.new("BillboardGui")
	board.Name = "RingSign"
	board.Size = UDim2.fromScale(30, 9)
	board.StudsOffsetWorldSpace = Vector3.yAxis * SIGN_HEIGHT
	board.LightInfluence = 0
	board.AlwaysOnTop = true
	board.MaxDistance = 260
	local title = addSignLine(board, 0, 0.62)
	local subtitle = addSignLine(board, 0.64, 0.34)
	board.Parent = anchor
	folder.Parent = workspace
	return {
		Walls = walls,
		Hoops = hoops,
		Light = light,
		Title = title,
		Subtitle = subtitle,
		Sparkles = sparkles,
	}
end

local function animate(view: Ring, deltaTime: number)
	color = color:Lerp(targetColor, 1 - math.exp(-COLOR_RESPONSE * deltaTime))
	local now = os.clock()
	for _, wall in view.Walls do
		wall.Color = color
	end
	view.Light.Color = color
	view.Sparkles.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.5))

	local cframes: { CFrame } = {}
	for index, piece in view.Hoops do
		local hoop = (index - 1) // HOOP_SEGMENTS
		local angle = (index - 1) % HOOP_SEGMENTS / HOOP_SEGMENTS * math.pi * 2
		local travel = (now * HOOP_SPEED + hoop * HOOP_TRAVEL / HOOP_COUNT) % HOOP_TRAVEL
		local radius = HubLayout.RingRadius + math.sin(now * 2 + hoop) * 0.35
		local position = Vector3.new(math.cos(angle) * radius, travel, math.sin(angle) * radius)
		local outward = position * Vector3.new(1, 0, 1)
		table.insert(cframes, CFrame.lookAlong(HubLayout.Center + position, outward))
		piece.Color = color
		piece.Transparency = travel / HOOP_TRAVEL
	end
	workspace:BulkMoveTo(view.Hoops, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

--[[
	Sets the ring's color and the two lines that float above it.
]]
function Module:SetRing(look: RingLook, title: string, subtitle: string)
	if ring then
		targetColor = COLORS[look] :: Color3
		ring.Title.Text = title
		ring.Subtitle.Text = subtitle
	end
end

function Module:Init()
	local view = build()
	ring = view
	RunService.PreRender:Connect(function(deltaTime: number)
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - HubLayout.Center).Magnitude < 600 then
			animate(view, deltaTime)
		end
	end)
end

return Module

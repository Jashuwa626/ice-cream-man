--!strict

const HillLayout = require("./HillLayout")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

export type ShellLook = {
	WallColor: Color3,
	WallMaterial: Enum.Material?,
	FloorColor: Color3,
	FloorMaterial: Enum.Material?,
	GlassColor: Color3?, -- nil for a front without windows
	SecretColor: Color3, -- the wall that lets runners through
	ExitColor: Color3?, -- a curtain over the way out in back, nil for a bare gap
}

const WALL_HEIGHT = 12
const FRONT_THICKNESS = 2
const FLOOR_THICKNESS = 4
-- Havens stand level on a slope, so their walls reach into the ground.
const FOUNDATION = 5
const SILL_HEIGHT = 2.6
const WINDOW_TOP = 8
const CORNER_WIDTH = 1
const BARRIER_HEIGHT = 3.2
const EXIT_HEIGHT = 7.5
const CURTAIN_STRIPS = 5

local Module = {}

Module.WallHeight = WALL_HEIGHT
Module.SillHeight = SILL_HEIGHT
Module.WindowTop = WINDOW_TOP
Module.PanelWidth = HillLayout.CubbyHalfLength - HillLayout.DoorWidth / 2

local function createWallAdder(parent: Instance, cubby: HillLayout.Cubby, look: ShellLook)
	local front = HillLayout.getShopFront(cubby)
	-- Walls are given by their height above the floor and run into the ground.
	return function(name: string, x: number, z: number, size: Vector3): Part
		local part = Shapes.block(
			name,
			size + Vector3.yAxis * FOUNDATION,
			front * CFrame.new(x, (size.Y - FOUNDATION) / 2, z),
			look.WallColor,
			{ Material = look.WallMaterial }
		)
		part.CanCollide = true
		part.CanQuery = true
		part.Parent = parent
		return part
	end
end

-- Keeps the front of the floor from flickering through the wall above it.
const FLOOR_INSET = 0.06

local function addFloor(parent: Instance, cubby: HillLayout.Cubby, look: ShellLook)
	local depth = HillLayout.getHavenDepth(cubby)
	local floor = Shapes.block(
		"HutFloor",
		Vector3.new(HillLayout.CubbyHalfLength * 2, FLOOR_THICKNESS, depth),
		HillLayout.getShopFront(cubby)
			* CFrame.new(0, -FLOOR_THICKNESS / 2, depth / 2 + FLOOR_INSET),
		look.FloorColor,
		{ Material = look.FloorMaterial }
	)
	floor.CanCollide = true
	floor.CanQuery = true
	floor.Parent = parent
end

-- The way out, where a haven has one, is a gap in the back wall that runners walk
-- through, curtain and all.
local function addBackExit(
	parent: Instance,
	cubby: HillLayout.Cubby,
	look: ShellLook,
	transparency: number
)
	local addWall = createWallAdder(parent, cubby, look)
	local front = HillLayout.getShopFront(cubby)
	local z = HillLayout.getHavenDepth(cubby) - 0.5
	local half = HillLayout.CubbyHalfLength - 1
	if not cubby.HasBackExit then
		local size = Vector3.new(half * 2, WALL_HEIGHT, 1)
		addWall("HutBack", 0, z, size).Transparency = transparency
		return
	end
	local exitX = HillLayout.getBackExitX(cubby)
	local gap = HillLayout.BackExitWidth
	for _, span in { Vector2.new(-half, exitX - gap / 2), Vector2.new(exitX + gap / 2, half) } do
		local size = Vector3.new(span.Y - span.X, WALL_HEIGHT, 1)
		addWall("HutBack", (span.X + span.Y) / 2, z, size).Transparency = transparency
	end
	local header = Shapes.block(
		"HutHeader",
		Vector3.new(gap, WALL_HEIGHT - EXIT_HEIGHT, 1),
		front * CFrame.new(exitX, (WALL_HEIGHT + EXIT_HEIGHT) / 2, z),
		look.WallColor,
		{ Material = look.WallMaterial, Transparency = transparency }
	)
	header.CanCollide = true
	header.CanQuery = true
	header.Parent = parent
	local exitColor = look.ExitColor
	if not exitColor then
		return
	end
	local stripWidth = gap / CURTAIN_STRIPS
	for strip = 1, CURTAIN_STRIPS do
		local x = exitX - gap / 2 + (strip - 0.5) * stripWidth
		local curtain = Shapes.block(
			"Curtain",
			Vector3.new(stripWidth, EXIT_HEIGHT - strip % 2 * 0.5, 0.4),
			front * CFrame.new(x, EXIT_HEIGHT / 2 + strip % 2 * 0.25, z - strip % 2 * 0.25),
			exitColor:Lerp(Color3.new(1, 1, 1), strip % 2 * 0.14)
		)
		curtain:AddTag("SecretDoor")
		curtain.Parent = parent
	end
end

local function addBack(
	parent: Instance,
	cubby: HillLayout.Cubby,
	look: ShellLook,
	transparency: number
)
	if cubby.HasSecretRoom then
		local width = HillLayout.CubbyHalfLength * 2 - 2
		local secret = createWallAdder(parent, cubby, look)(
			"HutBack",
			0,
			HillLayout.CubbyDepth - 0.5,
			Vector3.new(width, WALL_HEIGHT, 1)
		)
		secret.CanCollide = false
		secret.Color = look.SecretColor
		secret:AddTag("SecretDoor")
	end
	addBackExit(parent, cubby, look, transparency)
end

--[[
	Builds a closed room with a door too narrow for a truck, and windows to
	watch the road through when the look has glass.
]]
function Module.buildRoom(parent: Instance, cubby: HillLayout.Cubby, look: ShellLook)
	local front = HillLayout.getShopFront(cubby)
	local addWall = createWallAdder(parent, cubby, look)
	local half = HillLayout.CubbyHalfLength
	local depth = HillLayout.getHavenDepth(cubby)
	local panelWidth = Module.PanelWidth
	addFloor(parent, cubby, look)

	local ceiling = Shapes.block(
		"HutCeiling",
		Vector3.new(half * 2, 1, depth),
		front * CFrame.new(0, WALL_HEIGHT + 0.5, depth / 2),
		look.WallColor,
		{ Material = look.WallMaterial }
	)
	ceiling.CanCollide = true
	ceiling.CanQuery = true
	ceiling.Parent = parent

	for _, side in { -1, 1 } do
		local x = side * (HillLayout.DoorWidth + panelWidth) / 2
		local z = FRONT_THICKNESS / 2
		addWall("HutSide", side * (half - 0.5), depth / 2, Vector3.new(1, WALL_HEIGHT, depth))
		if not look.GlassColor then
			addWall("HutFront", x, z, Vector3.new(panelWidth, WALL_HEIGHT, FRONT_THICKNESS))
			continue
		end
		addWall("HutFront", x, z, Vector3.new(panelWidth, SILL_HEIGHT, FRONT_THICKNESS))
		for _, edge in { -1, 1 } do
			addWall(
				"HutPier",
				x + edge * (panelWidth - CORNER_WIDTH) / 2,
				z,
				Vector3.new(CORNER_WIDTH, WALL_HEIGHT, FRONT_THICKNESS)
			)
		end
		local header = Shapes.block(
			"HutHeader",
			Vector3.new(panelWidth, WALL_HEIGHT - WINDOW_TOP, FRONT_THICKNESS),
			front * CFrame.new(x, (WINDOW_TOP + WALL_HEIGHT) / 2, z),
			look.WallColor,
			{ Material = look.WallMaterial }
		)
		local glass = Shapes.block(
			"HutGlass",
			Vector3.new(panelWidth - CORNER_WIDTH * 2, WINDOW_TOP - SILL_HEIGHT, 0.3),
			front * CFrame.new(x, (SILL_HEIGHT + WINDOW_TOP) / 2, z),
			look.GlassColor,
			{ Transparency = 0.78 }
		)
		glass.CastShadow = false
		for _, part in { header, glass } do
			part.CanCollide = true
			part.CanQuery = true
			part.Parent = parent
		end
	end
	addBack(parent, cubby, look, 0)
end

--[[
	Fences a clearing without a roof. Runners can hop the low barrier in front,
	and no truck gets in, not even one thrown through the air. The fences are
	invisible, for the caller to cover with whatever grows there.
]]
function Module.buildClearing(parent: Instance, cubby: HillLayout.Cubby, look: ShellLook)
	local front = HillLayout.getShopFront(cubby)
	local addWall = createWallAdder(parent, cubby, look)
	local half = HillLayout.CubbyHalfLength
	local depth = HillLayout.getHavenDepth(cubby)
	addFloor(parent, cubby, look)
	for _, side in { -1, 1 } do
		local x = side * (HillLayout.DoorWidth + Module.PanelWidth) / 2
		local size = Vector3.new(Module.PanelWidth, BARRIER_HEIGHT, FRONT_THICKNESS)
		addWall("Barrier", x, FRONT_THICKNESS / 2, size).Transparency = 1
		local wall =
			addWall("HutSide", side * (half - 0.5), depth / 2, Vector3.new(1, WALL_HEIGHT, depth))
		wall.Transparency = 1
	end
	addBack(parent, cubby, look, if cubby.HasSecretRoom then 0 else 1)
	local guard = Shapes.block(
		"TruckGuard",
		Vector3.new(half * 2, 60, 1),
		front * CFrame.new(0, 26, 0.5),
		Color3.new(1, 1, 1),
		{ Transparency = 1 }
	)
	guard.CanCollide = true
	guard.CastShadow = false
	guard.CollisionGroup = "TruckGuard"
	guard.Parent = parent
end

return Module

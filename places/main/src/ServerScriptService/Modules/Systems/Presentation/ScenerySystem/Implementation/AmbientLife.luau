--!strict

const ActorClientService = require("../SystemPackage/ActorClientService")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const SceneryClientService = require("../SystemPackage/SceneryClientService")

type ActorPiece = ActorClientService.ActorPiece
type Group = SceneryClientService.Group

const WHITE = Color3.fromRGB(255, 252, 244)
const GRAY = Color3.fromRGB(168, 176, 190)
const ORANGE = Color3.fromRGB(250, 160, 60)
const HULL = Color3.fromRGB(104, 70, 54)
-- Feathers and wings as they look in the wild.
const FEATHERS = {
	Color3.fromRGB(72, 62, 56),
	Color3.fromRGB(104, 88, 72),
	Color3.fromRGB(58, 64, 76),
}
const BUTTERFLIES = { Color3.fromRGB(206, 128, 52), Color3.fromRGB(226, 220, 196) }
const SAILS = {
	Color3.fromRGB(226, 220, 206),
	Color3.fromRGB(150, 62, 54),
	Color3.fromRGB(62, 86, 110),
}

local Module = {}

local random = Random.new(31)

local function getBird(body: Color3, wing: Color3, scale: number): { ActorPiece }
	return {
		{ Size = Vector3.new(1.1, 1, 2.6) * scale, Offset = CFrame.identity, Color = body },
		{
			Size = Vector3.new(0.5, 0.4, 0.9) * scale,
			Offset = CFrame.new(0, 0, -1.5 * scale),
			Color = ORANGE,
		},
		{
			Size = Vector3.new(3.2, 0.3, 1.2) * scale,
			Offset = CFrame.new(-1.8 * scale, 0.2, 0),
			Color = wing,
			Swing = 0.55,
			IsWing = true,
		},
		{
			Size = Vector3.new(3.2, 0.3, 1.2) * scale,
			Offset = CFrame.new(1.8 * scale, 0.2, 0),
			Color = wing,
			Swing = -0.55,
			IsWing = true,
		},
	}
end

local function getCircle(center: Vector3, radius: number, speed: number, phase: number)
	return function(seconds: number): CFrame
		local angle = phase + seconds * speed
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local ahead = Vector3.new(-out.Z, 0, out.X) * math.sign(speed)
		local bob = math.sin(seconds * 0.7 + phase) * 3
		return CFrame.lookAlong(center + out * radius + Vector3.yAxis * bob, ahead)
			* CFrame.Angles(0, 0, math.sign(speed) * -0.25)
	end
end

local function addButterfly(group: Group, home: Vector3, color: Color3)
	local phase = random:NextNumber(0, 6)
	local wing = { Size = Vector3.new(1, 0.12, 1.1), Color = color, IsWing = true }
	ActorClientService:Add(
		group.Folder,
		{
			{ Size = Vector3.new(0.25, 0.25, 1), Offset = CFrame.identity, Color = HULL },
			{
				Size = wing.Size,
				Offset = CFrame.new(-0.55, 0, 0),
				Color = color,
				Swing = 1,
				IsWing = true,
			},
			{
				Size = wing.Size,
				Offset = CFrame.new(0.55, 0, 0),
				Color = color,
				Swing = -1,
				IsWing = true,
			},
		},
		16,
		function(seconds)
			local time = seconds * 0.5 + phase
			local wander = Vector3.new(
				math.sin(time) * 5,
				math.sin(time * 2.3) * 1.4 + math.sin(seconds * 7) * 0.2,
				math.cos(time * 0.8) * 5
			)
			return CFrame.new(home + wander) * CFrame.Angles(0, time * 1.3, 0)
		end
	)
end

local function addSailboat(group: Group, home: Vector3, color: Color3, phase: number)
	ActorClientService:Add(
		group.Folder,
		{
			{
				Size = Vector3.new(24, 5, 8),
				Offset = CFrame.new(0, 1, 0),
				Color = HULL,
				Shape = "Block",
			},
			{
				Size = Vector3.new(25, 1, 9),
				Offset = CFrame.new(0, 3.8, 0),
				Color = WHITE,
				Shape = "Block",
			},
			{
				Size = Vector3.new(0.8, 34, 0.8),
				Offset = CFrame.new(0, 18, 0),
				Color = HULL,
				Shape = "Block",
			},
			{
				Size = Vector3.new(0.5, 27, 12),
				Offset = CFrame.new(6.6, 19, 0) * CFrame.Angles(0, -math.pi / 2, 0),
				Color = color,
				Shape = "Wedge",
			},
			{
				Size = Vector3.new(0.5, 21, 9),
				Offset = CFrame.new(-5.2, 16, 0) * CFrame.Angles(0, math.pi / 2, 0),
				Color = WHITE,
				Shape = "Wedge",
			},
		},
		0,
		function(seconds)
			local sail = math.sin(seconds * 0.03 + phase) * 90
			return CFrame.new(home + Vector3.new(sail, math.sin(seconds * 0.9 + phase) * 0.8, 0))
				* CFrame.Angles(0, 0, math.sin(seconds * 0.8 + phase) * 0.06)
		end
	)
end

--[[
	Birds over the trees and a few butterflies by the road.
]]
function Module.fillForest(group: Group)
	for index = 1, 9 do
		local center = HillLayout.toWorld(random:NextNumber(-90, 90), 62, 40 + index * 42)
		ActorClientService:Add(
			group.Folder,
			getBird(FEATHERS[index % #FEATHERS + 1], FEATHERS[2], 0.9),
			9,
			getCircle(center, random:NextNumber(24, 50), 0.35, index)
		)
	end
	for index = 1, 8 do
		local side = if index % 2 == 0 then -1 else 1
		local home = HillLayout.toWorld(side * random:NextNumber(24, 29), 4, index * 52)
		addButterfly(group, home, BUTTERFLIES[index % #BUTTERFLIES + 1])
	end
end

--[[
	Gulls over the pier and street, and sailboats out on the water.
]]
function Module.fillBeach(group: Group)
	for index = 1, 10 do
		local center = if index <= 5
			then Vector3.new(random:NextNumber(-70, 70), 34, 130 + index * 40)
			else HillLayout.toWorld(random:NextNumber(-40, 40), 60, (index - 5) * 80)
		ActorClientService:Add(
			group.Folder,
			getBird(WHITE, GRAY, 1),
			6,
			getCircle(
				center,
				random:NextNumber(18, 44),
				if index % 2 == 0 then 0.4 else -0.4,
				index
			)
		)
	end
	for index = 1, 6 do
		addSailboat(
			group,
			Vector3.new(index * 130 - 455, 0, 480 + index % 3 * 130),
			SAILS[index % #SAILS + 1],
			index
		)
	end
end

return Module

--!strict

const RunService = game:GetService("RunService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Kind = "Woman" | "Man" | "Child"
type Mood = "Jump" | "Clap" | "Fists"
type Limb = "LeftArm" | "RightArm" | nil

type Piece = { Part: Part, Offset: CFrame, Limb: Limb }

type Fan = {
	Spot: CFrame,
	Scale: number,
	Mood: Mood,
	Beat: number, -- cheers a second
	Phase: number,
	Pieces: { Piece },
}

const KINDS: { Kind } = { "Woman", "Man", "Child", "Woman", "Child", "Man" }
const MOODS: { Mood } = { "Fists", "Jump", "Clap" }
const SCALES: { [string]: number } = { Woman = 1, Man = 1.08, Child = 0.68 }
const SKINS = {
	Color3.fromRGB(255, 214, 178),
	Color3.fromRGB(232, 178, 134),
	Color3.fromRGB(190, 130, 90),
	Color3.fromRGB(136, 88, 62),
	Color3.fromRGB(96, 62, 48),
}
const HAIRS = {
	Color3.fromRGB(48, 34, 30),
	Color3.fromRGB(110, 68, 42),
	Color3.fromRGB(214, 170, 96),
	Color3.fromRGB(172, 78, 46),
	Color3.fromRGB(206, 204, 206),
}
const CLOTHES = {
	Color3.fromRGB(222, 104, 124),
	Color3.fromRGB(84, 158, 190),
	Color3.fromRGB(236, 186, 92),
	Color3.fromRGB(122, 178, 124),
	Color3.fromRGB(150, 122, 194),
	Color3.fromRGB(232, 226, 214),
}
const PANTS = { Color3.fromRGB(58, 66, 92), Color3.fromRGB(92, 72, 62), Color3.fromRGB(70, 76, 80) }
const SHOULDER = 4

local Module = {}

local fans: { Fan } = {}
local connection: RBXScriptConnection? = nil
local startedAt = 0

local function createFan(spot: CFrame, index: number, parent: Instance): Fan
	local random = Random.new(index * 31)
	local function pick(colors: { Color3 }): Color3
		return colors[random:NextInteger(1, #colors)]
	end
	local kind = KINDS[(index - 1) % #KINDS + 1] :: Kind
	local skin, hair, top, pants = pick(SKINS), pick(HAIRS), pick(CLOTHES), pick(PANTS)
	local scale = SCALES[kind] * random:NextNumber(0.94, 1.06)
	local pieces: { Piece } = {}
	local function add(size: Vector3, offset: CFrame, color: Color3, limb: Limb)
		local part = Shapes.block("Fan", size * scale, spot, color)
		part.CastShadow = false
		part.Parent = parent
		table.insert(pieces, {
			Part = part,
			Offset = CFrame.new(offset.Position * scale) * offset.Rotation,
			Limb = limb,
		})
	end
	add(Vector3.new(0.85, 2, 0.9), CFrame.new(-0.48, 1, 0), pants)
	add(Vector3.new(0.85, 2, 0.9), CFrame.new(0.48, 1, 0), pants)
	add(Vector3.new(2, 2.1, 1), CFrame.new(0, 3, 0), top)
	add(Vector3.new(1.3, 1.3, 1.25), CFrame.new(0, 4.75, 0), skin)
	add(Vector3.new(1.45, 0.5, 1.4), CFrame.new(0, 5.4, 0.05), hair)
	if kind == "Woman" then
		-- Long hair down the back, and a skirt.
		add(Vector3.new(1.45, 2, 0.4), CFrame.new(0, 4.4, 0.65), hair)
		add(Vector3.new(2.3, 1.1, 1.3), CFrame.new(0, 1.8, 0), top)
	elseif kind == "Child" and index % 2 == 0 then
		-- A cap with a peak.
		add(Vector3.new(1.4, 0.25, 0.9), CFrame.new(0, 5.25, -0.95), top)
	end
	-- Arms hang from the shoulder, so a cheer can swing them.
	add(Vector3.new(0.75, 2, 0.8), CFrame.new(-1.4, 0, 0), skin, "LeftArm")
	add(Vector3.new(0.75, 2, 0.8), CFrame.new(1.4, 0, 0), skin, "RightArm")
	local face = Instance.new("Decal")
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = pieces[4].Part
	return {
		Spot = spot,
		Scale = scale,
		Mood = MOODS[index % #MOODS + 1] :: Mood,
		Beat = random:NextNumber(1.3, 1.9),
		Phase = random:NextNumber(0, 1),
		Pieces = pieces,
	}
end

local function getArm(fan: Fan, side: number, swing: number): CFrame
	local shoulder = CFrame.new(0, SHOULDER * fan.Scale, 0)
	local hang = CFrame.new(0, -0.8 * fan.Scale, 0)
	if fan.Mood == "Clap" then
		-- Forward, with the hands meeting in the middle.
		return shoulder * CFrame.Angles(1.45, 0, side * (-0.35 - swing * 0.35)) * hang
	elseif fan.Mood == "Fists" then
		local pump = if side > 0 then swing else 1 - swing
		return shoulder * CFrame.Angles(2.3 + pump * 0.7, 0, side * 0.12) * hang
	end
	return shoulder * CFrame.Angles(0, 0, side * (2.4 + swing * 0.4)) * hang
end

local function update()
	local time = os.clock() - startedAt
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for _, fan in fans do
		local beat = (time * fan.Beat + fan.Phase) % 1
		local swing = math.abs(math.sin(beat * math.pi * 2))
		local hop = if fan.Mood == "Clap" then swing * 0.15 else math.sin(beat * math.pi) * 1.5
		local base = fan.Spot + Vector3.yAxis * hop
		local left, right = getArm(fan, -1, swing), getArm(fan, 1, swing)
		for _, piece in fan.Pieces do
			local offset = piece.Offset
			if piece.Limb then
				offset = (if piece.Limb == "LeftArm" then left else right) * offset
			end
			table.insert(parts, piece.Part)
			table.insert(cframes, base * offset)
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

--[[
	Fills spots with cheering townsfolk, who face along each spot. Everybody leaves
	when the parent is destroyed and Clear is called.
]]
function Module:Fill(spots: { CFrame }, parent: Instance)
	Module:Clear()
	startedAt = os.clock()
	for index, spot in spots do
		table.insert(fans, createFan(spot, index, parent))
	end
	connection = RunService.PreRender:Connect(update)
end

function Module:Clear()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	table.clear(fans)
end

return Module

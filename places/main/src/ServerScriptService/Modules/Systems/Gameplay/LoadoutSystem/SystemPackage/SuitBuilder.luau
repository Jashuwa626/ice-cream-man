--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Shape = "Puff" | "Block" | "Column"
type Piece = {
	Limb: string,
	Shape: Shape,
	Size: Vector3, -- a column is X wide and Y tall
	Offset: CFrame, -- from the middle of the limb, facing -Z
	Color: Color3,
}

const SKIN = Color3.fromRGB(242, 196, 158)
const SHADE = Color3.fromRGB(224, 170, 132)
const BLACK = Color3.fromRGB(34, 32, 40)
const TRIM = Color3.fromRGB(62, 58, 72)
-- Of the figure the pieces are measured on.
const TORSO_HEIGHT = 1.6
const HEAD_HEIGHT = 1.2
const SMALLEST_SCALE = 0.7
const LARGEST_SCALE = 1.35
-- Holds the arms out over the belly, as an inflated suit does.
const ARM_SPREAD = 0.5
const ARM_LEAN = math.rad(32)

const PIECES: { Piece } = {
	{
		Limb = "UpperTorso",
		Shape = "Puff",
		Size = Vector3.new(3.95, 2.85, 3.6),
		Offset = CFrame.new(0, -0.5, -0.15),
		Color = SKIN,
	},
	{
		Limb = "UpperTorso",
		Shape = "Puff",
		Size = Vector3.new(2.7, 1, 1.9),
		Offset = CFrame.new(0, 0.5, 0),
		Color = SKIN,
	},
	-- Belly button.
	{
		Limb = "UpperTorso",
		Shape = "Puff",
		Size = Vector3.new(0.28, 0.24, 0.16),
		Offset = CFrame.new(0, -0.62, -1.94),
		Color = SHADE,
	},
	-- The belt, its front flap, and the knot at the back.
	{
		Limb = "UpperTorso",
		Shape = "Column",
		Size = Vector3.new(3.6, 0.6, 3.6),
		Offset = CFrame.new(0, -1.2, -0.12),
		Color = BLACK,
	},
	{
		Limb = "UpperTorso",
		Shape = "Column",
		Size = Vector3.new(3.66, 0.12, 3.66),
		Offset = CFrame.new(0, -1.2, -0.12),
		Color = TRIM,
	},
	{
		Limb = "UpperTorso",
		Shape = "Block",
		Size = Vector3.new(1.1, 1.15, 0.2),
		Offset = CFrame.new(0, -1.6, -1.9),
		Color = BLACK,
	},
	{
		Limb = "UpperTorso",
		Shape = "Block",
		Size = Vector3.new(1.2, 0.85, 0.45),
		Offset = CFrame.new(0, -1.2, 1.75),
		Color = BLACK,
	},
	-- The seat of the belt, which joins the legs.
	{
		Limb = "UpperTorso",
		Shape = "Puff",
		Size = Vector3.new(3, 1, 2.9),
		Offset = CFrame.new(0, -1.5, -0.1),
		Color = BLACK,
	},
	-- The wig: a cap, and a topknot tied and folded forward.
	{
		Limb = "Head",
		Shape = "Puff",
		Size = Vector3.new(1.36, 0.8, 1.36),
		Offset = CFrame.new(0, 0.48, 0.1),
		Color = BLACK,
	},
	{
		Limb = "Head",
		Shape = "Column",
		Size = Vector3.new(0.4, 0.4, 0.4),
		Offset = CFrame.new(0, 0.93, 0.18),
		Color = TRIM,
	},
	{
		Limb = "Head",
		Shape = "Puff",
		Size = Vector3.new(0.6, 0.42, 1.05),
		Offset = CFrame.new(0, 1.2, -0.02),
		Color = BLACK,
	},
}

for _, side in { "Left", "Right" } do
	const out = if side == "Left" then -1 else 1
	const LIMBS: { Piece } = {
		-- Chest, with a crease of shade under each side.
		{
			Limb = "UpperTorso",
			Shape = "Puff",
			Size = Vector3.new(1.55, 0.95, 0.9),
			Offset = CFrame.new(out * 0.76, -0.05, -1.22) * CFrame.Angles(0, out * -0.35, 0),
			Color = SHADE,
		},
		{
			Limb = "UpperTorso",
			Shape = "Puff",
			Size = Vector3.new(1.6, 0.95, 0.95),
			Offset = CFrame.new(out * 0.76, 0.06, -1.25) * CFrame.Angles(0, out * -0.35, 0),
			Color = SKIN,
		},
		{
			Limb = side .. "UpperArm",
			Shape = "Puff",
			Size = Vector3.new(1.45, 1.6, 1.45),
			Offset = CFrame.new(0, 0, 0),
			Color = SKIN,
		},
		{
			Limb = side .. "LowerArm",
			Shape = "Puff",
			Size = Vector3.new(1.3, 1.35, 1.3),
			Offset = CFrame.new(0, 0.05, 0),
			Color = SKIN,
		},
		{
			Limb = side .. "LowerArm",
			Shape = "Column",
			Size = Vector3.new(0.95, 0.14, 0.95),
			Offset = CFrame.new(0, -0.55, 0),
			Color = SHADE,
		},
		{
			Limb = side .. "UpperLeg",
			Shape = "Puff",
			Size = Vector3.new(1.75, 1.7, 1.8),
			Offset = CFrame.new(out * 0.35, -0.1, 0),
			Color = SKIN,
		},
		{
			Limb = side .. "LowerLeg",
			Shape = "Puff",
			Size = Vector3.new(1.4, 1.2, 1.45),
			Offset = CFrame.new(out * 0.25, -0.05, 0),
			Color = SKIN,
		},
		{
			Limb = side .. "LowerLeg",
			Shape = "Column",
			Size = Vector3.new(1.1, 0.14, 1.1),
			Offset = CFrame.new(out * 0.2, -0.6, 0),
			Color = SHADE,
		},
	}
	table.move(LIMBS, 1, #LIMBS, #PIECES + 1, PIECES)
end

-- Where each limb of a plain figure is, for a suit on show without a player.
const DISPLAY_LIMBS: { [string]: { Size: Vector3, At: CFrame } } = {
	UpperTorso = { Size = Vector3.new(2, 1.6, 1), At = CFrame.new(0, 0.2, 0) },
	Head = { Size = Vector3.new(1.15, 1.2, 1.15), At = CFrame.new(0, 1.6, 0) },
}
for _, side in { "Left", "Right" } do
	const out = if side == "Left" then -1 else 1
	const shoulder = CFrame.new(out * (1 + ARM_SPREAD), 0.65, 0)
		* CFrame.Angles(0, 0, out * ARM_LEAN)
	DISPLAY_LIMBS[side .. "UpperArm"] =
		{ Size = Vector3.new(0.9, 1.1, 0.9), At = shoulder * CFrame.new(out * 0.4, -0.35, 0) }
	DISPLAY_LIMBS[side .. "LowerArm"] =
		{ Size = Vector3.new(0.9, 1, 0.9), At = shoulder * CFrame.new(out * 0.4, -1.3, 0) }
	DISPLAY_LIMBS[side .. "Hand"] =
		{ Size = Vector3.new(0.75, 0.6, 0.75), At = shoulder * CFrame.new(out * 0.4, -2.05, 0) }
	DISPLAY_LIMBS[side .. "UpperLeg"] =
		{ Size = Vector3.new(0.9, 1.2, 0.9), At = CFrame.new(out * 0.5, -1.6, 0) }
	DISPLAY_LIMBS[side .. "LowerLeg"] =
		{ Size = Vector3.new(0.9, 1.1, 0.9), At = CFrame.new(out * 0.5, -2.4, 0) }
	DISPLAY_LIMBS[side .. "Foot"] =
		{ Size = Vector3.new(0.95, 0.45, 1.4), At = CFrame.new(out * 0.6, -3.1, -0.15) }
end

local Module = {}

local function addPiece(piece: Piece, limb: BasePart, scale: number, model: Model)
	local size = piece.Size * scale
	local offset = CFrame.new(piece.Offset.Position * scale) * piece.Offset.Rotation
	local cframe = limb.CFrame * offset
	local options = { IsWelded = true }
	local part: BasePart
	if piece.Shape == "Puff" then
		part = Shapes.puff("Suit", size, cframe, piece.Color, options)
	elseif piece.Shape == "Column" then
		part = Shapes.column("Suit", size.X, size.Y, cframe, piece.Color, options)
	else
		part = Shapes.block("Suit", size, cframe, piece.Color, options)
	end
	Shapes.weld(part, limb)
	part.Parent = model
end

-- Moves an arm's joint outward. Newer avatars hang the arm from an attachment
-- in place of a Motor6D.
local function spreadArm(character: Model, side: string, scale: number): (() -> ())?
	local arm = character:FindFirstChild(side .. "UpperArm")
	local joint = arm and arm:FindFirstChild(side .. "Shoulder")
	local out = if side == "Left" then -1 else 1
	local move = CFrame.new(out * ARM_SPREAD * scale, 0, 0) * CFrame.Angles(0, 0, out * ARM_LEAN)
	if joint and joint:IsA("Motor6D") then
		local before = joint.C0
		joint.C0 = CFrame.new(before.Position) * move * before.Rotation
		return function()
			joint.C0 = before
		end
	end
	local holder = if joint and joint:IsA("AnimationConstraint") then joint.Attachment0 else nil
	if holder then
		local before = holder.CFrame
		holder.CFrame = CFrame.new(before.Position) * move * before.Rotation
		return function()
			holder.CFrame = before
		end
	end
	return nil
end

-- Hair and hats would poke out through the wig.
local function hideHats(character: Model): () -> ()
	local shownAs: { [BasePart]: number } = {}
	for _, child in character:GetChildren() do
		if not child:IsA("Accessory") then
			continue
		end
		local handle = child:FindFirstChild("Handle")
		local isOnHead = child.AccessoryType == Enum.AccessoryType.Hair
			or child.AccessoryType == Enum.AccessoryType.Hat
		if isOnHead and handle and handle:IsA("BasePart") then
			shownAs[handle] = handle.Transparency
			handle.Transparency = 1
		end
	end
	return function()
		for handle, transparency in shownAs do
			handle.Transparency = transparency
		end
	end
end

--[[
	Puts the sumo suit on a character. Returns what takes it off again, or nil
	for a character without a body to put it on.
]]
function Module.wear(character: Model): (() -> ())?
	local torso = character:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") then
		return nil
	end
	local scale = math.clamp(torso.Size.Y / TORSO_HEIGHT, SMALLEST_SCALE, LARGEST_SCALE)
	local model = Instance.new("Model")
	model.Name = "SumoSuit"
	for _, piece in PIECES do
		local limb = character:FindFirstChild(piece.Limb)
		if limb and limb:IsA("BasePart") then
			local fit = if piece.Limb == "Head" then limb.Size.Y / HEAD_HEIGHT else scale
			addPiece(piece, limb, fit, model)
		end
	end
	local undo: { () -> () } = { hideHats(character) }
	for _, side in { "Left", "Right" } do
		local lower = spreadArm(character, side, scale)
		if lower then
			table.insert(undo, lower)
		end
	end
	model.Parent = character
	return function()
		model:Destroy()
		for _, restore in undo do
			restore()
		end
	end
end

--[[
	Builds the suit on a plain figure, to stand still on show.
]]
function Module.buildDisplay(): Model
	local model = Instance.new("Model")
	model.Name = "SumoSuitDisplay"
	local root = Shapes.block("Root", Vector3.one, CFrame.identity, SKIN, { Transparency = 1 })
	root.Parent = model
	model.PrimaryPart = root
	for name, limb in DISPLAY_LIMBS do
		local body = Shapes.block(name, limb.Size, limb.At, SKIN, { IsWelded = true })
		Shapes.weld(body, root)
		body.Parent = model
		for _, piece in PIECES do
			if piece.Limb == name then
				addPiece(piece, body, 1, model)
			end
		end
	end
	local head = model:FindFirstChild("Head") :: BasePart
	for _, side in { -1, 1 } do
		local eye = head.CFrame * CFrame.new(side * 0.24, 0.02, -0.58)
		local part =
			Shapes.block("Eye", Vector3.new(0.13, 0.24, 0.06), eye, BLACK, { IsWelded = true })
		Shapes.weld(part, head)
		part.Parent = model
	end
	return model
end

return Module

--!strict

const Debris = game:GetService("Debris")
const TweenService = game:GetService("TweenService")

const BrushStrokes = require("./BrushStrokes")
const RocketClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/RocketClientService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const WeaponModelBuilder = require("./WeaponModelBuilder")

type Look = RocketClientService.Look

const NEON = Enum.Material.Neon
const WHITE = Color3.fromRGB(255, 252, 244)
const FIRE_TEXTURE = "rbxasset://textures/particles/fire_main.dds"
const FIRE = Color3.fromRGB(255, 52, 36)
const FIRE_CORE = Color3.fromRGB(255, 176, 96)
const ICE = Color3.fromRGB(58, 150, 255)
const ICE_CORE = Color3.fromRGB(200, 242, 255)
const SOUL = Color3.fromRGB(56, 226, 84)
const SOUL_CORE = Color3.fromRGB(214, 255, 214)
const SOUL_BONE = Color3.fromRGB(196, 240, 200)
const THUNDER = Color3.fromRGB(44, 120, 255)
const THUNDER_CORE = Color3.fromRGB(176, 226, 255)
const INK = Color3.fromRGB(26, 20, 34)
const STRAWBERRY = Color3.fromRGB(244, 128, 162)
const VANILLA = Color3.fromRGB(255, 236, 196)
const MINT = Color3.fromRGB(140, 224, 190)
const SAUCE = Color3.fromRGB(96, 50, 42)
const CHERRY = Color3.fromRGB(214, 34, 52)

-- Turns a flat shape toward whoever looks from behind it.
const TILT = math.rad(32)
const PETALS = 5
-- What tears off a slash: from where to where around it, and how far out.
const LINES = {
	{ From = -70, To = 10, Out = 1.12, IsWhite = true },
	{ From = -20, To = 70, Out = 1.17, IsWhite = false },
	{ From = 30, To = 120, Out = 1.09, IsWhite = true },
	{ From = 60, To = 178, Out = 0.9, IsWhite = false },
	{ From = -168, To = -80, Out = 0.92, IsWhite = false },
}

-- How long a shot takes to grow to its full width as it leaves.
const OPEN_SECONDS = 0.12
const FLICKER_SPEED = 34
const FLICKER = 0.16
const ORBIT_SPEED = 15
const JAW_HINGE = CFrame.new(0, -0.7, 0.6)
const JAW_OPEN = math.rad(34)
const JAW_SPEED = 20
const ARROW_SCALE = 1.7
const BOLTS = 3
const BOLT_JOINTS = 5
const BOLT_SECONDS = 0.045

type Animation = (seconds: number, isStuck: boolean) -> ()

local Module = {}

local random = Random.new()
local templates: { [string]: Model? } = {}

local function add(model: Model, root: BasePart, part: BasePart)
	part.CastShadow = false
	Shapes.weld(part, root)
	part.Parent = model
end

local function createRoot(name: string): (Model, Part)
	local model = Instance.new("Model")
	model.Name = name
	local root = Shapes.block("Root", Vector3.one * 0.2, CFrame.identity, WHITE, {
		Transparency = 1,
	})
	root.Parent = model
	model.PrimaryPart = root
	return model, root
end

local function addSparks(root: BasePart, color: Color3, size: number, rate: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = FIRE_TEXTURE
	emitter.Color = ColorSequence.new(color:Lerp(WHITE, 0.4), color)
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Transparency = NumberSequence.new(0.35, 1)
	emitter.Lifetime = NumberRange.new(0.25, 0.5)
	emitter.Speed = NumberRange.new(1, 4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 0.8
	emitter.LightInfluence = 0
	emitter.Rate = rate
	emitter.Parent = root
end

-- Ribbons that stream off a shot. They circle it when it animates with an orbit.
local function addRibbons(
	root: BasePart,
	colors: { Color3 },
	radius: number,
	width: number,
	seconds: number
)
	for index, color in colors do
		local angle = (index - 1) / #colors * math.pi * 2
		local ends: { Attachment } = {}
		for edge = 0, 1 do
			local attachment = Instance.new("Attachment")
			attachment.Name = "Ribbon"
			attachment:SetAttribute("Angle", angle)
			attachment:SetAttribute("Radius", radius + edge * width)
			attachment.Position = Vector3.new(math.cos(angle), math.sin(angle), 0)
				* (radius + edge * width)
			attachment.Parent = root
			table.insert(ends, attachment)
		end
		local trail = Instance.new("Trail")
		trail.Attachment0 = ends[1]
		trail.Attachment1 = ends[2]
		trail.Color = ColorSequence.new(color:Lerp(WHITE, 0.2), color)
		trail.Transparency = NumberSequence.new(0.2, 1)
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.Lifetime = seconds
		trail.FaceCamera = true
		trail.LightEmission = 0.25
		trail.LightInfluence = 0
		trail.Parent = root
	end
end

local function animateRibbons(root: BasePart): Animation
	local ribbons: { { At: Attachment, Angle: number, Radius: number } } = {}
	for _, child in root:GetChildren() do
		if child:IsA("Attachment") and child.Name == "Ribbon" then
			table.insert(ribbons, {
				At = child,
				Angle = child:GetAttribute("Angle") :: number,
				Radius = child:GetAttribute("Radius") :: number,
			})
		end
	end
	return function(seconds)
		for _, ribbon in ribbons do
			local angle = ribbon.Angle + seconds * ORBIT_SPEED
			ribbon.At.Position = Vector3.new(math.cos(angle), math.sin(angle), 0) * ribbon.Radius
		end
	end
end

-- Brush strokes swing open as they leave, then burn unevenly.
local function animateStrokes(root: BasePart): Animation
	local strokes: { { Beam: Beam, Width0: number, Width1: number } } = {}
	for _, child in root:GetChildren() do
		if child:IsA("Beam") then
			table.insert(strokes, { Beam = child, Width0 = child.Width0, Width1 = child.Width1 })
		end
	end
	return function(seconds)
		local open = math.min(seconds / OPEN_SECONDS, 1)
		for index, stroke in strokes do
			local flicker = 1 + FLICKER * math.sin(seconds * FLICKER_SPEED + index * 0.9)
			stroke.Beam.Width0 = stroke.Width0 * open * flicker
			stroke.Beam.Width1 = stroke.Width1 * open * flicker
		end
	end
end

local function animateSkull(root: BasePart): Animation
	local jaw = root:FindFirstChild("Jaw") :: Weld
	local ribbons = animateRibbons(root)
	return function(seconds, isStuck)
		ribbons(seconds, isStuck)
		local open = (1 - math.cos(seconds * JAW_SPEED)) / 2 * JAW_OPEN
		jaw.C0 = JAW_HINGE * CFrame.Angles(open, 0, 0)
	end
end

-- Lightning that jumps around an arrow, and leaps farther while it is stuck.
local function animateArrow(root: BasePart): Animation
	local joints: { Attachment } = {}
	for _, child in root:GetChildren() do
		if child:IsA("Attachment") and child.Name == "Joint" then
			table.insert(joints, child)
		end
	end
	local ribbons = animateRibbons(root)
	local jumpAt = 0
	return function(seconds, isStuck)
		ribbons(seconds, isStuck)
		if os.clock() < jumpAt then
			return
		end
		jumpAt = os.clock() + BOLT_SECONDS
		local reach = if isStuck then 1.6 + seconds * 5 else 1.5
		for index, joint in joints do
			local along = (index - 1) % BOLT_JOINTS / (BOLT_JOINTS - 1)
			local angle = random:NextNumber(0, math.pi * 2)
			local out = reach * random:NextNumber(0.25, 1) * math.sin(math.pi * (0.1 + along * 0.8))
			joint.Position =
				Vector3.new(math.cos(angle) * out, math.sin(angle) * out, 3 - along * 9)
		end
	end
end

-- A white-hot crescent inside a colored glow, with thin lines tearing off behind it.
local function addSlash(root: BasePart, frame: CFrame, radius: number, color: Color3)
	local tilted = frame * CFrame.Angles(TILT, 0, 0)
	local function paint(stroke: { [string]: any })
		local out = stroke.Out or 1
		BrushStrokes.stroke(root, tilted, {
			Radius = Vector2.new(radius, radius * 0.62) * out,
			From = stroke.From,
			To = stroke.To,
			Width = radius * stroke.Width,
			Peak = stroke.Peak or 0.42,
			Color = stroke.Color,
			Transparency = stroke.Clear,
			Glow = stroke.Glow or 0.3,
			Sharpness = stroke.Sharpness,
			Layer = stroke.Layer,
			Pieces = stroke.Pieces or 5,
		})
	end
	-- These share their ends, so that every piece of one lies right over the others and
	-- the engine sorts them by layer.
	for _, layer in
		{
			{ Width = 0.6, Color = color, Clear = 0.82, Glow = 0.8, Sharpness = 1.3 },
			{ Width = 0.4, Color = color, Clear = 0, Glow = 0.3, Sharpness = 1.3 },
			{ Width = 0.2, Color = WHITE, Clear = 0, Glow = 0.6, Sharpness = 3.2 },
		}
	do
		paint({
			From = -150,
			To = 165,
			Width = layer.Width,
			Color = layer.Color,
			Clear = layer.Clear,
			Glow = layer.Glow,
			Sharpness = layer.Sharpness,
			Layer = if layer.Color == WHITE then 2 elseif layer.Clear == 0 then 1 else 0,
		})
	end
	for _, line in LINES do
		paint({
			From = line.From,
			To = line.To,
			Out = line.Out,
			Width = 0.035,
			Peak = 0.35,
			Color = if line.IsWhite then WHITE else color,
			Clear = 0.2,
			Layer = 3,
			Pieces = 2,
		})
	end
end

local function buildSlash(name: string, color: Color3): Model
	local model, root = createRoot(name)
	addSlash(root, CFrame.identity, 6.4, color)
	addRibbons(root, { color, color }, 5, 0.6, 0.14)
	addSparks(root, color, 1.8, 40)
	return model
end

-- One slash of each blade, side by side.
local function buildTwin(): Model
	local model, root = createRoot("TwinSlash")
	addSlash(root, CFrame.new(6.6, 0, 0) * CFrame.Angles(0, 0, math.rad(24)), 7, FIRE)
	addSlash(root, CFrame.new(-6.6, 0, 0) * CFrame.Angles(0, 0, math.rad(-24)), 7, ICE)
	addRibbons(root, { FIRE, ICE }, 11, 1, 0.2)
	addSparks(root, FIRE, 2.4, 36)
	addSparks(root, ICE, 2.4, 36)
	return model
end

-- A blade with the ones it left behind fading out after it, spread like a fan.
local function buildFan(name: string, length: number): Model
	local model, root = createRoot(name)
	local frame = CFrame.Angles(TILT, 0, 0) * CFrame.new(0, 0, length * 0.5)
	for index = 0, PETALS - 1 do
		local share = index / (PETALS - 1)
		BrushStrokes.petal(root, frame, {
			Angle = -78 + 110 * share,
			Length = length * (0.7 + 0.3 * share),
			Bulge = length * 0.24,
			Color = SOUL,
			Transparency = 0.65 * (1 - share),
			IsLeading = index == PETALS - 1,
		})
	end
	addRibbons(root, { SOUL, SOUL }, length * 0.7, 0.5, 0.16)
	addSparks(root, SOUL, 1.8, 40)
	return model
end

local function buildSkull(): Model
	local model, root = createRoot("SoulSkull")
	local bone = { IsWelded = true }
	local solid = { Material = NEON, IsWelded = true }
	local function puff(size: Vector3, offset: CFrame, color: Color3)
		add(model, root, Shapes.puff("Skull", size, offset, color, bone))
	end
	puff(Vector3.new(6, 5.6, 6), CFrame.new(0, 0.6, 0), SOUL_BONE)
	-- The jaw hangs from a hinge of its own, so it can bite.
	local jaw = Shapes.block("JawRoot", Vector3.one * 0.2, JAW_HINGE, SOUL, { Transparency = 1 })
	jaw.Anchored = false
	jaw.Parent = model
	local hinge = Instance.new("Weld")
	hinge.Name = "Jaw"
	hinge.Part0 = root
	hinge.Part1 = jaw
	hinge.C0 = JAW_HINGE
	hinge.Parent = root
	add(
		model,
		jaw,
		Shapes.puff("Skull", Vector3.new(4.2, 3, 3.6), CFrame.new(0, -1.8, -1), SOUL_BONE, bone)
	)
	for _, side in { -1, 1 } do
		local dark = { IsWelded = true }
		local eye = CFrame.new(side * 1.35, 0.7, -2.5)
		add(model, root, Shapes.puff("Skull", Vector3.new(1.7, 1.9, 1.2), eye, INK, dark))
		add(
			model,
			root,
			Shapes.puff("Skull", Vector3.one * 0.7, eye * CFrame.new(0, 0, -0.5), SOUL, solid)
		)
		local horn = CFrame.new(side * 2.2, 2.6, 0.4) * CFrame.Angles(0.5, 0, side * -0.8)
		add(
			model,
			root,
			Shapes.cone("Skull", 1.5, 3.6, horn * CFrame.new(0, 1.2, 0), SOUL_CORE, solid)
		)
	end
	for tooth = -2, 2 do
		add(
			model,
			jaw,
			Shapes.block(
				"Skull",
				Vector3.new(0.5, 1, 0.3),
				CFrame.new(tooth * 0.68, -2.3, -2.75 + math.abs(tooth) * 0.16),
				SOUL_CORE,
				solid
			)
		)
	end
	addRibbons(root, { SOUL, SOUL, SOUL }, 3.4, 0.6, 0.28)
	addSparks(root, SOUL, 4, 60)
	return model
end

local function buildArrow(): Model
	local model = WeaponModelBuilder.buildArrow(THUNDER)
	model:ScaleTo(ARROW_SCALE)
	local root = model.PrimaryPart :: Part
	root.Anchored = true
	for _ = 1, BOLTS do
		local last: Attachment? = nil
		for _ = 1, BOLT_JOINTS do
			local joint = Instance.new("Attachment")
			joint.Name = "Joint"
			joint.Parent = root
			if last then
				local bolt = Instance.new("Beam")
				bolt.Attachment0 = last
				bolt.Attachment1 = joint
				bolt.Color = ColorSequence.new(THUNDER_CORE, THUNDER)
				bolt.Transparency = NumberSequence.new(0.1)
				bolt.Width0 = 0.22
				bolt.Width1 = 0.22
				bolt.Segments = 1
				bolt.FaceCamera = true
				bolt.LightEmission = 0.7
				bolt.LightInfluence = 0
				bolt.Parent = root
			end
			last = joint
		end
	end
	-- One broad streak down the middle, and two thin ones that wind around it.
	addRibbons(root, { THUNDER }, -0.8, 1.6, 0.14)
	addRibbons(root, { THUNDER, THUNDER }, 1.1, 0.35, 0.2)
	addSparks(root, THUNDER, 1.6, 60)
	local light = Instance.new("PointLight")
	light.Color = THUNDER
	light.Range = 18
	light.Brightness = 3
	light.Parent = root
	return model
end

-- Falls with its lumpy side first and its sauce on top. It points forward, as shots do.
local function buildScoop(name: string, size: number, flavors: { Color3 }): Model
	local model, root = createRoot(name)
	local ice = { Material = Enum.Material.Snow, IsWelded = true }
	local glossy = { Material = Enum.Material.Glass, IsWelded = true }
	local function puff(scale: Vector3, offset: Vector3, color: Color3, options: any)
		local frame = CFrame.new(offset * size)
		add(model, root, Shapes.puff("Scoop", scale * size, frame, color, options))
	end
	for index, flavor in flavors do
		local angle = index / #flavors * math.pi * 2
		local spread = if #flavors > 1 then 0.34 else 0
		local out = Vector3.new(math.cos(angle), math.sin(angle), 0) * spread
		puff(Vector3.one * 0.92, out, flavor, ice)
		-- The skirt that a scoop squeezes out around its edge.
		for lump = 0, 5 do
			local turn = lump / 6 * math.pi * 2
			local edge = Vector3.new(math.cos(turn), math.sin(turn), 0) * 0.36
			puff(Vector3.new(0.34, 0.34, 0.24), out + edge - Vector3.zAxis * 0.2, flavor, ice)
		end
	end
	puff(Vector3.new(0.8, 0.8, 0.5), Vector3.new(0, 0, 0.32), SAUCE, glossy)
	for drip = 0, 4 do
		local turn = drip / 5 * math.pi * 2
		local spot = Vector3.new(math.cos(turn) * 0.36, math.sin(turn) * 0.36, 0.16)
		puff(Vector3.new(0.17, 0.17, 0.42), spot, SAUCE, glossy)
	end
	puff(Vector3.one * 0.24, Vector3.new(0, 0, 0.64), CHERRY, glossy)
	addRibbons(root, flavors, size * 0.4, size * 0.12, 0.22)
	addSparks(root, flavors[1], size * 0.35, 30)
	return model
end

type Builder = {
	Build: () -> Model,
	Animate: (root: BasePart) -> Animation,
	Spin: number?,
	Sway: number?,
}

const BUILDERS: { [string]: Builder } = {
	FireSlash = {
		Build = function()
			return buildSlash("FireSlash", FIRE)
		end,
		Animate = animateStrokes,
		Sway = 0.22,
	},
	IceSlash = {
		Build = function()
			return buildSlash("IceSlash", ICE)
		end,
		Animate = animateStrokes,
		Sway = 0.22,
	},
	TwinSlash = { Build = buildTwin, Animate = animateStrokes, Sway = 0.12 },
	ChainBlade = {
		Build = function()
			return buildFan("ChainBlade", 8)
		end,
		Animate = animateStrokes,
		Spin = 11,
	},
	SoulBlade = {
		Build = function()
			return buildFan("SoulBlade", 9)
		end,
		Animate = animateStrokes,
		Spin = 9,
	},
	SoulSkull = { Build = buildSkull, Animate = animateSkull, Sway = 0.2 },
	ThunderArrow = { Build = buildArrow, Animate = animateArrow, Spin = 8 },
	ThunderStrike = {
		Build = function()
			local model = buildArrow()
			model.Name = "ThunderStrike"
			model:ScaleTo(ARROW_SCALE * 2.4)
			return model
		end,
		Animate = animateArrow,
		Spin = 8,
	},
	SundaeScoop = {
		Build = function()
			return buildScoop("SundaeScoop", 4, { STRAWBERRY })
		end,
		Animate = animateRibbons,
		Spin = 4,
	},
	GiantScoop = {
		Build = function()
			return buildScoop("GiantScoop", 13, { STRAWBERRY, VANILLA, MINT })
		end,
		Animate = animateRibbons,
		Spin = 2,
	},
}

const COLORS: { [string]: { Color3 } } = {
	FireSlash = { FIRE, FIRE_CORE },
	IceSlash = { ICE, ICE_CORE },
	TwinSlash = { FIRE, ICE },
	ChainBlade = { SOUL, SOUL_CORE },
	SoulBlade = { SOUL, SOUL_CORE },
	SoulSkull = { SOUL, SOUL_CORE },
	ThunderArrow = { THUNDER, THUNDER_CORE },
	ThunderStrike = { THUNDER, THUNDER_CORE },
	SundaeScoop = { STRAWBERRY, VANILLA },
	GiantScoop = { STRAWBERRY, VANILLA, MINT },
}

--[[
	Returns the colors of what a shot leaves behind.
]]
function Module.getColors(look: string): { Color3 }
	return COLORS[look]
end

--[[
	Throws a star of thin streaks out of a spot, where a blade cut something.
]]
function Module.cut(position: Vector3, look: string, reach: number)
	local colors = COLORS[look]
	for index = 1, 7 do
		local streak = Shapes.block(
			"Cut",
			Vector3.new(0.5, 0.5, reach * 0.3),
			CFrame.lookAlong(position, Random.new():NextUnitVector()),
			if index <= 2 then WHITE else colors[index % #colors + 1],
			{ Material = NEON }
		)
		streak.CastShadow = false
		streak.Parent = workspace
		Debris:AddItem(streak, 0.35)
		local length = reach * (if index <= 2 then 2.4 else 1.5)
		TweenService:Create(streak, TweenInfo.new(0.3, Enum.EasingStyle.Quart), {
			Size = Vector3.new(0.05, 0.05, length),
			Transparency = 0.4,
		}):Play()
	end
end

-- A ring that opens around the muzzle, with streaks that shoot out ahead of it.
local function launch(frame: CFrame, look: string)
	local colors = COLORS[look]
	local flash = TweenInfo.new(0.2, Enum.EasingStyle.Quart)
	local ring = Shapes.column(
		"Flash",
		1.5,
		0.1,
		frame * CFrame.Angles(math.pi / 2, 0, 0),
		colors[1],
		{ Material = NEON, Transparency = 0.45 }
	)
	ring.CastShadow = false
	ring.Parent = workspace
	Debris:AddItem(ring, 0.25)
	TweenService:Create(ring, flash, {
		Size = Vector3.new(0.05, 8, 8),
		Transparency = 1,
	}):Play()
	for index = 1, 5 do
		local spread =
			CFrame.Angles(random:NextNumber(-0.45, 0.45), random:NextNumber(-0.45, 0.45), 0)
		local streak = Shapes.block(
			"Flash",
			Vector3.new(0.22, 0.22, 1),
			frame * spread * CFrame.new(0, 0, -1),
			if index == 1 then WHITE else colors[index % #colors + 1],
			{ Material = NEON }
		)
		streak.CastShadow = false
		streak.Parent = workspace
		Debris:AddItem(streak, 0.25)
		TweenService:Create(streak, flash, {
			Size = Vector3.new(0.03, 0.03, 5),
			CFrame = streak.CFrame * CFrame.new(0, 0, -7),
			Transparency = 0.5,
		}):Play()
	end
end

function Module.register()
	for name, entry in BUILDERS do
		RocketClientService:RegisterLook(name, function(): Look
			local template = templates[name]
			if not template then
				template = entry.Build()
				templates[name] = template
			end
			local model = (template :: Model):Clone()
			local root = model.PrimaryPart :: BasePart
			return {
				Model = model,
				Root = root,
				SpinSpeed = entry.Spin,
				Sway = entry.Sway,
				Animate = entry.Animate(root),
				Launch = function(frame)
					launch(frame, name)
				end,
			}
		end)
	end
end

return Module

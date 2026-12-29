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
const THUNDER = Color3.fromRGB(255, 150, 40)
const INK = Color3.fromRGB(26, 20, 34)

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

local Module = {}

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
	addSparks(root, color, 1.4, 26)
	return model
end

-- One slash of each blade, side by side.
local function buildTwin(): Model
	local model, root = createRoot("TwinSlash")
	addSlash(root, CFrame.new(6.6, 0, 0) * CFrame.Angles(0, 0, math.rad(24)), 7, FIRE)
	addSlash(root, CFrame.new(-6.6, 0, 0) * CFrame.Angles(0, 0, math.rad(-24)), 7, ICE)
	addSparks(root, FIRE, 2, 24)
	addSparks(root, ICE, 2, 24)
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
	addSparks(root, SOUL, 1.4, 26)
	return model
end

local function buildSkull(): Model
	local model, root = createRoot("SoulSkull")
	local glass = { Material = NEON, IsWelded = true, Transparency = 0.25 }
	local solid = { Material = NEON, IsWelded = true }
	local function puff(size: Vector3, offset: CFrame, color: Color3)
		add(model, root, Shapes.puff("Skull", size, offset, color, glass))
	end
	puff(Vector3.new(6, 5.6, 6), CFrame.new(0, 0.6, 0), SOUL)
	puff(Vector3.new(4.2, 3, 3.6), CFrame.new(0, -1.8, -1), SOUL)
	for _, side in { -1, 1 } do
		local dark = { IsWelded = true }
		local eye = CFrame.new(side * 1.35, 0.7, -2.5)
		add(model, root, Shapes.puff("Skull", Vector3.new(1.7, 1.9, 1.2), eye, INK, dark))
		add(
			model,
			root,
			Shapes.puff("Skull", Vector3.one * 0.7, eye * CFrame.new(0, 0, -0.5), WHITE, solid)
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
			root,
			Shapes.block(
				"Skull",
				Vector3.new(0.5, 1, 0.3),
				CFrame.new(tooth * 0.68, -2.3, -2.75 + math.abs(tooth) * 0.16),
				SOUL_CORE,
				solid
			)
		)
	end
	addSparks(root, SOUL, 4, 60)
	return model
end

local function buildArrow(): Model
	local model = WeaponModelBuilder.buildArrow(THUNDER)
	local root = model.PrimaryPart :: Part
	root.Anchored = true
	addSparks(root, THUNDER, 0.9, 40)
	return model
end

const BUILDERS: { [string]: { Build: () -> Model, Spin: number? } } = {
	FireSlash = {
		Build = function()
			return buildSlash("FireSlash", FIRE)
		end,
	},
	IceSlash = {
		Build = function()
			return buildSlash("IceSlash", ICE)
		end,
	},
	TwinSlash = { Build = buildTwin },
	ChainBlade = {
		Build = function()
			return buildFan("ChainBlade", 8)
		end,
		Spin = 7,
	},
	SoulBlade = {
		Build = function()
			return buildFan("SoulBlade", 9)
		end,
		Spin = 5,
	},
	SoulSkull = { Build = buildSkull },
	ThunderArrow = { Build = buildArrow },
}

const COLORS: { [string]: { Color3 } } = {
	FireSlash = { FIRE, FIRE_CORE },
	IceSlash = { ICE, ICE_CORE },
	TwinSlash = { FIRE, ICE },
	ChainBlade = { SOUL, SOUL_CORE },
	SoulBlade = { SOUL, SOUL_CORE },
	SoulSkull = { SOUL, SOUL_CORE },
	ThunderArrow = { THUNDER, WHITE },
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

function Module.register()
	for name, entry in BUILDERS do
		RocketClientService:RegisterLook(name, function(): Look
			local template = templates[name]
			if not template then
				template = entry.Build()
				templates[name] = template
			end
			local model = (template :: Model):Clone()
			return {
				Model = model,
				Root = model.PrimaryPart :: BasePart,
				SpinSpeed = entry.Spin,
			}
		end)
	end
end

return Module

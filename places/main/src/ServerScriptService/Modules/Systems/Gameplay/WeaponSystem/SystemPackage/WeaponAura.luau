--!strict

const FIRE = "rbxasset://textures/particles/fire_main.dds"
const SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
const RIGHT_PARTS = { "RightUpperArm", "RightLowerArm", "RightUpperLeg", "RightLowerLeg" }
const LEFT_PARTS = { "LeftUpperArm", "LeftLowerArm", "LeftUpperLeg", "LeftLowerLeg" }
const CORE_PARTS = { "UpperTorso", "Head" }
const BODY_RATE = 11
const BLADE_RATE = 26

export type Aura = {
	Emitters: { { Emitter: ParticleEmitter, Rate: number } },
	Holders: { Instance },
	Boost: number,
}

local Module = {}

local function fade(peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, peak),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function addFlames(aura: Aura, parent: Instance, color: Color3, size: number, rate: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Aura"
	emitter.Texture = FIRE
	emitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.45), color)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.5),
		NumberSequenceKeypoint.new(0.3, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = fade(0.5)
	emitter.Lifetime = NumberRange.new(0.45, 0.8)
	emitter.Speed = NumberRange.new(0.6, 1.6)
	emitter.Acceleration = Vector3.new(0, 7, 0)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Rotation = NumberRange.new(-20, 20)
	-- A brighter blend than this fades away against a sunny sky.
	emitter.LightEmission = 0.7
	emitter.ZOffset = 0.4
	emitter.LightInfluence = 0
	emitter.Rate = rate
	emitter.Parent = parent
	table.insert(aura.Emitters, { Emitter = emitter, Rate = rate })
	table.insert(aura.Holders, emitter)
end

local function addSparks(aura: Aura, parent: Instance, color: Color3, rate: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Aura"
	emitter.Texture = SPARKLE
	emitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.5))
	emitter.Size = NumberSequence.new(0.22, 0)
	emitter.Lifetime = NumberRange.new(0.5, 1)
	emitter.Speed = NumberRange.new(1, 3)
	emitter.Acceleration = Vector3.new(0, 5, 0)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Rate = rate
	emitter.Parent = parent
	table.insert(aura.Emitters, { Emitter = emitter, Rate = rate })
	table.insert(aura.Holders, emitter)
end

--[[
	Wraps a fighter in thin flames: one color down their right side, the other down their
	left, and the same on each blade.
]]
function Module.create(
	character: Model,
	right: Color3,
	left: Color3,
	rightWeapon: Model?,
	leftWeapon: Model?
): Aura
	local aura: Aura = { Emitters = {}, Holders = {}, Boost = 1 }
	for _, side in
		{
			{ Parts = RIGHT_PARTS, Color = right, Weapon = rightWeapon, X = 0.5 },
			{ Parts = LEFT_PARTS, Color = left, Weapon = leftWeapon, X = -0.5 },
		}
	do
		for _, name in side.Parts do
			local part = character:FindFirstChild(name)
			if part then
				addFlames(aura, part, side.Color, 1.5, BODY_RATE)
			end
		end
		for _, name in CORE_PARTS do
			local part = character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				local half = Instance.new("Attachment")
				half.Name = "Aura"
				half.Position = Vector3.new(side.X * part.Size.X * 0.75, 0, 0)
				half.Parent = part
				table.insert(aura.Holders, half)
				addFlames(aura, half, side.Color, 1.9, BODY_RATE)
				addSparks(aura, half, side.Color, 2)
			end
		end
		local fire = side.Weapon and side.Weapon:FindFirstChild("Fire")
		if fire then
			addFlames(aura, fire, side.Color, 0.9, BLADE_RATE)
			addSparks(aura, fire, side.Color, 4)
		end
	end
	return aura
end

--[[
	Makes the flames burn harder or softer. 1 is their usual size, and 0 puts them out.
]]
function Module.setBoost(aura: Aura, boost: number)
	if aura.Boost == boost then
		return
	end
	aura.Boost = boost
	for _, entry in aura.Emitters do
		entry.Emitter.Rate = entry.Rate * boost
		entry.Emitter.Enabled = boost > 0
	end
end

function Module.destroy(aura: Aura)
	for _, holder in aura.Holders do
		holder:Destroy()
	end
end

return Module

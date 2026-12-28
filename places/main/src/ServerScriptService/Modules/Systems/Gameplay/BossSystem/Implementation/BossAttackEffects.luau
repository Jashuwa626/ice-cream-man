--!strict

const BossRules = require("../SystemPackage/BossRules")
const BossTypes = require("../SystemPackage/BossTypes")
const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const loopSound = require("@game/ServerScriptService/Modules/Utilities/loopSound")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type Attack = BossTypes.Attack
type Look = BossTypes.Look

-- Draws itself at a moment, and returns false once it is over.
type Effect = {
	Update: (now: number) -> boolean,
	Parts: { Instance },
}

const DANGER = Color3.fromRGB(255, 64, 72)
const HOT = Color3.fromRGB(255, 236, 170)
const CRACK = Color3.fromRGB(26, 18, 26)
const NEON = { Material = Enum.Material.Neon }
const FALL_SECONDS = 0.55
const FALL_HEIGHT = 170
const CONE_HEIGHT = 10.5
-- A cone this near the camera turns see-through, so it never blocks the view.
const NEAR_CAMERA = 17
const CRACKS = 7
const CRUMBLE_AFTER = 0.7
const WAVE_PIECES = 9 -- a crack, three to a row
const SKY = 320
const SCORCH_GAP = 0.09
const SHAKE_REACH = 90

local Module = {}

local effects: { Effect } = {}
local shake: (amount: number) -> () = function(_) end
local random = Random.new()

local function add(parts: { Instance }, part: BasePart, transparency: number?): BasePart
	part.CastShadow = false
	part.Transparency = transparency or part.Transparency
	part.Parent = workspace
	table.insert(parts, part)
	return part
end

local function shakeFrom(position: Vector3, amount: number)
	local camera = workspace.CurrentCamera
	local gap = (camera.CFrame.Position - position).Magnitude
	shake(amount * math.clamp(1 - gap / SHAKE_REACH, 0, 1))
end

local function setDisc(disc: BasePart, spot: Vector3, height: number, radius: number)
	disc.Size = Vector3.new(0.16, radius * 2, radius * 2)
	disc.CFrame = CFrame.new(spot + Vector3.yAxis * height) * CFrame.Angles(0, 0, math.rad(90))
end

-- The floor splits open in a star around a spot.
local function addCracks(parts: { Instance }, spot: Vector3)
	for crack = 1, CRACKS do
		local length = random:NextNumber(5, 11)
		local turn = CFrame.new(spot + Vector3.yAxis * 0.14)
			* CFrame.Angles(0, crack * math.pi * 2 / CRACKS + random:NextNumber(-0.3, 0.3), 0)
		add(
			parts,
			Shapes.block(
				"Crack",
				Vector3.new(random:NextNumber(0.7, 1.5), 0.12, length),
				turn * CFrame.new(0, 0, -length / 2 - 1),
				CRACK
			)
		)
		add(
			parts,
			Shapes.wedge(
				"Slab",
				Vector3.new(3.4, 1.7, 3),
				turn * CFrame.Angles(0, 0.4, 0) * CFrame.new(0, 0.4, -4.6),
				Color3.fromRGB(92, 82, 92),
				{ Material = Enum.Material.Slate }
			)
		)
	end
end

local function findStanding(spot: Vector3): Instance?
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return nil
	end
	for _, child in hill:GetChildren() do
		if child.Name == "FallenCone" and child:IsA("BasePart") then
			if ((child.Position - spot) * Vector3.new(1, 0, 1)).Magnitude < 2 then
				return child
			end
		end
	end
	return nil
end

local function dropCone(attack: Attack, spot: Vector3, look: Look, index: number): Effect
	local parts: { Instance } = {}
	local landsAt = attack.StartsAt + BossRules.ConeWarning
	local ring = add(parts, Shapes.column("Target", 1, 0.16, CFrame.new(spot), DANGER, NEON), 0.7)
	local fill = add(parts, Shapes.column("Target", 1, 0.16, CFrame.new(spot), DANGER, NEON), 0.35)
	setDisc(ring, spot, 0.12, BossRules.ConeRadius)
	local flavor = look.Scoops[index % #look.Scoops + 1]
	local cone: { BasePart } = {}
	local offsets: { CFrame } = {}
	local function addPiece(part: BasePart, offset: CFrame)
		table.insert(cone, add(parts, part))
		table.insert(offsets, offset)
	end
	addPiece(
		Shapes.cone("Cone", 5.8, CONE_HEIGHT, CFrame.identity, look.Waffle),
		CFrame.new(0, CONE_HEIGHT / 2 - 2, 0) * CFrame.Angles(math.pi, 0, 0)
	)
	addPiece(
		Shapes.puff("Scoop", Vector3.new(6.8, 5.8, 6.8), CFrame.identity, flavor),
		CFrame.new(0, CONE_HEIGHT - 0.6, 0)
	)
	addPiece(
		Shapes.puff("Sauce", Vector3.new(5.4, 2.9, 5.4), CFrame.identity, look.Sauce),
		CFrame.new(0, CONE_HEIGHT + 1.5, 0)
	)
	addPiece(
		Shapes.column("Rim", 6.3, 0.9, CFrame.identity, look.Waffle),
		CFrame.new(0, CONE_HEIGHT - 2.2, 0) * CFrame.Angles(0, 0, math.rad(90))
	)
	local tilt =
		CFrame.Angles(random:NextNumber(-0.16, 0.16), index, random:NextNumber(-0.16, 0.16))
	local hasLanded = false
	local standing: Instance? = nil
	return {
		Parts = parts,
		Update = function(now)
			local left = landsAt - now
			local height = math.max(left / FALL_SECONDS, 0) * FALL_HEIGHT
			if not hasLanded then
				local share = math.clamp(1 - left / BossRules.ConeWarning, 0, 1)
				setDisc(fill, spot, 0.2, BossRules.ConeRadius * share)
				for piece, part in cone do
					part.CFrame = CFrame.new(spot + Vector3.yAxis * height) * tilt * offsets[piece]
				end
				if left > 0 then
					return true
				end
				hasLanded = true
				ring:Destroy()
				fill:Destroy()
				addCracks(parts, spot)
				playSound("ConeCrash", spot)
				BurstClientService:Pop(spot + Vector3.yAxis, { flavor, look.Waffle }, 9, 9)
				shakeFrom(spot, 0.9)
				return true
			end
			standing = standing or findStanding(spot)
			local isGone = if standing then standing.Parent == nil else -left > CRUMBLE_AFTER
			if isGone then
				local middle = spot + Vector3.yAxis * CONE_HEIGHT / 2
				BurstClientService:Pop(middle, { look.Waffle, flavor, look.Sauce }, 12, 9)
				playSound("Squish", spot)
				return false
			end
			local eye = workspace.CurrentCamera.CFrame.Position
			local isInTheWay = ((eye - spot) * Vector3.new(1, 0, 1)).Magnitude < NEAR_CAMERA
			for _, part in cone do
				part.Transparency = if isInTheWay then 0.75 else 0
			end
			return true
		end,
	}
end

-- A light from the sky that burns its way across the floor.
local function sweepBeam(attack: Attack, look: Look): Effect
	local parts: { Instance } = {}
	local from, to = attack.Spots[1], attack.Spots[2]
	local radius = BossRules.BeamRadius
	local length = (to - from).Magnitude
	local path = add(
		parts,
		Shapes.block(
			"Path",
			Vector3.new(radius * 2, 0.16, length),
			CFrame.lookAt((from + to) / 2, to) + Vector3.yAxis * 0.12,
			DANGER,
			NEON
		),
		0.75
	)
	local mark = add(parts, Shapes.column("Mark", 1, 0.2, CFrame.new(from), look.Eye, NEON), 0.4)
	local core = add(parts, Shapes.column("Beam", 1, SKY, CFrame.new(from), HOT, NEON), 1)
	local glow = add(parts, Shapes.column("Beam", 1, SKY, CFrame.new(from), look.Eye, NEON), 1)
	local sound: Sound? = nil
	local scorchedAt = 0
	return {
		Parts = parts,
		Update = function(now)
			local spot = BossRules.getBeamSpot(attack, now)
			local warning = (now - attack.StartsAt) / BossRules.BeamWarning
			if not spot then
				if warning > 1 then
					return false
				end
				path.Transparency = 0.7 + 0.15 * math.sin(now * 18)
				setDisc(mark, from, 0.2, radius * math.clamp(warning, 0.05, 1))
				-- A thin line shows where it will come down.
				core.Transparency = 0.5
				core.Size = Vector3.new(SKY, 0.8, 0.8)
				core.CFrame = CFrame.new(from + Vector3.yAxis * SKY / 2)
					* CFrame.Angles(0, 0, math.rad(90))
				return true
			end
			if not sound then
				sound = loopSound("BossBeam", core)
				path.Transparency = 0.86
			end
			local pulse = 1 + 0.08 * math.sin(now * 40)
			local upright = CFrame.new(spot + Vector3.yAxis * SKY / 2)
				* CFrame.Angles(0, 0, math.rad(90))
			core.Transparency = 0.1
			core.Size = Vector3.new(SKY, radius * pulse, radius * pulse)
			core.CFrame = upright
			glow.Transparency = 0.6
			glow.Size = Vector3.new(SKY, radius * 2 * pulse, radius * 2 * pulse)
			glow.CFrame = upright
			setDisc(mark, spot, 0.24, radius * 1.25 * pulse)
			shakeFrom(spot, 0.25)
			if now - scorchedAt > SCORCH_GAP then
				scorchedAt = now
				local scorch =
					add(parts, Shapes.column("Scorch", 1, 0.1, CFrame.new(spot), CRACK), 0.2)
				setDisc(scorch, spot, 0.1, radius * random:NextNumber(0.7, 0.95))
				BurstClientService:Pop(spot + Vector3.yAxis, { HOT, look.Eye }, 2, 8)
			end
			return true
		end,
	}
end

-- A wave of ice cream that spreads from where the fists come down.
local function spreadSlam(attack: Attack, look: Look): Effect
	local parts: { Instance } = {}
	local spot = attack.Spots[1]
	local lanes: { { Base: CFrame, Mark: BasePart, Wave: { BasePart } } } = {}
	local crest = HillLayout.CrestPosition
	local halfWidth = HillLayout.SummitWidth / 2
	local function isOnFloor(position: Vector3): boolean
		return math.abs(position.X - crest.X) < halfWidth
			and position.Z < crest.Z
			and position.Z > crest.Z - HillLayout.SummitDepth
	end
	for crack = 2, #attack.Spots do
		local base = CFrame.lookAt(spot, attack.Spots[crack])
		-- Only as long as the floor is, so no mark hangs over the moat.
		local length = BossRules.SlamReach
		while length > 10 and not isOnFloor((base * CFrame.new(0, 0, -length)).Position) do
			length -= 3
		end
		local mark = Shapes.block(
			"Mark",
			Vector3.new(BossRules.SlamWidth, 0.2, length),
			base * CFrame.new(0, 0.12, -length / 2),
			DANGER,
			NEON
		)
		local wave: { BasePart } = {}
		for piece = 1, WAVE_PIECES do
			local color = if piece % 3 == 0
				then look.Sauce
				else look.Scoops[piece % #look.Scoops + 1]
			table.insert(wave, add(parts, Shapes.cone("Wave", 3.4, 6, CFrame.new(spot), color), 1))
		end
		table.insert(lanes, { Base = base, Mark = add(parts, mark, 0.75), Wave = wave })
	end
	local hasLanded = false
	return {
		Parts = parts,
		Update = function(now)
			local warning = (now - attack.StartsAt) / BossRules.SlamWarning
			if warning < 1 then
				for _, lane in lanes do
					lane.Mark.Transparency = 0.8 - 0.45 * math.max(warning, 0)
				end
				return true
			end
			if not hasLanded then
				hasLanded = true
				addCracks(parts, spot)
				playSound("BossSlam", spot)
				BurstClientService:Pop(spot + Vector3.yAxis * 2, look.Scoops, 16, 20)
				shake(1.4)
			end
			local reach = BossRules.getSlamReach(attack, now)
			if not reach then
				return false
			end
			for _, lane in lanes do
				lane.Mark.Transparency = 0.7
				for piece, part in lane.Wave do
					-- A few rows of cones that shoot up as the wave gets to them.
					local row = (piece - 1) // 3
					local across = ((piece - 1) % 3 - 1) * BossRules.SlamWidth * 0.32
					local place = lane.Base * CFrame.new(across, 0, -(reach - row * 5))
					local isShown = reach > row * 5 and isOnFloor(place.Position)
					part.Transparency = if isShown then 0 else 1
					part.CFrame = place * CFrame.new(0, 2.4 - row * 1.5, 0)
				end
			end
			return true
		end,
	}
end

--[[
	Shows an attack from its warning until it is over.
]]
function Module.add(attack: Attack, look: Look)
	if attack.Kind == "Cones" then
		for index, spot in attack.Spots do
			table.insert(effects, dropCone(attack, spot, look, index))
		end
	elseif attack.Kind == "Beam" then
		table.insert(effects, sweepBeam(attack, look))
	else
		table.insert(effects, spreadSlam(attack, look))
	end
end

function Module.update(now: number)
	for index = #effects, 1, -1 do
		local effect = effects[index]
		if not effect.Update(now) then
			for _, part in effect.Parts do
				part:Destroy()
			end
			table.remove(effects, index)
		end
	end
end

function Module.clear()
	for _, effect in effects do
		for _, part in effect.Parts do
			part:Destroy()
		end
	end
	table.clear(effects)
end

--[[
	Sets what shakes the camera, by a number of studs.
]]
function Module.setShake(handler: (amount: number) -> ())
	shake = handler
end

return Module

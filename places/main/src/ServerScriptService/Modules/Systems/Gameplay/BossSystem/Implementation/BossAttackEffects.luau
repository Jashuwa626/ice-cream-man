--!strict

const BossRules = require("../SystemPackage/BossRules")
const BossTypes = require("../SystemPackage/BossTypes")
const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const ImpactClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/ImpactClientService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const loopSound = require("@game/ServerScriptService/Modules/Utilities/loopSound")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type Attack = BossTypes.Attack
type Look = BossTypes.Look
type Lump = { Part: BasePart, Offset: CFrame }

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
const THROW_SECONDS = 1
const THROW_HEIGHT = 34
const DROP_SECONDS = 0.8
const SPLAT_SECONDS = 0.7
const STRIPE_HEIGHT = 5
const CLOUD_HEIGHT = 46
const CONE_HEIGHT = 10.5
-- A cone this near the camera turns see-through, so it never blocks the view.
const NEAR_CAMERA = 17
const CRUMBLE_AFTER = 0.7
const WAVE_PIECES = 9 -- a crack, three to a row
const SKY = 320
const SCORCH_GAP = 0.09
const SHAKE_REACH = 90
const CONE_CRATER = 1.25 -- as a share of how far a cone hits
const SLAM_CRATER = 17
const CRATER_SECONDS = 12
const DROP_CRATER_SECONDS = 2.6
const FISSURE_STEP = 11 -- studs between the bends of a slam's crack
const CHIP_EVERY = 3 -- scorch marks
const HONEY = Color3.fromRGB(255, 188, 66)

local Module = {}

local effects: { Effect } = {}
local shake: (amount: number) -> () = function(_) end
local getSource: (cast: BossTypes.Cast) -> Vector3 = function(_)
	return HillLayout.BossPosition
end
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

-- What comes down on a runner's head, as tall as a runner can hide behind, with its
-- foot at the origin.
local function buildMissile(look: Look, missile: BossTypes.Missile?, index: number): { Lump }
	local lumps: { Lump } = {}
	local function put(part: BasePart, offset: CFrame)
		table.insert(lumps, { Part = part, Offset = offset })
	end
	const START = CFrame.identity
	const UPRIGHT = CFrame.Angles(0, 0, math.rad(90))
	local flavor = look.Scoops[index % #look.Scoops + 1]
	local color = look.Sprinkles[index % #look.Sprinkles + 1]
	if missile == "Chip" then
		put(Shapes.puff("Chip", Vector3.new(9.6, 5, 9.6), START, look.Sauce), CFrame.new(0, 2, 0))
		put(Shapes.cone("Chip", 9, 9.5, START, look.Sauce), CFrame.new(0, 6.4, 0))
		put(
			Shapes.puff("Shine", Vector3.new(1.6, 3.4, 1), START, look.Waffle),
			CFrame.new(-2.2, 4.4, -3.3) * CFrame.Angles(-0.4, 0, 0.4)
		)
	elseif missile == "Gumball" then
		local ball = Shapes.puff("Gumball", Vector3.one * 10, START, flavor)
		put(ball, CFrame.new(0, 4.6, 0))
		put(
			Shapes.puff("Shine", Vector3.new(3, 2, 1.4), START, Color3.new(1, 1, 1)),
			CFrame.new(-2, 7.6, -3.2)
		)
	elseif missile == "Spoon" then
		local gold = Color3.fromRGB(246, 190, 76)
		put(Shapes.puff("Spoon", Vector3.new(6, 8, 2.4), START, gold), CFrame.new(0, 3, 0))
		put(Shapes.block("Spoon", Vector3.new(1.6, 9, 1.2), START, gold), CFrame.new(0, 9.4, 0))
		put(Shapes.puff("Spoon", Vector3.new(3.4, 3.6, 1.6), START, gold), CFrame.new(0, 14, 0))
		put(Shapes.puff("Scoop", Vector3.new(5, 4, 4), START, flavor), CFrame.new(0, 3.4, -1.2))
	elseif missile == "Weight" then
		put(
			Shapes.column("Bar", 2, 11, START, Color3.fromRGB(190, 192, 204)),
			CFrame.new(0, 5.5, 0)
		)
		for _, height in { 1.4, 10.2 } do
			put(Shapes.column("Plate", 9, 2.4, START, look.Waffle), CFrame.new(0, height, 0))
			put(Shapes.column("Plate", 6.4, 3.4, START, look.Scoops[1]), CFrame.new(0, height, 0))
		end
		for _, lump in lumps do
			lump.Offset *= UPRIGHT
		end
	elseif missile == "Blueberry" then
		local blue = Color3.fromRGB(74, 86, 178)
		put(Shapes.puff("Blueberry", Vector3.new(9.8, 9, 9.8), START, blue), CFrame.new(0, 4, 0))
		put(
			Shapes.puff("Shine", Vector3.new(2.6, 1.8, 1.2), START, Color3.new(1, 1, 1)),
			CFrame.new(-2, 6.6, -3)
		)
		-- The little crown every blueberry has.
		for point = 1, 5 do
			local turn = CFrame.Angles(0, point * math.pi * 2 / 5, 0)
			put(
				Shapes.wedge(
					"Crown",
					Vector3.new(1.8, 2, 1.2),
					START,
					blue:Lerp(Color3.new(0, 0, 0), 0.45)
				),
				CFrame.new(0, 8.8, 0) * turn * CFrame.new(0, 0, -1.8)
			)
		end
	elseif missile == "Icicle" then
		put(
			Shapes.cone("Icicle", 2.6, 6, START, look.Scoops[3], { Material = Enum.Material.Glass }),
			CFrame.new(0, 3, 0) * CFrame.Angles(math.pi, 0, 0)
		)
	elseif missile == "Scoop" then
		put(Shapes.puff("Scoop", Vector3.new(4.4, 3.8, 4.4), START, flavor), CFrame.new(0, 1.8, 0))
	elseif missile == "Fudge" then
		put(
			Shapes.puff("Fudge", Vector3.new(3, 4, 3), START, look.Sauce, NEON),
			CFrame.new(0, 1.8, 0)
		)
	elseif missile == "Nectar" then
		put(
			Shapes.puff(
				"Nectar",
				Vector3.new(3, 4.4, 3),
				START,
				HONEY,
				{ Material = Enum.Material.Glass }
			),
			CFrame.new(0, 2, 0)
		)
	elseif missile == "Sprinkle" then
		put(
			Shapes.column("Sprinkle", 1.5, 5, START, color),
			CFrame.new(0, 1, 0) * CFrame.Angles(0, index, 0)
		)
	end
	return lumps
end

-- From where the boss throws it to a spot, by a share of the way.
local function getThrown(from: Vector3, spot: Vector3, share: number, height: number): Vector3
	return from:Lerp(spot, share) + Vector3.yAxis * height * 4 * share * (1 - share)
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
	for _, lump in buildMissile(look, attack.Missile, index) do
		table.insert(cone, add(parts, lump.Part))
		table.insert(offsets, lump.Offset)
	end
	-- Only what it throws itself comes from its hand.
	local isThrown = attack.Cast == "Throw"
	local source: Vector3? = nil
	local hidden = CFrame.new(spot + Vector3.yAxis * FALL_HEIGHT * 3)
	local tilt =
		CFrame.Angles(random:NextNumber(-0.16, 0.16), index, random:NextNumber(-0.16, 0.16))
	local hasLanded = false
	local standing: Instance? = nil
	local closeCrater = function() end
	return {
		Parts = parts,
		Update = function(now)
			local left = landsAt - now
			local height = math.max(left / FALL_SECONDS, 0) * FALL_HEIGHT
			if not hasLanded then
				local share = math.clamp(1 - left / BossRules.ConeWarning, 0, 1)
				setDisc(fill, spot, 0.2, BossRules.ConeRadius * share)
				local place = CFrame.new(spot + Vector3.yAxis * height) * tilt
				if isThrown and left > THROW_SECONDS then
					place = hidden
				elseif isThrown then
					local from = source or getSource(attack.Cast)
					source = from
					local flown = math.clamp(1 - left / THROW_SECONDS, 0, 1)
					place = CFrame.new(getThrown(from, spot, flown, THROW_HEIGHT))
						* CFrame.Angles((1 - flown) * 9, 0, 0)
						* tilt
				end
				for piece, part in cone do
					part.CFrame = place * offsets[piece]
				end
				if left > 0 then
					return true
				end
				hasLanded = true
				ring:Destroy()
				fill:Destroy()
				closeCrater = ImpactClientService:Blast(spot, {
					Radius = BossRules.ConeRadius * CONE_CRATER,
					Seconds = CRATER_SECONDS,
				})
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
				closeCrater()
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

-- Drops that come down one after another, all over the floor.
local function spray(attack: Attack, look: Look): Effect
	local parts: { Instance } = {}
	type Drop =
		{ Mark: BasePart, Lumps: { Lump }, LandsAt: number, Spot: Vector3, Source: Vector3? }
	local drops: { Drop } = {}
	for index, spot in attack.Spots do
		local mark = Shapes.column("Target", 1, 0.16, CFrame.new(spot), DANGER, NEON)
		local lumps = buildMissile(look, attack.Missile, index)
		for _, lump in lumps do
			add(parts, lump.Part, 1)
		end
		table.insert(drops, {
			Mark = add(parts, mark, 1),
			Lumps = lumps,
			LandsAt = BossRules.getDropTime(attack, index),
			Spot = spot,
		})
	end
	local splash = if attack.Missile == "Nectar" then HONEY else look.Scoops[3]
	return {
		Parts = parts,
		Update = function(now)
			for index = #drops, 1, -1 do
				local drop = drops[index]
				local left = drop.LandsAt - now
				local warning = math.clamp(1 - left / BossRules.SprayWarning, 0, 1)
				if left > 0 then
					setDisc(drop.Mark, drop.Spot, 0.14, BossRules.SprayRadius)
					drop.Mark.Transparency = if warning > 0 then 0.8 - warning * 0.45 else 1
				end
				if left > 0 and left < DROP_SECONDS then
					local from = drop.Source or getSource(attack.Cast)
					drop.Source = from
					local share = 1 - left / DROP_SECONDS
					local place = CFrame.new(getThrown(from, drop.Spot, share, THROW_HEIGHT))
						* CFrame.Angles(left * 11, index, left * 7)
					for _, lump in drop.Lumps do
						lump.Part.Transparency = 0
						lump.Part.CFrame = place * lump.Offset
					end
				elseif left <= 0 and left > -SPLAT_SECONDS then
					-- It squashes flat, and its mark turns into what is left of it.
					local share = -left / SPLAT_SECONDS
					if drop.Mark.Color == DANGER then
						drop.Mark.Color = splash
						drop.Mark.Material = Enum.Material.SmoothPlastic
						playSound("Pop", drop.Spot)
						ImpactClientService:Blast(drop.Spot, {
							Radius = BossRules.SprayRadius,
							Seconds = DROP_CRATER_SECONDS,
							IsSmall = true,
						})
					end
					setDisc(drop.Mark, drop.Spot, 0.16, BossRules.SprayRadius * (0.5 + share * 0.4))
					drop.Mark.Transparency = share
					for _, lump in drop.Lumps do
						lump.Part.Transparency = share
						lump.Part.CFrame = CFrame.new(drop.Spot) * lump.Offset
					end
				elseif left <= -SPLAT_SECONDS then
					drop.Mark.Transparency = 1
					for _, lump in drop.Lumps do
						lump.Part.Transparency = 1
					end
					table.remove(drops, index)
				end
			end
			return #drops > 0
		end,
	}
end

-- Every other lane of the floor shoots up as a slab of ice cream, and then the rest.
local function raiseStripes(attack: Attack, look: Look): Effect
	local parts: { Instance } = {}
	local first, second = BossRules.getStripeTimes(attack)
	local width = BossRules.getLaneWidth(attack)
	local length = HillLayout.SummitDepth - 6
	local lanes: { { Mark: BasePart, Slab: BasePart, HitsAt: number, Spot: Vector3 } } = {}
	local left = HillLayout.CrestPosition.X - HillLayout.SummitWidth / 2
	for lane = 1, math.round(HillLayout.SummitWidth / width) do
		local spot = attack.Spots[1] * Vector3.new(0, 1, 1)
			+ Vector3.xAxis * (left + (lane - 0.5) * width)
		local flavor = look.Scoops[(lane - 1) % #look.Scoops + 1]
		local size = Vector3.new(width - 0.8, 0.16, length)
		table.insert(lanes, {
			Mark = add(parts, Shapes.block("Lane", size, CFrame.new(spot), DANGER, NEON), 1),
			Slab = add(
				parts,
				Shapes.block(
					"Slab",
					Vector3.new(width - 0.8, STRIPE_HEIGHT, length),
					CFrame.new(spot),
					flavor
				),
				1
			),
			HitsAt = if BossRules.isInLane(attack, spot) then first else second,
			Spot = spot,
		})
	end
	local hits = 0
	return {
		Parts = parts,
		Update = function(now)
			local warnsFrom = if now < first then first else second
			for _, lane in lanes do
				local ahead = lane.HitsAt - now
				local isNext = lane.HitsAt == warnsFrom and ahead > 0
				lane.Mark.CFrame = CFrame.new(lane.Spot + Vector3.yAxis * 0.14)
				lane.Mark.Transparency = if isNext then 0.62 + 0.16 * math.sin(now * 14) else 1
				local share = -ahead / (BossRules.StripeSeconds * 2.4)
				local isUp = share > 0 and share < 1
				lane.Slab.Transparency = if isUp then 0 else 1
				local height = math.sin(math.clamp(share, 0, 1) * math.pi) * STRIPE_HEIGHT
				lane.Slab.CFrame =
					CFrame.new(lane.Spot + Vector3.yAxis * (height - STRIPE_HEIGHT / 2))
			end
			local due = (if now >= first then 1 else 0) + (if now >= second then 1 else 0)
			if due > hits then
				hits = due
				playSound("BossSlam", attack.Spots[1])
				shake(0.8)
			end
			return now < second + 1
		end,
	}
end

-- Something that comes down on a spot and burns, or rains, its way over the floor.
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
	local scorches = 0
	local isRain = attack.Missile == "Cloud"
	-- A look is far thinner than a beam from the sky. The mark still shows its reach.
	local girth = radius * (if attack.Missile == "Eyes" then 0.3 else 1)
	local cloud: { BasePart } = {}
	if isRain then
		core.Color = Color3.fromRGB(196, 220, 255)
		glow.Color = Color3.fromRGB(126, 178, 255)
		for lump = 1, 5 do
			local size = 17 - math.abs(lump - 3) * 3
			local puff = Shapes.puff(
				"Cloud",
				Vector3.new(size, size * 0.7, size),
				CFrame.new(from),
				Color3.fromRGB(120, 116, 156)
			)
			table.insert(cloud, add(parts, puff))
		end
	end
	-- Where the beam starts over the floor, for a spot it hits.
	local function getTop(spot: Vector3): Vector3
		if attack.Missile == "Eyes" then
			return getSource(attack.Cast)
		end
		return spot + Vector3.yAxis * (if isRain then CLOUD_HEIGHT else SKY)
	end
	local function setBeam(beam: BasePart, spot: Vector3, thickness: number)
		local top = getTop(spot)
		beam.Size = Vector3.new((top - spot).Magnitude, thickness, thickness)
		beam.CFrame = CFrame.lookAt((top + spot) / 2, spot + Vector3.zAxis * 0.01)
			* CFrame.Angles(0, math.rad(90), 0)
	end
	local function moveCloud(spot: Vector3)
		for lump, puff in cloud do
			local place = Vector3.new((lump - 3) * 7, CLOUD_HEIGHT - math.abs(lump - 3) * 1.5, 0)
			puff.CFrame = CFrame.new(spot + place)
		end
	end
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
				setBeam(core, from, 0.8)
				moveCloud(from)
				return true
			end
			if not sound then
				sound = loopSound("BossBeam", core)
				path.Transparency = 0.86
			end
			local pulse = 1 + 0.08 * math.sin(now * 40)
			moveCloud(spot)
			core.Transparency = if isRain then 0.5 else 0.1
			setBeam(core, spot, girth * pulse)
			glow.Transparency = if isRain then 0.75 else 0.6
			setBeam(glow, spot, girth * 2 * pulse)
			setDisc(mark, spot, 0.24, radius * 1.25 * pulse)
			shakeFrom(spot, 0.25)
			if now - scorchedAt > SCORCH_GAP then
				scorchedAt = now
				local scorch =
					add(parts, Shapes.column("Scorch", 1, 0.1, CFrame.new(spot), CRACK), 0.2)
				setDisc(scorch, spot, 0.1, radius * random:NextNumber(0.7, 0.95))
				BurstClientService:Pop(spot + Vector3.yAxis, { HOT, look.Eye }, 2, 8)
				scorches += 1
				if scorches % CHIP_EVERY == 0 then
					ImpactClientService:Chip(spot, radius)
				end
			end
			return true
		end,
	}
end

-- A jagged split in the floor, hidden until something opens it. The same seed and the
-- other side make its mirror image.
local function buildFissure(
	parts: { Instance },
	base: CFrame,
	length: number,
	seed: number,
	side: number
): { BasePart }
	local bends = Random.new(seed)
	local fissure: { BasePart } = {}
	local from = base * CFrame.new(0, 0.16, -SLAM_CRATER)
	local last = from.Position
	for bend = 1, (length - SLAM_CRATER) // FISSURE_STEP do
		local aside = (if bend % 2 == 0 then side else -side) * bends:NextNumber(0.8, 2.4)
		local to = (from * CFrame.new(aside, 0, -bend * FISSURE_STEP)).Position
		local width = bends:NextNumber(1.1, 2)
		local split = Shapes.block(
			"Fissure",
			Vector3.new(width, 0.2, (to - last).Magnitude + width * 0.7),
			CFrame.lookAt((last + to) / 2, to),
			CRACK
		)
		table.insert(fissure, add(parts, split, 1))
		last = to
	end
	return fissure
end

-- A wave of ice cream that spreads from where the fists come down.
local function spreadSlam(attack: Attack, look: Look): Effect
	local parts: { Instance } = {}
	local spot = attack.Spots[1]
	type Lane = {
		Base: CFrame,
		Mark: BasePart,
		Wave: { BasePart },
		Fissure: { BasePart },
		Opened: number, -- how many pieces of the fissure the wave has passed
	}
	local lanes: { Lane } = {}
	local crest = HillLayout.CrestPosition
	local halfWidth = HillLayout.SummitWidth / 2
	local function isOnFloor(position: Vector3): boolean
		return math.abs(position.X - crest.X) < halfWidth
			and position.Z < crest.Z
			and position.Z > crest.Z - HillLayout.SummitDepth
	end
	local seed = random:NextInteger(1, 100000)
	for crack = 2, #attack.Spots do
		local twin = #attack.Spots + 2 - crack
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
		table.insert(lanes, {
			Base = base,
			Mark = add(parts, mark, 0.75),
			Wave = wave,
			Fissure = buildFissure(
				parts,
				base,
				length,
				seed + math.min(crack, twin),
				if crack > twin then -1 else 1
			),
			Opened = 0,
		})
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
				ImpactClientService:Blast(spot, {
					Radius = SLAM_CRATER,
					Seconds = CRATER_SECONDS / 2,
				})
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
				-- The floor splits right behind the wave.
				while
					lane.Opened < #lane.Fissure
					and reach > SLAM_CRATER + lane.Opened * FISSURE_STEP
				do
					lane.Opened += 1
					local split = lane.Fissure[lane.Opened]
					split.Transparency = 0
					if lane.Opened % 2 == 0 then
						ImpactClientService:Heave(split.Position, 5)
					end
				end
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
	elseif attack.Kind == "Spray" then
		table.insert(effects, spray(attack, look))
	elseif attack.Kind == "Stripes" then
		table.insert(effects, raiseStripes(attack, look))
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
	ImpactClientService:Clear()
end

--[[
	Sets what finds where a boss casts from.
]]
function Module.setSource(handler: (cast: BossTypes.Cast) -> Vector3)
	getSource = handler
end

--[[
	Sets what shakes the camera, by a number of studs.
]]
function Module.setShake(handler: (amount: number) -> ())
	shake = handler
end

return Module

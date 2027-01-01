--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Attack = BossTypes.Attack
type Stage = BossTypes.Stage

export type Victim = {
	Position: Vector3,
	Velocity: Vector3,
	Hurt: (damage: number, from: Vector3) -> (),
}

export type Arena = {
	Map: Instance,
	Boss: Vector3, -- between its hips, on its throne
	Center: Vector3, -- of the floor
	HalfWidth: number,
	HalfDepth: number,
	Body: { Vector2 }, -- balls that stop rockets: height, and width
	Challenge: number, -- of the map, which makes the boss tougher or weaker
	Moves: { BossTypes.Move }, -- in order, with a rest after the last one
	-- Everybody the boss can see on the floor.
	GetVictims: () -> { Victim },
	-- A fallen cone breaks instead of standing where this says it can't.
	CanStand: (spot: Vector3) -> boolean,
}

const FIRST_ATTACK_SECONDS = 1.6
const CALM_GAP = NumberRange.new(1.1, 1.7) -- between two attacks
const ANGRY_GAP = NumberRange.new(0.5, 0.9)
const ANGRY_SHARE = 0.5
const MOST_CONES = 9
const ANGRY_MOST_CONES = 13
const FLAT = Vector3.new(1, 0, 1)
const EDGE = 9 -- studs from the walls that cones keep
-- Cones aim at where a runner will be, a little.
const LEAD_SECONDS = 0.5
const DROPS = 38
const ANGRY_DROPS = 54
const LANES = 8

const CRACKS = 5
const ANGRY_CRACKS = 6
const CRACK_START = 12 -- studs from the edge of the floor, at its feet

local Module = {}

local arena: Arena? = nil
local parts: { Instance } = {}
local health = 0
local mostHealth = 0
local startedWith = 1
local attacks: { Attack } = {}
local nextAttackAt = 0
local turn = 0
local checkedAt = 0
local version = 0
local defeatedHandlers: { () -> () } = {}
local random = Random.new()

local function setStage(stage: Stage?)
	local state = ReplicatedStorage.RoundState
	state:SetAttribute("BossStageAt", workspace:GetServerTimeNow())
	state:SetAttribute("BossStage", stage)
end

local function getStage(): unknown
	return ReplicatedStorage.RoundState:GetAttribute("BossStage")
end

local function isAngry(): boolean
	return health <= mostHealth * ANGRY_SHARE
end

-- Bosses of harder maps throw more, and rest less.
local function getCount(count: number): number
	assert(arena, "Wake must run first")
	return math.round(count * arena.Challenge)
end

local function keepInside(spot: Vector3): Vector3
	assert(arena, "Wake must run first")
	local offset = spot - arena.Center
	return arena.Center
		+ Vector3.new(
			math.clamp(offset.X, -arena.HalfWidth + EDGE, arena.HalfWidth - EDGE),
			0,
			math.clamp(offset.Z, -arena.HalfDepth + EDGE, arena.HalfDepth - EDGE)
		)
end

local function pickAnywhere(): Vector3
	assert(arena, "Wake must run first")
	return arena.Center
		+ Vector3.new(
			random:NextNumber(-1, 1) * (arena.HalfWidth - EDGE),
			0,
			random:NextNumber(-1, 1) * (arena.HalfDepth - EDGE)
		)
end

-- One cone for each runner, and the rest at random, so standing still or bunching
-- up is what gets somebody hit.
local function pickCones(victims: { Victim }): { Vector3 }
	local most = getCount(if isAngry() then ANGRY_MOST_CONES else MOST_CONES)
	local spots: { Vector3 } = {}
	for _, victim in victims do
		if #spots < most then
			table.insert(spots, keepInside(victim.Position + victim.Velocity * LEAD_SECONDS))
		end
	end
	while #spots < most do
		table.insert(spots, pickAnywhere())
	end
	return spots
end

-- The beam sweeps through a runner from the edge of the floor to the far side.
local function pickSweep(victims: { Victim }): { Vector3 }
	assert(arena, "Wake must run first")
	local through = if #victims > 0
		then victims[random:NextInteger(1, #victims)].Position
		else pickAnywhere()
	local angle = random:NextNumber(0, math.pi * 2)
	local along = Vector3.new(math.cos(angle), 0, math.sin(angle)) * arena.HalfWidth * 0.8
	return { keepInside(through - along), keepInside(through + along) }
end

-- Cracks fan out evenly to both sides from the boss's feet, one of them through a
-- runner when it can be. Between any two there is room to stand.
local function pickCracks(victims: { Victim }): { Vector3 }
	assert(arena, "Wake must run first")
	local foot =
		Vector3.new(arena.Boss.X, arena.Center.Y, arena.Center.Z - arena.HalfDepth + CRACK_START)
	local aim = 0
	if #victims > 0 then
		local offset = victims[random:NextInteger(1, #victims)].Position - foot
		aim = math.atan2(offset.X, math.max(offset.Z, 1))
	end
	local spots = { foot }
	for _, angle in BossRules.getCrackAngles(if isAngry() then ANGRY_CRACKS else CRACKS, aim) do
		local along = Vector3.new(math.sin(angle), 0, math.cos(angle))
		table.insert(spots, foot + along * BossRules.SlamReach)
	end
	return spots
end

-- Drops land all over, with every fourth one near a runner.
local function pickDrops(victims: { Victim }): { Vector3 }
	local spots: { Vector3 } = {}
	for drop = 1, getCount(if isAngry() then ANGRY_DROPS else DROPS) do
		if drop % 4 == 0 and #victims > 0 then
			local victim = victims[drop // 4 % #victims + 1]
			local aside = Vector3.new(random:NextNumber(-7, 7), 0, random:NextNumber(-7, 7))
			table.insert(spots, keepInside(victim.Position + aside))
		else
			table.insert(spots, pickAnywhere())
		end
	end
	return spots
end

-- Every other lane of the floor, from either side.
local function pickLanes(): { Vector3 }
	assert(arena, "Wake must run first")
	local width = arena.HalfWidth * 2 / LANES
	local first = if random:NextNumber() < 0.5 then 0.5 else 1.5
	local spots: { Vector3 } = {}
	for lane = 0, LANES / 2 - 1 do
		local across = (first + lane * 2) * width - arena.HalfWidth
		table.insert(spots, arena.Center + Vector3.xAxis * across)
	end
	return spots
end

local function startAttack(move: BossTypes.Move)
	assert(arena, "Wake must run first")
	local victims = arena.GetVictims()
	local spots: { Vector3 }
	if move.Kind == "Cones" then
		spots = pickCones(victims)
	elseif move.Kind == "Beam" then
		spots = pickSweep(victims)
	elseif move.Kind == "Spray" then
		spots = pickDrops(victims)
	elseif move.Kind == "Stripes" then
		spots = pickLanes()
	else
		spots = pickCracks(victims)
	end
	local attack: Attack = {
		Kind = move.Kind,
		Cast = move.Cast,
		Missile = move.Missile,
		StartsAt = workspace:GetServerTimeNow() + 0.15,
		Spots = spots,
	}
	table.insert(attacks, attack)
	ReplicatedStorage.Remotes.BossAttack:FireAllClients(attack)
end

local function standCone(spot: Vector3)
	if not arena or not arena.CanStand(spot) then
		return
	end
	local block = Shapes.block(
		"FallenCone",
		Vector3.new(4, 11, 4),
		CFrame.new(spot + Vector3.yAxis * 5.5),
		Color3.new(1, 1, 1),
		{ Transparency = 1 }
	)
	block.CanCollide = true
	block.CanQuery = true
	block.CastShadow = false
	block.Parent = arena.Map
	table.insert(parts, block)
	task.delay(BossRules.ConeStandSeconds, function()
		block:Destroy()
	end)
end

local function getDamage(kind: BossTypes.AttackKind): number
	if kind == "Cones" then
		return BossRules.ConeDamage
	end
	if kind == "Spray" then
		return BossRules.SprayDamage
	elseif kind == "Stripes" then
		return BossRules.StripeDamage
	end
	return if kind == "Beam" then BossRules.BeamDamage else BossRules.SlamDamage
end

local function getSource(attack: Attack, position: Vector3, now: number): Vector3
	if attack.Kind == "Beam" then
		return BossRules.getBeamSpot(attack, now) or attack.Spots[1]
	elseif attack.Kind == "Stripes" then
		return position
	end
	local nearest = attack.Spots[1]
	if attack.Kind == "Slam" then
		return nearest
	end
	for _, spot in attack.Spots do
		if (spot - position).Magnitude < (nearest - position).Magnitude then
			nearest = spot
		end
	end
	return nearest
end

local function step()
	local now = workspace:GetServerTimeNow()
	local from = checkedAt
	checkedAt = now
	local field = arena
	if field then
		for _, part in parts do
			if part.Name == "FallenCone" and part:IsA("BasePart") and part.Parent then
				if not field.CanStand(part.Position) then
					part:Destroy()
				end
			end
		end
	end
	if not field or getStage() ~= "Fighting" then
		return
	end
	local pressure = BossRules.getPressure(startedWith)
	for index = #attacks, 1, -1 do
		local attack = attacks[index]
		for _, victim in field.GetVictims() do
			if BossRules.isHit(attack, victim.Position, from, now) then
				victim.Hurt(
					math.round(getDamage(attack.Kind) * field.Challenge * pressure),
					getSource(attack, victim.Position, now)
				)
			end
		end
		if now > BossRules.getEnd(attack) then
			table.remove(attacks, index)
			if attack.Kind == "Cones" then
				for _, spot in attack.Spots do
					standCone(spot)
				end
			end
		end
	end
	if now >= nextAttackAt then
		turn += 1
		startAttack(field.Moves[(turn - 1) % #field.Moves + 1])
		local gap = if isAngry() then ANGRY_GAP else CALM_GAP
		-- The waves cross the whole floor, but the next attack may start behind it.
		local busy = BossRules.getEnd(attacks[#attacks]) - now
		nextAttackAt = now + math.min(busy, 3.4) + random:NextNumber(gap.Min, gap.Max)
		if turn % #field.Moves == 0 then
			-- It takes a break, which is everybody's chance.
			nextAttackAt = now + busy + BossRules.RestSeconds / field.Challenge / pressure
			ReplicatedStorage.RoundState:SetAttribute("BossRestsAt", now + busy)
		end
	end
end

--[[
	Starts the scene that shows a boss, as tough as this many real players need. It only
	attacks after Fight.
]]
function Module:Wake(newArena: Arena, name: string, players: number)
	Module:Clear()
	startedWith = players
	local startingHealth = BossRules.getHealth(startedWith, newArena.Challenge)
	arena = newArena
	health = startingHealth
	mostHealth = startingHealth
	turn = 0
	local state = ReplicatedStorage.RoundState
	state:SetAttribute("BossName", name)
	state:SetAttribute("BossMaxHealth", startingHealth)
	state:SetAttribute("BossHealth", startingHealth)
	state:SetAttribute("BossRestsAt", nil)
	for _, size in newArena.Body do
		local ball = Shapes.block(
			"BossBody",
			Vector3.one * size.Y,
			CFrame.new(newArena.Boss + Vector3.yAxis * size.X),
			Color3.new(1, 1, 1),
			{ Transparency = 1 }
		)
		ball.Shape = Enum.PartType.Ball
		ball.CanCollide = true
		ball.CanQuery = true
		ball.CastShadow = false
		ball.Parent = newArena.Map
		table.insert(parts, ball)
	end
	setStage("Entrance")
end

function Module:Fight()
	local widest: BasePart? = nil
	for _, part in parts do
		if part.Name == "BossBody" and part:IsA("BasePart") then
			if not widest or part.Size.X > widest.Size.X then
				widest = part
			end
		end
	end
	if widest then
		-- Thumbs get help aiming at this.
		widest:AddTag("RocketTarget")
	end
	nextAttackAt = workspace:GetServerTimeNow() + FIRST_ATTACK_SECONDS
	setStage("Fighting")
end

--[[
	Whether an explosion reaches the boss.
]]
function Module:IsReached(position: Vector3, radius: number): boolean
	if getStage() ~= "Fighting" then
		return false
	end
	for _, part in parts do
		if part.Name == "BossBody" and part:IsA("BasePart") then
			if (part.Position - position).Magnitude - part.Size.X / 2 <= radius then
				return true
			end
		end
	end
	return false
end

--[[
	Whether a part is the head of the boss, which is its topmost one.
]]
function Module:IsHead(part: BasePart): boolean
	local head: BasePart? = nil
	for _, other in parts do
		if other.Name == "BossBody" and other:IsA("BasePart") then
			if not head or other.Position.Y > head.Position.Y then
				head = other
			end
		end
	end
	return head == part
end

--[[
	Takes health off, counted in rockets, and brings the boss down when none is left.
	Returns whether it could be hurt.
]]
function Module:Hit(rockets: number, playersAlive: number): boolean
	if getStage() ~= "Fighting" then
		return false
	end
	health = math.max(health - rockets * BossRules.getDamageShare(startedWith, playersAlive), 0)
	ReplicatedStorage.RoundState:SetAttribute("BossHealth", health)
	if health > 0 then
		return true
	end
	table.clear(attacks)
	setStage("Falling")
	for _, part in parts do
		part:Destroy()
	end
	table.clear(parts)
	local fallVersion = version
	task.delay(BossRules.FallSeconds, function()
		if fallVersion == version then
			setStage("Scoop")
		end
	end)
	for _, handler in defeatedHandlers do
		handler()
	end
	return true
end

--[[
	Calls a handler as the boss starts to fall.
]]
function Module:OnDefeated(handler: () -> ())
	table.insert(defeatedHandlers, handler)
end

--[[
	Returns where the boss is in its fight, or nil while it sleeps.
]]
function Module:GetStage(): Stage?
	return getStage() :: Stage?
end

--[[
	Returns the way out of whatever is about to land on a position, or nil when it is
	fine there.
]]
function Module:GetEscape(position: Vector3): Vector3?
	local now = workspace:GetServerTimeNow()
	for _, attack in attacks do
		local spot: Vector3? = nil
		local radius = BossRules.ConeRadius
		if attack.Kind == "Spray" then
			radius = BossRules.SprayRadius
			for drop, target in attack.Spots do
				local left = BossRules.getDropTime(attack, drop) - now
				if
					left > 0
					and left < 1
					and ((target - position) * FLAT).Magnitude < radius + 1
				then
					spot = target
				end
			end
		elseif attack.Kind == "Stripes" then
			local first = BossRules.getStripeTimes(attack)
			local isInDanger = BossRules.isInLane(attack, position)
			if now > first + BossRules.StripeSeconds then
				isInDanger = not isInDanger
			end
			if isInDanger then
				local width = BossRules.getLaneWidth(attack)
				local beside = (position.X - attack.Spots[1].X + width / 2) % width - width / 2
				local side = if beside < 0 then -1 else 1
				if
					math.abs(position.X + side * width - (arena :: Arena).Center.X)
					> (arena :: Arena).HalfWidth - EDGE
				then
					side = -side
				end
				return position + Vector3.xAxis * (side * width * 0.8 - beside)
			end
		elseif attack.Kind == "Cones" then
			for _, target in attack.Spots do
				if ((target - position) * FLAT).Magnitude < radius + 2 then
					spot = target
				end
			end
		elseif attack.Kind == "Beam" then
			radius = BossRules.BeamRadius + 6
			local beam = BossRules.getBeamSpot(attack, now) or attack.Spots[1]
			if ((beam - position) * FLAT).Magnitude < radius + 8 then
				spot = beam
			end
		else
			for crack = 1, #attack.Spots - 1 do
				local along, beside = BossRules.getPlaceOnCrack(attack, crack, position)
				local reach = BossRules.getSlamReach(attack, now) or 0
				local room = BossRules.SlamWidth / 2 + 2
				if along > reach - 2 and math.abs(beside) < room then
					local ahead = ((attack.Spots[crack + 1] - attack.Spots[1]) * FLAT).Unit
					local right = ahead:Cross(Vector3.yAxis)
					local side = if beside < 0 then -1 else 1
					return keepInside(position + right * side * (room - math.abs(beside) + 1.5))
				end
			end
		end
		if spot then
			local away = (position - spot) * FLAT
			local direction = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			if attack.Kind == "Beam" then
				-- Out of its way instead of along in front of it.
				local along = ((attack.Spots[2] - attack.Spots[1]) * FLAT).Unit
				local across = Vector3.new(-along.Z, 0, along.X)
				direction = if across:Dot(away) < 0 then -across else across
			end
			return keepInside(position + direction * (radius + 6))
		end
	end
	return nil
end

--[[
	Ends its attacks for good, when the round is over and it still sits there.
]]
function Module:StopAttacking()
	table.clear(attacks)
	nextAttackAt = math.huge
end

function Module:Clear()
	version += 1
	arena = nil
	table.clear(attacks)
	for _, part in parts do
		part:Destroy()
	end
	table.clear(parts)
	setStage(nil)
end

function Module:Init()
	RunService.Heartbeat:Connect(step)
end

return Module

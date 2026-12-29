--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const RollClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RollSystem/SystemPackage/RollClientService"
)
const RunnerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerClientService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const ShotLooks = require("./ShotLooks")
const SwingStrokes = require("./SwingStrokes")
const WeaponAura = require("./WeaponAura")
const WeaponCatalog = require("./WeaponCatalog")
const WeaponClips = require("./WeaponClips")
const WeaponModelBuilder = require("./WeaponModelBuilder")
const WeaponRig = require("./WeaponRig")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type AttackName = WeaponCatalog.AttackName
type Pose = WeaponRig.Pose

type Held = { Model: Model, Grip: Part, Weld: Weld, Rest: CFrame }

type Playing = { Clip: WeaponClips.Clip, StartedAt: number, Heard: number, Direction: Vector3? }

type Fighter = {
	Character: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Weapon: WeaponCatalog.Weapon,
	Rig: WeaponRig.Rig,
	Right: Held?,
	Left: Held?,
	Extras: { Instance },
	Chain: { Part },
	String: { Part },
	Arrow: Model?,
	Aura: WeaponAura.Aura,
	Pose: Pose,
	From: Pose, -- where the body was as the last clip began
	FromAt: number,
	Playing: Playing?,
	Run: number, -- 0 standing to 1 running
	Draw: number, -- how far the arms are into aiming a bow
	Weight: number,
	Count: number, -- of basic attacks the owner saw themself make
}

const BLEND_SECONDS = 0.07
const SETTLE_SECONDS = 0.24
const FAR = 230
const RESPONSE = 12
const TURN_RESPONSE = 22
const MOST_PITCH = math.rad(38)
const LINKS = 24
const LINK_COLOR = Color3.fromRGB(120, 112, 104)
const CHAIN_SLACK = 3.6 -- how much longer a chain is than the space between two hands
const POMMEL = Vector3.new(0, 0, 1.05)
-- A clip that the owner already sees is not started again when the server tells everybody.
const PREDICT_SECONDS = 0.7
const BOW_REST = CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, -Vector3.zAxis, Vector3.yAxis)
const CHARGE_RATE = 70
const CHARGE_LIGHT = 4
const PUNCH = 5 -- degrees the view widens as an ultimate starts

local Module = {}

local player = Players.LocalPlayer
local fighters: { [Model]: Fighter? } = {}
local seen: { [Model]: boolean? } = setmetatable({}, { __mode = "k" }) :: any
local predictedAt = 0
local ultimateHandlers: { (character: Model, weapon: WeaponCatalog.Weapon) -> () } = {}
local canTurn = false

local function hold(character: Model, handName: string, model: Model?, rest: CFrame): Held?
	local hand = character:FindFirstChild(handName)
	if not model or not hand or not hand:IsA("BasePart") then
		return nil
	end
	local grip = model.PrimaryPart :: Part
	model:PivotTo(hand.CFrame * rest)
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = grip
	weld.C0 = rest
	weld.Parent = grip
	model.Parent = character
	return { Model = model, Grip = grip, Weld = weld, Rest = rest }
end

local function createLoose(count: number, size: Vector3, color: Color3): { Part }
	local parts: { Part } = {}
	for _ = 1, count do
		local part = Shapes.block("Link", size, CFrame.new(0, -400, 0), color, {
			Material = Enum.Material.Metal,
		})
		part.CastShadow = false
		part.Parent = workspace
		table.insert(parts, part)
	end
	return parts
end

-- Sparks that gather around the head of an arrow while its bow is drawn.
local function addCharge(root: BasePart, color: Color3)
	local head = Instance.new("Attachment")
	head.Name = "Charge"
	head.Position = Vector3.new(0, 0, -3.2)
	head.Parent = root
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	sparks.Size = NumberSequence.new(0.1, 0.55)
	sparks.Transparency = NumberSequence.new(0.8, 0)
	sparks.Shape = Enum.ParticleEmitterShape.Sphere
	sparks.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	sparks.Lifetime = NumberRange.new(0.2, 0.35)
	sparks.Speed = NumberRange.new(4, 7)
	sparks.LightEmission = 0.8
	sparks.LightInfluence = 0
	sparks.LockedToPart = true
	sparks.Rate = 0
	sparks.Parent = head
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Color = color
	light.Range = 12
	light.Brightness = 0
	light.Parent = head
end

local function add(character: Model, weapon: WeaponCatalog.Weapon): Fighter?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local rig = WeaponRig.find(character)
	if not humanoid or not rig or not root or not root:IsA("BasePart") then
		return nil
	end
	local set = WeaponModelBuilder.build(weapon.Id)
	local isBow = weapon.Draws
	local right = hold(character, "RightHand", set.Right, CFrame.identity)
	local left = hold(character, "LeftHand", set.Left, if isBow then BOW_REST else CFrame.identity)
	local extras: { Instance } = {}
	local back = hold(character, "UpperTorso", set.Back, CFrame.new(0, 0.1, 0.35))
	if back then
		table.insert(extras, back.Model)
	end
	local arrow: Model? = nil
	if isBow then
		local nocked = WeaponModelBuilder.buildArrow(weapon.RightColor);
		(nocked.PrimaryPart :: Part).Anchored = true
		addCharge(nocked.PrimaryPart :: Part, weapon.RightColor)
		arrow = nocked
	end
	local stance = WeaponClips.Stances[weapon.Id]
	return {
		Character = character,
		Humanoid = humanoid,
		Root = root,
		Weapon = weapon,
		Rig = rig,
		Right = right,
		Left = left,
		Extras = extras,
		Chain = if weapon.Id == "ReaperChains"
			then createLoose(LINKS, Vector3.new(0.13, 0.24, 0.3), LINK_COLOR)
			else {},
		String = if isBow then createLoose(2, Vector3.new(0.05, 0.05, 1), weapon.LeftColor) else {},
		Arrow = arrow,
		Aura = WeaponAura.create(
			character,
			weapon.RightColor,
			weapon.LeftColor,
			if right then right.Model else nil,
			if left then left.Model else nil
		),
		Pose = stance.Stand,
		From = stance.Stand,
		FromAt = 0,
		Playing = nil,
		Run = 0,
		Draw = 0,
		Weight = 0,
		Count = 0,
	}
end

local function play(fighter: Fighter, name: string, direction: Vector3?)
	fighter.From = fighter.Pose
	fighter.FromAt = os.clock()
	fighter.Playing = {
		Clip = WeaponClips.Clips[name],
		StartedAt = os.clock(),
		Heard = 0,
		Direction = direction,
	}
end

local function remove(fighter: Fighter)
	if fighter.Right then
		fighter.Right.Model:Destroy()
	end
	if fighter.Left then
		fighter.Left.Model:Destroy()
	end
	for _, list in { fighter.Extras, fighter.Chain :: any, fighter.String :: any } do
		for _, extra in list do
			extra:Destroy()
		end
	end
	if fighter.Arrow then
		fighter.Arrow:Destroy()
	end
	WeaponAura.destroy(fighter.Aura)
	if fighter.Character == player.Character then
		fighter.Humanoid.AutoRotate = true
	end
end

-- Finds who picked a weapon up, swapped it away, or left.
local function refresh()
	for character, fighter in fighters do
		local held = character:GetAttribute("HeldWeapon")
		if fighter and (not character:IsDescendantOf(workspace) or held ~= fighter.Weapon.Id) then
			remove(fighter)
			fighters[character] = nil
		end
	end
	for _, character in workspace:GetChildren() do
		if not character:IsA("Model") or fighters[character] then
			continue
		end
		local weapon = WeaponCatalog.find(character:GetAttribute("HeldWeapon"))
		local fighter = if weapon then add(character, weapon) else nil
		if not weapon or not fighter then
			continue
		end
		fighters[character] = fighter
		if not seen[character] then
			seen[character] = true
			play(fighter, WeaponClips.getInspection(weapon.Id))
		end
	end
end

local function approach(from: number, to: number, deltaTime: number): number
	return from + (to - from) * (1 - math.exp(-RESPONSE * deltaTime))
end

local function hearSounds(fighter: Fighter, playing: Playing, seconds: number)
	local sounds = playing.Clip.Sounds
	while playing.Heard < #sounds and seconds >= sounds[playing.Heard + 1].At do
		playing.Heard += 1
		playSound(sounds[playing.Heard].Name, fighter.Root)
	end
end

local function getDraw(fighter: Fighter): number?
	local drawnSince = fighter.Character:GetAttribute("DrawnSince")
	if typeof(drawnSince) ~= "number" then
		return nil
	end
	local seconds = workspace:GetServerTimeNow() - drawnSince
	return math.clamp(seconds / WeaponCatalog.DrawSeconds, 0, 1)
end

-- Turns a player to where they aim for as long as they attack.
local function face(fighter: Fighter, direction: Vector3?, deltaTime: number)
	if fighter.Character ~= player.Character then
		return
	end
	local flat = if direction then direction * Vector3.new(1, 0, 1) else Vector3.zero
	local isFree = not fighter.Humanoid.PlatformStand and not fighter.Root.Anchored
	if flat.Magnitude < 0.1 or not isFree or RollClientService:IsRolling(fighter.Character) then
		if canTurn then
			canTurn = false
			fighter.Humanoid.AutoRotate = true
		end
		return
	end
	canTurn = true
	fighter.Humanoid.AutoRotate = false
	local root = fighter.Root
	local goal = CFrame.lookAlong(root.Position, flat)
	root.CFrame = root.CFrame:Lerp(goal, 1 - math.exp(-TURN_RESPONSE * deltaTime))
end

local function getAimDirection(fighter: Fighter): Vector3?
	if fighter.Character ~= player.Character then
		return nil
	end
	local point = RunnerClientService:GetAimPoint()
	return if point then (point - fighter.Root.Position).Unit else nil
end

local function breathe(pose: Pose): Pose
	local sway = math.sin(os.clock() * 2.2)
	local breathing: Pose = table.clone(pose)
	breathing.Hips += Vector3.new(0, sway * 0.05, 0)
	breathing.RightHand += Vector3.new(0, sway * 0.06, 0)
	breathing.LeftHand += Vector3.new(0, math.sin(os.clock() * 2.2 - 0.6) * 0.06, 0)
	return breathing
end

local function update(fighter: Fighter, deltaTime: number)
	local humanoid = fighter.Humanoid
	local camera = workspace.CurrentCamera
	local isFar = (camera.CFrame.Position - fighter.Root.Position).Magnitude > FAR
	local isUp = humanoid.Health > 0 and not humanoid.PlatformStand and not humanoid.Sit
	local isPosed = isUp and not isFar and not RollClientService:IsRolling(fighter.Character)
	fighter.Weight = approach(fighter.Weight, if isPosed then 1 else 0, deltaTime)
	local stance = WeaponClips.Stances[fighter.Weapon.Id]
	local speed = (fighter.Root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	fighter.Run = approach(fighter.Run, if speed > 2 then 1 else 0, deltaTime)

	local pose = WeaponRig.mix(breathe(stance.Stand), stance.Run, fighter.Run)
	local legs = 1 - fighter.Run
	local direction: Vector3? = nil
	local draw = getDraw(fighter)
	fighter.Draw = approach(fighter.Draw, if draw then 1 else 0, deltaTime * 1.6)
	if stance.Nocked and stance.Drawn and fighter.Draw > 0.01 then
		local aiming = WeaponRig.mix(stance.Nocked, stance.Drawn, draw or 0)
		pose = WeaponRig.mix(pose, aiming, fighter.Draw)
		if draw then
			direction = getAimDirection(fighter)
		end
	end

	local boost = 1
	local playing = fighter.Playing
	if playing then
		local clip = playing.Clip
		local seconds = os.clock() - playing.StartedAt
		hearSounds(fighter, playing, seconds)
		if seconds >= clip.Seconds then
			fighter.Playing = nil
		else
			local left = math.clamp((clip.Seconds - seconds) / SETTLE_SECONDS, 0, 1)
			local sample = WeaponClips.sample(clip, seconds)
			-- Whole turns look the same as none, so the body does not unwind on its way back.
			if left < 1 then
				sample = WeaponRig.mix(sample, pose, 0)
				local unwound: Pose = table.clone(sample)
				unwound.Spin = Vector3.zero
				unwound.RightTwirl = 0
				unwound.LeftTwirl = 0
				sample = unwound
			end
			pose = WeaponRig.mix(pose, sample, left * left * (3 - 2 * left))
			if clip.IsWholeBody then
				legs = math.max(legs, left)
			end
			direction = playing.Direction or direction
			boost = if clip.IsStrike then 1 + 1.6 * left else 1
		end
	end
	local blend = (os.clock() - fighter.FromAt) / BLEND_SECONDS
	if blend < 1 then
		pose = WeaponRig.mix(fighter.From, pose, blend)
	end
	fighter.Pose = pose
	face(fighter, direction, deltaTime)
	WeaponAura.setBoost(fighter.Aura, if isFar then 0 else math.round(boost * 4) / 4)
	if fighter.Weight < 0.02 then
		return
	end
	local pitch = if direction then math.asin(math.clamp(direction.Y, -1, 1)) else 0
	WeaponRig.apply(
		fighter.Rig,
		pose,
		fighter.Weight,
		fighter.Weight * legs,
		math.clamp(pitch, -MOST_PITCH, MOST_PITCH)
	)
	local function place(held: Held?, twirl: number, reach: number)
		if held then
			held.Weld.C0 = held.Rest
				* CFrame.Angles(math.rad(twirl), 0, 0)
				* CFrame.new(0, 0, -reach)
		end
	end
	place(fighter.Right, pose.RightTwirl, pose.RightReach)
	place(fighter.Left, pose.LeftTwirl, pose.LeftReach)
end

-- Runs the chain from one blade through both hands to the other, sagging between them.
local function drawChain(fighter: Fighter, right: Held, left: Held)
	local rightHand = right.Weld.Part0
	local leftHand = left.Weld.Part0
	if not rightHand or not leftHand then
		return
	end
	local ends = {
		right.Grip.CFrame * POMMEL,
		rightHand.Position,
		leftHand.Position,
		left.Grip.CFrame * POMMEL,
	}
	local span = (ends[3] - ends[2]).Magnitude
	local sag = math.sqrt(math.max((span + CHAIN_SLACK) ^ 2 - span ^ 2, 0)) * 0.42
	local lengths = { (ends[2] - ends[1]).Magnitude, span + sag, (ends[4] - ends[3]).Magnitude }
	-- A blade in the hand needs no chain of its own.
	for _, index in { 1, 3 } do
		if lengths[index] < 1.6 then
			lengths[index] = 0
		end
	end
	local total = lengths[1] + lengths[2] + lengths[3]
	local function at(distance: number): Vector3
		if distance < lengths[1] then
			return ends[1]:Lerp(ends[2], distance / lengths[1])
		elseif distance > total - lengths[3] then
			return ends[4]:Lerp(ends[3], (total - distance) / math.max(lengths[3], 0.01))
		end
		local share = math.clamp((distance - lengths[1]) / lengths[2], 0, 1)
		return ends[2]:Lerp(ends[3], share) - Vector3.yAxis * sag * 4 * share * (1 - share) * 0.7
	end
	local step = total / LINKS
	for index, link in fighter.Chain do
		local from, to = at((index - 1) * step), at(index * step)
		local middle = (from + to) / 2
		if (to - from).Magnitude < 0.01 then
			continue
		end
		link.Size = Vector3.new(0.13, 0.25, step * 1.15)
		link.CFrame = CFrame.lookAt(middle, to) * CFrame.Angles(0, 0, index % 2 * math.pi / 2)
	end
end

local function drawString(fighter: Fighter, bow: Held)
	local hand = fighter.Character:FindFirstChild("RightHand")
	local arrow = fighter.Arrow
	if not hand or not hand:IsA("BasePart") or not arrow then
		return
	end
	local frame = bow.Grip.CFrame
	local tip = WeaponModelBuilder.StringTip
	local draw = getDraw(fighter)
	local rest = frame * Vector3.new(0, 0, tip.Z)
	local nock = if draw then rest:Lerp(hand.Position, fighter.Draw) else rest
	for index, up in { 1, -1 } do
		local from = frame * Vector3.new(0, tip.Y * up, tip.Z)
		local part = fighter.String[index]
		part.Size = Vector3.new(0.05, 0.05, (nock - from).Magnitude)
		part.CFrame = CFrame.lookAt((from + nock) / 2, nock)
		part.Material = if draw then Enum.Material.Neon else Enum.Material.Metal
	end
	local isShown = draw ~= nil and fighter.Draw > 0.5
	arrow.Parent = if isShown then workspace else nil
	if isShown then
		local ahead = frame.Position - nock
		local root = arrow.PrimaryPart :: Part
		-- A full draw trembles, so its owner feels when to let go.
		local power = draw or 0
		local tremble = if power >= 1 then math.sin(os.clock() * 70) * 0.012 else 0
		root.CFrame = CFrame.lookAlong(nock, ahead) * CFrame.Angles(tremble, tremble, 0)
		local head = root:FindFirstChild("Charge")
		if head then
			(head:FindFirstChild("Sparks") :: ParticleEmitter).Rate = CHARGE_RATE * power;
			(head:FindFirstChild("Light") :: PointLight).Brightness = CHARGE_LIGHT * power
		end
	end
end

local function draw()
	for _, fighter in fighters do
		if not fighter then
			continue
		end
		local right, left = fighter.Right, fighter.Left
		if right and left and #fighter.Chain > 0 then
			drawChain(fighter, right, left)
		elseif left and #fighter.String > 0 then
			drawString(fighter, left)
		end
	end
end

local function attack(fighter: Fighter, name: AttackName, index: number, direction: Vector3)
	local variant = fighter.Weapon.Attacks[name].Variants[index]
	if variant then
		play(fighter, variant.Clip, direction)
		local playing = fighter.Playing
		local colors = { Right = fighter.Weapon.RightColor, Left = fighter.Weapon.LeftColor }
		SwingStrokes.play(fighter.Root, variant.Clip, colors, function()
			return fighter.Playing == playing
		end)
	end
	if name == "Ultimate" then
		for _, handler in ultimateHandlers do
			handler(fighter.Character, fighter.Weapon)
		end
	end
end

-- The owner sees their own swing at once. The server has the last word on the shots.
local function onActed(action: string, direction: Vector3)
	local character = player.Character
	local fighter = if character then fighters[character] else nil
	local name = string.match(action, "^Weapon(%a+)$")
	if not character or not fighter or not name or name == "Ultimate" or fighter.Weapon.Draws then
		return
	end
	local readyAt = character:GetAttribute(`Weapon{name}ReadyAt`)
	local now = workspace:GetServerTimeNow()
	if typeof(readyAt) == "number" and readyAt > now or fighter.Humanoid.PlatformStand then
		return
	end
	if os.clock() - predictedAt < 0.3 then
		return
	end
	predictedAt = os.clock()
	local moves = fighter.Weapon.Attacks[name :: AttackName]
	attack(fighter, name :: AttackName, WeaponCatalog.getVariant(moves, fighter.Count), direction)
	if name == "Basic" then
		fighter.Count += 1
	end
end

local function onMotion(character: Model?, name: AttackName, index: number, direction: Vector3)
	local fighter = if character then fighters[character] else nil
	if not fighter then
		return
	end
	local isMine = character == player.Character
	if name == "Basic" then
		fighter.Count = index
	end
	if isMine and name ~= "Ultimate" and os.clock() - predictedAt < PREDICT_SECONDS then
		return
	end
	attack(fighter, name, index, direction)
end

--[[
	Calls a handler as somebody starts their ultimate.
]]
function Module:OnUltimate(handler: (character: Model, weapon: WeaponCatalog.Weapon) -> ())
	table.insert(ultimateHandlers, handler)
end

--[[
	Widens the view for a moment, for whoever just started their ultimate.
]]
function Module:Punch()
	local camera = workspace.CurrentCamera
	local usual = camera.FieldOfView
	camera.FieldOfView = usual + PUNCH
	task.delay(0.5, function()
		camera.FieldOfView = usual
	end)
end

function Module:Init()
	ShotLooks.register()
	RunnerClientService:SetDrawRule(function(id)
		local weapon = WeaponCatalog.find(id)
		return weapon ~= nil and weapon.Draws
	end)
	RunnerClientService:OnActed(onActed)
	ReplicatedStorage.Remotes.WeaponMotion.OnClientEvent:Connect(onMotion)
	RunService.PreSimulation:Connect(function(deltaTime)
		refresh()
		for _, fighter in fighters do
			if fighter then
				update(fighter, deltaTime)
			end
		end
	end)
	RunService.PreRender:Connect(draw)
end

return Module

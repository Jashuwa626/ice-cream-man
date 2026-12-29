--!strict

const RunService = game:GetService("RunService")

export type Collector = {
	Root: BasePart,
}

export type PickupKind = {
	Label: string,
	Color: Color3,
	Diameter: number,
	IsWeapon: boolean?,
	-- Builds something to float inside the orb.
	Display: (() -> Model)?,
	-- While this returns false the pickup is hidden and can't be taken.
	IsAvailable: (() -> boolean)?,
	-- Returns false to leave the pickup where it is.
	Collect: (collector: any) -> boolean,
}

type Pickup = {
	Kind: PickupKind,
	Orb: Part,
	Display: Model?,
	IsShown: boolean,
	RespawnSeconds: number?,
	AvailableAt: number,
}

const COLLECT_RANGE = 4.5
const HOVER_HEIGHT = 3

local Module = {}

local kinds: { [string]: PickupKind? } = {}
local pickups: { Pickup } = {}
local getCollectors: (() -> { Collector })? = nil

local function setVisible(pickup: Pickup, isVisible: boolean)
	pickup.IsShown = isVisible
	local shown = if pickup.Display then 0.82 else 0.15
	pickup.Orb.Transparency = if isVisible then shown else 1
	if pickup.Display then
		pickup.Display.Parent = if isVisible then workspace else nil
	end
	for _, child in pickup.Orb:GetChildren() do
		if child:IsA("PointLight") or child:IsA("BillboardGui") then
			(child :: any).Enabled = isVisible
		end
	end
end

local function buildOrb(kind: PickupKind, position: Vector3): Part
	local orb = Instance.new("Part")
	orb.Name = "Pickup"
	orb:AddTag("Pickup")
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.one * kind.Diameter
	orb.Position = position + Vector3.yAxis * HOVER_HEIGHT
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanTouch = false
	orb.CanQuery = false
	orb.Color = kind.Color
	orb.Material = Enum.Material.Neon
	if kind.IsWeapon then
		orb:AddTag("WeaponPickup")
	end

	local light = Instance.new("PointLight")
	light.Color = kind.Color
	light.Range = 10
	light.Parent = orb

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromScale(7, 1.6)
	billboard.StudsOffset = Vector3.new(0, kind.Diameter / 2 + 1.2, 0)
	-- Close range only, so hidden pickups stay hidden.
	billboard.MaxDistance = 30
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = kind.Label
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Parent = billboard
	billboard.Parent = orb
	return orb
end

local function tryCollect(pickup: Pickup, collectors: { Collector }): boolean
	for _, collector in collectors do
		local distance = (collector.Root.Position - pickup.Orb.Position).Magnitude
		if distance <= COLLECT_RANGE and pickup.Kind.Collect(collector) then
			return true
		end
	end
	return false
end

local function onHeartbeat()
	if not getCollectors or #pickups == 0 then
		return
	end
	local collectors = getCollectors()
	local now = os.clock()
	for _, pickup in pickups do
		local isAvailable = now >= pickup.AvailableAt
			and (not pickup.Kind.IsAvailable or pickup.Kind.IsAvailable())
		if pickup.IsShown ~= isAvailable then
			setVisible(pickup, isAvailable)
		end
		if isAvailable and tryCollect(pickup, collectors) then
			-- One that is back at once never leaves.
			if pickup.RespawnSeconds ~= 0 then
				pickup.AvailableAt = now + (pickup.RespawnSeconds or math.huge)
				setVisible(pickup, false)
			end
		end
	end
end

function Module:RegisterKind(name: string, kind: PickupKind)
	kinds[name] = kind
end

function Module:SetCollectors(newGetCollectors: () -> { Collector })
	getCollectors = newGetCollectors
end

--[[
	Places a pickup on the floor at a position. Without respawnSeconds it can be
	collected once. Returns its orb.
]]
function Module:Place(kindName: string, position: Vector3, respawnSeconds: number?): BasePart
	local kind = kinds[kindName]
	assert(kind, "Unknown pickup kind")
	local orb = buildOrb(kind, position)
	orb.Parent = workspace
	local display = kind.Display and kind.Display()
	if display then
		-- Scenes hide it by this.
		display:AddTag("PickupDisplay")
		display.Name = kindName .. "Display"
	end
	if display then
		display:PivotTo(orb.CFrame)
	end
	local pickup: Pickup = {
		Kind = kind,
		Orb = orb,
		Display = display,
		IsShown = false,
		RespawnSeconds = respawnSeconds,
		AvailableAt = 0,
	}
	table.insert(pickups, pickup)
	return orb
end

--[[
	Whether the pickup with this orb is there to be taken, or still on its way.
]]
function Module:IsWaiting(orb: BasePart): boolean
	for _, pickup in pickups do
		if pickup.Orb == orb then
			return pickup.IsShown or os.clock() >= pickup.AvailableAt
		end
	end
	return false
end

--[[
	Returns where the nearest pickup of a kind is waiting right now, or nil.
]]
function Module:FindAvailable(kindName: string, from: Vector3): Vector3?
	local nearest: Vector3? = nil
	local nearestDistance = math.huge
	for _, pickup in pickups do
		local distance = (pickup.Orb.Position - from).Magnitude
		if pickup.IsShown and pickup.Kind == kinds[kindName] and distance < nearestDistance then
			nearest = pickup.Orb.Position
			nearestDistance = distance
		end
	end
	return nearest
end

function Module:Clear()
	for _, pickup in pickups do
		pickup.Orb:Destroy()
		if pickup.Display then
			pickup.Display:Destroy()
		end
	end
	table.clear(pickups)
end

function Module:Init()
	RunService.Heartbeat:Connect(onHeartbeat)
end

return Module

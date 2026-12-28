--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const GuideBeacon = require("../SystemPackage/GuideBeacon")
const GuideDialog = require("../SystemPackage/GuideDialog")
const GuideRules = require("../SystemPackage/GuideRules")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

type Bubble = { Frame: Frame, Words: TextLabel }
type Target = { Position: Vector3, Climb: number }

const BUBBLE_SIZE = UDim2.fromOffset(372, 78)
const FRAME = Color3.fromRGB(92, 150, 206)
const FRAME_DARK = Color3.fromRGB(44, 82, 130)
const PAPER = Color3.fromRGB(253, 252, 246)
const INK = Color3.fromRGB(58, 48, 66)
-- Long enough to read a tip that is done at once.
const LEAST_SECONDS = 2.5
const TOUCH_SCALE = 0.8
const TRAIL_REACH = 3
const FINISH_CLIMB = HillLayout.RampLength

local Module = {}

local player = Players.LocalPlayer
local bubble: Bubble
local index = 0
local shownAt = 0
local target: Target? = nil
local weaponUsesBefore = 0

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

-- It lines up with the timer and the news, so nothing ever covers anything.
local function buildAsync(): Bubble
	local top = player:WaitForChild("PlayerGui"):WaitForChild("Hud"):WaitForChild("Top")
	local frame = Instance.new("Frame")
	frame.Name = "GuideTip"
	frame.LayoutOrder = 2
	frame.Size = BUBBLE_SIZE
	frame.BackgroundColor3 = FRAME
	frame.BorderSizePixel = 0
	addCorner(frame, 14)
	local edge = Instance.new("UIStroke")
	edge.Color = FRAME_DARK
	edge.Thickness = 2
	edge.Parent = frame
	local portrait = GuideDialog.addPortrait(frame)
	portrait.Position = UDim2.fromOffset(4, 4)
	portrait.Size = UDim2.fromOffset(66, 70)
	local page = Instance.new("Frame")
	page.Position = UDim2.fromOffset(72, 6)
	page.Size = UDim2.new(1, -78, 1, -12)
	page.BackgroundColor3 = PAPER
	page.BorderSizePixel = 0
	addCorner(page, 10)
	page.Parent = frame
	local words = Instance.new("TextLabel")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.Position = UDim2.fromOffset(12, 4)
	words.Size = UDim2.new(1, -24, 1, -8)
	words.Font = Enum.Font.FredokaOne
	words.TextColor3 = INK
	words.TextSize = 19
	words.TextWrapped = true
	words.Parent = page
	-- A phone has little room to spare in the middle of a game.
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	HudView.observeTouch(function(hasTouch)
		scale.Scale = if hasTouch then TOUCH_SCALE else 1
	end)
	frame.Visible = false
	frame.Parent = top
	return { Frame = frame, Words = words }
end

local function countWeaponUses(character: Model?): number
	local total = 0
	for _, attribute in { "HammerCharges", "RayShots" } do
		local count = character and character:GetAttribute(attribute)
		total += if typeof(count) == "number" then count else 0
	end
	return total
end

local function getFacts(character: Model, root: BasePart): GuideRules.Facts
	local spot = HillLayout.toHill(root.Position)
	local isInHaven = HillLayout.findHaven(root.Position) ~= nil
	return {
		Climb = spot.Z,
		IsTruckAwake = ReplicatedStorage.RoundState:GetAttribute("Phase") == "Live",
		IsInHaven = isInHaven,
		IsOnTrail = not isInHaven and HillLayout.isNearTrail(spot.X, spot.Z, TRAIL_REACH),
		-- They may have brought a gadget along, so only a new one counts.
		HasWeapon = countWeaponUses(character) > weaponUsesBefore,
		HasLauncher = character:GetAttribute("HasLauncher") == true,
		HasCrossed = HillLayout.hasCrossed(root.Position),
	}
end

local function findCubby(climb: number, isMatch: (cubby: HillLayout.Cubby) -> boolean): Target?
	for _, cubby in HillLayout.getCubbies() do
		if cubby.Distance > climb and isMatch(cubby) then
			return { Position = HillLayout.getShopFront(cubby).Position, Climb = cubby.Distance }
		end
	end
	return nil
end

local function findTarget(id: GuideRules.TipId, climb: number): Target?
	if id == "Hide" then
		return findCubby(climb, function()
			return true
		end)
	elseif id == "Path" then
		-- The runner may be inside that very haven already.
		return findCubby(climb - HillLayout.CubbyHalfLength, function(cubby)
			return cubby.HasBackExit
		end)
	elseif id == "Weapon" then
		return findCubby(climb - HillLayout.CubbyHalfLength, function(cubby)
			return cubby.HasSecretRoom
		end)
	elseif id == "Fire" then
		return nil
	end
	return { Position = HillLayout.LauncherPosition, Climb = FINISH_CLIMB }
end

local function show(newIndex: number, climb: number)
	index = newIndex
	shownAt = os.clock()
	weaponUsesBefore = countWeaponUses(player.Character)
	local tip = GuideRules.Tips[newIndex]
	target = if tip then findTarget(tip.Id, climb) else nil
	-- Nothing left to point at up the hill, so this secret stays one.
	local isSecret = tip ~= nil and (tip.Id == "Path" or tip.Id == "Weapon")
	if isSecret and not target then
		show(newIndex + 1, climb)
		return
	end
	if target then
		GuideBeacon.show(target.Position)
	else
		GuideBeacon.hide()
	end
	if tip then
		bubble.Words.Text = tip.Text
		playLocalSound("PetBubble")
	end
end

local function stop()
	if index ~= 0 then
		index = 0
		target = nil
		GuideBeacon.hide()
	end
	bubble.Frame.Visible = false
	player:SetAttribute("HasGuideTip", nil)
end

local function update()
	local phase = ReplicatedStorage.RoundState:GetAttribute("Phase")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		player:GetAttribute("Guide") ~= "FirstGame"
		or player:GetAttribute("Activity") ~= "Round"
		or (phase ~= "HeadStart" and phase ~= "Live")
		or not character
		or not character:GetAttribute("IsRunner")
		or not root
		or not root:IsA("BasePart")
	then
		stop()
		return
	end
	local facts = getFacts(character, root)
	if index == 0 then
		show(1, facts.Climb)
	elseif os.clock() - shownAt >= LEAST_SECONDS then
		local newIndex = GuideRules.advance(index, facts, if target then target.Climb else nil)
		-- They ran by the doorway, so point at the next one.
		local isBehind = GuideRules.Tips[index]
			and GuideRules.Tips[index].Id == "Hide"
			and target
			and facts.Climb > target.Climb + HillLayout.CubbyHalfLength
		if newIndex ~= index or isBehind then
			show(newIndex, facts.Climb)
		end
	end
	GuideBeacon.update()
	bubble.Frame.Visible = GuideRules.Tips[index] ~= nil
	player:SetAttribute("HasGuideTip", bubble.Frame.Visible)
end

function Module:Start()
	task.spawn(function()
		bubble = buildAsync()
		RunService.Heartbeat:Connect(update)
	end)
end

return Module

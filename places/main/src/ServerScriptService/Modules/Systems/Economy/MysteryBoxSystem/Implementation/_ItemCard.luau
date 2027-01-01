--!strict

const Players = game:GetService("Players")

const BoxPrizes = require("./BoxPrizes")
const BoxRules = require("../SystemPackage/BoxRules")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const ModelPicture = require("@game/ServerScriptService/Modules/Utilities/ModelPicture")
const PetModelBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/PetModelBuilder"
)
const SuitBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/SuitBuilder"
)
const ToyBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/ToyBuilder"
)
const WeaponModelBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponModelBuilder"
)

type Item = LoadoutCatalog.Item

const FREE_COLOR = Color3.fromRGB(226, 214, 200)
const CREAM = Color3.fromRGB(255, 250, 240)
const VIEW_DIRECTION = Vector3.new(-0.45, 0.32, -1).Unit
const SUIT_ARM_SPREAD = 0.9 -- studs
const SUIT_ARM_LEAN = math.rad(35)

local Module = {}

-- Joints do not move in a view, so the arms go beside the big belly by hand.
local function spreadArms(character: Model, torso: BasePart)
	for _, side in { "Left", "Right" } do
		local out = if side == "Left" then -1 else 1
		local upper = character:FindFirstChild(side .. "UpperArm")
		if not upper or not upper:IsA("BasePart") then
			continue
		end
		local shoulder = torso.CFrame:PointToObjectSpace(upper.Position)
			+ Vector3.yAxis * upper.Size.Y / 2
		local move = torso.CFrame
			* CFrame.new(shoulder + Vector3.xAxis * out * SUIT_ARM_SPREAD)
			* CFrame.Angles(0, 0, out * SUIT_ARM_LEAN)
			* CFrame.new(-shoulder)
			* torso.CFrame:Inverse()
		for _, name in { "UpperArm", "LowerArm", "Hand" } do
			local limb = character:FindFirstChild(side .. name)
			if limb and limb:IsA("BasePart") then
				limb.CFrame = move * limb.CFrame
			end
		end
	end
end

-- The player's own character in the suit, or a plain figure while there is none.
local function buildSuit(): Model
	local character = Players.LocalPlayer.Character
	if not character or not character:FindFirstChild("UpperTorso") then
		return SuitBuilder.buildDisplay()
	end
	character.Archivable = true
	local isWorn = character:FindFirstChild("SumoSuit") ~= nil
	local copy = character:Clone()
	-- Only the player, without the pet, tools and toys they have with them.
	for _, child in copy:GetChildren() do
		if child:IsA("Model") or child:IsA("Folder") or child:IsA("Tool") then
			child:Destroy()
		end
	end
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") or descendant:IsA("Sound") then
			descendant:Destroy()
		end
	end
	local torso = copy:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") and not isWorn then
		spreadArms(copy, torso)
	end
	SuitBuilder.wear(copy)
	SuitBuilder.settle(copy)
	return copy
end

--[[
	Builds an item to show in a view, or nil for one that has not loaded yet.
]]
function Module.buildModel(item: Item): Model?
	if item.Kind == "Pet" then
		local pet = PetModelBuilder.build(item.Id)
		if not pet then
			return nil
		end
		for _, piece in pet.Pieces do
			piece.Part.CFrame = piece.Offset
		end
		return pet.Model
	elseif item.Kind == "Gadget" then
		return ToyBuilder.buildDisplay(item.Id)
	elseif item.Kind == "Suit" then
		return buildSuit()
	elseif item.Kind == "Weapon" then
		return WeaponModelBuilder.buildDisplay(item.Id)
	end
	if item.Kind == "Truck" then
		local hub = workspace:FindFirstChild("Hub")
		for _, child in if hub then hub:GetChildren() else {} do
			if child:IsA("Model") and child:GetAttribute("VehicleId") == item.Id then
				local truck = child:Clone()
				truck:PivotTo(CFrame.identity)
				-- Unseen parts would shrink the picture.
				for _, part in truck:GetDescendants() do
					if part:IsA("BasePart") and part.Transparency == 1 then
						part:Destroy()
					end
				end
				return truck
			end
		end
		return nil
	end
	-- The hub's own demo figure, held in place by its joints.
	local figure = workspace:FindFirstChild("RollShowcase", true)
	return if figure and figure:IsA("Model") then figure:Clone() else nil
end

function Module.getColor(item: Item): Color3
	local rarity = item.Rarity
	return if rarity then BoxRules.getTier(rarity :: string).Color else FREE_COLOR
end

--[[
	Returns the chance of an item in a box as text, or nil for one no box holds.
]]
function Module.getChanceText(item: Item, isLucky: boolean?): string?
	for _, prize in BoxPrizes do
		if prize.Id == item.Id then
			return string.format("%.2g%%", BoxRules.getChance(BoxPrizes, prize, isLucky))
		end
	end
	return nil
end

function Module.addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

--[[
	Scales a panel to its screen, now and whenever the window changes size.
]]
function Module.fitToScreen(gui: ScreenGui, panel: Frame, panelSize: Vector2, mostScale: number)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function refresh()
		local space = gui.AbsoluteSize
		local fit = math.min(space.X / (panelSize.X + 24), space.Y / (panelSize.Y + 24))
		scale.Scale = math.clamp(fit, 0.4, mostScale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	refresh()
end

function Module.addText(
	parent: Instance,
	text: string,
	size: number,
	position: UDim2,
	area: UDim2,
	color: Color3?
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextSize = size
	label.TextColor3 = color or CREAM
	label.TextWrapped = true
	label.Position = position
	label.Size = area
	label.Parent = parent
	return label
end

--[[
	Draws an item in 3D. Returns the view for the caller to place.
]]
function Module.addPicture(item: Item, parent: Instance): ViewportFrame
	local model = Module.buildModel(item)
	if not model then
		local empty = Instance.new("ViewportFrame")
		empty.Name = "Picture"
		empty.BackgroundTransparency = 1
		empty.Parent = parent
		return empty
	end
	-- Displays of gadgets lie along Z, and look best from the side.
	local direction = if item.Kind == "Gadget" then ToyBuilder.BestView else VIEW_DIRECTION
	return ModelPicture.add(model, direction, 1.08, parent)
end

return Module

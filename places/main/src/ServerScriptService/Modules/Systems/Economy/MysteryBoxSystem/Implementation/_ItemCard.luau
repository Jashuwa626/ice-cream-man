--!strict

const BoxPrizes = require("./BoxPrizes")
const BoxRules = require("../SystemPackage/BoxRules")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const ModelPicture = require("@game/ServerScriptService/Modules/Utilities/ModelPicture")
const PetModelBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/PetModelBuilder"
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
const CARD_COLOR = Color3.fromRGB(70, 52, 72)
const CREAM = Color3.fromRGB(255, 250, 240)
const VIEW_DIRECTION = Vector3.new(-0.45, 0.32, -1).Unit

local Module = {}

local function buildModel(item: Item): Model?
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
		return SuitBuilder.buildDisplay()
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
	local model = buildModel(item)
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

--[[
	Builds a card with a picture, a name, and a stripe in the rarity's color.
]]
function Module.build(item: Item, line: string, parent: Instance): TextButton
	local color = Module.getColor(item)
	local card = Instance.new("TextButton")
	card.Name = item.Id
	card.Text = ""
	card.AutoButtonColor = true
	card.BorderSizePixel = 0
	card.BackgroundColor3 = CARD_COLOR:Lerp(color, 0.28)
	card.ClipsDescendants = true
	Module.addCorner(card, 12)
	local stripe = Instance.new("Frame")
	stripe.Name = "Stripe"
	stripe.BorderSizePixel = 0
	stripe.BackgroundColor3 = color
	stripe.Size = UDim2.new(1, 0, 0, 6)
	stripe.Position = UDim2.new(0, 0, 1, -6)
	stripe.Parent = card
	local picture = Module.addPicture(item, card)
	picture.Size = UDim2.new(1, -8, 1, -56)
	picture.Position = UDim2.fromOffset(4, 4)
	local name =
		Module.addText(card, item.Name, 16, UDim2.new(0, 4, 1, -52), UDim2.new(1, -8, 0, 20))
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.TextWrapped = false
	local detail =
		Module.addText(card, line, 14, UDim2.new(0, 4, 1, -30), UDim2.new(1, -8, 0, 20), color)
	detail.Name = "Detail"
	card.Parent = parent
	return card
end

return Module

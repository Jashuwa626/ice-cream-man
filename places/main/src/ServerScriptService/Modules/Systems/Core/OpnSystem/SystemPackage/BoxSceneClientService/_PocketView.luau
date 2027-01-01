--!strict

--[[
	A player's own opening in a corner of their screen, for when they can't stand still.
	Joints don't move inside a view, so a copy of the avatar is put together by hand, part
	by part. Nothing here touches the real character or the camera.
]]

const Players = game:GetService("Players")

const BoxPoser = require("../BoxPoser")
const ShopParts = require("../ShopParts")

export type Pocket = {
	Gui: ScreenGui,
	Panel: Frame,
	View: ViewportFrame,
	Name: TextLabel,
	Line: TextLabel,
	Skip: TextButton,
	Rig: BoxPoser.Rig?,
	Height: number,
	Limbs: { [string]: BasePart },
	-- What hangs on a limb, such as hair.
	Worn: { { Part: BasePart, Limb: string, Offset: CFrame } },
}

const PANEL_COLOR = Color3.fromRGB(34, 26, 52)
const GOLD = Color3.fromRGB(255, 205, 84)
const QUIET = Color3.fromRGB(150, 140, 175)
const SIZE = Vector2.new(250, 326)
const VIEW_HEIGHT = 216
-- Of the screen's height that the panel may cover.
const MOST_SHARE = 0.55
const MOST_SCALE = 1.15
const FIELD_OF_VIEW = 37
const KEPT_CLASSES =
	{ "Accessory", "Shirt", "Pants", "ShirtGraphic", "BodyColors", "Humanoid", "CharacterMesh" }

local Module = {}

local function findLimb(part: BasePart, character: Model, rig: BoxPoser.Rig): string?
	for _, instance in part:GetDescendants() do
		if instance:IsA("Weld") or instance:IsA("WeldConstraint") then
			for _, other in { instance.Part0, instance.Part1 } do
				if other and other.Parent == character and rig.Sizes[other.Name] then
					return other.Name
				end
			end
		end
	end
	return nil
end

local function copyAvatar(pocket: Pocket, character: Model)
	local rig = BoxPoser.findRig(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not rig or not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	local limbNames: { [string]: boolean? } = {}
	for name in rig.Sizes do
		limbNames[name] = true
	end
	pocket.Height = humanoid.HipHeight + root.Size.Y / 2
	character.Archivable = true
	local copy = character:Clone()
	for _, child in copy:GetChildren() do
		local isLimb = child:IsA("BasePart") and limbNames[child.Name] == true
		if not isLimb and not table.find(KEPT_CLASSES, child.ClassName) then
			child:Destroy()
		end
	end
	for name in rig.Sizes do
		local limb = copy:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			pocket.Limbs[name] = limb
		end
	end
	for _, part in copy:GetDescendants() do
		if part:IsA("LuaSourceContainer") or part:IsA("Sound") then
			part:Destroy()
		elseif part:IsA("BasePart") then
			part.Anchored = true
			part.LocalTransparencyModifier = 0
			local limb = if part.Parent ~= copy then findLimb(part, copy, rig) else nil
			if limb and pocket.Limbs[limb] then
				table.insert(pocket.Worn, {
					Part = part,
					Limb = limb,
					Offset = pocket.Limbs[limb].CFrame:Inverse() * part.CFrame,
				})
			end
		end
	end
	local display = copy:FindFirstChildOfClass("Humanoid")
	if display then
		display.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	pocket.Rig = rig
	copy.Parent = pocket.View
end

--[[
	Opens the panel with a copy of a character. The anchor and the position say in which
	corner.
]]
function Module.open(character: Model?, anchor: Vector2, position: UDim2): Pocket
	local gui = Instance.new("ScreenGui")
	gui.Name = "OpnBoxPocket"
	gui.DisplayOrder = 15
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = anchor
	panel.Position = position
	panel.Size = UDim2.fromOffset(SIZE.X, SIZE.Y)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 20)
	corner.Parent = panel
	local edge = Instance.new("UIStroke")
	edge.Name = "Edge"
	edge.Color = GOLD
	edge.Thickness = 3
	edge.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	panel.Parent = gui

	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Position = UDim2.fromOffset(6, 6)
	view.Size = UDim2.new(1, -12, 0, VIEW_HEIGHT)
	view.Ambient = Color3.fromRGB(190, 184, 200)
	view.LightColor = Color3.fromRGB(255, 246, 236)
	view.LightDirection = Vector3.new(-0.6, -1, 0.5)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = panel

	local function addLine(isTitle: boolean, textSize: number, top: number, height: number)
		local place, size = UDim2.fromOffset(8, top), UDim2.new(1, -16, 0, height)
		local label = if isTitle
			then ShopParts.addTitle(panel, "", textSize, place, size)
			else ShopParts.addText(panel, "", textSize, place, size)
		label.TextXAlignment = Enum.TextXAlignment.Center
		return label
	end
	local pocket: Pocket = {
		Gui = gui,
		Panel = panel,
		View = view,
		Name = addLine(true, 24, VIEW_HEIGHT + 4, 28),
		Line = addLine(false, 17, VIEW_HEIGHT + 32, 20),
		Skip = ShopParts.addButton(
			panel,
			"SKIP",
			QUIET,
			UDim2.new(0.5, -65, 1, -54),
			UDim2.fromOffset(130, 46)
		),
		Rig = nil,
		Height = 3,
		Limbs = {},
		Worn = {},
	}
	pocket.Name.Text = "MYSTERY BOX"
	pocket.Name.TextColor3 = GOLD
	pocket.Skip.TextSize = 22
	if character then
		copyAvatar(pocket, character)
	end
	-- From the front and to the side, far enough back for arms in the air.
	local size = pocket.Height / 3
	camera.CFrame =
		CFrame.lookAt(Vector3.new(9.5, 2.6, -9) * size, Vector3.new(0, 0.95, -0.9) * size)

	local function fit()
		scale.Scale = math.min(gui.AbsoluteSize.Y * MOST_SHARE / SIZE.Y, MOST_SCALE)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fit()
	return pocket
end

--[[
	Puts the copy together in a pose, around the middle of the view.
]]
function Module.pose(pocket: Pocket, solved: BoxPoser.Solved)
	for name, limb in pocket.Limbs do
		limb.CFrame = solved.Parts[name]
	end
	for _, worn in pocket.Worn do
		worn.Part.CFrame = solved.Parts[worn.Limb] * worn.Offset
	end
end

return Module

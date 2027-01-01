--!strict

--[[
	Plays what BoxSceneServerService shows: in the world for everybody near, or in a corner
	for the one player whose box it is. Every OPN game opens its boxes with this.
]]

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const BoxPoser = require("./BoxPoser")
const BoxScene = require("./BoxScene")
const BoxStage = require("@self/_BoxStage")
const OpnEconomy = require("./OpnEconomy")
const OpnPetCatalog = require("./OpnPetCatalog")
const PetModelBuilder = require("./PetModelBuilder")
const PocketView = require("@self/_PocketView")
const PrizeCard = require("@self/_PrizeCard")
const ShopParts = require("./ShopParts")

export type Prize = BoxStage.Prize
type Show = {
	Player: Player,
	PrizeId: string,
	Coins: number,
	Prize: Prize,
	StartedAt: number,
	Stage: BoxStage.Stage,
	Rig: BoxPoser.Rig?,
	IsRevealed: boolean,
	-- Only in the world.
	Character: Model?,
	Stance: CFrame?,
	Hidden: { BasePart },
	WasOffstage: unknown,
	View: CFrame?,
	Eye: number?, -- 1 to look from the right, -1 from the left
	Card: PrizeCard.Card?,
	-- Only in the corner.
	Pocket: PocketView.Pocket?,
}

const CAMERA_STEP = "OpnBoxCamera"
const OFFSTAGE_ATTRIBUTE = "IsOffstage"
const SHOWN_PET_ATTRIBUTE = "ShownPetId"
const BLEND_SECONDS = 0.25
const VIEW_SHARE = 4 -- how fast the camera glides, as a response rate
-- Scenes farther away than this don't play.
const FARTHEST = 220
-- How long the name of the prize stays after the scene.
const READ_SECONDS = 2.5
-- A request that never comes back must not keep the old pet forever.
const LONGEST_HOLD = 15
const CAMERA_ROOM = 0.6

local Module = {}

const player = Players.LocalPlayer
local shows: { [Player]: Show? } = {}
local cameraShow: Show? = nil
local cardGui: ScreenGui? = nil
local holdNumber = 0
-- The upper right, as a phone has its jump and action buttons below.
local pocketAnchor = Vector2.new(1, 0)
local pocketPosition = UDim2.new(1, -14, 0, 8)
local onRevealed: ((prizeId: string, coins: number) -> ())? = nil
local onStarted: (() -> ())? = nil
local isStill: () -> boolean = function()
	return GuiService.ReducedMotionEnabled
end

local function describePet(prizeId: string): Prize?
	local pet = OpnPetCatalog.find(prizeId)
	if not pet then
		return nil
	end
	local tier = OpnEconomy.getTier(pet.Rarity)
	return {
		Name = pet.Name,
		Line = pet.Rarity :: string,
		Color = tier.Color,
		Grade = table.find(OpnEconomy.Tiers, tier) or 1,
		Build = function()
			local built = PetModelBuilder.build(prizeId)
			return if built then built.Model else nil
		end,
	}
end

local describe: (prizeId: string) -> Prize? = describePet

--[[
	Sets what the boxes of a game hold, when that isn't only the network's pets.
]]
function Module:SetPrizes(newDescribe: (prizeId: string) -> Prize?)
	describe = newDescribe
end

--[[
	Sets in which corner the small version plays, clear of a game's own buttons.
]]
function Module:SetPocketPlace(anchor: Vector2, position: UDim2)
	pocketAnchor = anchor
	pocketPosition = position
end

--[[
	Calls a handler once a player's own prize is out, in place of the card with its name.
]]
function Module:SetReveal(handler: (prizeId: string, coins: number) -> ())
	onRevealed = handler
end

--[[
	Calls a handler when the player's own scene starts, to close what is in front of it.
]]
function Module:SetStarted(handler: () -> ())
	onStarted = handler
end

--[[
	Sets who gets a camera that cuts instead of glides, for a game with its own setting.
]]
function Module:SetStill(newIsStill: () -> boolean)
	isStill = newIsStill
end

--[[
	Keeps showing the pet the player has now. Call it before asking for a box, because a
	new pet comes along as soon as it is saved, long before it is out of the box.
]]
function Module:Hold()
	holdNumber += 1
	local current = holdNumber
	player:SetAttribute(SHOWN_PET_ATTRIBUTE, player:GetAttribute("PetId") or "")
	task.delay(LONGEST_HOLD, function()
		if holdNumber == current then
			Module:Release()
		end
	end)
end

function Module:Release()
	holdNumber += 1
	player:SetAttribute(SHOWN_PET_ATTRIBUTE, nil)
end

local function getCoinsLine(show: Show): string
	return if show.Coins > 0
		then `You have it, so +{ShopParts.formatNumber(show.Coins)} coins`
		else `{show.Prize.Line} and all yours`
end

local function reveal(show: Show)
	if show.IsRevealed or show.Player ~= player then
		return
	end
	show.IsRevealed = true
	Module:Release()
	local pocket = show.Pocket
	if onRevealed then
		onRevealed(show.PrizeId, show.Coins)
	elseif show.Card then
		show.Card.Show(show.Prize.Name, getCoinsLine(show), show.Prize.Color)
	end
	if pocket then
		pocket.Name.Text = show.Prize.Name
		pocket.Name.TextColor3 = show.Prize.Color
		pocket.Line.Text = getCoinsLine(show)
		const edge = pocket.Panel:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Color = show.Prize.Color
		end
	end
end

local function getCameraParams(show: Show): RaycastParams
	local params = RaycastParams.new()
	if show.Character then
		params.FilterDescendantsInstances = { show.Character }
	end
	return params
end

--[[
	Picks the side with more room between the scene and the camera.
]]
local function pickEye(show: Show, stance: CFrame): number
	local params = getCameraParams(show)
	local size = show.Stage.Height / 3
	local best, bestRoom = 1, -1
	for _, side in { 1, -1 } do
		local from = stance * Vector3.new(0, 0, -size)
		local offset = stance * (Vector3.new(side * 8, 2.5, -4) * size) - from
		local wall = workspace:Raycast(from, offset, params)
		local room = if wall then wall.Distance else offset.Magnitude
		if room > bestRoom + 0.5 then
			best, bestRoom = side, room
		end
	end
	return best
end

local function moveCamera(deltaTime: number)
	local show = cameraShow
	local camera = workspace.CurrentCamera
	local stance = if show then show.Stance else nil
	if not show or not camera or not stance then
		return
	end
	local seconds = os.clock() - show.StartedAt
	local size = show.Stage.Height / 3
	local side = show.Eye or pickEye(show, stance)
	show.Eye = side
	local eye, target = Vector3.new(side * 7, 2.4, -5), Vector3.new(0, -0.8, -1.2)
	if seconds > BoxScene.PullSeconds - 0.2 then
		-- Farther back, for arms in the air and the prize on top of them.
		eye, target = Vector3.new(side * 7.6, 1.8, -6.6), Vector3.new(0, 0.9, -0.5)
	elseif seconds > BoxScene.DigSeconds then
		eye, target = Vector3.new(side * 6, 3.2, -4), Vector3.new(0, -0.9, -1.3)
	end
	local from = stance * (target * size)
	local to = stance * (eye * size)
	local params = getCameraParams(show)
	local wall = workspace:Raycast(from, to - from, params)
	if wall then
		to = from + (to - from).Unit * math.max(wall.Distance - CAMERA_ROOM, 1)
	end
	local goal = CFrame.lookAt(to, from)
	local view = show.View or camera.CFrame
	view = if isStill() then goal else view:Lerp(goal, 1 - math.exp(-VIEW_SHARE * deltaTime))
	show.View = view
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = view
end

local function closeGui(show: Show, delaySeconds: number)
	local gui = if show.Card then show.Card.Gui elseif show.Pocket then show.Pocket.Gui else nil
	if gui then
		task.delay(delaySeconds, function()
			gui:Destroy()
		end)
	end
end

local function finish(show: Show)
	if shows[show.Player] ~= show then
		return
	end
	shows[show.Player] = nil
	-- Whoever skips still wants to know what they got.
	reveal(show)
	if show.Rig and show.Character then
		for _, joint in show.Rig.Joints do
			joint.Motor.Transform = CFrame.identity
		end
	end
	for _, part in show.Hidden do
		part.LocalTransparencyModifier = 0
	end
	if show.Character then
		show.Character:SetAttribute(OFFSTAGE_ATTRIBUTE, show.WasOffstage)
	end
	local card = show.Card
	if card then
		card.Skip.Visible = false
	end
	if show.Pocket then
		show.Pocket.Skip.Visible = false
	end
	if show.Pocket and os.clock() - show.StartedAt < BoxScene.Seconds - 0.5 then
		-- Skipped, so nothing is left to look at but the prize.
		show.Pocket.View.Visible = false
	end
	if not show.Pocket then
		BoxStage.destroy(show.Stage)
	end
	closeGui(show, if show.Card and onRevealed then 0 else READ_SECONDS)
	if cameraShow == show then
		cameraShow = nil
		RunService:UnbindFromRenderStep(CAMERA_STEP)
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end

-- Lies on top of whatever animation the character is playing.
local function poseCharacter(rig: BoxPoser.Rig, solved: BoxPoser.Solved, seconds: number)
	local weight = math.clamp(math.min(seconds, BoxScene.Seconds - seconds) / BLEND_SECONDS, 0, 1)
	for name, transform in solved.Transforms do
		local motor = rig.Joints[name].Motor
		motor.Transform = motor.Transform:Lerp(transform, weight)
	end
end

local function update()
	local now = os.clock()
	for _, show in shows do
		if not show then
			continue
		end
		local seconds = now - show.StartedAt
		local isGone = show.Character ~= nil and not show.Character:IsDescendantOf(workspace)
		if seconds >= BoxScene.Seconds or isGone then
			finish(show)
			continue
		end
		local rig = show.Rig
		local solved = if rig
			then BoxPoser.solve(rig, BoxScene.getPose(seconds), show.Stage.Height)
			else nil
		if rig and solved then
			if show.Pocket then
				PocketView.pose(show.Pocket, solved)
			else
				poseCharacter(rig, solved, seconds)
			end
		end
		BoxStage.update(show.Stage, seconds, show.Stance or CFrame.identity, rig, solved)
		for _, part in show.Hidden do
			part.LocalTransparencyModifier = 1
		end
		if seconds >= BoxScene.RevealSeconds then
			reveal(show)
		end
	end
end

local function skip()
	local show = shows[player]
	if show then
		finish(show);
		(ReplicatedStorage :: any).OpnBox.Scene:FireServer()
	end
end

local function getHeld(character: Model): { BasePart }
	local parts: { BasePart } = {}
	for _, held in character:GetChildren() do
		-- Some games hold models instead of tools.
		if held:IsA("Model") or held:IsA("Folder") then
			for _, part in held:GetDescendants() do
				if part:IsA("BasePart") then
					table.insert(parts, part)
				end
			end
		end
	end
	return parts
end

local function isNear(stance: CFrame): boolean
	return (workspace.CurrentCamera.CFrame.Position - stance.Position).Magnitude < FARTHEST
end

local function play(owner: Player, prizeId: string, coins: number, stance: CFrame?, height: number?)
	local prize = describe(prizeId)
	local old = shows[owner]
	if old then
		finish(old)
	end
	local isOwn = owner == player
	local character = owner.Character
	if not prize or stance and not isOwn and not isNear(stance) then
		return
	end
	if isOwn and onStarted then
		onStarted()
	end
	local pocket = if stance then nil else PocketView.open(character, pocketAnchor, pocketPosition)
	local stageHeight = if pocket then pocket.Height else height or 3
	local show: Show = {
		Player = owner,
		PrizeId = prizeId,
		Coins = coins,
		Prize = prize,
		StartedAt = os.clock(),
		Stage = BoxStage.create(
			if pocket then pocket.View else workspace,
			stageHeight,
			prize,
			pocket == nil
		),
		Rig = if pocket then pocket.Rig elseif character then BoxPoser.findRig(character) else nil,
		IsRevealed = false,
		Character = if pocket then nil else character,
		Stance = stance,
		Hidden = if character and not pocket then getHeld(character) else {},
		Pocket = pocket,
	}
	if pocket then
		pocket.Skip.Activated:Connect(skip)
	elseif character then
		show.WasOffstage = character:GetAttribute(OFFSTAGE_ATTRIBUTE)
		character:SetAttribute(OFFSTAGE_ATTRIBUTE, true)
	end
	if isOwn and not pocket then
		local card = PrizeCard.open()
		card.Skip.Activated:Connect(skip)
		show.Card = card
		cardGui = card.Gui
		cameraShow = show
		RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Camera.Value + 3, moveCamera)
	end
	shows[owner] = show
end

--[[
	Whether the player's own box is being opened right now.
]]
function Module:IsPlaying(): boolean
	return shows[player] ~= nil
end

--[[
	Whether the skip button or the prize is at the bottom of the player's screen. It stays
	a moment longer than the scene.
]]
function Module:HasCard(): boolean
	return cardGui ~= nil and cardGui.Parent ~= nil
end

--[[
	Ends the player's own scene and shows what they got.
]]
function Module:Skip()
	skip()
end

function Module:Start()
	-- Animations write their poses before this event, so the scene goes on top.
	RunService.PreSimulation:Connect(update)
	Players.PlayerRemoving:Connect(function(leaver: Player)
		local show = shows[leaver]
		if show then
			finish(show)
		end
	end)
	task.spawn(function()
		local event = ReplicatedStorage:WaitForChild("OpnBox"):WaitForChild("Scene") :: RemoteEvent
		event.OnClientEvent:Connect(
			function(
				kind: string,
				owner: Player,
				prizeId: string,
				coins: number,
				stance: CFrame?,
				height: number?
			)
				if kind == "Play" then
					play(owner, prizeId, coins, stance, height)
				else
					local show = shows[owner]
					if show then
						finish(show)
					end
				end
			end
		)
	end)
end

return Module

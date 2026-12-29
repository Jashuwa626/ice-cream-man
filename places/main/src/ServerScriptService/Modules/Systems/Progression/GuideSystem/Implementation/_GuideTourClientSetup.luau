--!strict

const CollectionService = game:GetService("CollectionService")
const GroupService = game:GetService("GroupService")
const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const FreeBoxRules = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/FreeBoxRules"
)
const GroupGiftRules = require(
	"@game/ServerScriptService/Modules/Systems/Social/GroupGiftSystem/SystemPackage/GroupGiftRules"
)
const GuideDialog = require("../SystemPackage/GuideDialog")
const GuideRules = require("../SystemPackage/GuideRules")
const GuideSpotlight = require("../SystemPackage/GuideSpotlight")
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)
const WheelPanel = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WheelSystem/Implementation/WheelPanel"
)
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

type Step = {
	Text: string,
	Path: { string }?, -- the control to tap, down from PlayerGui
	NextText: string?,
	Place: GuideDialog.Place?,
	-- Nil for a step that only ends with its button.
	IsDone: (() -> boolean)?,
	Begin: (() -> ())?,
	-- Runs after the button, before the next step.
	ActAsync: (() -> ())?,
	-- Turns the step down for free, where the usual button skips the whole tour.
	DeclineText: string?,
	-- There is nothing left to skip.
	IsAfterTour: boolean?,
	IsNeeded: (() -> boolean)?,
}

const ROBUX_ICON = utf8.char(0xE002)
const NOT_OPEN_TEXT = "Skipping opens when the game does. I'll be quick, promise!"
const NOTICE_SECONDS = 3
-- Where the steps about a panel begin again when it was closed.
const REWARDS_STEP = 2
const SHOP_STEP = 5
-- A moment to look around town first.
const ARRIVE_SECONDS = 1.2
const BOX_ARRIVE_SECONDS = 1

local Module = {}

local player = Players.LocalPlayer
local index = 0
local isReplay = false
local hasTapped = false
local inTownSince: number? = nil
local noticeUntil = 0
local isActing = false
local spinsBefore = 0
local begunAt = 0
local dialog: any = nil
local endSpotlight: (() -> ())? = nil

local function find(path: { string }): GuiObject?
	local found: Instance? = player:FindFirstChildOfClass("PlayerGui")
	for _, name in path do
		found = found and found:FindFirstChild(name)
	end
	return if found and found:IsA("GuiObject") then found else nil
end

local function isTabOpen(tab: string): () -> boolean
	return function()
		local button = find({ "Shop", "Panel", tab })
		return button ~= nil and button:GetAttribute("IsOpen") == true
	end
end

local function isFreeBoxTaken(): boolean
	local openedAt = player:GetAttribute("Mark_" .. FreeBoxRules.Mark)
	return typeof(openedAt) == "number"
		and FreeBoxRules.getWait(openedAt, workspace:GetServerTimeNow()) > 0
end

local function isPanelOpen(name: string): () -> boolean
	return function()
		return ModalPanel.isOpen(name)
	end
end

local function joinGroupAsync()
	-- Throws when Roblox can't answer or show the window right now.
	local hasAnswer, status = pcall(function()
		if player:IsInGroupAsync(GroupGiftRules.GroupId) then
			return Enum.GroupMembershipStatus.AlreadyMember
		end
		return GroupService:PromptJoinAsync(GroupGiftRules.GroupId)
	end)
	if
		hasAnswer
		and (
			status == Enum.GroupMembershipStatus.Joined
			or status == Enum.GroupMembershipStatus.AlreadyMember
		)
	then
		ReplicatedStorage.Remotes.GroupGift:FireServer()
	end
end

const STEPS: { Step } = {
	{
		Text = "Nice run! I'm Swirly. Want to see what your coins can do?",
		NextText = "Show me!",
	},
	{
		Text = "Every game gives you a free spin. Tap Rewards!",
		Path = { "HubMenu", "Menu", "Rewards" },
		Begin = ModalPanel.close,
		IsDone = isPanelOpen("Wheel"),
	},
	{
		Text = "Give it a spin!",
		Path = { "Wheel", "Panel", "Spin" },
		Place = "Top",
		Begin = function()
			spinsBefore = WheelPanel.countSpins()
		end,
		IsDone = function()
			return spinsBefore == 0
				or WheelPanel.countSpins() < spinsBefore and not WheelPanel.isSpinning()
		end,
	},
	{
		Text = "Free coins! Now let's go spend some.",
		NextText = "Next",
		Place = "Bottom",
	},
	{
		Text = "Tap Shop!",
		Path = { "HubMenu", "Menu", "Shop" },
		Begin = ModalPanel.close,
		IsDone = isPanelOpen("Shop"),
	},
	{
		Text = "Pets run along with you, and some have powers. Tap Pets!",
		Path = { "Shop", "Panel", "Pets" },
		Place = "Bottom",
		IsDone = isTabOpen("Pets"),
	},
	{
		Text = "Trucks are for when it's your turn to drive. Tap Trucks!",
		Path = { "Shop", "Panel", "Trucks" },
		Place = "Bottom",
		IsDone = isTabOpen("Trucks"),
	},
	{
		Text = "You get a free mystery box too. Tap Boxes!",
		Path = { "Shop", "Panel", "Boxes" },
		Place = "Bottom",
		IsDone = isTabOpen("Boxes"),
	},
	{
		Text = "Take your free box!",
		Path = { "Shop", "Panel", "Page", "FreeBox" },
		Place = "Top",
		IsDone = isFreeBoxTaken,
	},
	{
		Text = "Open it! What's inside is yours to keep.",
		Path = { "Shop", "Panel", "Page", "OpenBox" },
		Place = "Top",
		IsDone = function()
			-- The count of boxes can arrive a moment after the free one was taken.
			return os.clock() - begunAt > BOX_ARRIVE_SECONDS
				and (player:GetAttribute("Boxes") or 0) == 0
		end,
	},
	{
		Text = "Now pick what comes with you. Tap Loadout!",
		Path = { "HubMenu", "Menu", "Loadout" },
		Begin = ModalPanel.close,
		IsDone = isPanelOpen("Loadout"),
	},
	{
		Text = "You take one of each into every game. Tap a slot to swap it!",
		NextText = "Got it!",
		Place = "Bottom",
	},
	{
		Text = "Having fun? A thumbs up on the game's page helps us a lot!",
		NextText = "Okay!",
		IsAfterTour = true,
		Begin = ModalPanel.close,
	},
	{
		Text = `Join our group for {GroupGiftRules.Coins} coins, a pet, and a mystery box!`,
		NextText = "Join",
		DeclineText = "Not now",
		ActAsync = joinGroupAsync,
		IsNeeded = function()
			return player:GetAttribute("Mark_" .. GroupGiftRules.Mark) == nil
		end,
	},
	{
		Text = `That's all! Here's {GuideRules.Reward} coins. Tap Play!`,
		Path = { "HubMenu", "Menu", "Play" },
		Begin = ModalPanel.close,
		IsDone = function()
			return player:GetAttribute("Activity") ~= "Hub"
		end,
	},
}

local function clearSpotlight()
	if endSpotlight then
		endSpotlight()
		endSpotlight = nil
	end
end

local function stop()
	index = 0
	clearSpotlight()
	if dialog then
		dialog.Destroy()
		dialog = nil
	end
end

local function begin(newIndex: number)
	local isNeeded = STEPS[newIndex] and STEPS[newIndex].IsNeeded
	if isNeeded and not isNeeded() then
		begin(newIndex + 1)
		return
	end
	index = newIndex
	hasTapped = false
	noticeUntil = 0
	begunAt = os.clock()
	clearSpotlight()
	local step = STEPS[newIndex]
	if not step then
		stop()
		return
	end
	if step.Begin then
		step.Begin()
	end
	-- The reward is safe even if they leave before tapping Play.
	if newIndex == #STEPS and not isReplay then
		ReplicatedStorage.Remotes.Guide:FireServer()
	end
	local path = step.Path
	if path then
		endSpotlight = GuideSpotlight.create(function()
			local isHidden = ModalPanel.isOpen() ~= (path[1] ~= "HubMenu")
			return if isHidden then nil else find(path)
		end)
	end
end

local function skip()
	local step = STEPS[index]
	if step and step.DeclineText then
		begin(index + 1)
	elseif isReplay then
		stop()
	elseif GuideRules.SkipProductId then
		MarketplaceService:PromptProductPurchase(player, GuideRules.SkipProductId)
	else
		noticeUntil = os.clock() + NOTICE_SECONDS
	end
end

local function start(newIsReplay: boolean)
	stop()
	isReplay = newIsReplay
	local skipText = if isReplay
		then "Close"
		else `Skip {ROBUX_ICON}{formatNumber(GuideRules.SkipPrice)}`
	dialog = GuideDialog.create(skipText, function()
		hasTapped = true
	end, skip)
	begin(1)
end

local function isPrizeShown(): boolean
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	return playerGui ~= nil and playerGui:FindFirstChild("MysteryBox") ~= nil
end

local function isInTown(): boolean
	return player:GetAttribute("Activity") == "Hub"
		and player:GetAttribute("IsWalletLoaded") == true
		and not player:GetAttribute("IsOpeningBox")
		and not isPrizeShown()
		and not SpectateClientService:IsWatching()
end

local function goOn()
	local step = STEPS[index]
	if hasTapped and step.ActAsync then
		local act = step.ActAsync
		hasTapped = false
		isActing = true
		dialog.Hide()
		task.spawn(function()
			act()
			isActing = false
			if STEPS[index] == step then
				begin(index + 1)
			end
		end)
	elseif hasTapped and step.NextText or step.IsDone and step.IsDone() then
		begin(index + 1)
	elseif step.Path and step.Path[1] ~= "HubMenu" and not ModalPanel.isOpen() then
		-- The panel this step is about was closed, so go back to opening it.
		begin(if step.Path[1] == "Shop" then SHOP_STEP else REWARDS_STEP)
	end
end

local function update()
	if index == 0 and player:GetAttribute("Guide") ~= "Tour" then
		return
	end
	-- Bought while the window was open.
	local isOver = not isReplay and player:GetAttribute("Guide") == "Done"
	if index > 0 and index < #STEPS and isOver then
		stop()
		return
	end
	if not isInTown() then
		inTownSince = nil
		if index == #STEPS then
			stop()
		elseif index > 0 then
			-- The rest can wait until they are back in town.
			clearSpotlight()
			dialog.Hide()
		end
		return
	end
	if not inTownSince then
		inTownSince = os.clock()
		if index > 0 then
			begin(index)
		end
	end
	if index == 0 then
		if os.clock() - (inTownSince :: number) > ARRIVE_SECONDS and not ModalPanel.isOpen() then
			start(false)
		end
		return
	end
	if WheelPanel.isSpinning() then
		-- Nothing may stand in front of the wheel now.
		clearSpotlight()
		dialog.Hide()
		return
	end
	if isActing then
		return
	end
	goOn()
	local step = STEPS[index]
	if step and not isActing then
		local isNotice = os.clock() < noticeUntil
		dialog.Say({
			Text = if isNotice then NOT_OPEN_TEXT else step.Text,
			HasSkip = index < #STEPS and not step.IsAfterTour,
			SkipText = step.DeclineText,
			NextText = step.NextText,
			Place = step.Place,
		})
	end
end

local function onPromptAdded(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(by: Player)
			if by == player and index == 0 then
				ModalPanel.close()
				start(player:GetAttribute("Guide") ~= "Tour")
			end
		end)
	end
end

function Module:Start()
	CollectionService:GetInstanceAddedSignal("GuidePrompt"):Connect(onPromptAdded)
	for _, prompt in CollectionService:GetTagged("GuidePrompt") do
		onPromptAdded(prompt)
	end
	RunService.Heartbeat:Connect(update)
end

return Module

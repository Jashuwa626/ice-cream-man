--!strict

--[[
	A shop screen with tabs: the balance and the messages that the screen covers up
	otherwise, and one page at a time.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const ShopParts =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/ShopParts")
const getBalance = require("../../WalletSystem/SystemPackage/getBalance")

const PAGE_TOP = 52
const MESSAGE_SECONDS = 2.5
const HINT_SECONDS = 7
const HINT = "OPN Coins work in every OPN game!"

local Module = {}

local player = Players.LocalPlayer
-- Said once, the first time a screen with a balance opens.
local hasHinted = false

local function addMessages(screen: ShopParts.Screen): RBXScriptConnection
	local message = ShopParts.addText(
		screen.Body.Parent :: Instance,
		"",
		17,
		UDim2.fromOffset(190, 10),
		UDim2.fromOffset(270, 46)
	)
	message.Name = "Message"
	message.TextXAlignment = Enum.TextXAlignment.Center
	message.TextWrapped = true
	local shownAt = 0
	local function showFor(seconds: number)
		shownAt = os.clock()
		local thisShow = shownAt
		task.delay(seconds, function()
			if shownAt == thisShow then
				message.Text = ""
			end
		end)
	end
	if not hasHinted then
		hasHinted = true
		message.Text = HINT
		showFor(HINT_SECONDS)
	end
	return ReplicatedStorage.Remotes.Coins.OnClientEvent:Connect(
		function(amount: number, reason: string)
			message.Text = if amount > 0
				then `+{ShopParts.formatNumber(amount)}  {reason}`
				else reason
			showFor(MESSAGE_SECONDS)
		end
	)
end

--[[
	Opens a screen on one of its tabs. Fill puts a tab's page together and returns what
	refreshes it. The body's Tab attribute says which one is open.
]]
function Module.open(
	name: string,
	title: string,
	tabs: { string },
	firstTab: string,
	fill: (page: Frame, tab: string) -> () -> ()
)
	local screen = ModalPanel.openShop(name, title)
	local page: Frame? = nil
	local refreshPage = function() end
	local pick = ShopParts.addTabs(
		screen.Body,
		tabs,
		UDim2.fromOffset(17, 0),
		UDim2.fromOffset(726, 44),
		function(tab)
			if page then
				page:Destroy()
			end
			local newPage = Instance.new("Frame")
			newPage.Name = "Page"
			newPage.BackgroundTransparency = 1
			newPage.Position = UDim2.fromOffset(0, PAGE_TOP)
			newPage.Size = UDim2.new(1, 0, 1, -PAGE_TOP)
			newPage.Parent = screen.Body
			page = newPage
			refreshPage = fill(newPage, tab)
			refreshPage()
			screen.Body:SetAttribute("Tab", tab)
		end
	)
	pick(firstTab)

	local isStale = true
	local connection = player.AttributeChanged:Connect(function()
		isStale = true
	end)
	local messages = addMessages(screen)
	screen.Gui.Destroying:Connect(function()
		connection:Disconnect()
		messages:Disconnect()
	end)
	-- Many attributes change together, and the wait for a free box counts down.
	task.spawn(function()
		local refreshedAt = 0
		while screen.Gui.Parent do
			if isStale or os.clock() - refreshedAt >= 1 then
				isStale = false
				refreshedAt = os.clock()
				screen.SetCoins(getBalance(player))
				refreshPage()
			end
			task.wait()
		end
	end)
end

return Module

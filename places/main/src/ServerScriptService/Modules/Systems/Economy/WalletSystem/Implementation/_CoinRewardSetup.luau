--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const CoinScatter = require("./CoinScatter")
const FinishRewards = require("../SystemPackage/FinishRewards")
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const ItemLevelRules = require(
	"@game/ServerScriptService/Modules/Systems/Progression/ItemLevelSystem/SystemPackage/ItemLevelRules"
)
const ItemLevelServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/ItemLevelSystem/SystemPackage/ItemLevelServerService"
)
const LeaderboardServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/LeaderboardSystem/SystemPackage/LeaderboardServerService"
)
const LoadoutServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutServerService"
)
const MysteryBoxServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/MysteryBoxServerService"
)
const QuestServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/QuestSystem/SystemPackage/QuestServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)
const WalletServerService = require("../SystemPackage/WalletServerService")
const WheelServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WheelSystem/SystemPackage/WheelServerService"
)

type Runner = RunnerServerService.Runner
type Progress = {
	Havens: { [number]: boolean? },
	Coins: { [number]: boolean? },
	HasHiddenOnce: boolean,
}

-- An ordinary game pays about 1,000 with its free spin, and a perfect one 2,300. So
-- the first truck takes about 15 games, and the dearest pet more than 100: something
-- to come back for, with the first one always in sight.
const COIN_VALUE = 25
const HAVEN_REWARD = 60
const WIN_REWARD = 1000
const LAUNCH_REWARD = 150
-- For the coins that burst out of a beaten boss.
const LOOT_REWARD = 100

const COLLECT_RANGE = 5.5
const CHECK_SECONDS = 0.1
const GOLD = Color3.fromRGB(255, 200, 50)
const RUNNER_WINS = { GoldenScoop = true, DriverDefeated = true, DriverLeft = true }

local Module = {}

local progress: { [Player]: Progress? } = {}
local spots: { Vector3 } = {}
local folder: Folder? = nil
local driver: Player? = nil
-- Everybody at the top so far, bots too, since they take places as well.
local finishers: { Runner } = {}

-- Whatever the player brought along finds a few more coins the higher its level is.
local function getItems(player: Player, isDriver: boolean): { string }
	if isDriver then
		return { VehicleServerService:GetChoice(player).Id }
	end
	local pet = LoadoutServerService:GetPet(player)
	local gadget = LoadoutServerService:GetGadget(player)
	local items: { string } = {}
	for _, item in { pet, gadget } do
		if item then
			table.insert(items, item.Id)
		end
	end
	return items
end

local function award(player: Player, amount: number, reason: string, coinIndex: number?)
	local share = 1
	for _, itemId in getItems(player, player == driver) do
		share += ItemLevelRules.getCoinShare(ItemLevelServerService:GetLevel(player, itemId))
	end
	WalletServerService:Award(player, math.round(amount * share), reason, coinIndex)
end

local function clearCoins()
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(spots)
end

local function placeCoins()
	clearCoins()
	local newFolder = Instance.new("Folder")
	newFolder.Name = "HillCoins"
	spots = CoinScatter.getSpots(Random.new(), HillCourse.getCurrent())
	for index, spot in spots do
		local coin = Shapes.block("Coin", Vector3.new(0.5, 3, 3), CFrame.new(spot), GOLD)
		coin.Shape = Enum.PartType.Cylinder
		coin.Reflectance = 0.12
		coin.CastShadow = false
		coin:SetAttribute("Index", index)
		coin.Parent = newFolder
	end
	newFolder.Parent = workspace
	folder = newFolder
end

local function collectCoins(player: Player, position: Vector3, current: Progress)
	for index, spot in spots do
		if not current.Coins[index] and (spot - position).Magnitude <= COLLECT_RANGE then
			current.Coins[index] = true
			award(player, COIN_VALUE, "", index)
			QuestServerService:Count(player, "Coin")
		end
	end
end

local function checkRunner(player: Player, runner: Runner, current: Progress)
	local position = runner.Root.Position
	collectCoins(player, position, current)
	local haven = HillLayout.findHaven(position)
	if haven and not current.Havens[haven] then
		current.Havens[haven] = true
		current.HasHiddenOnce = true
		award(player, HAVEN_REWARD, "Safe haven!")
		QuestServerService:Count(player, "Haven")
	end
end

local function checkFinish(runner: Runner)
	if not HillLayout.hasCrossed(runner.Root.Position) or table.find(finishers, runner) then
		return
	end
	table.insert(finishers, runner)
	local player = runner.Player
	if player then
		const place = #finishers
		award(player, FinishRewards.getCoins(place), FinishRewards.getText(place))
		QuestServerService:Count(player, "Top")
	end
end

local function payLoot()
	for _, runner in RunnerServerService:GetAlive() do
		if runner.Player and HillLayout.hasCrossed(runner.Root.Position) then
			award(runner.Player, LOOT_REWARD, "Boss loot!")
		end
	end
end

local function finishGame(player: Player)
	if not player.Parent then
		return
	end
	QuestServerService:Count(player, "Game")
	WheelServerService:Earn(player)
	for _, itemId in getItems(player, player == driver) do
		ItemLevelServerService:CountGame(player, itemId)
	end
end

local function countGame()
	for player in progress do
		finishGame(player)
	end
	if driver then
		finishGame(driver)
	end
end

local function payWinners(outcome: string)
	if RUNNER_WINS[outcome] then
		for player, current in progress do
			-- Standing at the bottom while others win pays nothing.
			local hasTried = (current :: Progress).HasHiddenOnce
			if player.Parent and hasTried then
				award(player, WIN_REWARD, "Your team won!")
				LeaderboardServerService:AddOne(player, "RunnerWins")
				QuestServerService:Count(player, "Win")
				MysteryBoxServerService:Award(player)
			end
		end
	elseif driver and driver.Parent then
		award(driver, WIN_REWARD, "You won!")
		LeaderboardServerService:AddOne(driver, "DriverWins")
		QuestServerService:Count(driver, "Win")
		MysteryBoxServerService:Award(driver)
	end
	table.clear(progress)
	driver = nil
end

function Module:Init()
	RunnerServerService:OnAdded(function(runner: Runner)
		if runner.Player then
			progress[runner.Player] = {
				Havens = {},
				Coins = {},
				HasHiddenOnce = false,
			}
		end
	end)
	RunnerServerService:OnDowned(function(_runner, byPlayer: Player?)
		if byPlayer then
			award(byPlayer, LAUNCH_REWARD, "Scooped!")
			LeaderboardServerService:AddOne(byPlayer, "Knockouts")
			QuestServerService:Count(byPlayer, "Knockout")
		end
	end)

	local state = ReplicatedStorage.RoundState
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = state:GetAttribute("Phase")
		if phase == "Intro" then
			placeCoins()
			table.clear(finishers)
			-- Remembered now, because a defeated driver's truck is gone.
			driver = VehicleServerService:GetDriverPlayer()
		elseif phase == "Results" then
			clearCoins()
		end
	end)
	state:GetAttributeChangedSignal("BossStage"):Connect(function()
		if state:GetAttribute("BossStage") == "Scoop" then
			payLoot()
		end
	end)
	state:GetAttributeChangedSignal("Outcome"):Connect(function()
		local outcome = state:GetAttribute("Outcome")
		if typeof(outcome) == "string" then
			countGame()
			payWinners(outcome)
		end
	end)

	local sinceCheck = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceCheck += deltaTime
		if sinceCheck < CHECK_SECONDS then
			return
		end
		sinceCheck = 0
		for _, runner in RunnerServerService:GetAlive() do
			checkFinish(runner)
			local player = runner.Player
			local current = player and progress[player]
			if player and current then
				checkRunner(player, runner, current)
			end
		end
	end)
end

return Module

--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const CoinModels = require("../SystemPackage/CoinModels")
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
const OpnCoin =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnCoin")
const OpnEconomy =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnEconomy")
const QuestServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/QuestSystem/SystemPackage/QuestServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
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
	HasBossSack: boolean,
	HasHiddenOnce: boolean,
}

-- An ordinary game pays about 100 with its free spin, and a perfect one 280 and the sack
-- on the trails, like every OPN game for the time it takes. The first truck takes about 15 games: something to
-- come back for, always in sight.
const COIN_VALUES = { 2, 3 } -- every second coin is the better one
const HAVEN_REWARD = 6
const WIN_REWARD = 100
const LAUNCH_REWARD = 15
-- The part of a win that whoever reached the boss finds in its sack.
const WIN_SHARE_IN_SACK = 40

const COLLECT_RANGE = 5.5
const SACK_RANGE = 7.5
-- Coins count from 1.
const BOSS_SACK_INDEX = 0
-- Off to the side, so nobody gets it on the way to the Golden Scoop.
const BOSS_SACK_SPOT = HillLayout.CrestPosition + Vector3.new(26, 0, -72)
const CHECK_SECONDS = 0.1
const RUNNER_WINS = { GoldenScoop = true, DriverDefeated = true, DriverLeft = true }

local Module = {}

local progress: { [Player]: Progress? } = {}
local spots: { Vector3 } = {}
local folder: Folder? = nil
local trailSack: Model? = nil
local bossSack: Model? = nil
local driver: Player? = nil
-- Everybody at the top so far, bots too, since they take places as well.
local finishers: { Runner } = {}

-- Whatever helps the player finds a few more coins the higher its level is.
local function getItems(player: Player, isDriver: boolean): { string }
	if isDriver then
		return { VehicleServerService:GetChoice(player).Id }
	end
	local gadget = LoadoutServerService:GetGadget(player)
	return if gadget then { gadget.Id } else {}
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
		trailSack = nil
		bossSack = nil
	end
	table.clear(spots)
end

local function placeCoins()
	clearCoins()
	local newFolder = Instance.new("Folder")
	newFolder.Name = "HillCoins"
	local random = Random.new()
	spots = CoinScatter.getSpots(random, HillCourse.getCurrent())
	for index, spot in spots do
		local coin = OpnCoin.createCoin("Coin", 3, CFrame.new(spot))
		coin:SetAttribute("Index", index)
		coin.Parent = newFolder
	end
	local sackSpot = CoinScatter.getSackSpot(random, spots)
	if sackSpot then
		local sack = CoinModels.createSack("Sack", sackSpot)
		sack.Parent = newFolder
		trailSack = sack
	end
	newFolder.Parent = workspace
	folder = newFolder
end

local function placeBossSack()
	local sack = CoinModels.createSack("Sack", BOSS_SACK_SPOT)
	sack:SetAttribute("Index", BOSS_SACK_INDEX)
	sack.Parent = folder
	bossSack = sack
end

local function isNear(sack: Model, position: Vector3): boolean
	return (sack:GetPivot().Position - position).Magnitude <= SACK_RANGE
end

local function takeBossSack(player: Player, current: Progress)
	current.HasBossSack = true
	award(player, OpnEconomy.SackCoins, "Sack of coins!", BOSS_SACK_INDEX)
end

local function collectSacks(player: Player, position: Vector3, current: Progress)
	local hidden = trailSack
	if hidden and isNear(hidden, position) then
		-- There is one for everybody, and the first to find it has it.
		trailSack = nil
		hidden:Destroy()
		award(player, OpnEconomy.SackCoins, "Sack of coins!")
	end
	local prize = bossSack
	if prize and not current.HasBossSack and isNear(prize, position) then
		takeBossSack(player, current)
	end
end

local function collectCoins(player: Player, position: Vector3, current: Progress)
	for index, spot in spots do
		if not current.Coins[index] and (spot - position).Magnitude <= COLLECT_RANGE then
			current.Coins[index] = true
			award(player, COIN_VALUES[index % #COIN_VALUES + 1], "", index)
			QuestServerService:Count(player, "Coin")
		end
	end
end

local function checkRunner(player: Player, runner: Runner, current: Progress)
	local position = runner.Root.Position
	collectCoins(player, position, current)
	collectSacks(player, position, current)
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

-- Somebody else may end the round before everybody got to the sack.
local function shareBossSack()
	if not bossSack then
		return
	end
	for _, runner in RunnerServerService:GetAlive() do
		local player = runner.Player
		local current = player and progress[player]
		if
			player
			and current
			and not current.HasBossSack
			and HillLayout.hasCrossed(runner.Root.Position)
		then
			takeBossSack(player, current)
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
				local inSack = if (current :: Progress).HasBossSack then WIN_SHARE_IN_SACK else 0
				award(player, WIN_REWARD - inSack, "Your team won!")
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
				HasBossSack = false,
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
			placeBossSack()
		end
	end)
	state:GetAttributeChangedSignal("Outcome"):Connect(function()
		local outcome = state:GetAttribute("Outcome")
		if typeof(outcome) == "string" then
			shareBossSack()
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

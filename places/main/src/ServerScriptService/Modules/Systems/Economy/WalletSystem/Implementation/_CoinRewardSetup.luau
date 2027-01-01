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
const FreeBoxRules = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/FreeBoxRules"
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
const OpnTelemetryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnTelemetryServerService"
)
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

type Runner = RunnerServerService.Runner
type Progress = {
	Havens: { [number]: boolean? },
	Coins: { [number]: boolean? },
	HasBossSack: boolean,
	HasHiddenOnce: boolean,
}
type Part = "Objective" | "Performance"
-- What a player did and got in this game, whichever side they are on.
type Ledger = {
	Seconds: number, -- in the game and not out yet
	HasPlayed: boolean, -- did anything at all
	StartedAt: Vector3?, -- where the driver's truck stood
	Objective: number,
	Performance: number,
	HasHitCap: boolean,
}

-- An ordinary game pays about 125, like every OPN game for the time it takes: 50 for
-- taking part, 40 for what somebody picks up and reaches, and 35 for how it went. The caps
-- in OpnEconomy keep a very good one from paying much more.
const INCOME = OpnEconomy.getIncome("IceCreamMan")
const COIN_VALUES = { 2, 3 } -- every second coin is the better one
const HAVEN_REWARD = 3
const WIN_REWARD = 35
const LAUNCH_REWARD = 5
const FINISHED_REWARD = 10
-- The part of a win that whoever reached the boss finds in its sack.
const WIN_SHARE_IN_SACK = 15
-- How far a truck has to go before its driver counts as playing.
const DRIVEN_STUDS = 40
-- Marks from when games gave spins on a wheel. Whoever has some left gets their coins.
const SPINS_EARNED_MARK = "WheelEarned"
const SPINS_USED_MARK = "WheelUsed"
const COINS_PER_SPIN = 22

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
local ledgers: { [Player]: Ledger? } = {}
local spots: { Vector3 } = {}
local folder: Folder? = nil
local trailSack: Model? = nil
local bossSack: Model? = nil
local driver: Player? = nil
-- Everybody at the top so far, bots too, since they take places as well.
local finishers: { Runner } = {}

local function startLedger(player: Player)
	ledgers[player] = {
		Seconds = 0,
		HasPlayed = false,
		Objective = 0,
		Performance = 0,
		HasHitCap = false,
	}
end

-- Pays what still fits under the cap of its part, and says only that.
local function award(player: Player, part: Part, amount: number, reason: string, coinIndex: number?)
	local ledger = ledgers[player]
	if not ledger then
		return
	end
	local paid: number
	if part == "Objective" then
		paid = OpnEconomy.fitUnder(INCOME.ObjectiveCap, ledger.Objective, amount)
		ledger.Objective += paid
	else
		paid = OpnEconomy.fitUnder(INCOME.PerformanceCap, ledger.Performance, amount)
		ledger.Performance += paid
	end
	-- Also for nothing, because the coin has to go from their screen.
	WalletServerService:Award(player, paid, if paid > 0 then reason else "", coinIndex)
	if paid < amount and part == "Objective" and not ledger.HasHitCap then
		ledger.HasHitCap = true
		WalletServerService:Tell(player, "Pockets full! Now get that win!")
	end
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
	award(player, "Performance", WIN_SHARE_IN_SACK, "Sack of coins!", BOSS_SACK_INDEX)
end

local function collectSacks(player: Player, position: Vector3, current: Progress)
	local hidden = trailSack
	if hidden and isNear(hidden, position) then
		-- There is one for everybody, and the first to find it has it.
		trailSack = nil
		hidden:Destroy()
		award(player, "Objective", OpnEconomy.SackCoins, "Sack of coins!")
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
			award(player, "Objective", COIN_VALUES[index % #COIN_VALUES + 1], "", index)
			QuestServerService:Count(player, "Coin")
		end
	end
end

local function checkRunner(player: Player, runner: Runner, current: Progress, ledger: Ledger)
	local position = runner.Root.Position
	collectCoins(player, position, current)
	collectSacks(player, position, current)
	ledger.Seconds += CHECK_SECONDS
	ledger.HasPlayed = ledger.HasPlayed or current.HasHiddenOnce or next(current.Coins) ~= nil
	local haven = HillLayout.findHaven(position)
	if haven and not current.Havens[haven] then
		current.Havens[haven] = true
		current.HasHiddenOnce = true
		award(player, "Objective", HAVEN_REWARD, "Safe haven!")
		QuestServerService:Count(player, "Haven")
	end
end

local function checkDriver(player: Player, ledger: Ledger)
	local character = player.Character
	if not character then
		return
	end
	local position = character:GetPivot().Position
	local start = ledger.StartedAt or position
	ledger.StartedAt = start
	ledger.Seconds += CHECK_SECONDS
	ledger.HasPlayed = ledger.HasPlayed or (position - start).Magnitude > DRIVEN_STUDS
end

local function checkFinish(runner: Runner)
	if not HillLayout.hasCrossed(runner.Root.Position) or table.find(finishers, runner) then
		return
	end
	table.insert(finishers, runner)
	local player = runner.Player
	if player then
		const place = #finishers
		award(player, "Performance", FinishRewards.getCoins(place), FinishRewards.getText(place))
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

local function payOldSpins(player: Player)
	local earned = WalletServerService:GetMark(player, SPINS_EARNED_MARK) or 0
	local left = earned - (WalletServerService:GetMark(player, SPINS_USED_MARK) or 0)
	if left > 0 then
		WalletServerService:SetMark(player, SPINS_USED_MARK, earned)
		WalletServerService:Award(player, left * COINS_PER_SPIN, "For your saved spins!")
	end
end

-- Pays for taking part. Somebody who stood around the whole game gets nothing.
local function finishGame(player: Player, ledger: Ledger)
	if not player.Parent or not ledger.HasPlayed then
		return
	end
	local taking = OpnEconomy.getParticipation(INCOME, ledger.Seconds)
	WalletServerService:Award(player, taking + FINISHED_REWARD, "Game finished!")
	OpnTelemetryServerService:Earned(player, taking + FINISHED_REWARD, "Participation")
	if WalletServerService:IsLoaded(player) then
		WalletServerService:SetMark(player, FreeBoxRules.FinishedMark, os.time())
		payOldSpins(player)
	end
	OpnTelemetryServerService:Earned(player, WalletServerService:AwardWelcome(player), "Welcome")
	QuestServerService:Count(player, "Game")
	local gadget = LoadoutServerService:GetGadget(player)
	if gadget and player ~= driver then
		ItemLevelServerService:CountGame(player, gadget.Id)
	end
end

local function countGame()
	for player, ledger in ledgers do
		finishGame(player, ledger :: Ledger)
	end
end

-- Runs after the winners were paid, so the numbers are whole.
local function reportGame()
	for player, entry in ledgers do
		local ledger = entry :: Ledger
		OpnTelemetryServerService:Earned(player, ledger.Objective, "Objective")
		OpnTelemetryServerService:Earned(player, ledger.Performance, "Performance")
		if ledger.HasPlayed then
			local taking = OpnEconomy.getParticipation(INCOME, ledger.Seconds)
			OpnTelemetryServerService:RoundEnded(
				player,
				taking + FINISHED_REWARD + ledger.Objective + ledger.Performance,
				ledger.Seconds
			)
		end
	end
	table.clear(ledgers)
end

local function payWinners(outcome: string)
	if RUNNER_WINS[outcome] then
		for player, current in progress do
			-- Standing at the bottom while others win pays nothing.
			local hasTried = (current :: Progress).HasHiddenOnce
			if player.Parent and hasTried then
				local inSack = if (current :: Progress).HasBossSack then WIN_SHARE_IN_SACK else 0
				award(player, "Performance", WIN_REWARD - inSack, "Your team won!")
				LeaderboardServerService:AddOne(player, "RunnerWins")
				QuestServerService:Count(player, "Win")
				MysteryBoxServerService:Award(player)
			end
		end
	elseif driver and driver.Parent then
		local ledger = ledgers[driver]
		if ledger and ledger.HasPlayed then
			award(driver, "Performance", WIN_REWARD, "You won!")
			LeaderboardServerService:AddOne(driver, "DriverWins")
			QuestServerService:Count(driver, "Win")
			MysteryBoxServerService:Award(driver)
		end
	end
	table.clear(progress)
	driver = nil
end

function Module:Init()
	RunnerServerService:OnAdded(function(runner: Runner)
		if runner.Player then
			startLedger(runner.Player)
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
			award(byPlayer, "Objective", LAUNCH_REWARD, "Scooped!")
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
			if driver then
				startLedger(driver)
			end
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
			reportGame()
		end
	end)

	local sinceCheck = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceCheck += deltaTime
		if sinceCheck < CHECK_SECONDS then
			return
		end
		sinceCheck = 0
		const phase = state:GetAttribute("Phase")
		if phase ~= "HeadStart" and phase ~= "Live" then
			return
		end
		for _, runner in RunnerServerService:GetAlive() do
			checkFinish(runner)
			local player = runner.Player
			local current = player and progress[player]
			local ledger = player and ledgers[player]
			if player and current and ledger then
				checkRunner(player, runner, current, ledger)
			end
		end
		local ledger = driver and ledgers[driver]
		if driver and ledger then
			checkDriver(driver, ledger)
		end
	end)
end

return Module

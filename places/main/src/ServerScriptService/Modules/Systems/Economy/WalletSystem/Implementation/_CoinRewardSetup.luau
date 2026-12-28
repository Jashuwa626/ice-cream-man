--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const CoinScatter = require("./CoinScatter")
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const LeaderboardServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/LeaderboardSystem/SystemPackage/LeaderboardServerService"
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

type Runner = RunnerServerService.Runner
type Progress = {
	Havens: { [number]: boolean? },
	Coins: { [number]: boolean? },
	HasHiddenOnce: boolean,
	HasReachedTop: boolean,
}

-- A perfect game pays about 2,200, so a 30,000-coin pet is 14 perfect games or
-- more than twice as many ordinary ones.
const COIN_VALUE = 10
const HAVEN_REWARD = 100
const TOP_REWARD = 300
const WIN_REWARD = 1000
const LAUNCH_REWARD = 150

const COLLECT_RANGE = 5.5
const CHECK_SECONDS = 0.1
const GOLD = Color3.fromRGB(255, 200, 50)
const RUNNER_WINS = { DriverDefeated = true, DriverLeft = true }

local Module = {}

local progress: { [Player]: Progress? } = {}
local spots: { Vector3 } = {}
local folder: Folder? = nil
local driver: Player? = nil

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
			WalletServerService:Award(player, COIN_VALUE, "", index)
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
		WalletServerService:Award(player, HAVEN_REWARD, "Safe haven!")
		QuestServerService:Count(player, "Haven")
	end
	if not current.HasReachedTop and HillLayout.hasCrossed(position) then
		current.HasReachedTop = true
		WalletServerService:Award(player, TOP_REWARD, "You reached the top!")
		QuestServerService:Count(player, "Top")
	end
end

local function countGame()
	for player in progress do
		if player.Parent then
			QuestServerService:Count(player, "Game")
		end
	end
	if driver and driver.Parent then
		QuestServerService:Count(driver, "Game")
	end
end

local function payWinners(outcome: string)
	if RUNNER_WINS[outcome] then
		for player, current in progress do
			-- Standing at the bottom while others win pays nothing.
			local hasTried = (current :: Progress).HasHiddenOnce
			if player.Parent and hasTried then
				WalletServerService:Award(player, WIN_REWARD, "Your team won!")
				LeaderboardServerService:AddOne(player, "RunnerWins")
				QuestServerService:Count(player, "Win")
				MysteryBoxServerService:Award(player)
			end
		end
	elseif driver and driver.Parent then
		WalletServerService:Award(driver, WIN_REWARD, "You won!")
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
				HasReachedTop = false,
			}
		end
	end)
	RunnerServerService:OnDowned(function(_runner, byPlayer: Player?)
		if byPlayer then
			WalletServerService:Award(byPlayer, LAUNCH_REWARD, "Scooped!")
			LeaderboardServerService:AddOne(byPlayer, "Knockouts")
			QuestServerService:Count(byPlayer, "Knockout")
		end
	end)

	local state = ReplicatedStorage.RoundState
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = state:GetAttribute("Phase")
		if phase == "Intro" then
			placeCoins()
			-- Remembered now, because a defeated driver's truck is gone.
			driver = VehicleServerService:GetDriverPlayer()
		elseif phase == "Results" then
			clearCoins()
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
			local player = runner.Player
			local current = player and progress[player]
			if player and current then
				checkRunner(player, runner, current)
			end
		end
	end)
end

return Module

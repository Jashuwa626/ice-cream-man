--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const SkillCatalog = require("../SystemPackage/SkillCatalog")
const SkillServerService = require("../SystemPackage/SkillServerService")
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

type Role = SkillCatalog.Role
type Game = {
	Role: Role,
	Exp: number,
	Havens: { [number]: boolean? },
	HasReachedTop: boolean,
}

-- A lost game still pays, so everybody moves up a little each time they play.
const PLAY_EXP = 50
const HAVEN_EXP = 10
const TOP_EXP = 30
const KNOCKOUT_EXP = 25
const WIN_EXP = 60
const CHECK_SECONDS = 0.2
const RUNNER_WINS = { GoldenScoop = true, DriverDefeated = true, DriverLeft = true }

local Module = {}

-- By user id, so a player who reconnects keeps what they earned.
local games: { [number]: Game? } = {}

local function startGame(player: Player, role: Role)
	if games[player.UserId] then
		return
	end
	games[player.UserId] = { Role = role, Exp = PLAY_EXP, Havens = {}, HasReachedTop = false }
end

local function trackRunner(player: Player, position: Vector3)
	local current = games[player.UserId]
	if not current then
		return
	end
	local haven = HillLayout.findHaven(position)
	if haven and not current.Havens[haven] then
		current.Havens[haven] = true
		current.Exp += HAVEN_EXP
	end
	if not current.HasReachedTop and HillLayout.hasCrossed(position) then
		current.HasReachedTop = true
		current.Exp += TOP_EXP
	end
end

local function payEverybody(outcome: string)
	local hasRunnerWon = RUNNER_WINS[outcome] == true
	for userId, value in games do
		local current = value :: Game
		local player = Players:GetPlayerByUserId(userId)
		if not player then
			continue
		end
		-- Waiting at the bottom while others win doesn't count as winning.
		local hasTried = current.Role == "Driver" or next(current.Havens) ~= nil
		local isWinner = (current.Role == "Runner") == hasRunnerWon
		local exp = current.Exp + (if isWinner and hasTried then WIN_EXP else 0)
		local newLevel = SkillServerService:AddExp(player, current.Role, exp)
		WalletServerService:Tell(player, `+{exp} {current.Role} EXP`)
		if newLevel then
			WalletServerService:Tell(player, `{current.Role} level {newLevel}!`)
		end
	end
	table.clear(games)
end

function Module:Init()
	RunnerServerService:OnAdded(function(runner)
		if runner.Player then
			startGame(runner.Player, "Runner")
		end
	end)
	RunnerServerService:OnDowned(function(_runner, byPlayer: Player?)
		local current = byPlayer and games[byPlayer.UserId]
		if current and current.Role == "Driver" then
			current.Exp += KNOCKOUT_EXP
		end
	end)
	local state = ReplicatedStorage.RoundState
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		local driver = VehicleServerService:GetDriverPlayer()
		if state:GetAttribute("Phase") == "Intro" and driver then
			startGame(driver, "Driver")
		end
	end)
	state:GetAttributeChangedSignal("Outcome"):Connect(function()
		local outcome = state:GetAttribute("Outcome")
		if typeof(outcome) == "string" then
			payEverybody(outcome)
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
			if runner.Player then
				trackRunner(runner.Player, runner.Root.Position)
			end
		end
	end)
end

return Module

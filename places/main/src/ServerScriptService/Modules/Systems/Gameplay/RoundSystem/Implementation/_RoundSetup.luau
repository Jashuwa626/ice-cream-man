--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BotServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BotSystem/SystemPackage/BotServerService"
)
const DriverRotation = require("../SystemPackage/DriverRotation")
const BananaServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/BananaServerService"
)
const HeldSpots = require("./HeldSpots")
const HillServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillServerService"
)
const HillThemeCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/Implementation/HillThemeCatalog"
)
const HubServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubServerService"
)
const QueueRules =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/QueueRules")
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const MineServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/MineServerService"
)
const MissileServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/MissileServerService"
)
const PickupServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PickupSystem/SystemPackage/PickupServerService"
)
const RoundServerService = require("../SystemPackage/RoundServerService")
const RunnersBox = require("./RunnersBox")
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

-- Runners need 8 to 10 seconds to reach the first haven, and the fastest truck needs
-- about 5 to come down to it, so a shorter head start than this would be unfair.
const HEAD_START_SECONDS = 3
-- Keep in step with the shots in _IntroClientSetup.
const INTRO_SECONDS = 8
const SHORT_INTRO_SECONDS = 4.4 -- for a match of only newcomers
const GET_READY_SECONDS = 3
-- Eight crossings take a bit over a minute of running, so this allows roughly
-- 13 seconds of hiding at each stop.
const ROUND_SECONDS = 180
-- The clock after somebody reaches the top: enough to hunt the driver down, and
-- short enough for the driver to try and wait it out.
const SHORTEST_HUNT_SECONDS = 60
const LONGEST_HUNT_SECONDS = 90
-- A straight run up takes about 40 seconds. Nobody can end a match on that alone,
-- because the rockets only land after this long.
const ROCKET_SECONDS = 70
const RESULTS_SECONDS = 4
const TICK_SECONDS = 0.1
-- Long enough for the launch to finish before the buttons appear.
const KNOCKOUT_VIEW_SECONDS = 3.4
-- A returning runner looks around before the truck can hurt them again.
const RETURN_SAFE_SECONDS = 3
const LEFT_CHECK_SECONDS = 1
-- What a player has on, which a new connection starts without.
const WORN_ATTRIBUTES = { "PetId", "GadgetId", "MoveId", "SuitId", "VehicleId", "IsShowingBanana" }

-- Bots fill the team up to this size, so the game plays with one person.
const MINIMUM_RUNNERS = 4
-- Out on the road, on alternating sides, so getting one takes some nerve.
const HEALTH_PACK_DISTANCES = { 160, 320 }
const HEALTH_PACK_ACROSS = 17
const HEALTH_PACK_RESPAWN_SECONDS = 40
const LAUNCHER_RESPAWN_SECONDS = 4
const ORB_RESPAWN_SECONDS = 20

-- Stands in for a bot in the driver rotation while one person tests alone.
const BOT_DRIVER = "Bot"

local Module = {}

local timesDriven: { [any]: number? } = {}
local roundNumber = 0
local runnerTotal = 0
local startedAt = 0
local highestClimb = 0
local heldRunnerCount = 0
-- Everybody who has had a turn this round, so nobody gets a second life.
local hasPlayed: { [number]: boolean? } = {}

local function clearMatch()
	VehicleServerService:Clear()
	BananaServerService:Clear()
	MineServerService:Clear()
	MissileServerService:Clear()
	PickupServerService:Clear()
	BotServerService:Clear()
	RunnerServerService:Clear()
	HeldSpots.clear()
	heldRunnerCount = 0
end

local function placePickups()
	const SECRET_Z = HillLayout.CubbyDepth + HillLayout.SecretRoomDepth / 2
	for _, cubby in HillLayout.getCubbies() do
		local front = HillLayout.getShopFront(cubby)
		if cubby.HasSecretRoom then
			PickupServerService:Place("Hammer", front * Vector3.new(0, 0, SECRET_Z))
		elseif cubby.Index % 4 == 1 then
			PickupServerService:Place("Boost", front * Vector3.new(4, 0, 9))
		elseif cubby.Index == 7 then
			PickupServerService:Place("RayGun", front * Vector3.new(-4, 0, 10))
		end
	end
	local course = HillCourse.getCurrent()
	for index, distance in HEALTH_PACK_DISTANCES do
		local side = if index % 2 == 0 then 1 else -1
		while HillCourse.isInTerrace(course, side * HEALTH_PACK_ACROSS, distance, 4) do
			distance += 4
		end
		PickupServerService:Place(
			"Heal",
			HillLayout.toWorld(side * HEALTH_PACK_ACROSS, 0, distance),
			HEALTH_PACK_RESPAWN_SECONDS
		)
	end
end

local function landRockets()
	PickupServerService:Place("Launcher", HillLayout.LauncherPosition, LAUNCHER_RESPAWN_SECONDS)
	PickupServerService:Place("GoldenOrb", HillLayout.GoalPosition, ORB_RESPAWN_SECONDS)
	ReplicatedStorage.RoundState:SetAttribute("HasRockets", true)
	ReplicatedStorage.Remotes.Effect:FireAllClients("RocketBlast", HillLayout.LauncherPosition)
end

-- The first game is about running to the top, so a newcomer never drives.
local function isNewcomer(player: Player): boolean
	return player:GetAttribute("Guide") == "FirstGame"
end

local function getVeterans(players: { Player }): { Player }
	local veterans: { Player } = {}
	for _, player in players do
		if not isNewcomer(player) then
			table.insert(veterans, player)
		end
	end
	return veterans
end

local function chooseDriver(players: { Player }): Player?
	local candidates: { any } = getVeterans(players) :: { any }
	if #players == 1 or #candidates == 0 then
		table.insert(candidates, BOT_DRIVER)
	end
	local choice = DriverRotation.pick(candidates, timesDriven, math.random())
	if choice then
		timesDriven[choice] = (timesDriven[choice] or 0) + 1
	end
	return if choice == BOT_DRIVER then nil else choice
end

local function updateRunnerCount()
	-- Runners who may still reconnect keep the match going.
	local alive = #RunnerServerService:GetAlive() + heldRunnerCount
	RoundServerService:SetRunnerCount(alive, runnerTotal)
	if alive == 0 then
		RoundServerService:Finish("RunnersDown")
	end
end

-- Somebody at the top starts the hunt: rockets for the runners, and a way out
-- of the truck for the driver.
local function findFirstAtTop(): RunnerServerService.Runner?
	for _, runner in RunnerServerService:GetAlive() do
		if HillLayout.hasCrossed(runner.Root.Position) then
			return runner
		end
	end
	return nil
end

-- The hub character comes along, so nobody waits for an avatar to load.
local function addPlayerRunner(player: Player, spot: CFrame): RunnerServerService.Runner?
	local character = player.Character
	if not character then
		return nil
	end
	hasPlayed[player.UserId] = true
	HubServerService:SetActivity(player, "Round")
	character:PivotTo(spot)
	return RunnerServerService:Add(character, player)
end

local function setUpMatchAsync(players: { Player })
	table.clear(hasPlayed)
	local driver = chooseDriver(players)
	runnerTotal = 0
	for _, player in players do
		if player ~= driver and addPlayerRunner(player, RunnersBox.getSpot(runnerTotal + 1)) then
			runnerTotal += 1
		end
	end
	for index = runnerTotal + 1, MINIMUM_RUNNERS do
		if BotServerService:AddRunnerAsync(index) then
			runnerTotal += 1
		end
	end

	RoundServerService:SetMatch(
		if driver then driver.DisplayName else BotServerService:PickDriver()
	)
	local driverCharacter = driver and driver.Character
	if driver and driverCharacter then
		hasPlayed[driver.UserId] = true
		HubServerService:SetActivity(driver, "Round")
		driverCharacter:PivotTo(HillLayout.VehicleSpawn + Vector3.yAxis * 6)
		VehicleServerService:Spawn(VehicleServerService:GetChoice(driver), {
			Player = driver,
			Character = driverCharacter,
		})
	else
		VehicleServerService:Spawn(VehicleCatalog.Default, {
			GetInput = BotServerService.getDriverInput,
			Tune = BotServerService.tuneTruck,
		})
	end
	placePickups()
end

-- Lets anybody who steps into the ring mid-round play at once, in a bot's
-- place when there is one.
local function admitLateJoiners()
	RunnersBox.update()
	HeldSpots.update()
	local secondsIn = os.clock() - startedAt
	local hasBot = BotServerService:CanTakeOver()
	ReplicatedStorage.RoundState:SetAttribute(
		"CanJoinLate",
		QueueRules.canJoinLate(secondsIn, hasBot, false, false)
	)
	for _, player in HubServerService:GetQueued() do
		local canJoin = QueueRules.canJoinLate(
			secondsIn,
			BotServerService:CanTakeOver(),
			hasPlayed[player.UserId] == true,
			isNewcomer(player)
		)
		if not canJoin then
			continue
		end
		local botSpot = BotServerService:TakeOver()
		local isEarly = secondsIn <= QueueRules.LateJoinSeconds
		local spot = if botSpot and not isEarly
			then botSpot
			else RunnersBox.getSpot(math.random(10))
		local runner = addPlayerRunner(player, spot)
		if runner and not isEarly then
			RunnerServerService:Shield(runner, RETURN_SAFE_SECONDS)
		end
		if runner and not botSpot then
			runnerTotal += 1
		end
	end
end

local function waitWhileJoinable(seconds: number)
	local endsAt = os.clock() + seconds
	while os.clock() < endsAt do
		admitLateJoiners()
		task.wait(TICK_SECONDS)
	end
end

-- Remembers who got the farthest, for the results.
local function trackClimbs()
	for _, runner in RunnerServerService:GetAlive() do
		local climb = HillLayout.toHill(runner.Root.Position).Z / HillLayout.RampLength
		if climb > highestClimb then
			highestClimb = climb
			local name = if runner.Player then runner.Player.DisplayName else runner.Character.Name
			local percent = math.min(math.round(climb * 100), 100)
			ReplicatedStorage.RoundState:SetAttribute(
				"Highlight",
				`{name} climbed the highest: {percent}%`
			)
		end
	end
end

local function playLiveAsync()
	local endsAt = os.clock() + ROUND_SECONDS
	local isHunt = false
	local hasRockets = false
	while not RoundServerService:GetOutcome() do
		admitLateJoiners()
		trackClimbs()
		updateRunnerCount()
		if not hasRockets and os.clock() - startedAt >= ROCKET_SECONDS then
			hasRockets = true
			landRockets()
		end
		local leader = if isHunt or not hasRockets then nil else findFirstAtTop()
		if leader then
			isHunt = true
			local seconds =
				math.clamp(endsAt - os.clock(), SHORTEST_HUNT_SECONDS, LONGEST_HUNT_SECONDS)
			endsAt = os.clock() + seconds
			RoundServerService:StartHunt(
				if leader.Player then leader.Player.DisplayName else leader.Character.Name,
				seconds
			)
			VehicleServerService:AllowExit()
		end
		if not VehicleServerService:HasDriver() then
			RoundServerService:Finish("DriverLeft")
		elseif os.clock() >= endsAt then
			RoundServerService:Finish("TimeUp")
		end
		task.wait(TICK_SECONDS)
	end
end

local function playRoundAsync(players: { Player })
	-- First, because it decides where the runners start.
	RunnersBox.lock()
	setUpMatchAsync(players)
	RoundServerService:SetRunnerCount(runnerTotal, runnerTotal)
	highestClimb = 0
	ReplicatedStorage.RoundState:SetAttribute("Highlight", nil)
	ReplicatedStorage.RoundState:SetAttribute("HasRockets", nil)
	ReplicatedStorage.RoundState:SetAttribute("RocketsAt", nil)
	ReplicatedStorage.RoundState:SetAttribute("IsDriverAway", nil)

	RunnerServerService:SetPlayersFrozen(true)
	local introSeconds = if #getVeterans(players) == 0 then SHORT_INTRO_SECONDS else INTRO_SECONDS
	RoundServerService:SetPhase("Intro", introSeconds)
	task.wait(introSeconds)
	RunnerServerService:SetPlayersFrozen(false)
	RoundServerService:SetPhase("GetReady", GET_READY_SECONDS)
	task.wait(GET_READY_SECONDS)
	RunnersBox.open()

	startedAt = os.clock()
	ReplicatedStorage.RoundState:SetAttribute(
		"RocketsAt",
		workspace:GetServerTimeNow() + ROCKET_SECONDS
	)
	RoundServerService:SetPhase("HeadStart", HEAD_START_SECONDS)
	waitWhileJoinable(HEAD_START_SECONDS)
	VehicleServerService:Release()

	RoundServerService:SetPhase("Live", ROUND_SECONDS)
	playLiveAsync()

	ReplicatedStorage.RoundState:SetAttribute("CanJoinLate", false)
	RoundServerService:SetPhase("Results", RESULTS_SECONDS)
	task.wait(RESULTS_SECONDS)
end

--[[
	Waits for the ring to fill and its countdown to run out, then returns who is
	inside. The countdown stops when everybody steps out.
]]
local function gatherPlayersAsync(): { Player }
	while true do
		RoundServerService:SetPhase("Waiting")
		while #HubServerService:GetQueued() == 0 do
			task.wait(TICK_SECONDS)
		end
		local endsAt = math.huge
		while #HubServerService:GetQueued() > 0 do
			local queued = HubServerService:GetQueued()
			local longest = QueueRules.getCountdown(
				#queued,
				#HubServerService:GetInHub(),
				#getVeterans(queued) < #queued
			)
			if endsAt - os.clock() > longest then
				endsAt = os.clock() + longest
				RoundServerService:SetPhase("Countdown", longest)
			elseif os.clock() >= endsAt then
				return HubServerService:GetQueued()
			end
			task.wait(TICK_SECONDS)
		end
	end
end

local function prepareMap()
	local map = HillThemeCatalog.Maps[roundNumber % #HillThemeCatalog.Maps + 1]
	local hill = HillServerService:Build(map)
	ReplicatedStorage.RoundState:SetAttribute("MapName", map.Name)
	VehicleServerService:SetTrack({
		Ground = hill,
		Home = HillLayout.VehicleSpawn,
		Returns = { HillLayout.VehicleSpawn, HillLayout.VehicleReturn },
		IsLost = function(position)
			return position.Y < -20 or HillLayout.isInForest(position)
		end,
	})
end

local function runRoundsAsync()
	while true do
		local players = gatherPlayersAsync()
		roundNumber += 1
		playRoundAsync(players)
		clearMatch()
		for _, player in Players:GetPlayers() do
			local activity = player:GetAttribute("Activity")
			if activity == "Round" or activity == "Watching" then
				task.spawn(function()
					HubServerService:SendToHubAsync(player)
				end)
			end
		end
		prepareMap()
	end
end

local function getName(runner: RunnerServerService.Runner): string
	return if runner.Player then runner.Player.DisplayName else runner.Character.Name
end

local function announceElimination(runner: RunnerServerService.Runner)
	local phase = ReplicatedStorage.RoundState:GetAttribute("Phase")
	if RoundServerService:GetOutcome() or (phase ~= "HeadStart" and phase ~= "Live") then
		return
	end
	local alive = RunnerServerService:GetAlive()
	local last = if #alive == 1 then alive[1] else nil
	ReplicatedStorage.Remotes.Elimination:FireAllClients(
		getName(runner),
		if last then getName(last) else nil,
		if last then last.Player else nil
	)
end

local function getWorn(player: Player): { [string]: any }
	local worn: { [string]: any } = {}
	for _, name in WORN_ATTRIBUTES do
		worn[name] = player:GetAttribute(name)
	end
	return worn
end

local function wear(player: Player, worn: { [string]: any })
	for name, value in worn do
		player:SetAttribute(name, value)
	end
end

local function isMatchOn(): boolean
	local phase = ReplicatedStorage.RoundState:GetAttribute("Phase")
	return RoundServerService:GetOutcome() == nil
		and (phase == "Intro" or phase == "GetReady" or phase == "HeadStart" or phase == "Live")
end

local function holdRunner(runner: RunnerServerService.Runner, player: Player)
	local spot = runner.Root.CFrame
	local worn = getWorn(player)
	local belongings = RunnerServerService:GetBelongings(runner)
	heldRunnerCount += 1
	HeldSpots.hold(player.UserId, {
		Claim = function(returning)
			heldRunnerCount -= 1
			wear(returning, worn)
			local isInShutBox = HillLayout.isInBox(spot.Position) and not RunnersBox.isOpen()
			local returned = addPlayerRunner(
				returning,
				if isInShutBox then RunnersBox.getSpot(math.random(5)) else spot
			)
			if returned then
				RunnerServerService:SetBelongings(returned, belongings)
				RunnerServerService:Shield(returned, RETURN_SAFE_SECONDS)
			end
		end,
		Expire = function()
			heldRunnerCount -= 1
			announceElimination(runner)
		end,
	})
end

local function holdDriver(player: Player): boolean
	if not isMatchOn() then
		return false
	end
	local worn = getWorn(player)
	local state = ReplicatedStorage.RoundState
	state:SetAttribute("IsDriverAway", true)
	HeldSpots.hold(player.UserId, {
		Claim = function(returning)
			state:SetAttribute("IsDriverAway", nil)
			wear(returning, worn)
			hasPlayed[returning.UserId] = true
			HubServerService:SetActivity(returning, "Round")
			VehicleServerService:ReturnDriver(returning)
		end,
		Expire = function()
			state:SetAttribute("IsDriverAway", nil)
			VehicleServerService:Clear()
		end,
	})
	return true
end

local function onDowned(runner: RunnerServerService.Runner)
	local player = runner.Player
	if player and runner.HasLeft and isMatchOn() then
		holdRunner(runner, player)
		task.delay(LEFT_CHECK_SECONDS, function()
			-- They lost their body some other way, which counts as a knockout.
			if player.Parent and HeldSpots.isHeld(player.UserId) then
				HeldSpots.expire(player.UserId)
				HubServerService:SetActivity(player, "Watching")
			end
		end)
		return
	end
	announceElimination(runner)
	if not player then
		return
	end
	local downedRound = roundNumber
	task.delay(KNOCKOUT_VIEW_SECONDS, function()
		if downedRound == roundNumber and player:GetAttribute("Activity") == "Round" then
			HubServerService:SetActivity(player, "Watching")
		end
	end)
end

function Module:Init()
	VehicleServerService:OnDriverDefeated(function()
		RoundServerService:Finish("DriverDefeated")
	end)
	RunnerServerService:OnDowned(onDowned)
	VehicleServerService:SetSeatKeeper(holdDriver)
	HeldSpots.watch()
	Players.PlayerRemoving:Connect(function(player: Player)
		timesDriven[player] = nil
	end)
end

function Module:Start()
	prepareMap()
	task.spawn(runRoundsAsync)
end

return Module

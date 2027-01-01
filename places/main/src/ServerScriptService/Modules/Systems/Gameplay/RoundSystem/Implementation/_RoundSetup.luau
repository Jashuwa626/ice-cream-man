--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BotServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BotSystem/SystemPackage/BotServerService"
)
const BossFight = require("./BossFight")
const DriverRotation = require("../SystemPackage/DriverRotation")
const BananaServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/BananaServerService"
)
const EndingRules = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/VictorySystem/SystemPackage/EndingRules"
)
const HeldSpots = require("./HeldSpots")
const HillServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillServerService"
)
const HillFooting = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillFooting"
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
const MapRotation = require("../SystemPackage/MapRotation")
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
const SkipServerService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SkipSystem/SystemPackage/SkipServerService"
)
const UpdateNoticeServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/NetworkPortalSystem/SystemPackage/UpdateNoticeServerService"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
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
const ROUND_SECONDS = 210
const DRIVER_RETURN_SECONDS = 10
-- From the finish line, for the first runner to pick up a launcher.
const ARMING_SECONDS = 8
-- A returning truck stands still this long, so nobody is hit by one out of nowhere.
const DRIVER_WARNING_SECONDS = 1.5
-- Where it may come back, best first: at the castle's front corners once it is open,
-- and down the road. Studs across, and studs from the crest, uphill below 0.
const RETURN_SPOTS = {
	Vector2.new(-60, -24),
	Vector2.new(60, -24),
	Vector2.new(0, 60),
	Vector2.new(-16, 100),
	Vector2.new(16, 100),
}
const RETURN_DISTANCE = 55 -- from any runner
const TRUCK_CLEARANCE = 5
const TICK_SECONDS = 0.1
-- Long enough for the launch to finish before the buttons appear.
const KNOCKOUT_VIEW_SECONDS = 3.4
-- A returning runner looks around before the truck can hurt them again.
const RETURN_SAFE_SECONDS = 3
const LEFT_CHECK_SECONDS = 1
-- What a player has on, which a new connection starts without. Their pet comes with
-- their save.
const WORN_ATTRIBUTES = {
	"GadgetId",
	"MoveId",
	"SuitId",
	"WeaponId",
	"VehicleId",
	"IsShowingBanana",
}

-- Bots fill the team up to this size, so the game plays with one person.
const MINIMUM_RUNNERS = 4
-- Out on the road, on alternating sides, so getting one takes some nerve.
const HEALTH_PACK_DISTANCES = { 188, 376 }
const HEALTH_PACK_ACROSS = 17
const HEALTH_PACK_RESPAWN_SECONDS = 40
const LAUNCHER_RESPAWN_SECONDS = 0
const ORB_RESPAWN_SECONDS = 20

-- How many games a beginner has behind them. Players from before there was a set
-- order have none.
const MAP_MARK = "MapStep"

-- Stands in for a bot in the driver rotation while one person tests alone.
const BOT_DRIVER = "Bot"

local Module = {}

local timesDriven: { [any]: number? } = {}
local roundNumber = 0
local runnerTotal = 0
local mapId = ""
local mapIndex: number? = nil
local beginnerMap: number? = nil
local timesShown: { [number]: number? } = {}
local isDriverReturning = false
local startedAt = 0
local highestClimb = 0
local heldRunnerCount = 0
-- Everybody who has had a turn this round, so nobody gets a second life.
local hasPlayed: { [number]: boolean? } = {}

local function clearMatch()
	BossFight.clear()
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

local function placeRockets()
	for _, spot in HillLayout.LauncherSpots do
		PickupServerService:Place("Launcher", spot, LAUNCHER_RESPAWN_SECONDS)
	end
	PickupServerService:Place("GoldenOrb", HillLayout.GoalPosition, ORB_RESPAWN_SECONDS)
end

-- The first game is about running to the top, so a newcomer never drives.
local function isNewcomer(player: Player): boolean
	return player:GetAttribute("Guide") == "FirstGame"
end

-- Counts them as a beginner until they have been to every map.
local function markPlayed(player: Player)
	hasPlayed[player.UserId] = true
	if isNewcomer(player) and not WalletServerService:GetMark(player, MAP_MARK) then
		WalletServerService:SetMark(player, MAP_MARK, 0)
	end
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

local function isAnybodyArmed(): boolean
	for _, runner in RunnerServerService:GetAlive() do
		if runner.HasLauncher and HillLayout.hasCrossed(runner.Root.Position) then
			return true
		end
	end
	return false
end

-- The hub character comes along, so nobody waits for an avatar to load.
local function addPlayerRunner(player: Player, spot: CFrame): RunnerServerService.Runner?
	local character = player.Character
	if not character then
		return nil
	end
	markPlayed(player)
	HubServerService:SetActivity(player, "Round")
	player:SetAttribute("Side", "Runner")
	character:PivotTo(spot)
	return RunnerServerService:Add(character, player)
end

-- The first spot with nobody near it, or else the one farthest from everybody.
local function pickReturnSpot(): CFrame
	local best = CFrame.identity
	local bestGap = -1
	for _, spot in RETURN_SPOTS do
		local isInside = spot.Y < 0
		if isInside and not HillLayout.isArenaOpen() then
			continue
		end
		local position = if isInside
			then HillLayout.CrestPosition + Vector3.new(spot.X, 5, spot.Y)
			else HillLayout.toWorld(spot.X, 5, HillLayout.RampLength - spot.Y)
		local facing = if isInside
			then CFrame.lookAt(position, HillLayout.CrestPosition + Vector3.new(0, 5, -75))
			else HillLayout.HillCFrame.Rotation + position
		local gap = math.huge
		for _, runner in RunnerServerService:GetAlive() do
			gap = math.min(gap, (runner.Root.Position - position).Magnitude)
		end
		if gap >= RETURN_DISTANCE then
			return facing
		elseif gap > bestGap then
			best = facing
			bestGap = gap
		end
	end
	return best
end

local function sendDriverToWatch(player: Player)
	local character = player.Character
	player.Character = nil
	if character then
		character:Destroy()
	end
	HubServerService:SetActivity(player, "Watching")
end

-- With the boss down there is nobody left to chase, so the driver watches the
-- runners take the Golden Scoop until the ending plays.
local function retireDriver()
	local player = VehicleServerService:GetDriverPlayer()
	VehicleServerService:Retire()
	local state = ReplicatedStorage.RoundState
	state:SetAttribute("DriverReturnsAt", nil)
	state:SetAttribute("IsDriverAway", nil)
	if player and player.Parent and player:GetAttribute("Activity") == "Round" then
		sendDriverToWatch(player)
	end
end

-- A driver whose truck blew up during the boss fight gets a new one. A bot takes over
-- for one who left the server.
local function sendDriverBackAsync()
	local player = VehicleServerService:GetDriverPlayer()
	local returnRound = roundNumber
	local function canReturn(): boolean
		return returnRound == roundNumber
			and RoundServerService:GetOutcome() == nil
			and BossFight.isAwake()
			and not BossFight.isWon()
	end
	isDriverReturning = true
	local state = ReplicatedStorage.RoundState
	state:SetAttribute("DriverReturnsAt", workspace:GetServerTimeNow() + DRIVER_RETURN_SECONDS)
	task.wait(DRIVER_RETURN_SECONDS)
	if returnRound ~= roundNumber then
		return
	end
	state:SetAttribute("DriverReturnsAt", nil)
	if not canReturn() then
		return
	end
	local character: Model? = nil
	if player and player.Parent then
		-- Loading throws when the player leaves partway through.
		pcall(function()
			player:LoadCharacterAsync()
		end)
		character = player.Character
		if not canReturn() then
			-- The boss fell while the new body loaded.
			if returnRound == roundNumber and BossFight.isWon() then
				sendDriverToWatch(player)
			end
			return
		end
	end
	local spot = pickReturnSpot()
	if player and player.Parent and character then
		character:SetAttribute("IsSettled", true)
		character:PivotTo(spot + Vector3.yAxis * 6)
		VehicleServerService:Spawn(
			VehicleServerService:GetChoice(player),
			{ Player = player, Character = character },
			spot
		)
	else
		VehicleServerService:Spawn(VehicleCatalog.Default, {
			GetInput = BotServerService.getDriverInput,
			Tune = BotServerService.tuneTruck,
		}, spot)
	end
	isDriverReturning = false
	ReplicatedStorage.Remotes.Effect:FireAllClients("Honk", spot.Position)
	task.wait(DRIVER_WARNING_SECONDS)
	if canReturn() then
		VehicleServerService:Release()
	end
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
		markPlayed(driver)
		HubServerService:SetActivity(driver, "Round")
		driver:SetAttribute("Side", "Driver")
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
	placeRockets()
end

-- Lets anybody who steps into the ring mid-round play at once, in a bot's
-- place when there is one.
-- Nobody starts another game in a server that is out of date.
local function getQueued(): { Player }
	return if UpdateNoticeServerService:IsPending() then {} else HubServerService:GetQueued()
end

local function admitLateJoiners()
	RunnersBox.update()
	HeldSpots.update()
	local secondsIn = os.clock() - startedAt
	local hasBot = BotServerService:CanTakeOver()
	ReplicatedStorage.RoundState:SetAttribute(
		"CanJoinLate",
		not UpdateNoticeServerService:IsPending()
			and QueueRules.canJoinLate(secondsIn, hasBot, false, false)
	)
	for _, player in getQueued() do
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
	local isBossAwake = false
	local crossedAt: number? = nil
	while not RoundServerService:GetOutcome() do
		admitLateJoiners()
		trackClimbs()
		updateRunnerCount()
		local leader = if isBossAwake then nil else findFirstAtTop()
		if leader and not crossedAt then
			crossedAt = os.clock()
			endsAt = math.max(endsAt, os.clock() + ARMING_SECONDS + 1)
			RoundServerService:StartHunt(
				if leader.Player then leader.Player.DisplayName else leader.Character.Name,
				endsAt - os.clock()
			)
		end
		-- The boss lets the first one arm themself, but not wait around forever.
		local isLate = crossedAt ~= nil and os.clock() - crossedAt > ARMING_SECONDS
		if leader and (isLate or isAnybodyArmed()) then
			isBossAwake = true
			-- The clock starts over when somebody reaches the top and wakes the boss up.
			local seconds = BossFight.getSeconds(mapId)
			endsAt = os.clock() + seconds
			RoundServerService:SetPhase("Live", seconds)
			BossFight.start(mapId)
		end
		if BossFight.isWon() then
			-- Nothing is left to fight, so the clock stops.
			if endsAt < math.huge then
				endsAt = math.huge
				RoundServerService:SetPhase("Live")
			end
			local holder = BossFight.findScoopHolder()
			if holder then
				local state = ReplicatedStorage.RoundState
				state:SetAttribute(
					"ScoopHolder",
					if holder.Player then holder.Player.DisplayName else holder.Character.Name
				)
				holder.Character:SetAttribute("HasGoldenScoop", true)
				RoundServerService:Finish("GoldenScoop")
			end
		elseif not VehicleServerService:HasDriver() and not isDriverReturning then
			if isBossAwake then
				task.spawn(sendDriverBackAsync)
			else
				RoundServerService:Finish("DriverLeft")
			end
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
	isDriverReturning = false
	ReplicatedStorage.RoundState:SetAttribute("ScoopHolder", nil)
	ReplicatedStorage.RoundState:SetAttribute("DriverReturnsAt", nil)
	ReplicatedStorage.RoundState:SetAttribute("Highlight", nil)
	ReplicatedStorage.RoundState:SetAttribute("IsDriverAway", nil)

	RunnerServerService:SetPlayersFrozen(true)
	local introSeconds = if #getVeterans(players) == 0 then SHORT_INTRO_SECONDS else INTRO_SECONDS
	SkipServerService:Begin()
	RoundServerService:SetPhase("Intro", introSeconds)
	SkipServerService:WaitAsync(introSeconds, function()
		return players
	end)
	SkipServerService:End()
	RunnerServerService:SetPlayersFrozen(false)
	RoundServerService:SetPhase("GetReady", GET_READY_SECONDS)
	task.wait(GET_READY_SECONDS)
	RunnersBox.open()

	startedAt = os.clock()
	RoundServerService:SetPhase("HeadStart", HEAD_START_SECONDS)
	waitWhileJoinable(HEAD_START_SECONDS)
	VehicleServerService:Release()

	RoundServerService:SetPhase("Live", ROUND_SECONDS)
	playLiveAsync()

	ReplicatedStorage.RoundState:SetAttribute("CanJoinLate", false)
	BossFight.stopAttacks()
	local resultsSeconds = EndingRules.getSeconds(RoundServerService:GetOutcome())
	RoundServerService:SetPhase("Results", resultsSeconds)
	task.wait(resultsSeconds)
end

-- The map beginners play next, when there is nobody but beginners.
local function findBeginnerMap(): number?
	local steps: { number | false } = {}
	for _, player in Players:GetPlayers() do
		-- Set once their saved items are there.
		if player:GetAttribute("Guide") ~= nil then
			local fallback: number | false = if isNewcomer(player) then 0 else false
			table.insert(steps, WalletServerService:GetMark(player, MAP_MARK) or fallback)
		end
	end
	return MapRotation.getBeginnerMap(steps, #HillThemeCatalog.Maps)
end

local function advanceBeginners()
	for _, player in Players:GetPlayers() do
		local step = WalletServerService:GetMark(player, MAP_MARK)
		if hasPlayed[player.UserId] and step and step < #HillThemeCatalog.Maps then
			WalletServerService:SetMark(player, MAP_MARK, step + 1)
		end
	end
end

local function prepareMap()
	beginnerMap = findBeginnerMap()
	local index = beginnerMap
		or MapRotation.pick(#HillThemeCatalog.Maps, mapIndex, timesShown, math.random())
	mapIndex = index
	timesShown[index] = (timesShown[index] or 0) + 1
	local map = HillThemeCatalog.Maps[index]
	local hill = HillServerService:Build(map)
	mapId = map.Id
	ReplicatedStorage.RoundState:SetAttribute("MapName", map.Name)
	VehicleServerService:SetTrack({
		Ground = hill,
		Home = HillLayout.VehicleSpawn,
		GetRoadSpot = function(position, look)
			return HillFooting.findRoadSpot(position, look, function(across, distance)
				local course = HillCourse.getCurrent()
				local island = HillLayout.getIsland()
				return HillCourse.isInTerrace(course, across, distance, TRUCK_CLEARANCE)
					or HillCourse.isInBed(course, across, distance, TRUCK_CLEARANCE)
					or island ~= nil
						and Vector2.new(across, distance - island.Distance).Magnitude < island.Reach + TRUCK_CLEARANCE
			end)
		end,
		IsLost = function(position)
			return position.Y < -20 or HillLayout.isInForest(position)
		end,
	})
end

-- The map is up before anybody has joined, so it may turn out to be the wrong kind.
local function fitMapToPlayers()
	local isSomebodyKnown = false
	for _, player in Players:GetPlayers() do
		isSomebodyKnown = isSomebodyKnown or player:GetAttribute("Guide") ~= nil
	end
	if isSomebodyKnown and findBeginnerMap() ~= beginnerMap then
		prepareMap()
	end
end

--[[
	Waits for the ring to fill and its countdown to run out, then returns who is
	inside. The countdown stops when everybody steps out.
]]
local function gatherPlayersAsync(): { Player }
	while true do
		RoundServerService:SetPhase("Waiting")
		fitMapToPlayers()
		while #getQueued() == 0 do
			fitMapToPlayers()
			task.wait(TICK_SECONDS)
		end
		local endsAt = math.huge
		while #getQueued() > 0 do
			local queued = getQueued()
			local longest = QueueRules.getCountdown(
				#queued,
				#HubServerService:GetInHub(),
				#getVeterans(queued) < #queued
			)
			if endsAt - os.clock() > longest then
				endsAt = os.clock() + longest
				RoundServerService:SetPhase("Countdown", longest)
			elseif os.clock() >= endsAt then
				return getQueued()
			end
			task.wait(TICK_SECONDS)
		end
	end
end

local function runRoundsAsync()
	while true do
		local players = gatherPlayersAsync()
		roundNumber += 1
		playRoundAsync(players)
		advanceBeginners()
		clearMatch()
		for _, player in Players:GetPlayers() do
			local activity = player:GetAttribute("Activity")
			player:SetAttribute("Side", nil)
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
	if not isMatchOn() or isDriverReturning or BossFight.isWon() then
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
			returning:SetAttribute("Side", "Driver")
			if BossFight.isWon() then
				HubServerService:SetActivity(returning, "Watching")
				return
			end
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
		if BossFight.isAwake() then
			task.spawn(sendDriverBackAsync)
		else
			RoundServerService:Finish("DriverDefeated")
		end
	end)
	RunnerServerService:OnDowned(onDowned)
	VehicleServerService:SetSeatKeeper(holdDriver)
	BossFight.watch(function()
		retireDriver()
		-- Only the prize is left to take, and it lands where the golden orb was.
		PickupServerService:Clear()
	end)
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

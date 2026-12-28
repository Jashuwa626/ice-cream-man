--!strict

-- The first four are done with somebody, the other two alone.
export type Activity = "Wave" | "Dance" | "Hop" | "Circle" | "Stroll" | "LookAround"
export type Gesture = "Wave" | "Dance" | "Hop" | "Circle" | "Cheer" | "Laugh"

type Body = { Humanoid: Humanoid, Root: BasePart, Animator: Animator }

type WarmupData = {
	Activity: Activity?, -- what it started itself, nil while it rests or answers
	Friend: BasePart?, -- who it is busy with
	_Body: Body,
	_Favorite: Activity,
	_Home: Vector3,
	_Random: Random,
	_IsApproaching: boolean,
	_EndsAt: number,
	_BeatAt: number, -- when it next moves within the activity
	_Beats: number,
	_AnswersAt: number?,
	_Answer: Gesture?,
	_GreetsAt: number, -- when it is ready to react to a player again
	_LooksAt: Vector3?,
	_Emote: AnimationTrack?,
}

local BotWarmup = {}
BotWarmup.__index = BotWarmup

export type BotWarmup = typeof(setmetatable({} :: WarmupData, BotWarmup))

export type Person = {
	Root: BasePart,
	Humanoid: Humanoid,
	Warmup: BotWarmup?, -- nil for a real player
}

const ACTIVITIES: { Activity } = { "Wave", "Dance", "Hop", "Circle", "Stroll", "LookAround" }
const TOGETHER: { [Activity]: boolean? } = { Wave = true, Dance = true, Hop = true, Circle = true }
-- What somebody does back, never the same thing.
const ANSWERS: { [Gesture]: { Gesture } } = {
	Wave = { "Hop", "Cheer", "Dance" },
	Dance = { "Cheer", "Hop", "Laugh" },
	Hop = { "Laugh", "Wave", "Dance" },
	Circle = { "Laugh", "Hop", "Cheer" },
	Cheer = { "Wave" },
	Laugh = { "Wave" },
}
const FAVORITE_CHANCE = 0.5
const ALONE_CHANCE = 0.2
const PLAYER_CHANCE = 0.55
const TALK_DISTANCE = 5.5
const APPROACH_SECONDS = 2.6
const GESTURE_SECONDS = NumberRange.new(1.5, 2.6)
const ALONE_SECONDS = NumberRange.new(0.8, 1.7)
const REST_SECONDS = NumberRange.new(0.1, 0.8)
const REPLY_SECONDS = NumberRange.new(0.3, 0.8)
-- A player this close who jumps or walks up gets an answer.
const JUMP_DISTANCE = 18
const NEAR_DISTANCE = 8
const GREET_AGAIN_SECONDS = 2.5
const TURN_SPEED = 9 -- of the remaining angle, a second
-- The box runners wait in, inside the ring of posts around the spawn pad.
const ROOM = Vector3.new(17, 0, 7)
-- Roblox's own emotes, which every game may play.
const EMOTES: { [Gesture]: { string }? } = {
	Wave = { "rbxassetid://507770239" },
	Dance = {
		"rbxassetid://507771019",
		"rbxassetid://507776043",
		"rbxassetid://507777268",
	},
	Cheer = { "rbxassetid://507770677" },
	Laugh = { "rbxassetid://507770818" },
}

local Module = {}

local function draw(range: NumberRange, random: Random): number
	return random:NextNumber(range.Min, range.Max)
end

local function getFlat(offset: Vector3): Vector3
	return offset * Vector3.new(1, 0, 1)
end

--[[
	Picks what a waiting bot starts next: often its favorite, and never something
	another bot is already doing. Without company it can only be alone.
]]
function Module.pickActivity(
	favorite: Activity,
	taken: { [Activity]: boolean? },
	hasCompany: boolean,
	random: Random
): Activity
	local wantsCompany = hasCompany and random:NextNumber() > ALONE_CHANCE
	if wantsCompany and not taken[favorite] and random:NextNumber() < FAVORITE_CHANCE then
		return favorite
	end
	local free: { Activity } = {}
	for _, name in ACTIVITIES do
		local activity: Activity = name :: Activity
		if not taken[activity] and (TOGETHER[activity] == true) == wantsCompany then
			table.insert(free, activity)
		end
	end
	if #free > 0 then
		return free[random:NextInteger(1, #free)]
	end
	return "LookAround"
end

--[[
	Picks what somebody does back.
]]
function Module.pickAnswer(gesture: Gesture, random: Random): Gesture
	local answers = ANSWERS[gesture]
	return answers[random:NextInteger(1, #answers)]
end

--[[
	Deals favorites from a shuffled deck, so no two bots share one until every
	shared activity has been dealt.
]]
function Module.drawFavorite(deck: { Activity }, random: Random): Activity
	if #deck == 0 then
		for _, name in ACTIVITIES do
			local activity: Activity = name :: Activity
			if TOGETHER[activity] then
				table.insert(deck, random:NextInteger(1, #deck + 1), activity)
			end
		end
	end
	return table.remove(deck) :: Activity
end

--[[
	Keeps a bot busy with the people around it, the way a waiting player would
	be, until Stop.
]]
function Module.new(body: Body, home: Vector3, favorite: Activity, random: Random): BotWarmup
	return setmetatable(
		{
			Activity = nil,
			Friend = nil,
			_Body = body,
			_Favorite = favorite,
			_Home = home,
			_Random = random,
			_IsApproaching = false,
			_EndsAt = os.clock() + random:NextNumber(0, 1.2),
			_BeatAt = math.huge,
			_Beats = 0,
			_AnswersAt = nil,
			_Answer = nil,
			_GreetsAt = 0,
			_LooksAt = nil,
			_Emote = nil,
		} :: WarmupData,
		BotWarmup
	)
end

function BotWarmup._WalkTo(self: BotWarmup, spot: Vector3)
	local offset = spot - self._Home
	local across = math.clamp(offset.X, -ROOM.X, ROOM.X)
	local along = math.clamp(offset.Z, -ROOM.Z, ROOM.Z)
	self._Body.Humanoid:MoveTo(self._Home + Vector3.new(across, 0, along))
end

function BotWarmup._Halt(self: BotWarmup)
	self._Body.Humanoid:MoveTo(self._Body.Root.Position)
end

function BotWarmup._StopEmote(self: BotWarmup)
	if self._Emote then
		self._Emote:Stop(0.2)
		self._Emote = nil
	end
end

function BotWarmup._Rest(self: BotWarmup, now: number)
	self:Stop()
	self._EndsAt = now + draw(REST_SECONDS, self._Random)
end

-- Starts a gesture toward the friend, for long enough to be seen.
function BotWarmup._Gesture(self: BotWarmup, gesture: Gesture, now: number)
	self:_StopEmote()
	self._EndsAt = now + draw(GESTURE_SECONDS, self._Random)
	self._BeatAt = if gesture == "Hop" or gesture == "Circle" then now else math.huge
	self._Beats = 0
	local emotes = EMOTES[gesture]
	if emotes then
		self:_Halt()
		local animation = Instance.new("Animation")
		animation.AnimationId = emotes[self._Random:NextInteger(1, #emotes)]
		local track = self._Body.Animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0.2)
		self._Emote = track
	end
end

--[[
	Tells a bot that somebody is on the way over, so it stops and looks at them.
	Returns false when it is busy already.
]]
function BotWarmup.Meet(self: BotWarmup, visitor: BasePart): boolean
	if self.Friend or self.Activity then
		return false
	end
	self.Friend = visitor
	self._EndsAt = os.clock() + APPROACH_SECONDS + 0.5
	self:_Halt()
	return true
end

--[[
	Shows a bot a gesture, which it answers after a moment.
]]
function BotWarmup.Receive(self: BotWarmup, gesture: Gesture)
	local now = os.clock()
	self._AnswersAt = now + draw(REPLY_SECONDS, self._Random)
	self._Answer = Module.pickAnswer(gesture, self._Random)
	self._EndsAt = now + 2
end

function BotWarmup._FindFriend(self: BotWarmup, people: { Person }): Person?
	local busy: { [BasePart]: boolean? } = {}
	for _, person in people do
		local warmup = person.Warmup
		if warmup and warmup.Friend then
			busy[warmup.Friend] = true
		end
	end
	local players: { Person } = {}
	local bots: { Person } = {}
	for _, person in people do
		local warmup = person.Warmup
		if person.Root == self._Body.Root or busy[person.Root] then
			continue
		elseif not warmup then
			table.insert(players, person)
		elseif not warmup.Friend and not warmup.Activity then
			table.insert(bots, person)
		end
	end
	local wantsPlayer = #bots == 0 or self._Random:NextNumber() < PLAYER_CHANCE
	local choices = if #players > 0 and wantsPlayer then players else bots
	return if #choices > 0 then choices[self._Random:NextInteger(1, #choices)] else nil
end

-- A player who jumps nearby or walks up gets a hop or a wave, from one bot.
function BotWarmup._ReactToPlayers(self: BotWarmup, people: { Person }, now: number)
	if self.Friend or self.Activity or now < self._GreetsAt then
		return
	end
	for _, person in people do
		if person.Warmup then
			continue
		end
		for _, other in people do
			if other.Warmup and other.Warmup.Friend == person.Root then
				return
			end
		end
		local distance = getFlat(person.Root.Position - self._Body.Root.Position).Magnitude
		local velocity = person.Root.AssemblyLinearVelocity
		local isJumping = velocity.Y > 12 and distance < JUMP_DISTANCE
		local isComing = getFlat(velocity).Magnitude > 4 and distance < NEAR_DISTANCE
		if isJumping or isComing then
			self.Friend = person.Root
			self._GreetsAt = now + GREET_AGAIN_SECONDS
			self._AnswersAt = now + draw(REPLY_SECONDS, self._Random) / 2
			self._Answer = if isJumping then "Hop" else "Wave"
			self._EndsAt = now + 2
			return
		end
	end
end

function BotWarmup._Begin(self: BotWarmup, activity: Activity, friend: Person?, now: number)
	self.Activity = activity
	if friend and TOGETHER[activity] then
		self.Friend = friend.Root
		self._IsApproaching = true
		self._EndsAt = now + APPROACH_SECONDS
		if friend.Warmup then
			friend.Warmup:Meet(self._Body.Root)
		end
		return
	end
	self._EndsAt = now + draw(ALONE_SECONDS, self._Random)
	self._BeatAt = now
end

function BotWarmup._Approach(self: BotWarmup, friend: BasePart, people: { Person }, now: number)
	local offset = getFlat(self._Body.Root.Position - friend.Position)
	if offset.Magnitude > TALK_DISTANCE then
		self:_WalkTo(friend.Position + offset.Unit * (TALK_DISTANCE - 1.2))
		return
	end
	self._IsApproaching = false
	self:_Halt()
	local gesture: Gesture = (self.Activity :: any) :: Gesture
	self:_Gesture(gesture, now)
	for _, person in people do
		if person.Root == friend and person.Warmup then
			person.Warmup:Receive(gesture)
		end
	end
end

function BotWarmup._DoBeat(self: BotWarmup, now: number)
	local random = self._Random
	local position = self._Body.Root.Position
	local friend = self.Friend
	self._Beats += 1
	if self.Activity == "Circle" and friend then
		local offset = getFlat(position - friend.Position)
		local ahead = CFrame.Angles(0, 1, 0) * (offset.Unit * TALK_DISTANCE)
		self:_WalkTo(friend.Position + ahead)
		self._BeatAt = now + 0.25
	elseif friend then
		self._Body.Humanoid.Jump = true
		self._BeatAt = now + random:NextNumber(0.75, 1.2)
	elseif self.Activity == "Stroll" then
		self:_WalkTo(position + Vector3.new(random:NextNumber(-9, 9), 0, random:NextNumber(-5, 5)))
		self._BeatAt = math.huge
	else
		local angle = random:NextNumber(-1.2, 1.2)
		self._LooksAt = position
			+ CFrame.Angles(0, angle, 0) * self._Body.Root.CFrame.LookVector * 9
		self._BeatAt = now + random:NextNumber(0.5, 0.9)
	end
end

--[[
	Carries on with what it is doing, answers whoever is with it, or finds
	somebody new.
]]
function BotWarmup.Update(self: BotWarmup, people: { Person }, taken: { [Activity]: boolean? })
	local now = os.clock()
	self:_ReactToPlayers(people, now)
	local friend = self.Friend
	if friend and not friend.Parent then
		self:_Rest(now)
		return
	end
	if self._AnswersAt and self._Answer and now >= self._AnswersAt then
		self._AnswersAt = nil
		self:_Gesture(self._Answer, now)
	end
	if now >= self._EndsAt then
		if self.Activity or friend then
			self:_Rest(now)
			return
		end
		local company = self:_FindFriend(people)
		local activity: Activity =
			Module.pickActivity(self._Favorite, taken, company ~= nil, self._Random)
		self:_Begin(activity, company, now)
	elseif self._IsApproaching and friend then
		self:_Approach(friend, people, now)
	end
	if now >= self._BeatAt then
		self:_DoBeat(now)
	end
end

--[[
	Turns the body toward whoever it is with. Run it every frame, or the turns
	look choppy.
]]
function BotWarmup.Turn(self: BotWarmup, deltaTime: number)
	local root = self._Body.Root
	local target = if self.Friend then self.Friend.Position else self._LooksAt
	if not target or getFlat(root.AssemblyLinearVelocity).Magnitude > 2 then
		return
	end
	local offset = getFlat(target - root.Position)
	if offset.Magnitude > 0.5 then
		local facing = CFrame.lookAlong(root.Position, offset)
		root.CFrame = root.CFrame:Lerp(facing, math.min(deltaTime * TURN_SPEED, 1))
	end
end

--[[
	Ends whatever it is doing, so it can run.
]]
function BotWarmup.Stop(self: BotWarmup)
	self.Activity = nil
	self.Friend = nil
	self._IsApproaching = false
	self._AnswersAt = nil
	self._Answer = nil
	self._LooksAt = nil
	self._BeatAt = math.huge
	self:_StopEmote()
	self:_Halt()
end

return Module

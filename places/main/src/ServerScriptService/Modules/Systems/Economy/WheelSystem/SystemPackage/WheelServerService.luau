--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)
const WheelRules = require("./WheelRules")

local Module = {}

local spinsUntil: { [Player]: number? } = {}
local random = Random.new()

local function takeSpin(player: Player): boolean
	local now = os.time()
	if WheelRules.getWait(WalletServerService:GetMark(player, WheelRules.TimeMark), now) <= 0 then
		WalletServerService:SetMark(player, WheelRules.TimeMark, now)
		return true
	end
	local used = WalletServerService:GetMark(player, WheelRules.UsedMark) or 0
	if
		WheelRules.getSaved(WalletServerService:GetMark(player, WheelRules.EarnedMark), used) < 1
	then
		return false
	end
	WalletServerService:SetMark(player, WheelRules.UsedMark, used + 1)
	return true
end

--[[
	Spins the wheel if the player has a spin. The coins are theirs at once, so
	leaving early loses nothing.
]]
function Module:Spin(player: Player)
	-- Before the save arrives, nobody knows how many spins there are.
	if not WalletServerService:IsLoaded(player) or os.clock() < (spinsUntil[player] or 0) then
		return
	end
	if not takeSpin(player) then
		return
	end
	spinsUntil[player] = os.clock() + WheelRules.SpinSeconds
	local slice = random:NextInteger(1, #WheelRules.Slices)
	ReplicatedStorage.Remotes.Wheel:FireClient(player, slice)
	WalletServerService:AddQuietly(player, WheelRules.Slices[slice])
	WalletServerService:Save(player)
end

--[[
	Adds a spin for a finished game.
]]
function Module:Earn(player: Player)
	local earned = WalletServerService:GetMark(player, WheelRules.EarnedMark) or 0
	local used = WalletServerService:GetMark(player, WheelRules.UsedMark)
	if WalletServerService:IsLoaded(player) and WheelRules.canEarn(earned, used) then
		WalletServerService:SetMark(player, WheelRules.EarnedMark, earned + 1)
	end
end

function Module:Forget(player: Player)
	spinsUntil[player] = nil
end

return Module

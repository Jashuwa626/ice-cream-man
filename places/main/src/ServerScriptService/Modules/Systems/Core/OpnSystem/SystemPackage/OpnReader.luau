--!strict

--[[
	Reads another game's save. Roblox keeps the saves of each experience apart, so
	this goes through Open Cloud, with a key that can only read.
]]

const HttpService = game:GetService("HttpService")

const OpnGames = require("./OpnGames")

-- The experience secret that holds the key. tools/opn/README.md says how to make it.
const SECRET_NAME = "OPN_READ_KEY"
const HOST = "https://apis.roblox.com/cloud/v2/universes"

local Module = {}

local key: Secret? = nil

--[[
	Returns whether this server has the key.
]]
function Module.loadKey(): boolean
	-- Throws when the experience has no such secret, and always in Studio.
	local hasKey, secret = pcall(function(): Secret
		return HttpService:GetSecret(SECRET_NAME)
	end)
	key = if hasKey then secret else nil
	return hasKey
end

function Module.getUrl(
	entry: OpnGames.Game,
	environment: OpnGames.Environment,
	userId: number
): string
	local universeId = OpnGames.getUniverseId(entry, environment)
	local store = HttpService:UrlEncode(entry.Store)
	local saveKey = HttpService:UrlEncode(entry.KeyPrefix .. userId)
	return string.format("%s/%d/data-stores/%s/entries/%s", HOST, universeId, store, saveKey)
end

--[[
	Returns whether an answer could be read, and the save in it. A player who never
	played that game has none.
]]
function Module.parse(statusCode: number, body: string): (boolean, unknown)
	if statusCode == 404 then
		return true, nil
	elseif statusCode ~= 200 then
		return false, nil
	end
	-- Throws on a body that was cut short.
	local isJson, decoded = pcall(function(): any
		return HttpService:JSONDecode(body)
	end)
	if not isJson or typeof(decoded) ~= "table" then
		return false, nil
	end
	return true, decoded.value
end

function Module.readAsync(
	entry: OpnGames.Game,
	environment: OpnGames.Environment,
	userId: number
): (boolean, unknown)
	if not key then
		return false, nil
	end
	-- Throws when the request can't be sent or takes too long.
	local wasSent, response = pcall(function()
		return HttpService:RequestAsync({
			Url = Module.getUrl(entry, environment, userId),
			Method = "GET",
			Headers = { ["x-api-key"] = key } :: any,
		})
	end)
	if not wasSent then
		warn(`Couldn't ask {entry.Id} for its coins: {response}`)
		return false, nil
	end
	local hasRead, save = Module.parse(response.StatusCode, response.Body)
	if not hasRead then
		warn(`{entry.Id} didn't give its coins: {response.StatusCode}`)
	end
	return hasRead, save
end

return Module

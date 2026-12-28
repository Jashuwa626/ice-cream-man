--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const SettingsRules = require("./SettingsRules")

export type Settings = SettingsRules.Settings

const SEND_SECONDS = 1

local Module = {}

local settings = SettingsRules.read(nil)
local handlers: { (settings: Settings) -> () } = {}
local isSending = false

local function apply(newSettings: Settings)
	settings = newSettings
	for _, handler in handlers do
		handler(newSettings)
	end
end

function Module:Get(): Settings
	return settings
end

--[[
	Calls a handler now and after every change.
]]
function Module:Observe(handler: (settings: Settings) -> ())
	table.insert(handlers, handler)
	handler(settings)
end

--[[
	Changes some settings here at once, and has the server save them.
]]
function Module:Change(change: { [string]: number | boolean | string })
	local merged: { [string]: unknown } = table.clone(settings :: any)
	for name, value in change do
		merged[name] = value
	end
	apply(SettingsRules.read(merged))
	-- A run of quick taps goes out as one message.
	if not isSending then
		isSending = true
		task.delay(SEND_SECONDS, function()
			isSending = false
			ReplicatedStorage.Remotes.Settings:FireServer(settings)
		end)
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.Settings.OnClientEvent:Connect(function(saved: Settings)
		apply(SettingsRules.read(saved))
	end)
end

return Module

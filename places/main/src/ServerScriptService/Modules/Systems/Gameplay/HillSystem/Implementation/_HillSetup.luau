--!strict

const CollisionGroups = require("@game/ServerScriptService/Modules/Utilities/CollisionGroups")

local Module = {}

function Module:Init()
	CollisionGroups.register()
end

return Module

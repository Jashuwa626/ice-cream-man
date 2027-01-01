--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const SoundCatalog = require("@game/ServerScriptService/Modules/Utilities/SoundCatalog")

describe("SoundCatalog", function()
	it("plays only a slice of the file that holds all of the game's own sounds", function()
		local packedFile = SoundCatalog.Step.Id
		local wrong = {}
		for name, entry in SoundCatalog do
			local regions = entry.Regions
			local hasRegion = entry.Region ~= nil or (regions ~= nil and #regions == 3)
			if entry.Id == packedFile and not hasRegion then
				table.insert(wrong, name)
			end
		end

		expect(wrong).toEqual({})
	end)
end)

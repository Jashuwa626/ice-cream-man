--!strict
const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const EquippedItems = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/Implementation/EquippedItems"
)

local function getEquippedId(player: Instance, kind: string): string?
	local item = EquippedItems.getEquipped(player, kind)
	return if item then item.Id else nil
end

describe("EquippedItems", function()
	it("gives a new player the free van and nothing else", function()
		local player = Instance.new("Folder")

		expect(getEquippedId(player, "Truck")).toBe("IceCreamVan")
		expect(getEquippedId(player, "Pet")).toBeNil()
		expect(getEquippedId(player, "Gadget")).toBeNil()
		expect(getEquippedId(player, "Move")).toBeNil()
	end)

	it("shows a bought move as equipped from then on", function()
		local player = Instance.new("Folder")

		player:SetAttribute("Owns_DodgeRoll", true)

		expect(getEquippedId(player, "Move")).toBe("DodgeRoll")
	end)
end)

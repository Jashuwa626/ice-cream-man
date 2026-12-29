--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BossRules =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossRules")
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const WeaponCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponCatalog"
)

const TRUCK_HEALTH = 100

describe("WeaponCatalog", function()
	it("has no attack that ends a boss or a truck by itself", function()
		-- The weakest boss: one runner, on a straight road.
		local easiest = HillCourse.getChallenge(HillCourse.get("SunnyPier"), 540)
		local bossHealth = BossRules.getHealth(1, easiest)

		local tooStrong = {}
		for _, weapon in WeaponCatalog.Weapons do
			for name, attack in weapon.Attacks do
				for _, variant in attack.Variants do
					local boss, truck = 0, 0
					for _, shot in variant.Shots do
						boss += shot.BossDamage
						truck += shot.TruckDamage
					end
					if boss >= bossHealth / 2 or truck >= TRUCK_HEALTH then
						table.insert(tooStrong, `{weapon.Id} {name}`)
					end
				end
			end
		end

		expect(tooStrong).toEqual({})
	end)

	it("sells every weapon, and keeps all of them out of mystery boxes", function()
		local wrong = {}
		for _, weapon in WeaponCatalog.Weapons do
			local item = LoadoutCatalog.find(weapon.Id)
			if not item or item.Kind ~= "Weapon" or not item.Price or item.Rarity then
				table.insert(wrong, weapon.Id)
			end
		end

		expect(wrong).toEqual({})
	end)

	it("only makes an arrow stick when the bow is drawn all the way", function()
		local bow = WeaponCatalog.find("ThunderBow") :: WeaponCatalog.Weapon
		local arrow = bow.Attacks["Basic" :: WeaponCatalog.AttackName].Variants[1].Shots[1]

		local early = WeaponCatalog.weaken(arrow, 0.5)
		local full = WeaponCatalog.weaken(arrow, 1)

		expect(early.FuseSeconds).toBeNil()
		expect(early.BossDamage).toBeLessThan(arrow.BossDamage)
		expect(full.FuseSeconds).toBe(arrow.FuseSeconds)
		expect(full.BossDamage).toBeCloseTo(arrow.BossDamage)
	end)
end)

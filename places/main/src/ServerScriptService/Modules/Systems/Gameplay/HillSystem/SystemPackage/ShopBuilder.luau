--!strict

const HavenShell = require("./HavenShell")
const HillLayout = require("./HillLayout")
const HillTypes = require("./HillTypes")
const HutTrimBuilder = require("./HutTrimBuilder")
const ShopInteriorBuilder = require("./ShopInteriorBuilder")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

type HillTheme = HillTypes.HillTheme

local Module = {}

--[[
	Builds a shop runners can hide in, with a door too narrow for a truck and
	windows to watch the road through.
]]
function Module.build(parent: Instance, cubby: HillLayout.Cubby, theme: HillTheme)
	local front = HillLayout.getShopFront(cubby)
	local wallColor = theme.HutWalls[(cubby.Index - 1) % #theme.HutWalls + 1]
	local accent = theme.HutScoops[(cubby.Index - 1) % #theme.HutScoops + 1]
	local shop = theme.Shops[(cubby.Index - 1) % #theme.Shops + 1]

	HavenShell.buildRoom(parent, cubby, {
		WallColor = wallColor,
		FloorColor = theme.HutFloor.Color,
		GlassColor = theme.HutGlass,
		SecretColor = wallColor:Lerp(theme.Sauce, 0.14),
		ExitColor = if cubby.HasSecretRoom then accent else nil,
	})
	for _, side in { -1, 1 } do
		for _, height in { HavenShell.SillHeight, HavenShell.WindowTop } do
			Trim.strip(
				parent,
				front,
				Vector2.new(side * (HillLayout.DoorWidth + HavenShell.PanelWidth) / 2, height),
				Vector3.new(HavenShell.PanelWidth - 0.6, 0.5, 0.8),
				theme.Door.Color
			)
		end
	end

	local exitSide = math.sign(HillLayout.getBackExitX(cubby))
	ShopInteriorBuilder.furnish(
		parent,
		front,
		shop.Kind,
		accent,
		exitSide,
		cubby.HasBackExit and not cubby.HasSecretRoom,
		theme
	)
	HutTrimBuilder.dress(parent, front, HavenShell.WallHeight, cubby.Index, theme)
	-- Out past the roof's edge, where the scoop can't drip over it.
	Trim.sign(
		parent,
		front * CFrame.new(0, 0, -3),
		Vector2.new(0, HavenShell.WallHeight + 1.4),
		Vector2.new(13, 2.6),
		shop.Name,
		accent,
		theme.Door.Color
	)
end

return Module

--!strict

-- Far off and far below, so from either place the other sits behind the
-- scenery. The project lowers FallenPartsDestroyHeight to match.
const CENTER = Vector3.new(0, -1500, 14000)

local Module = {}

Module.Center = CENTER
Module.RingRadius = 13
Module.RingHeight = 320
Module.PlazaRadius = 86
-- About three seconds from the ring at hub walking speed.
Module.Spawn = CFrame.lookAlong(CENTER + Vector3.new(0, 3, 54), -Vector3.zAxis)

-- Both rows flank the walk to the ring, so new players pass them.
Module.TruckStands = {
	CENTER + Vector3.new(-44, 0, 22),
	CENTER + Vector3.new(-54, 0, -6),
	CENTER + Vector3.new(-44, 0, -34),
	CENTER + Vector3.new(-64, 0, -46),
	CENTER + Vector3.new(-73, 0, 12),
	CENTER + Vector3.new(-73, 0, -20),
	CENTER + Vector3.new(-64, 0, 42),
	CENTER + Vector3.new(-42, 0, 62),
}
Module.PetStands = {
	CENTER + Vector3.new(40, 0, 30),
	CENTER + Vector3.new(50, 0, 14),
	CENTER + Vector3.new(54, 0, -4),
	CENTER + Vector3.new(50, 0, -22),
	CENTER + Vector3.new(40, 0, -38),
	-- The rarest ones stand in a second row, behind the first.
	CENTER + Vector3.new(66, 0, 22),
	CENTER + Vector3.new(69, 0, 4),
	CENTER + Vector3.new(66, 0, -14),
}
Module.GadgetStands = {
	CENTER + Vector3.new(0, 0, -58),
	CENTER + Vector3.new(-16, 0, -54),
	CENTER + Vector3.new(16, 0, -54),
}
-- In a second row, behind the gadgets.
Module.WeaponStands = {
	CENTER + Vector3.new(-14, 0, -71),
	CENTER + Vector3.new(0, 0, -75),
	CENTER + Vector3.new(14, 0, -71),
}
-- By the walk to the ring, across from the guide.
Module.MoveStands = {
	CENTER + Vector3.new(20, 0, 40),
}

Module.SuitStands = {
	CENTER + Vector3.new(31, 0, 45),
}

-- Beside the ring as seen from the spawn, so its glow does not hide it.
Module.WatchScreen = CFrame.lookAlong(CENTER + Vector3.new(50, 0, -68), Vector3.new(-50, 0, 90))
-- Across the ring from the watch screen.
Module.Leaderboards = CFrame.lookAlong(CENTER + Vector3.new(-50, 0, -68), Vector3.new(50, 0, 90))
Module.InviteStand = CENTER + Vector3.new(-31, 0, 47)
-- Near the spawn, to the left of the quest board so it hides nothing.
Module.GuideStand = CENTER + Vector3.new(-20, 0, 42)
-- One on each side of the ring, clear of the walk to it and of the boards behind.
Module.QuestStand = CFrame.lookAlong(CENTER + Vector3.new(-31, 0, 7), Vector3.new(31, 0, 40))
Module.BigButton = CENTER + Vector3.new(31, 0, 7)
Module.BoxStand = CENTER + Vector3.new(29, 0, -16)

--[[
	Whether a position is inside the glowing ring.
]]
function Module.isInRing(position: Vector3): boolean
	local offset = (position - CENTER) * Vector3.new(1, 0, 1)
	return offset.Magnitude <= Module.RingRadius and math.abs(position.Y - CENTER.Y) < 40
end

return Module

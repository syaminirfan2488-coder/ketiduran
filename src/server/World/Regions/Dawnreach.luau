--[[
	Dawnreach Isle - starting island (levels 1-9)
	Fishing village, western bandit bluff, crab beaches, lighthouse (hidden
	shard on top, reached by the outer stair), a hidden cove behind a
	waterfall, a shipwreck and the Rotting Grove boss arena.
]]

local Builder = require(script.Parent.Parent.Builder)

local C3 = Color3.fromRGB
local M = Enum.Material

return function(region, rng)
	local C = region.Center
	local function at(x, z, y)
		return Vector3.new(C.X + x, y or C.Y, C.Z + z)
	end
	local top = 6
	local anchors = {}

	-- Terrain ------------------------------------------------------------
	Builder.Island(C, region.Radius, top, M.Grass, M.Sand)
	Builder.Hills(C, region.Radius, top, 14, 14, 26, M.Grass, rng, {
		{ P = at(-40, 40), R = 70 }, { P = at(-30, -175), R = 55 }, { P = at(95, -50), R = 40 }, { P = at(140, 130), R = 35 },
	})
	-- Western bluff (bandit camp) is a raised plateau
	Builder.Hill(at(-150, -95, top - 20), 48, M.Rock)
	Builder.Flatten(at(-120, -85), 40, top + 10, M.Grass)
	-- village and boss grove stay flat
	Builder.Flatten(at(-40, 40), 62, top + 0.5, M.Grass)
	Builder.Flatten(at(-30, -175), 46, top, M.Mud)
	-- cove cliffs + pool
	Builder.Hill(at(-205, 70, top), 30, M.Rock)
	Builder.Pit(at(-178, 70, top), 12, 5)
	workspace.Terrain:FillCylinder(CFrame.new(C.X - 178, top - 3, C.Z + 70), 3, 11, M.Water)

	-- Village --------------------------------------------------------------
	local palette = { Wall = C3(235, 225, 200), Roof = C3(70, 110, 160), Trim = C3(110, 80, 55) }
	local houses = {
		{ -75, 15, 0.3 }, { -70, 75, 2.6 }, { -10, 80, 3.4 }, { 5, 10, -0.4 }, { -40, -5, 0.1 },
	}
	for _, h in ipairs(houses) do
		local pos = Builder.OnGround(at(h[1], h[2]))
		Builder.House(pos, h[3], Vector3.new(16, 11, 14), palette)
	end
	Builder.Campfire(Builder.OnGround(at(-30, 45)))
	for _, p in ipairs({ { -55, 30 }, { -20, 60 }, { -10, 30 }, { -60, 60 } }) do
		Builder.Lamp(Builder.OnGround(at(p[1], p[2])), C3(255, 210, 140), 10)
	end
	for i = 1, 8 do
		Builder.Crate(Builder.OnGround(at(-60 + rng:NextNumber(-6, 6), 55 + rng:NextNumber(-6, 6))), rng:NextNumber(2, 3.2), rng)
	end
	-- Docks east of the village
	local dockStart = Builder.OnGround(at(70, 100))
	Builder.Part({ Name = "Dock", Size = Vector3.new(10, 1.2, 50), Color = C3(130, 95, 65), Material = M.WoodPlanks,
		CFrame = CFrame.new(dockStart.X + 10, 3, dockStart.Z + 25) * CFrame.Angles(0, math.rad(-30), 0) })
	Builder.Barrel(Builder.OnGround(at(82, 92)))
	Builder.Barrel(Builder.OnGround(at(86, 96)))

	-- Bandit bluff camp ------------------------------------------------------
	local camp = Builder.OnGround(at(-115, -80))
	Builder.Campfire(camp)
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.4
		local p = Builder.OnGround(camp + Vector3.new(math.cos(a) * 14, 0, math.sin(a) * 14))
		Builder.Wedge({ Name = "Tent", Size = Vector3.new(8, 6, 8), Color = C3(150, 60, 50), Material = M.Fabric,
			CFrame = CFrame.new(p + Vector3.new(0, 3, 0)) * CFrame.Angles(0, a, 0) })
	end
	Builder.Banner(Builder.OnGround(at(-95, -70)), C3(170, 40, 40), 14)
	Builder.Rocks(at(-130, -90), 45, 18, 4, 10, C3(120, 115, 110), M.Slate, rng)

	-- Crab beach + wreck ---------------------------------------------------------
	Builder.Rocks(at(95, -50), 40, 14, 3, 7, C3(140, 130, 115), M.Rock, rng)
	local wreck = Builder.OnGround(at(142, 140))
	Builder.Part({ Name = "Hull", Size = Vector3.new(14, 8, 40), Color = C3(90, 65, 45), Material = M.WoodPlanks,
		CFrame = CFrame.new(wreck + Vector3.new(0, 3, 0)) * CFrame.Angles(math.rad(8), math.rad(35), math.rad(18)) })
	Builder.Part({ Name = "Mast", Size = Vector3.new(1.5, 30, 1.5), Color = C3(80, 60, 45), Material = M.Wood,
		CFrame = CFrame.new(wreck + Vector3.new(4, 12, -6)) * CFrame.Angles(math.rad(35), 0, math.rad(20)) })
	Builder.Part({ Name = "HoldFloor", Size = Vector3.new(10, 1, 12), Color = C3(100, 75, 50), Material = M.WoodPlanks,
		CFrame = CFrame.new(wreck + Vector3.new(0, 0.5, 0)) })

	-- Lighthouse (hidden shard on top) ---------------------------------------
	local lh = Builder.OnGround(at(158, -14))
	Builder.Hill(lh - Vector3.new(0, 12, 0), 18, M.Rock)
	lh = Builder.OnGround(at(158, -14))
	Builder.Tower(lh, 46, 6, C3(235, 235, 235), M.Concrete, C3(200, 50, 50))
	for i = 0, 3 do
		Builder.Deco({ Name = "Stripe", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 12.2, 12.2), Color = C3(200, 50, 50), Material = M.Concrete,
			CFrame = CFrame.new(lh + Vector3.new(0, 8 + i * 10, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	end
	Builder.Part({ Name = "Gallery", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 18, 18), Color = C3(60, 60, 65), Material = M.Metal,
		CFrame = CFrame.new(lh + Vector3.new(0, 47, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	local beacon = Builder.Lamp(lh + Vector3.new(0, 47, 0), C3(255, 240, 180), 3)
	beacon.Size = Vector3.new(3, 3, 3)
	Builder.SpiralSteps(lh, 9.5, lh.Y + 2, lh.Y + 46, C3(120, 110, 100), M.Slate, Vector3.new(5, 1, 4))
	anchors.shard_dawn_1 = lh + Vector3.new(5, 49.5, 0)

	-- Hidden cove behind the falls ----------------------------------------------
	local cliffTop = at(-196, 70, top + 26)
	Builder.Waterfall(cliffTop, at(-186, 70, top - 2), 12)
	Builder.Rocks(at(-185, 70), 20, 8, 4, 8, C3(100, 100, 105), M.Slate, rng)
	Builder.Crystal(Builder.OnGround(at(-178, 74)), C3(120, 200, 255), 3, true)

	-- Rotting Grove (boss arena) ----------------------------------------------
	local grove = Builder.OnGround(at(-30, -175))
	Builder.ArenaRing(grove, region.Boss.Radius + 4, 10, C3(90, 85, 70), M.Slate, 14)
	Builder.Forest(grove, region.Boss.Radius + 22, 14, { "Dead" }, 1.1, 1.6, rng, { { P = grove, R = region.Boss.Radius + 6 } })

	-- Countryside foliage --------------------------------------------------------
	Builder.Forest(C, region.Radius - 20, 70, { "Oak", "Oak", "Pine", "Blossom" }, 0.9, 1.5, rng, {
		{ P = at(-40, 40), R = 65 }, { P = grove, R = 70 }, { P = at(-115, -80), R = 35 }, { P = at(95, -50), R = 35 },
		{ P = at(158, -14), R = 20 }, { P = at(140, 130), R = 30 }, { P = at(40, -120), R = 25 },
	})
	Builder.Forest(at(150, 60), 60, 10, { "Palm" }, 1, 1.3, rng)
	Builder.Rocks(C, region.Radius - 20, 25, 2, 5, C3(130, 130, 125), M.Slate, rng)

	-- Stone bridge to Port Solenne ------------------------------------------------
	Builder.Bridge(at(region.Radius - 10, 0), Vector3.new(500, 0, 0), 18, 9, C3(175, 165, 150), M.Cobblestone)
	return anchors
end

--[[
	Port Solenne - coastal city (levels 8-18)
	Grand plaza with the Radiant Order, merchant streets, a climbable clock
	tower (hidden shard on top), corsair warehouses, the Umbral cult hideout,
	eastern piers (shard beneath) and the Admiral's flagship pier arena.
]]

local Builder = require(script.Parent.Parent.Builder)

local C3 = Color3.fromRGB
local M = Enum.Material

return function(region, rng)
	local C = region.Center
	local function at(x, z, y)
		return Vector3.new(C.X + x, y or C.Y, C.Z + z)
	end
	local top = 8
	local anchors = {}

	Builder.Island(C, region.Radius, top, M.Grass, M.Sand)
	Builder.Flatten(C, 170, top, M.Grass)
	Builder.Hills(C, region.Radius, top, 8, 12, 20, M.Grass, rng, { { P = C, R = 190 } })

	-- Paved city core
	Builder.Part({ Name = "Plaza", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 90, 90), Color = C3(200, 190, 170), Material = M.Cobblestone,
		CFrame = CFrame.new(at(0, 20, top + 0.5)) * CFrame.Angles(0, 0, math.rad(90)) })
	Builder.Part({ Name = "Fountain", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 20, 20), Color = C3(210, 205, 195), Material = M.Marble,
		CFrame = CFrame.new(at(0, 20, top + 2)) * CFrame.Angles(0, 0, math.rad(90)) })
	local water = Builder.Deco({ Name = "FountainWater", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 17, 17), Color = C3(90, 170, 230), Material = M.Glass,
		Transparency = 0.3, CFrame = CFrame.new(at(0, 20, top + 3.4)) * CFrame.Angles(0, 0, math.rad(90)) })
	water.CanCollide = false
	Builder.Part({ Name = "Statue", Size = Vector3.new(3, 12, 3), Color = C3(230, 220, 180), Material = M.Marble, CFrame = CFrame.new(at(0, 20, top + 9.5)) })
	Builder.Crystal(at(0, 20, top + 15.5), C3(255, 220, 120), 3, true)

	-- Streets of houses
	local palettes = {
		{ Wall = C3(240, 230, 205), Roof = C3(190, 80, 60), Trim = C3(120, 90, 60) },
		{ Wall = C3(225, 215, 240), Roof = C3(70, 90, 150), Trim = C3(90, 80, 100) },
		{ Wall = C3(245, 225, 200), Roof = C3(80, 140, 110), Trim = C3(110, 80, 60) },
	}
	local clear = { { P = at(0, 20), R = 55 }, { P = at(0, -62), R = 18 }, { P = at(-62, -58), R = 12 }, { P = at(14, -8), R = 10 } }
	for gx = -150, 150, 38 do
		for gz = -140, 140, 36 do
			local p = at(gx + rng:NextNumber(-4, 4), gz + rng:NextNumber(-4, 4))
			local blocked = false
			for _, c in ipairs(clear) do
				if (Vector3.new(p.X, 0, p.Z) - Vector3.new(c.P.X, 0, c.P.Z)).Magnitude < c.R + 14 then
					blocked = true
				end
			end
			-- keep the main avenues open
			if math.abs(gx) < 12 or math.abs(gz - 20) < 14 then
				blocked = true
			end
			if not blocked and rng:NextNumber() < 0.7 then
				local size = Vector3.new(rng:NextInteger(14, 20), rng:NextInteger(11, 16), rng:NextInteger(12, 18))
				Builder.House(Builder.OnGround(p), math.rad(rng:NextInteger(0, 3) * 90), size, palettes[rng:NextInteger(1, #palettes)])
			end
		end
	end
	for _, p in ipairs({ { 20, 50 }, { -20, 50 }, { 20, -10 }, { -20, -10 }, { 45, 20 }, { -45, 20 }, { 0, 100 }, { 0, -110 } }) do
		Builder.Lamp(Builder.OnGround(at(p[1], p[2])), C3(255, 215, 150), 11)
	end
	-- Market stalls by Odette
	for i = 0, 3 do
		local p = Builder.OnGround(at(56 + i * 8, 34))
		Builder.Part({ Name = "Stall", Size = Vector3.new(6, 1, 4), Color = C3(140, 100, 70), Material = M.WoodPlanks, CFrame = CFrame.new(p + Vector3.new(0, 3, 0)) })
		Builder.Deco({ Name = "Awning", Size = Vector3.new(7, 0.3, 5), Color = ({ C3(200, 60, 60), C3(60, 120, 200), C3(220, 180, 60), C3(80, 160, 90) })[i + 1],
			Material = M.Fabric, CFrame = CFrame.new(p + Vector3.new(0, 7, 0)) * CFrame.Angles(math.rad(10), 0, 0) })
	end
	-- Forge glow by Garrick
	local forge = Builder.OnGround(at(-52, 34))
	Builder.Part({ Name = "Anvil", Size = Vector3.new(3, 2.5, 1.6), Color = C3(60, 60, 65), Material = M.Metal, CFrame = CFrame.new(forge + Vector3.new(0, 1.25, 0)) })
	Builder.Campfire(Builder.OnGround(at(-60, 30)))

	-- Clock tower with exterior climbing stair (shard on top)
	local towerBase = Builder.OnGround(at(0, -62))
	Builder.Part({ Name = "ClockTower", Size = Vector3.new(14, 60, 14), Color = C3(210, 200, 180), Material = M.Brick, CFrame = CFrame.new(towerBase + Vector3.new(0, 30, 0)) })
	Builder.Part({ Name = "ClockRoof", Size = Vector3.new(18, 2, 18), Color = C3(80, 90, 130), Material = M.Slate, CFrame = CFrame.new(towerBase + Vector3.new(0, 61, 0)) })
	for _, face in ipairs({ 0, math.pi / 2, math.pi, -math.pi / 2 }) do
		Builder.Deco({ Name = "ClockFace", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 8, 8), Color = C3(250, 245, 230), Material = M.Neon,
			CFrame = CFrame.new(towerBase + Vector3.new(0, 50, 0)) * CFrame.Angles(0, face, 0) * CFrame.new(0, 0, -7.2) * CFrame.Angles(0, math.rad(90), 0) })
	end
	Builder.SpiralSteps(towerBase, 11.5, towerBase.Y + 2, towerBase.Y + 60, C3(150, 140, 125), M.Slate, Vector3.new(6, 1, 5))
	anchors.shard_sol_1 = towerBase + Vector3.new(0, 63.5, 0)

	-- Corsair warehouses (NE)
	for i = 0, 2 do
		local p = Builder.OnGround(at(150 + i * 28, -140 + (i % 2) * 30))
		Builder.House(p, math.rad(90), Vector3.new(22, 14, 18), { Wall = C3(120, 100, 80), Roof = C3(60, 60, 70), Trim = C3(70, 55, 40), WallMaterial = M.WoodPlanks })
	end
	for i = 1, 14 do
		Builder.Crate(Builder.OnGround(at(175 + rng:NextNumber(-30, 30), -115 + rng:NextNumber(-25, 25))), rng:NextNumber(2.5, 4), rng)
	end
	Builder.Banner(Builder.OnGround(at(190, -95)), C3(40, 60, 150), 14)

	-- Umbral cult hideout (NW) - dark chapel with the shard inside
	local hideout = Builder.OnGround(at(-212, -200))
	Builder.House(hideout, math.rad(45), Vector3.new(26, 18, 26), { Wall = C3(50, 40, 60), Roof = C3(30, 20, 40), Trim = C3(70, 30, 90), WallMaterial = M.Slate })
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		Builder.Crystal(Builder.OnGround(hideout + Vector3.new(math.cos(a) * 22, 0, math.sin(a) * 22)), C3(160, 60, 255), 5, i % 2 == 0)
	end
	Builder.Rocks(at(-170, -125), 35, 10, 3, 7, C3(70, 60, 80), M.Slate, rng)

	-- Eastern piers (shard under the pier at water level)
	for i = 0, 2 do
		local z = -10 + i * 30
		Builder.Part({ Name = "Pier", Size = Vector3.new(60, 1.5, 10), Color = C3(130, 95, 65), Material = M.WoodPlanks,
			CFrame = CFrame.new(at(region.Radius - 15, z, top + 1)) })
		for px = -25, 25, 12.5 do
			Builder.Part({ Name = "PierPost", Size = Vector3.new(1.5, 16, 1.5), Color = C3(90, 70, 50), Material = M.Wood,
				CFrame = CFrame.new(at(region.Radius - 15 + px, z + 4.5, top - 6)) })
		end
	end
	Builder.Part({ Name = "UnderPierLedge", Size = Vector3.new(12, 1, 8), Color = C3(110, 85, 60), Material = M.WoodPlanks, CFrame = CFrame.new(at(225, 30, 1.2)) })
	anchors.shard_sol_2 = at(225, 30, 3.2)

	-- Flagship pier (boss arena) on the south coast
	local arena = at(region.Boss.Offset.X, region.Boss.Offset.Z, top + 0.5)
	Builder.Disc(arena + Vector3.new(0, 0.5, 0), region.Boss.Radius + 8, 3, C3(125, 90, 60), M.WoodPlanks)
	Builder.Part({ Name = "Flagship", Size = Vector3.new(26, 14, 70), Color = C3(70, 40, 35), Material = M.WoodPlanks,
		CFrame = CFrame.new(arena + Vector3.new(0, 2, region.Boss.Radius + 30)) * CFrame.Angles(0, math.rad(90), 0) })
	Builder.Part({ Name = "FlagshipMast", Size = Vector3.new(2, 50, 2), Color = C3(80, 60, 45), Material = M.Wood, CFrame = CFrame.new(arena + Vector3.new(0, 30, region.Boss.Radius + 30)) })
	Builder.Deco({ Name = "Sail", Size = Vector3.new(24, 20, 0.5), Color = C3(170, 30, 40), Material = M.Fabric, CFrame = CFrame.new(arena + Vector3.new(0, 34, region.Boss.Radius + 29)) })
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		Builder.Barrel(arena + Vector3.new(math.cos(a) * (region.Boss.Radius + 4), 1, math.sin(a) * (region.Boss.Radius + 4)))
	end

	-- City walls with gates on the bridge side and the north road
	for i = 0, 11 do
		local a1 = i / 12 * math.pi * 2
		local a2 = (i + 1) / 12 * math.pi * 2
		local gates = { [0] = true, [2] = true, [3] = true, [5] = true, [6] = true, [8] = true, [9] = true }
		if not gates[i] then
			local r = 185
			local p1 = Builder.OnGround(at(math.cos(a1) * r, math.sin(a1) * r))
			local p2 = Builder.OnGround(at(math.cos(a2) * r, math.sin(a2) * r))
			Builder.Wall(p1 - Vector3.new(0, 2, 0), p2 - Vector3.new(0, 2, 0), 14, 4, C3(190, 180, 160), M.Cobblestone)
		end
	end

	Builder.Forest(C, region.Radius - 15, 26, { "Palm", "Oak" }, 0.9, 1.3, rng, { { P = C, R = 195 }, { P = arena, R = 60 } })
	return anchors
end

--[[
	The Underdeep - underground dungeon (levels 58-75)
	A sealed cavern far beneath Aurelith, built from parts: a basalt floor at
	Y = -400, a rock ceiling, cavern walls, glowing crystal clusters, the
	crawler nest (shard), the horror's den (shard) and Nyxmaw's lair (shard).
	The only ways in and out are the portals.
]]

local Builder = require(script.Parent.Parent.Builder)

local C3 = Color3.fromRGB
local M = Enum.Material

return function(region, rng)
	local C = region.Center
	local floorY = region.FlatFloorY
	local R = region.Radius
	local ceilingY = floorY + 70
	local function at(x, z, y)
		return Vector3.new(C.X + x, y or floorY, C.Z + z)
	end
	local anchors = {}
	local rock = C3(45, 40, 55)
	local floorColor = C3(55, 50, 65)

	-- Floor and ceiling tiles (square tiling, clipped visually by the walls)
	local tile = 120
	for x = -R - 20, R + 19, tile do
		for z = -R - 20, R + 19, tile do
			local cx, cz = x + tile / 2, z + tile / 2
			if math.sqrt(cx * cx + cz * cz) < R + tile then
				Builder.Part({ Name = "CavernFloor", Size = Vector3.new(tile, 8, tile), Color = floorColor, Material = M.Slate, CFrame = CFrame.new(at(cx, cz, floorY - 4)) })
				Builder.Part({ Name = "CavernCeiling", Size = Vector3.new(tile, 10, tile), Color = rock, Material = M.Rock, CFrame = CFrame.new(at(cx, cz, ceilingY + 5)) })
			end
		end
	end

	-- Cavern wall ring
	local segments = 40
	for i = 0, segments - 1 do
		local a0 = i / segments * math.pi * 2
		local a1 = (i + 1) / segments * math.pi * 2
		local p0 = at(math.cos(a0) * R, math.sin(a0) * R)
		local p1 = at(math.cos(a1) * R, math.sin(a1) * R)
		local mid = (p0 + p1) / 2
		local len = (p1 - p0).Magnitude + 4
		Builder.Part({ Name = "CavernWall", Size = Vector3.new(12, ceilingY - floorY + 4, len), Color = rock, Material = M.Rock,
			CFrame = CFrame.lookAt(mid + Vector3.new(0, (ceilingY - floorY) / 2, 0), p1 + Vector3.new(0, (ceilingY - floorY) / 2, 0)) })
	end

	-- Stalactites and pillars (kept away from paths/arenas)
	local avoid = {
		{ P = at(150, 0), R = 60 }, { P = at(-170, 0), R = 40 }, { P = at(-80, 70), R = 30 }, { P = at(-80, -70), R = 30 },
		{ P = at(20, 80), R = 25 }, { P = at(20, -80), R = 25 }, { P = at(40, 0), R = 20 }, { P = at(-80, 112), R = 15 },
		{ P = at(20, -122), R = 15 },
	}
	local function blocked(p, pad)
		for _, a in ipairs(avoid) do
			if (Vector3.new(p.X, 0, p.Z) - Vector3.new(a.P.X, 0, a.P.Z)).Magnitude < a.R + (pad or 0) then
				return true
			end
		end
		return false
	end
	for _ = 1, 22 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(30, R - 25)
		local p = at(math.cos(a) * d, math.sin(a) * d)
		if not blocked(p, 8) then
			local w = rng:NextNumber(6, 12)
			Builder.Part({ Name = "CavePillar", Size = Vector3.new(w, ceilingY - floorY, w), Color = rock, Material = M.Rock,
				CFrame = CFrame.new(p + Vector3.new(0, (ceilingY - floorY) / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0) })
		end
	end
	for _ = 1, 40 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(10, R - 15)
		local h = rng:NextNumber(6, 18)
		Builder.Deco({ Name = "Stalactite", Size = Vector3.new(3, h, 3), Color = rock, Material = M.Rock, CanCollide = false,
			CFrame = CFrame.new(at(math.cos(a) * d, math.sin(a) * d, ceilingY - h / 2)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0) })
	end

	-- Crystal clusters provide the light (limited count for performance)
	local lights = 0
	for _ = 1, 30 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(20, R - 15)
		local p = at(math.cos(a) * d, math.sin(a) * d)
		if not blocked(p, 0) then
			lights += 1
			local color = (lights % 3 == 0) and C3(90, 200, 255) or C3(170, 90, 255)
			Builder.Crystal(p, color, rng:NextNumber(4, 9), lights <= 16)
		end
	end

	-- Entry chamber: stairs feel + campfire
	local entry = at(-170, 0)
	Builder.Campfire(entry + Vector3.new(14, 0, 8))
	Builder.Lamp(entry + Vector3.new(0, 0, 18), C3(255, 210, 150), 9)
	Builder.Lamp(entry + Vector3.new(0, 0, -18), C3(255, 210, 150), 9)
	for i = 0, 5 do
		Builder.Part({ Name = "DescentStep", Size = Vector3.new(6, 2 + i * 3, 24), Color = C3(80, 70, 70), Material = M.Cobblestone,
			CFrame = CFrame.new(at(-218 + i * 4, 0, floorY + (2 + i * 3) / 2)) })
	end

	-- Crawler nest (shard)
	local nest = at(-80, 112)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		Builder.Deco({ Name = "NestWeb", Size = Vector3.new(0.4, 10, 12), Color = C3(200, 200, 210), Material = M.Fabric, Transparency = 0.5, CanCollide = false,
			CFrame = CFrame.new(nest + Vector3.new(math.cos(a) * 12, 5, math.sin(a) * 12)) * CFrame.Angles(0, -a, 0) })
	end
	Builder.Disc(nest + Vector3.new(0, 0.5, 0), 10, 1, C3(70, 60, 50), M.Mud)
	anchors.shard_ud_1 = nest + Vector3.new(0, 2, 0)

	-- Horror's den (shard)
	local den = at(20, -122)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		Builder.Rock(den + Vector3.new(math.cos(a) * 14, 0, math.sin(a) * 14), rng:NextNumber(4, 7), rock, M.Rock, rng)
	end
	for _ = 1, 6 do
		Builder.Deco({ Name = "Bones", Size = Vector3.new(0.6, 0.6, rng:NextNumber(2, 4)), Color = C3(230, 225, 200), Material = M.SmoothPlastic,
			CFrame = CFrame.new(den + Vector3.new(rng:NextNumber(-6, 6), 0.3, rng:NextNumber(-6, 6))) * CFrame.Angles(0, rng:NextNumber(0, 3), 0) })
	end
	anchors.shard_ud_2 = den + Vector3.new(0, 2, 0)

	-- Nyxmaw's lair (boss arena)
	local lair = at(150, 0)
	Builder.Disc(lair + Vector3.new(0, 0.6, 0), region.Boss.Radius, 1, C3(30, 20, 45), M.Slate)
	Builder.Disc(lair + Vector3.new(0, 0.8, 0), 10, 1, C3(90, 30, 160), M.Neon)
	Builder.ArenaRing(lair, region.Boss.Radius + 4, 12, C3(60, 50, 80), M.Rock, 20)
	anchors.shard_ud_3 = at(150, 60, floorY + 2)

	return anchors
end

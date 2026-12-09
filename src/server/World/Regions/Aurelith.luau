--[[
	Ruins of Aurelith - abandoned kingdom (levels 25-40)
	Broken walls and colonnades, the Radiant Order camp at the Fallen Gate, the
	castle courtyard (Hollow King arena) with a climbable rampart (shard), the
	catacomb graveyard (shard), a dry well (shard at the bottom) and the
	Sealed Catacomb Gate down to the Underdeep.
]]

local Builder = require(script.Parent.Parent.Builder)

local C3 = Color3.fromRGB
local M = Enum.Material

return function(region, rng)
	local C = region.Center
	local function at(x, z, y)
		return Vector3.new(C.X + x, y or C.Y, C.Z + z)
	end
	local top = 12
	local anchors = {}
	local stone = C3(190, 175, 145)
	local gold = C3(220, 190, 110)

	Builder.Island(C, region.Radius, top, M.Ground, M.Sand)
	Builder.Hills(C, region.Radius, top, 12, 12, 22, M.Ground, rng, { { P = at(140, -150), R = 80 }, { P = at(-230, 0), R = 40 } })
	Builder.Flatten(at(140, -150), 60, top, M.Pavement)
	Builder.Flatten(at(-220, 0), 36, top, M.Ground)
	-- roads to Whisperwood (west), Emberfall (south) and Frostspire (east)
	Builder.LandStrip(Vector3.new(1050, 0, -720), Vector3.new(1210, 0, -720), 80, 10, M.Ground)
	Builder.LandStrip(Vector3.new(1500, 0, -430), Vector3.new(1500, 0, -270), 80, 10, M.Ground)
	Builder.LandStrip(Vector3.new(1790, 0, -720), Vector3.new(1950, 0, -720), 80, 12, M.Ground)

	-- Order camp at the Fallen Gate
	local camp = Builder.OnGround(at(-220, 0))
	Builder.Campfire(camp + Vector3.new(8, 0, 0))
	for i = 0, 2 do
		local p = Builder.OnGround(camp + Vector3.new(-14, 0, -20 + i * 20))
		Builder.Wedge({ Name = "Tent", Size = Vector3.new(10, 7, 10), Color = C3(230, 225, 210), Material = M.Fabric, CFrame = CFrame.new(p + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, math.rad(90), 0) })
	end
	Builder.Banner(Builder.OnGround(camp + Vector3.new(14, 0, 12)), C3(240, 220, 140), 16)
	Builder.Banner(Builder.OnGround(camp + Vector3.new(14, 0, -12)), C3(240, 220, 140), 16)
	-- broken gate arch
	local gate = Builder.OnGround(at(-195, 0))
	Builder.Part({ Name = "GatePillar", Size = Vector3.new(6, 26, 6), Color = stone, Material = M.Cobblestone, CFrame = CFrame.new(gate + Vector3.new(0, 13, -12)) })
	Builder.Part({ Name = "GatePillar", Size = Vector3.new(6, 18, 6), Color = stone, Material = M.Cobblestone, CFrame = CFrame.new(gate + Vector3.new(0, 9, 12)) })
	Builder.Part({ Name = "GateArch", Size = Vector3.new(6, 4, 20), Color = stone, Material = M.Cobblestone, CFrame = CFrame.new(gate + Vector3.new(0, 24, -6)) * CFrame.Angles(math.rad(-12), 0, 0) })

	-- Ruined city: broken walls and colonnades
	for _ = 1, 26 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(40, region.Radius - 40)
		local p = Builder.OnGround(at(math.cos(a) * d, math.sin(a) * d))
		if (p - at(140, -150, p.Y)).Magnitude > 75 and (p - camp).Magnitude > 40 then
			local dir = CFrame.Angles(0, rng:NextNumber(0, math.pi), 0).LookVector
			local len = rng:NextNumber(10, 26)
			Builder.Wall(p - dir * len / 2, p + dir * len / 2, rng:NextNumber(5, 14), 3, stone:Lerp(C3(120, 110, 95), rng:NextNumber(0, 0.5)), M.Cobblestone)
		end
	end
	for i = 0, 7 do
		local p = Builder.OnGround(at(-80 + i * 14, 120))
		Builder.Pillar(p, 20, 3, stone, M.Marble, i % 3 == 2)
	end
	for i = 0, 5 do
		local p = Builder.OnGround(at(60, -20 + i * 14))
		Builder.Pillar(p, 18, 3, stone, M.Marble, i % 2 == 1)
	end

	-- Castle courtyard (arena) + walls + climbable rampart
	local court = Builder.OnGround(at(140, -150))
	local r = region.Boss.Radius + 10
	for i = 0, 15 do
		local a1 = i / 16 * math.pi * 2
		local a2 = (i + 1) / 16 * math.pi * 2
		if i ~= 7 and i ~= 8 then -- entrance facing the ruins (west)
			Builder.Wall(court + Vector3.new(math.cos(a1) * r, -1, math.sin(a1) * r), court + Vector3.new(math.cos(a2) * r, -1, math.sin(a2) * r), 22, 5, stone, M.Cobblestone)
		end
	end
	Builder.Part({ Name = "Throne", Size = Vector3.new(10, 14, 6), Color = gold, Material = M.Marble, CFrame = CFrame.new(court + Vector3.new(0, 7, -r + 8)) })
	Builder.Crystal(court + Vector3.new(0, 14, -r + 8), C3(140, 220, 255), 4, true)
	-- rampart (shard at offset (140, 34, -78) = north side)
	local rampart = Builder.OnGround(at(140, -86))
	Builder.Platform(at(140, -78, top + 22), Vector3.new(26, 2, 12), stone, M.Cobblestone)
	anchors.shard_au_1 = at(140, -78, top + 23.5)
	for i = 0, 10 do
		Builder.Part({ Name = "RampartStair", Size = Vector3.new(6, 1, 4), Color = stone, Material = M.Cobblestone,
			CFrame = CFrame.new(rampart + Vector3.new(-26 + i * 2.2, 1 + i * 2, 4)) })
	end
	Builder.Banner(court + Vector3.new(r - 6, 0, 0), C3(140, 20, 30), 22)
	Builder.Banner(court + Vector3.new(-r + 6, 0, 14), C3(140, 20, 30), 22)

	-- Catacomb graveyard + sealed gate
	local graves = Builder.OnGround(at(-110, -235))
	for i = 1, 24 do
		local p = Builder.OnGround(graves + Vector3.new(rng:NextNumber(-35, 35), 0, rng:NextNumber(-25, 25)))
		Builder.Part({ Name = "Gravestone", Size = Vector3.new(3, rng:NextNumber(3, 5), 0.8), Color = C3(130, 130, 125), Material = M.Slate,
			CFrame = CFrame.new(p + Vector3.new(0, 1.5, 0)) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), rng:NextNumber(-0.3, 0.3), 0) })
	end
	Builder.Forest(graves, 45, 8, { "Dead" }, 1, 1.4, rng)

	-- Dry well (shard at the bottom)
	local well = Builder.OnGround(at(-20, 26))
	Builder.Pit(well, 5, 12)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		Builder.Part({ Name = "WellStone", Size = Vector3.new(3.5, 3, 1.5), Color = stone, Material = M.Cobblestone,
			CFrame = CFrame.new(well + Vector3.new(math.cos(a) * 6, 1.5, math.sin(a) * 6)) * CFrame.Angles(0, -a + math.pi / 2, 0) })
	end
	-- climbable ledges inside the well so players can get back out
	for i = 0, 4 do
		local a = i * 1.2
		Builder.Part({ Name = "WellLedge", Size = Vector3.new(2.5, 0.8, 2.5), Color = stone, Material = M.Cobblestone,
			CFrame = CFrame.new(well + Vector3.new(math.cos(a) * 3.8, -10 + i * 2.6, math.sin(a) * 3.8)) })
	end

	Builder.Forest(C, region.Radius - 20, 30, { "Dead", "Oak" }, 0.9, 1.4, rng, { { P = court, R = 80 }, { P = camp, R = 45 }, { P = graves, R = 50 } })
	Builder.Rocks(C, region.Radius - 20, 30, 3, 7, stone, M.Cobblestone, rng)
	return anchors
end

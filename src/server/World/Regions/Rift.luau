--[[
	The Eclipse Rift - endgame sky realm (levels 72-100)
	Floating basalt islands at Y = 600 joined by walkways and stepping stones,
	under a burning eclipse. The Rift Landing, the sentinel and hound isles,
	the reaver isle, the archon's spire (shard behind it), a drifting islet
	(shard), the Throne of the Eclipse (Vael'Zarith) and the world's edge (shard).
	Falling into the void is handled by WorldService (players are recovered).
]]

local Builder = require(script.Parent.Parent.Builder)

local C3 = Color3.fromRGB
local M = Enum.Material

return function(region, rng)
	local C = region.Center
	local Y = region.FlatFloorY
	local function at(x, z, y)
		return Vector3.new(C.X + x, y or Y, C.Z + z)
	end
	local anchors = {}
	local stone = C3(50, 40, 60)
	local edge = C3(200, 60, 130)

	-- Floating island: a cylinder deck (top at Y) with a tapered rock underside
	local function island(x, z, radius)
		local center = at(x, z)
		Builder.Disc(center, radius, 6, stone, M.Basalt)
		Builder.Deco({ Name = "IslandUnderside", Shape = Enum.PartType.Cylinder, Size = Vector3.new(14, radius * 1.4, radius * 1.4), Color = C3(35, 28, 45), Material = M.Rock,
			CFrame = CFrame.new(center - Vector3.new(0, 13, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
		Builder.Deco({ Name = "IslandRoot", Shape = Enum.PartType.Ball, Size = Vector3.new(radius * 0.9, radius * 0.9, radius * 0.9), Color = C3(30, 24, 40), Material = M.Rock,
			CFrame = CFrame.new(center - Vector3.new(0, 20 + radius * 0.2, 0)) })
		-- glowing rim accents
		local accents = math.max(4, math.floor(radius / 6))
		for i = 0, accents - 1 do
			local a = i / accents * math.pi * 2
			Builder.Deco({ Name = "RimGlow", Size = Vector3.new(2, 0.4, 5), Color = edge, Material = M.Neon, CanCollide = false,
				CFrame = CFrame.new(center + Vector3.new(math.cos(a) * (radius - 1.5), 0.2, math.sin(a) * (radius - 1.5))) * CFrame.Angles(0, -a, 0) })
		end
		return center
	end

	-- Walkway between two deck points (with low rails)
	local function walkway(a, b, width)
		local pa, pb = at(a.X, a.Z), at(b.X, b.Z)
		local mid = (pa + pb) / 2
		local cf = CFrame.lookAt(mid, pb)
		local len = (pb - pa).Magnitude
		Builder.Part({ Name = "Walkway", Size = Vector3.new(width, 2, len), Color = C3(70, 55, 85), Material = M.Slate, CFrame = cf * CFrame.new(0, -1, 0) })
		Builder.Part({ Name = "WalkRail", Size = Vector3.new(0.6, 2.5, len), Color = edge, Material = M.Neon, CFrame = cf * CFrame.new(-width / 2 + 0.3, 1.25, 0) })
		Builder.Part({ Name = "WalkRail", Size = Vector3.new(0.6, 2.5, len), Color = edge, Material = M.Neon, CFrame = cf * CFrame.new(width / 2 - 0.3, 1.25, 0) })
	end

	-- Stepping stones (jumpable gaps)
	local function stones(a, b, count)
		for i = 1, count do
			local p = at(a.X, a.Z):Lerp(at(b.X, b.Z), i / (count + 1))
			Builder.Platform(p + Vector3.new(0, (i % 2) * 1.5, 0), Vector3.new(7, 2, 7), C3(70, 55, 85), M.Slate)
		end
	end

	local P = Vector3.new
	local landing = island(-200, 0, 44)
	island(-80, 0, 40)
	island(-80, 90, 34)
	island(-80, -90, 34)
	island(30, 100, 30)
	island(30, -100, 28)
	local throne = island(140, 0, region.Boss.Radius + 6)
	local drift = island(-80, 150, 12)
	local behind = island(30, -160, 12)
	local worldEdge = island(230, 0, 12)

	walkway(P(-160, 0, 0), P(-118, 0, 0), 12)
	walkway(P(-80, 38, 0), P(-80, 58, 0), 10)
	walkway(P(-80, -38, 0), P(-80, -58, 0), 10)
	walkway(P(-54, 26, 0), P(10, 80, 0), 9)
	walkway(P(-54, -26, 0), P(12, -80, 0), 9)
	walkway(P(-42, 0, 0), P(88, 0, 0), 14)
	stones(P(-80, 122, 0), P(-80, 140, 0), 2)
	stones(P(30, -126, 0), P(30, -150, 0), 2)
	stones(P(196, 0, 0), P(220, 0, 0), 2)

	-- Rift Landing details
	Builder.Campfire(landing + Vector3.new(14, 0, -8))
	Builder.Lamp(landing + Vector3.new(20, 0, 20), C3(255, 180, 230), 9)
	Builder.Lamp(landing + Vector3.new(20, 0, -26), C3(255, 180, 230), 9)

	-- Archon's spire
	local spire = at(30, -112)
	Builder.Tower(spire, 34, 6, C3(40, 30, 50), M.Basalt, edge)
	anchors.shard_ri_2 = behind + Vector3.new(0, 2, 0)
	anchors.shard_ri_1 = drift + Vector3.new(0, 2, 0)
	anchors.shard_ri_3 = worldEdge + Vector3.new(0, 2, 0)

	-- Throne of the Eclipse arena
	Builder.Disc(throne + Vector3.new(0, 0.3, 0), 12, 0.6, C3(255, 70, 150), M.Neon)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local p = throne + Vector3.new(math.cos(a) * (region.Boss.Radius + 2), 0, math.sin(a) * (region.Boss.Radius + 2))
		Builder.Pillar(p, 18 + (i % 3) * 6, 2.6, C3(40, 30, 50), M.Basalt, i % 4 == 2)
	end

	-- The eclipse itself, hanging in the sky
	local sun = Builder.Deco({ Name = "EclipseCorona", Shape = Enum.PartType.Ball, Size = Vector3.new(150, 150, 150), Color = C3(255, 80, 160), Material = M.Neon,
		Transparency = 0.35, CanCollide = false, CFrame = CFrame.new(at(400, -250, Y + 320)) })
	sun.CastShadow = false
	Builder.Deco({ Name = "EclipseDisc", Shape = Enum.PartType.Ball, Size = Vector3.new(136, 136, 136), Color = C3(5, 0, 10), Material = M.SmoothPlastic,
		CanCollide = false, CFrame = CFrame.new(at(392, -244, Y + 318)) })

	-- Drifting debris
	for _ = 1, 26 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(60, 330)
		local s = rng:NextNumber(3, 12)
		Builder.Deco({ Name = "Debris", Size = Vector3.new(s, s * 0.7, s), Color = C3(40, 32, 50), Material = M.Rock, CanCollide = false,
			CFrame = CFrame.new(at(math.cos(a) * d, math.sin(a) * d, Y + rng:NextNumber(-90, 80)))
				* CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3)) })
	end
	for _ = 1, 10 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(10, 34)
		Builder.Crystal(at(-80 + math.cos(a) * d, math.sin(a) * d), C3(255, 90, 170), rng:NextNumber(3, 7), false)
	end
	return anchors
end

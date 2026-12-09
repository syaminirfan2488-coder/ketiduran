--[[
	Emberfall Caldera - volcanic region (levels 38-52)
	Basalt plains with lava rivers (hazard), the Ashen Camp, a volcano you can
	climb (shard on the rim), a lava tube tunnel (shard inside), a hidden
	obsidian ledge (shard) and the Caldera Floor boss arena.
]]

local Builder = require(script.Parent.Parent.Builder)

local C3 = Color3.fromRGB
local M = Enum.Material

return function(region, rng)
	local C = region.Center
	local function at(x, z, y)
		return Vector3.new(C.X + x, y or C.Y, C.Z + z)
	end
	local top = 10
	local anchors = {}

	Builder.Island(C, region.Radius, top, M.Basalt, M.Rock)
	Builder.Hills(C, region.Radius, top, 14, 12, 24, M.Basalt, rng, {
		{ P = at(0, -230), R = 40 }, { P = at(0, 30), R = 60 }, { P = at(0, 170), R = 80 },
	})
	Builder.Flatten(at(0, -225), 38, top, M.Basalt)
	Builder.Flatten(at(0, 30), 55, top, M.Basalt)

	-- Volcano (climbable slopes, shard on the rim)
	local volcano = at(0, 170, top - 2)
	Builder.Mountain(volcano, 85, 84, top - 2, M.Basalt, M.Rock, 999)
	Builder.Pit(at(0, 170, top + 84), 20, 14)
	workspace.Terrain:FillCylinder(CFrame.new(C.X, top + 72, C.Z + 170), 4, 18, M.CrackedLava)
	local rimY = Builder.GroundY(C.X, C.Z + 145, top + 140, 200) or (top + 72)
	anchors.shard_em_2 = Vector3.new(C.X, rimY + 1.5, C.Z + 145)
	local smoke = Builder.Deco({ Name = "VolcanoSmoke", Size = Vector3.new(30, 1, 30), Transparency = 1, CanCollide = false, CFrame = CFrame.new(at(0, 170, top + 86)) })
	local emitter = Instance.new("Smoke")
	emitter.Color = C3(60, 50, 50)
	emitter.Size = 40
	emitter.RiseVelocity = 15
	emitter.Opacity = 0.25
	emitter.Parent = smoke

	-- Lava rivers (hazard parts damage players who touch them)
	for i = 1, 6 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(60, 200)
		local p = Builder.OnGround(at(math.cos(a) * d, math.sin(a) * d))
		if (p - at(0, 30, p.Y)).Magnitude > 70 and (p - at(0, -225, p.Y)).Magnitude > 50 then
			local lava = Builder.Part({ Name = "Lava", Size = Vector3.new(rng:NextNumber(10, 18), 1, rng:NextNumber(30, 60)), Color = C3(255, 100, 20), Material = M.Neon,
				CFrame = CFrame.new(p + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0) })
			lava.CanCollide = false
			Builder.Hazard(lava, 0.08)
		end
	end

	-- Ashen Camp
	local camp = Builder.OnGround(at(0, -225))
	Builder.Campfire(camp)
	Builder.House(Builder.OnGround(at(40, -235)), math.rad(-90), Vector3.new(16, 11, 14), { Wall = C3(90, 80, 75), Roof = C3(50, 40, 40), Trim = C3(60, 45, 35), WallMaterial = M.Slate })
	local forge = Builder.OnGround(at(26, -214))
	Builder.Part({ Name = "Anvil", Size = Vector3.new(3, 2.5, 1.6), Color = C3(60, 60, 65), Material = M.Metal, CFrame = CFrame.new(forge + Vector3.new(4, 1.25, 0)) })
	local furnace = Builder.Part({ Name = "Furnace", Size = Vector3.new(6, 6, 6), Color = C3(70, 60, 55), Material = M.Brick, CFrame = CFrame.new(forge + Vector3.new(-4, 3, 4)) })
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Parent = furnace
	for i = 0, 3 do
		Builder.Lamp(Builder.OnGround(camp + Vector3.new(math.cos(i * 1.57) * 24, 0, math.sin(i * 1.57) * 24)), C3(255, 170, 90), 9)
	end

	-- Lava tube (tunnel with shard inside)
	local tube = Builder.OnGround(at(-205, 40))
	for i = 0, 5 do
		local p = tube + Vector3.new(0, 0, -25 + i * 10)
		Builder.Part({ Name = "TubeWall", Size = Vector3.new(2, 12, 10), Color = C3(40, 30, 30), Material = M.Basalt, CFrame = CFrame.new(p + Vector3.new(-7, 6, 0)) })
		Builder.Part({ Name = "TubeWall", Size = Vector3.new(2, 12, 10), Color = C3(40, 30, 30), Material = M.Basalt, CFrame = CFrame.new(p + Vector3.new(7, 6, 0)) })
		Builder.Part({ Name = "TubeRoof", Size = Vector3.new(16, 2, 10), Color = C3(40, 30, 30), Material = M.Basalt, CFrame = CFrame.new(p + Vector3.new(0, 13, 0)) })
		local glow = Builder.Deco({ Name = "LavaVein", Size = Vector3.new(0.4, 1, 8), Color = C3(255, 110, 30), Material = M.Neon, CFrame = CFrame.new(p + Vector3.new(-5.9, 4, 0)) })
		if i % 2 == 0 then
			local light = Instance.new("PointLight")
			light.Color = C3(255, 120, 40)
			light.Range = 16
			light.Parent = glow
		end
	end

	-- Hidden obsidian ledge: stepping pillars up to a high shelf
	local ledgeBase = Builder.OnGround(at(170, -130))
	for i = 0, 4 do
		Builder.Part({ Name = "ObsidianPillar", Size = Vector3.new(5, 6 + i * 4, 5), Color = C3(25, 20, 30), Material = M.Glass,
			CFrame = CFrame.new(ledgeBase + Vector3.new(i * 5, 3 + i * 2, -i * 4)) })
	end
	Builder.Platform(ledgeBase + Vector3.new(24, 24, -20), Vector3.new(12, 2, 12), C3(25, 20, 30), M.Glass)
	anchors.shard_em_3 = ledgeBase + Vector3.new(24, 25.5, -20)

	-- Caldera Floor (boss arena)
	local arena = Builder.OnGround(at(0, 30))
	Builder.ArenaRing(arena, region.Boss.Radius + 4, 10, C3(40, 30, 30), M.Basalt, 15)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local p = arena + Vector3.new(math.cos(a) * (region.Boss.Radius + 4), 0, math.sin(a) * (region.Boss.Radius + 4))
		local brazier = Builder.Deco({ Name = "Brazier", Size = Vector3.new(2, 1, 2), Color = C3(255, 120, 30), Material = M.Neon, CFrame = CFrame.new(p + Vector3.new(0, 17, 0)) })
		local f = Instance.new("Fire")
		f.Size = 4
		f.Parent = brazier
	end

	Builder.Forest(C, region.Radius - 15, 30, { "Ash" }, 0.9, 1.5, rng, { { P = arena, R = 65 }, { P = camp, R = 40 }, { P = at(0, 170), R = 90 } })
	Builder.Rocks(C, region.Radius - 15, 45, 3, 9, C3(35, 30, 32), M.Basalt, rng)
	for _ = 1, 12 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(30, region.Radius - 30)
		Builder.Crystal(Builder.OnGround(at(math.cos(a) * d, math.sin(a) * d)), C3(255, 120, 30), rng:NextNumber(3, 6), false)
	end
	return anchors
end

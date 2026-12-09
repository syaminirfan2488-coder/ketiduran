--[[
	Whisperwood - dangerous forest (levels 15-28)
	Dense ancient forest, Druid's Glade, a glowing mushroom hollow (shard), the
	climbable Elder Tree (shard in its crown) and the Heart of the Wood arena
	with a giant glowing tree (shard behind it).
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

	Builder.Island(C, region.Radius, top, M.Grass, M.Mud)
	Builder.Hills(C, region.Radius, top, 22, 14, 28, M.LeafyGrass, rng, {
		{ P = at(0, 230), R = 45 }, { P = at(0, -205), R = 60 }, { P = at(205, -62), R = 30 }, { P = at(-205, 150), R = 30 },
	})
	Builder.Flatten(at(0, 225), 42, top, M.LeafyGrass)
	Builder.Flatten(at(0, -205), 52, top, M.LeafyGrass)
	-- road south to Solenne
	Builder.LandStrip(Vector3.new(760, 0, -240), Vector3.new(760, 0, -450), 90, 8, M.Grass)

	-- Druid's Glade: stone circle
	local glade = Builder.OnGround(at(0, 225))
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		Builder.Rock(Builder.OnGround(glade + Vector3.new(math.cos(a) * 26, 0, math.sin(a) * 26)) + Vector3.new(0, 4, 0), Vector3.new(3, 9, 2), C3(140, 140, 130), M.Slate)
	end
	Builder.Campfire(glade + Vector3.new(0, 0, -10))
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		Builder.Lamp(Builder.OnGround(glade + Vector3.new(math.cos(a) * 34, 0, math.sin(a) * 34)), C3(170, 255, 170), 8)
	end
	-- Wildkin trading hut
	Builder.House(Builder.OnGround(at(-42, 205)), math.rad(90), Vector3.new(14, 10, 12), { Wall = C3(120, 90, 60), Roof = C3(70, 110, 50), Trim = C3(80, 60, 40), WallMaterial = M.Wood })

	-- Mushroom hollow (shard)
	local hollow = Builder.OnGround(at(205, -62))
	Builder.Pit(hollow, 18, 6)
	for i = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(6, 26)
		local p = Builder.OnGround(hollow + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
		Builder.Mushroom(p, ({ C3(255, 120, 220), C3(120, 220, 255), C3(200, 255, 120) })[rng:NextInteger(1, 3)], rng:NextNumber(0.8, 2.2))
	end

	-- Elder Tree (climbable via branch spiral)
	local elder = Builder.OnGround(at(-205, 150))
	Builder.Part({ Name = "ElderTrunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(62, 14, 14), Color = C3(85, 60, 45), Material = M.Wood,
		CFrame = CFrame.new(elder + Vector3.new(0, 31, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	Builder.SpiralSteps(elder, 10.5, elder.Y + 2, elder.Y + 56, C3(95, 70, 50), M.Wood, Vector3.new(7, 1.2, 5))
	Builder.Part({ Name = "ElderCrownFloor", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.5, 26, 26), Color = C3(90, 65, 45), Material = M.WoodPlanks,
		CFrame = CFrame.new(elder + Vector3.new(0, 57, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	anchors.shard_ww_1 = elder + Vector3.new(0, 59.5, 0)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		Builder.Part({ Name = "ElderLeaves", Shape = Enum.PartType.Ball, Size = Vector3.new(22, 16, 22), Color = C3(50, 120, 70), Material = M.LeafyGrass, CanCollide = false,
			CFrame = CFrame.new(elder + Vector3.new(math.cos(a) * 16, 70, math.sin(a) * 16)) })
	end

	-- Heart of the Wood (boss arena)
	local heart = Builder.OnGround(at(0, -205))
	Builder.ArenaRing(heart, region.Boss.Radius + 4, 12, C3(80, 110, 70), M.Slate, 12)
	local great = Builder.OnGround(at(-12, -262))
	Builder.Part({ Name = "HeartTree", Shape = Enum.PartType.Cylinder, Size = Vector3.new(50, 18, 18), Color = C3(70, 50, 40), Material = M.Wood,
		CFrame = CFrame.new(great + Vector3.new(0, 25, 8)) * CFrame.Angles(0, 0, math.rad(90)) })
	local heartGlow = Builder.Deco({ Name = "HeartCore", Shape = Enum.PartType.Ball, Size = Vector3.new(7, 7, 7), Color = C3(170, 255, 130), Material = M.Neon,
		CFrame = CFrame.new(great + Vector3.new(0, 14, -1)) })
	local light = Instance.new("PointLight")
	light.Color = C3(170, 255, 130)
	light.Range = 40
	light.Brightness = 2
	light.Parent = heartGlow
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		Builder.Part({ Name = "HeartLeaves", Shape = Enum.PartType.Ball, Size = Vector3.new(26, 18, 26), Color = C3(60, 140, 80), Material = M.LeafyGrass, CanCollide = false,
			CFrame = CFrame.new(great + Vector3.new(math.cos(a) * 14, 52, 8 + math.sin(a) * 14)) })
	end

	-- Ranger lookout
	local lookout = Builder.OnGround(at(110, 15))
	Builder.Platform(lookout + Vector3.new(0, 10, 0), Vector3.new(12, 1, 12), C3(110, 80, 55), M.WoodPlanks)
	for _, o in ipairs({ { -5, -5 }, { 5, -5 }, { -5, 5 }, { 5, 5 } }) do
		Builder.Part({ Name = "Stilt", Size = Vector3.new(1, 10, 1), Color = C3(90, 65, 45), Material = M.Wood, CFrame = CFrame.new(lookout + Vector3.new(o[1], 5, o[2])) })
	end

	-- Dense forest everywhere else
	local avoid = {
		{ P = glade, R = 48 }, { P = heart, R = region.Boss.Radius + 12 }, { P = hollow, R = 30 }, { P = elder, R = 22 },
		{ P = at(-120, 100), R = 25 }, { P = at(120, 90), R = 22 }, { P = at(-60, -110), R = 25 }, { P = lookout, R = 12 },
		{ P = great, R = 22 },
	}
	Builder.Forest(C, region.Radius - 10, 170, { "Ancient", "Pine", "Ancient", "Oak" }, 1.1, 2.1, rng, avoid)
	Builder.Rocks(C, region.Radius - 20, 30, 3, 8, C3(100, 110, 95), M.Slate, rng)
	for _ = 1, 30 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(20, region.Radius - 20)
		local p = Builder.OnGround(at(math.cos(a) * d, math.sin(a) * d))
		Builder.Mushroom(p, C3(255, 140, 220), rng:NextNumber(0.4, 0.9))
	end
	return anchors
end

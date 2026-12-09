--[[
	Frostspire Peaks - frozen mountains (levels 50-65)
	Snowfields around a towering central peak (shard at the summit), Brann's
	Hold longhouses, an ice cave (shard), a frozen lake (shard), the raised
	Oracle's Summit arena (ramp access) and the Rift Gate.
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

	Builder.Island(C, region.Radius, top, M.Snow, M.Glacier)
	Builder.Hills(C, region.Radius, top, 18, 14, 30, M.Snow, rng, {
		{ P = at(-230, 0), R = 45 }, { P = at(40, -210), R = 70 }, { P = at(150, 205), R = 50 }, { P = at(185, 130), R = 30 }, { P = at(40, -125), R = 35 },
	})
	Builder.Flatten(at(-225, 0), 40, top, M.Snow)

	-- Central peak (climbable terrain slope)
	Builder.Mountain(at(0, 0, top - 2), 95, 104, top - 2, M.Rock, M.Snow, top + 40)
	local peakY = Builder.GroundY(C.X, C.Z, top + 200, 300) or (top + 100)
	anchors.shard_fr_2 = Vector3.new(C.X, peakY + 1.5, C.Z)
	-- secondary peaks
	Builder.Mountain(at(-120, -120, top - 2), 50, 50, top - 2, M.Rock, M.Snow, top + 20)
	Builder.Mountain(at(150, 40, top - 2), 45, 44, top - 2, M.Rock, M.Snow, top + 18)

	-- Oracle's Summit: raised plateau + ramp
	local summit = at(40, -210)
	Builder.Flatten(summit, 52, top + 18, M.Glacier)
	workspace.Terrain:FillCylinder(CFrame.new(summit.X, (top + 18 - 24) / 2, summit.Z), top + 18 + 24, 52, M.Glacier)
	-- Ramp from the snowfield up to the plateau (tall face toward the summit)
	local rampLen = 44
	local rampH = 18
	local rampPos = at(40, -158 + rampLen / 2 - 2, top + rampH / 2)
	Builder.Wedge({ Name = "SummitRamp", Size = Vector3.new(26, rampH, rampLen), Color = C3(200, 225, 240), Material = M.Glacier,
		CFrame = CFrame.lookAt(rampPos, rampPos + Vector3.new(0, 0, 1)) })
	workspace.Terrain:FillBlock(CFrame.new(at(40, -158 + rampLen + 6, top - 4)), Vector3.new(30, 8, 14), M.Snow)
	local arena = Builder.OnGround(summit + Vector3.new(0, 40, 0))
	Builder.ArenaRing(arena, region.Boss.Radius + 4, 12, C3(190, 220, 240), M.Ice, 14)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		Builder.Crystal(arena + Vector3.new(math.cos(a) * (region.Boss.Radius - 6), 0, math.sin(a) * (region.Boss.Radius - 6)), C3(170, 230, 255), 7, i % 2 == 0)
	end

	-- Brann's Hold
	local hold = Builder.OnGround(at(-225, 0))
	Builder.House(Builder.OnGround(at(-250, 30)), math.rad(90), Vector3.new(26, 12, 14), { Wall = C3(120, 95, 70), Roof = C3(230, 235, 240), Trim = C3(80, 60, 45), WallMaterial = M.Wood })
	Builder.House(Builder.OnGround(at(-250, -30)), math.rad(90), Vector3.new(26, 12, 14), { Wall = C3(120, 95, 70), Roof = C3(230, 235, 240), Trim = C3(80, 60, 45), WallMaterial = M.Wood })
	Builder.Campfire(hold)
	Builder.Banner(Builder.OnGround(at(-205, 14)), C3(80, 120, 190), 15)
	for i = 0, 3 do
		Builder.Lamp(Builder.OnGround(hold + Vector3.new(math.cos(i * 1.57 + 0.7) * 22, 0, math.sin(i * 1.57 + 0.7) * 22)), C3(255, 200, 140), 9)
	end

	-- Ice cave
	local cave = Builder.OnGround(at(-165, -175))
	for i = 0, 4 do
		local p = cave + Vector3.new(-16 + i * 8, 0, 0)
		Builder.Part({ Name = "IceWall", Size = Vector3.new(8, 12, 2), Color = C3(170, 220, 250), Material = M.Ice, Transparency = 0.2, CFrame = CFrame.new(p + Vector3.new(0, 6, -8)) })
		Builder.Part({ Name = "IceWall", Size = Vector3.new(8, 12, 2), Color = C3(170, 220, 250), Material = M.Ice, Transparency = 0.2, CFrame = CFrame.new(p + Vector3.new(0, 6, 8)) })
		Builder.Part({ Name = "IceRoof", Size = Vector3.new(8, 2, 18), Color = C3(190, 230, 255), Material = M.Ice, Transparency = 0.1, CFrame = CFrame.new(p + Vector3.new(0, 13, 0)) })
	end
	Builder.Crystal(cave + Vector3.new(14, 0, 4), C3(150, 220, 255), 5, true)

	-- Frozen lake
	local lake = at(150, 205)
	Builder.Flatten(lake, 42, top - 1, M.Snow)
	workspace.Terrain:FillCylinder(CFrame.new(lake.X, top - 1.5, lake.Z), 3, 38, M.Ice)

	Builder.Forest(C, region.Radius - 15, 60, { "Snow", "Pine", "Snow" }, 1, 1.7, rng, {
		{ P = at(0, 0), R = 100 }, { P = summit, R = 70 }, { P = hold, R = 45 }, { P = lake, R = 45 }, { P = cave, R = 25 },
		{ P = at(185, 130), R = 20 }, { P = at(-100, 90), R = 25 }, { P = at(-60, -90), R = 25 }, { P = at(80, 110), R = 25 },
	})
	Builder.Rocks(C, region.Radius - 20, 30, 3, 8, C3(200, 210, 220), M.Glacier, rng)
	return anchors
end

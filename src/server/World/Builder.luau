--[[
	Builder
	Procedural construction primitives for the world: terrain shaping, foliage,
	buildings, ruins, props and lights. Everything is built from Roblox
	Terrain and Parts, so the world needs no uploaded assets.

	All parts are anchored, placed under the current target folder, and lean
	on cheap materials. CastShadow is disabled on small decoration to keep
	lower-end mobile devices happy.
]]

local CollectionService = game:GetService("CollectionService")

local Spatial = require(script.Parent.Parent.Util.Spatial)

local Builder = {}

local terrain = workspace.Terrain
local target = nil
local partCount = 0

function Builder.SetTarget(folder)
	target = folder
end

function Builder.PartCount()
	return partCount
end

function Builder.Folder(name, parent)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent or target
	return folder
end

function Builder.Part(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	if not p.CanCollide then
		-- walk-through decoration must not catch ground/LoS raycasts (Touched still fires)
		p.CanQuery = false
	end
	p.Parent = parent or target
	partCount += 1
	return p
end

function Builder.Wedge(props, parent)
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent or target
	partCount += 1
	return p
end

-- Decoration helper: small parts do not cast shadows / collide
function Builder.Deco(props, parent)
	local p = Builder.Part(props, parent)
	p.CastShadow = false
	return p
end

function Builder.GroundY(x, z, fromY, depth)
	return Spatial.GroundY(x, z, fromY or 900, depth or 1800)
end

-- Position snapped to the ground (returns the original position when nothing is below)
function Builder.OnGround(position, fromY)
	local y = Builder.GroundY(position.X, position.Z, fromY or position.Y + 300)
	return Vector3.new(position.X, y or position.Y, position.Z)
end

---------------------------------------------------------------------------
-- Terrain
---------------------------------------------------------------------------
function Builder.Sea(minX, maxX, minZ, maxZ, level)
	local tile = 512
	for x = minX, maxX - 1, tile do
		for z = minZ, maxZ - 1, tile do
			local cx = x + tile / 2
			local cz = z + tile / 2
			terrain:FillBlock(CFrame.new(cx, level - 26, cz), Vector3.new(tile, 8, tile), Enum.Material.Sand)
			terrain:FillBlock(CFrame.new(cx, level - 11, cz), Vector3.new(tile, 22, tile), Enum.Material.Water)
		end
	end
end

-- Flat-topped landmass with a sandy rim. top = surface height.
function Builder.Island(center, radius, top, material, rimMaterial)
	local bottom = -24
	if rimMaterial then
		local rimTop = 2
		terrain:FillCylinder(CFrame.new(center.X, (rimTop + bottom) / 2, center.Z), rimTop - bottom, radius + 16, rimMaterial)
	end
	terrain:FillCylinder(CFrame.new(center.X, (top + bottom) / 2, center.Z), top - bottom, radius, material)
	-- soften the edge with a gentle slope ring
	terrain:FillCylinder(CFrame.new(center.X, (top - 3 + bottom) / 2, center.Z), top - 3 - bottom, radius + 8, material)
end

-- Land bridge between two points (flat strip)
function Builder.LandStrip(a, b, width, top, material)
	local mid = (a + b) / 2
	local length = (Vector3.new(b.X, 0, b.Z) - Vector3.new(a.X, 0, a.Z)).Magnitude
	local cf = CFrame.lookAt(Vector3.new(mid.X, (top - 24) / 2, mid.Z), Vector3.new(b.X, (top - 24) / 2, b.Z))
	terrain:FillBlock(cf, Vector3.new(width, top + 24, length + 40), material)
end

function Builder.Hill(position, radius, material)
	terrain:FillBall(position, radius, material)
end

-- Random hills scattered inside a radius, staying below maxBulge above top
function Builder.Hills(center, radius, top, count, minR, maxR, material, rng, avoid)
	for _ = 1, count do
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(0, radius * 0.82)
		local x = center.X + math.cos(angle) * dist
		local z = center.Z + math.sin(angle) * dist
		local skip = false
		if avoid then
			for _, a in ipairs(avoid) do
				if ((Vector3.new(x, 0, z) - Vector3.new(a.P.X, 0, a.P.Z)).Magnitude) < a.R then
					skip = true
					break
				end
			end
		end
		if not skip then
			local r = rng:NextNumber(minR, maxR)
			terrain:FillBall(Vector3.new(x, top - r * 0.72, z), r, material)
		end
	end
end

-- Flatten a circular area to a given height (clears hills, fills holes)
function Builder.Flatten(center, radius, top, material)
	terrain:FillCylinder(CFrame.new(center.X, top + 30, center.Z), 60, radius, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(center.X, top - 10, center.Z), 20, radius, material)
end

-- Conical mountain from stacked cylinders; snow above snowLine
function Builder.Mountain(center, baseRadius, height, base, material, snowMaterial, snowLine)
	local layers = math.max(4, math.floor(height / 6))
	for i = 0, layers - 1 do
		local t = i / layers
		local r = baseRadius * (1 - t) ^ 1.1 + 4
		local y = base + height * t
		local mat = material
		if snowMaterial and y >= snowLine then
			mat = snowMaterial
		end
		terrain:FillCylinder(CFrame.new(center.X, y + height / layers / 2, center.Z), height / layers + 1, r, mat)
	end
end

function Builder.Pit(center, radius, depth)
	terrain:FillCylinder(CFrame.new(center.X, center.Y - depth / 2 + 1, center.Z), depth + 2, radius, Enum.Material.Air)
end

---------------------------------------------------------------------------
-- Foliage
---------------------------------------------------------------------------
local TREE_STYLES = {
	Oak = { Trunk = Color3.fromRGB(105, 75, 50), Leaves = { Color3.fromRGB(70, 140, 60), Color3.fromRGB(90, 160, 70) }, Shape = "Round" },
	Pine = { Trunk = Color3.fromRGB(90, 65, 45), Leaves = { Color3.fromRGB(40, 95, 55), Color3.fromRGB(50, 110, 60) }, Shape = "Cone" },
	Palm = { Trunk = Color3.fromRGB(150, 120, 80), Leaves = { Color3.fromRGB(80, 170, 70) }, Shape = "Palm" },
	Dead = { Trunk = Color3.fromRGB(80, 70, 60), Leaves = {}, Shape = "Dead" },
	Ancient = { Trunk = Color3.fromRGB(85, 60, 45), Leaves = { Color3.fromRGB(45, 110, 60), Color3.fromRGB(60, 130, 80), Color3.fromRGB(110, 170, 90) }, Shape = "Round" },
	Snow = { Trunk = Color3.fromRGB(80, 60, 50), Leaves = { Color3.fromRGB(230, 240, 250), Color3.fromRGB(60, 100, 80) }, Shape = "Cone" },
	Ash = { Trunk = Color3.fromRGB(40, 35, 35), Leaves = {}, Shape = "Dead" },
	Crystal = { Trunk = Color3.fromRGB(60, 30, 80), Leaves = { Color3.fromRGB(200, 80, 255) }, Shape = "Crystal" },
	Blossom = { Trunk = Color3.fromRGB(100, 70, 60), Leaves = { Color3.fromRGB(255, 180, 210), Color3.fromRGB(255, 210, 230) }, Shape = "Round" },
}

function Builder.Tree(position, style, scale, rng)
	local s = TREE_STYLES[style] or TREE_STYLES.Oak
	scale = scale or 1
	local trunkHeight = 10 * scale
	local trunkWidth = 1.6 * scale
	local base = position
	if s.Shape == "Palm" then
		local lean = rng:NextNumber(-0.25, 0.25)
		Builder.Part({
			Name = "Trunk", Size = Vector3.new(trunkWidth, trunkHeight * 1.3, trunkWidth), Color = s.Trunk, Material = Enum.Material.Wood,
			CFrame = CFrame.new(base + Vector3.new(0, trunkHeight * 0.65, 0)) * CFrame.Angles(lean, 0, lean),
		})
		local top = base + Vector3.new(lean * trunkHeight * 0.6, trunkHeight * 1.3, -lean * trunkHeight * 0.6)
		for i = 0, 5 do
			local a = i * math.pi / 3
			Builder.Deco({
				Name = "Frond", Size = Vector3.new(1.2 * scale, 0.3, 7 * scale), Color = s.Leaves[1], Material = Enum.Material.Grass,
				CFrame = CFrame.new(top) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-20), 0, 0) * CFrame.new(0, 0, -3 * scale),
			})
		end
		return
	end
	Builder.Part({
		Name = "Trunk", Size = Vector3.new(trunkWidth, trunkHeight, trunkWidth), Color = s.Trunk, Material = Enum.Material.Wood,
		CFrame = CFrame.new(base + Vector3.new(0, trunkHeight / 2 - 0.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
	})
	local top = base + Vector3.new(0, trunkHeight, 0)
	if s.Shape == "Round" then
		for i = 1, 3 do
			local r = rng:NextNumber(6, 9) * scale
			local offset = Vector3.new(rng:NextNumber(-2.5, 2.5), rng:NextNumber(-1, 2.5), rng:NextNumber(-2.5, 2.5)) * scale
			Builder.Part({
				Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(r, r, r),
				Color = s.Leaves[(i - 1) % #s.Leaves + 1], Material = Enum.Material.Grass, CanCollide = false,
				CFrame = CFrame.new(top + offset),
			})
		end
	elseif s.Shape == "Cone" then
		for i = 0, 2 do
			local w = (8 - i * 2.2) * scale
			local h = 4 * scale
			Builder.Part({
				Name = "Leaves", Size = Vector3.new(w, h, w), Color = s.Leaves[(i % #s.Leaves) + 1], Material = Enum.Material.Grass, CanCollide = false,
				CFrame = CFrame.new(top + Vector3.new(0, -3 * scale + i * 3.2 * scale, 0)) * CFrame.Angles(0, math.rad(45 * i), 0),
			})
		end
	elseif s.Shape == "Dead" then
		for i = 1, 3 do
			Builder.Deco({
				Name = "Branch", Size = Vector3.new(0.7 * scale, 5 * scale, 0.7 * scale), Color = s.Trunk, Material = Enum.Material.Wood,
				CFrame = CFrame.new(top - Vector3.new(0, i * 1.8 * scale, 0)) * CFrame.Angles(0, i * 2.1, math.rad(55)) * CFrame.new(0, 2 * scale, 0),
			})
		end
	elseif s.Shape == "Crystal" then
		for i = 1, 3 do
			local h = rng:NextNumber(3, 6) * scale
			local crystal = Builder.Deco({
				Name = "Crystal", Size = Vector3.new(1.2 * scale, h, 1.2 * scale), Color = s.Leaves[1], Material = Enum.Material.Neon,
				CFrame = CFrame.new(top + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2))) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 3), rng:NextNumber(-0.5, 0.5)),
			})
			crystal.CanCollide = false
		end
	end
end

function Builder.Forest(center, radius, count, styles, scaleMin, scaleMax, rng, avoid)
	local placed = 0
	for _ = 1, count * 2 do
		if placed >= count then
			break
		end
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = math.sqrt(rng:NextNumber()) * radius
		local x = center.X + math.cos(angle) * dist
		local z = center.Z + math.sin(angle) * dist
		local ok = true
		if avoid then
			for _, a in ipairs(avoid) do
				if (Vector3.new(x, 0, z) - Vector3.new(a.P.X, 0, a.P.Z)).Magnitude < a.R then
					ok = false
					break
				end
			end
		end
		if ok then
			local y = Builder.GroundY(x, z, center.Y + 300)
			if y and y > 1.5 then
				Builder.Tree(Vector3.new(x, y, z), styles[rng:NextInteger(1, #styles)], rng:NextNumber(scaleMin, scaleMax), rng)
				placed += 1
			end
		end
	end
end

function Builder.Rock(position, size, color, material, rng)
	local rot = rng and CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)) or CFrame.new()
	return Builder.Part({
		Name = "Rock", Size = size, Color = color or Color3.fromRGB(110, 110, 115), Material = material or Enum.Material.Slate,
		CFrame = CFrame.new(position) * rot,
	})
end

function Builder.Rocks(center, radius, count, sizeMin, sizeMax, color, material, rng)
	for _ = 1, count do
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(0, radius)
		local x = center.X + math.cos(angle) * dist
		local z = center.Z + math.sin(angle) * dist
		local y = Builder.GroundY(x, z, center.Y + 300)
		if y then
			local s = rng:NextNumber(sizeMin, sizeMax)
			Builder.Rock(Vector3.new(x, y + s * 0.25, z), Vector3.new(s * rng:NextNumber(0.8, 1.4), s * rng:NextNumber(0.6, 1.0), s * rng:NextNumber(0.8, 1.4)), color, material, rng)
		end
	end
end

function Builder.Mushroom(position, color, scale)
	scale = scale or 1
	Builder.Deco({
		Name = "Stem", Size = Vector3.new(1.2, 4, 1.2) * scale, Color = Color3.fromRGB(235, 225, 210), Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(position + Vector3.new(0, 2 * scale, 0)),
	})
	local cap = Builder.Deco({
		Name = "Cap", Shape = Enum.PartType.Ball, Size = Vector3.new(5, 2.6, 5) * scale, Color = color, Material = Enum.Material.Neon,
		CFrame = CFrame.new(position + Vector3.new(0, 4.2 * scale, 0)),
	})
	return cap
end

---------------------------------------------------------------------------
-- Structures
---------------------------------------------------------------------------
-- Simple house: walls with a door gap, gabled roof (two wedges)
function Builder.House(position, yaw, size, palette)
	local w, d, h = size.X, size.Z, size.Y
	local cf = CFrame.new(position) * CFrame.Angles(0, yaw or 0, 0)
	local wall = palette.Wall or Color3.fromRGB(220, 210, 190)
	local wallMat = palette.WallMaterial or Enum.Material.Brick
	local roof = palette.Roof or Color3.fromRGB(150, 60, 50)
	local trim = palette.Trim or Color3.fromRGB(100, 75, 55)
	local t = 1
	-- floor
	Builder.Part({ Name = "Floor", Size = Vector3.new(w, 1, d), Color = trim, Material = Enum.Material.WoodPlanks, CFrame = cf * CFrame.new(0, 0.5, 0) })
	-- back + sides
	Builder.Part({ Name = "Wall", Size = Vector3.new(w, h, t), Color = wall, Material = wallMat, CFrame = cf * CFrame.new(0, h / 2 + 1, d / 2 - t / 2) })
	Builder.Part({ Name = "Wall", Size = Vector3.new(t, h, d), Color = wall, Material = wallMat, CFrame = cf * CFrame.new(-w / 2 + t / 2, h / 2 + 1, 0) })
	Builder.Part({ Name = "Wall", Size = Vector3.new(t, h, d), Color = wall, Material = wallMat, CFrame = cf * CFrame.new(w / 2 - t / 2, h / 2 + 1, 0) })
	-- front with door gap
	local door = 5
	local side = (w - door) / 2
	Builder.Part({ Name = "Wall", Size = Vector3.new(side, h, t), Color = wall, Material = wallMat, CFrame = cf * CFrame.new(-w / 2 + side / 2, h / 2 + 1, -d / 2 + t / 2) })
	Builder.Part({ Name = "Wall", Size = Vector3.new(side, h, t), Color = wall, Material = wallMat, CFrame = cf * CFrame.new(w / 2 - side / 2, h / 2 + 1, -d / 2 + t / 2) })
	Builder.Part({ Name = "Lintel", Size = Vector3.new(door, h - 8, t), Color = wall, Material = wallMat, CFrame = cf * CFrame.new(0, h + 1 - (h - 8) / 2, -d / 2 + t / 2) })
	-- trim beams
	for _, x in ipairs({ -w / 2, w / 2 }) do
		for _, z in ipairs({ -d / 2, d / 2 }) do
			Builder.Deco({ Name = "Beam", Size = Vector3.new(1.3, h, 1.3), Color = trim, Material = Enum.Material.Wood, CFrame = cf * CFrame.new(x, h / 2 + 1, z) })
		end
	end
	-- windows
	Builder.Deco({ Name = "Window", Size = Vector3.new(3, 3, 0.4), Color = Color3.fromRGB(255, 220, 140), Material = Enum.Material.Neon, CFrame = cf * CFrame.new(-w / 4 - 1, h * 0.6 + 1, -d / 2 - 0.1) })
	Builder.Deco({ Name = "Window", Size = Vector3.new(3, 3, 0.4), Color = Color3.fromRGB(255, 220, 140), Material = Enum.Material.Neon, CFrame = cf * CFrame.new(w / 4 + 1, h * 0.6 + 1, -d / 2 - 0.1) })
	-- roof
	local roofH = math.min(w, d) * 0.45
	local overhang = 2
	Builder.Wedge({ Name = "Roof", Size = Vector3.new(w + overhang, roofH, d / 2 + overhang / 2), Color = roof, Material = Enum.Material.Slate,
		CFrame = cf * CFrame.new(0, h + 1 + roofH / 2, -d / 4 - overhang / 4) })
	-- A WedgePart's slope faces -Z (its tall face is at +Z), so the front half
	-- is used as-is and the back half is turned around to form a gable.
	Builder.Wedge({ Name = "Roof", Size = Vector3.new(w + overhang, roofH, d / 2 + overhang / 2), Color = roof, Material = Enum.Material.Slate,
		CFrame = cf * CFrame.new(0, h + 1 + roofH / 2, d / 4 + overhang / 4) * CFrame.Angles(0, math.pi, 0) })
end

function Builder.Wall(a, b, height, thickness, color, material)
	local mid = (a + b) / 2
	local length = (b - a).Magnitude
	return Builder.Part({
		Name = "Wall", Size = Vector3.new(thickness, height, length), Color = color, Material = material or Enum.Material.Cobblestone,
		CFrame = CFrame.lookAt(mid + Vector3.new(0, height / 2, 0), b + Vector3.new(0, height / 2, 0)),
	})
end

function Builder.Pillar(position, height, width, color, material, broken)
	local h = broken and height * 0.55 or height
	Builder.Part({ Name = "PillarBase", Size = Vector3.new(width + 1.5, 1.5, width + 1.5), Color = color, Material = material, CFrame = CFrame.new(position + Vector3.new(0, 0.75, 0)) })
	Builder.Part({ Name = "Pillar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, width, width), Color = color, Material = material,
		CFrame = CFrame.new(position + Vector3.new(0, h / 2 + 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	if not broken then
		Builder.Part({ Name = "PillarCap", Size = Vector3.new(width + 1.5, 1.5, width + 1.5), Color = color, Material = material, CFrame = CFrame.new(position + Vector3.new(0, h + 2.25, 0)) })
	end
end

function Builder.Tower(position, height, radius, color, material, roofColor)
	Builder.Part({ Name = "Tower", Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, radius * 2, radius * 2), Color = color, Material = material,
		CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	if roofColor then
		Builder.Part({ Name = "TowerTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, radius * 2 + 3, radius * 2 + 3), Color = roofColor, Material = Enum.Material.Slate,
			CFrame = CFrame.new(position + Vector3.new(0, height + 1, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	end
end

-- Spiral of stepping platforms around a vertical axis (climbable)
function Builder.SpiralSteps(center, radius, startY, endY, color, material, stepSize)
	local steps = math.ceil((endY - startY) / 3.2)
	for i = 0, steps do
		local angle = i * 0.55
		local y = startY + (endY - startY) * (i / steps)
		Builder.Part({
			Name = "Step", Size = stepSize or Vector3.new(6, 1, 5), Color = color, Material = material,
			CFrame = CFrame.new(center.X + math.cos(angle) * radius, y, center.Z + math.sin(angle) * radius) * CFrame.Angles(0, -angle, 0),
		})
	end
end

function Builder.Lamp(position, color, height)
	height = height or 10
	Builder.Deco({ Name = "LampPost", Size = Vector3.new(0.6, height, 0.6), Color = Color3.fromRGB(50, 45, 40), Material = Enum.Material.Metal, CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) })
	local bulb = Builder.Deco({ Name = "Lamp", Size = Vector3.new(1.4, 1.6, 1.4), Color = color or Color3.fromRGB(255, 210, 130), Material = Enum.Material.Neon, CFrame = CFrame.new(position + Vector3.new(0, height + 0.6, 0)) })
	local light = Instance.new("PointLight")
	light.Color = color or Color3.fromRGB(255, 210, 130)
	light.Range = 22
	light.Brightness = 1.4
	light.Shadows = false
	light.Parent = bulb
	return bulb
end

function Builder.Campfire(position)
	for i = 0, 5 do
		local a = i * math.pi / 3
		Builder.Deco({ Name = "Stone", Size = Vector3.new(1.2, 0.8, 1.2), Color = Color3.fromRGB(100, 100, 100), Material = Enum.Material.Slate,
			CFrame = CFrame.new(position + Vector3.new(math.cos(a) * 2, 0.4, math.sin(a) * 2)) })
	end
	local logs = Builder.Deco({ Name = "Logs", Size = Vector3.new(3, 0.8, 0.8), Color = Color3.fromRGB(90, 60, 40), Material = Enum.Material.Wood, CFrame = CFrame.new(position + Vector3.new(0, 0.5, 0)) })
	local fire = Instance.new("Fire")
	fire.Size = 5
	fire.Heat = 8
	fire.Parent = logs
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 80)
	light.Range = 20
	light.Brightness = 2
	light.Parent = logs
	return logs
end

function Builder.Crate(position, size, rng)
	return Builder.Part({ Name = "Crate", Size = Vector3.new(size, size, size), Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.WoodPlanks,
		CFrame = CFrame.new(position + Vector3.new(0, size / 2, 0)) * CFrame.Angles(0, rng and rng:NextNumber(0, 1) or 0, 0) })
end

function Builder.Barrel(position)
	return Builder.Part({ Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.5, 2.6, 2.6), Color = Color3.fromRGB(120, 80, 50), Material = Enum.Material.Wood,
		CFrame = CFrame.new(position + Vector3.new(0, 1.75, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
end

function Builder.Crystal(position, color, height, withLight)
	local c = Builder.Deco({
		Name = "Crystal", Size = Vector3.new(height * 0.3, height, height * 0.3), Color = color, Material = Enum.Material.Neon,
		CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, math.rad(45), math.rad(8)),
	})
	if withLight then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = height * 3
		light.Brightness = 1.5
		light.Parent = c
	end
	return c
end

function Builder.Banner(position, color, height)
	height = height or 12
	Builder.Deco({ Name = "Pole", Size = Vector3.new(0.5, height, 0.5), Color = Color3.fromRGB(70, 60, 50), Material = Enum.Material.Wood, CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) })
	Builder.Deco({ Name = "Banner", Size = Vector3.new(3, 5, 0.2), Color = color, Material = Enum.Material.Fabric, CFrame = CFrame.new(position + Vector3.new(1.7, height - 3, 0)) })
end

function Builder.Bridge(a, b, width, deckY, color, material)
	local flatA = Vector3.new(a.X, deckY, a.Z)
	local flatB = Vector3.new(b.X, deckY, b.Z)
	local mid = (flatA + flatB) / 2
	local length = (flatB - flatA).Magnitude
	local cf = CFrame.lookAt(mid, flatB)
	Builder.Part({ Name = "BridgeDeck", Size = Vector3.new(width, 2, length), Color = color, Material = material, CFrame = cf })
	Builder.Part({ Name = "BridgeRail", Size = Vector3.new(1, 3, length), Color = color, Material = material, CFrame = cf * CFrame.new(-width / 2 + 0.5, 2.5, 0) })
	Builder.Part({ Name = "BridgeRail", Size = Vector3.new(1, 3, length), Color = color, Material = material, CFrame = cf * CFrame.new(width / 2 - 0.5, 2.5, 0) })
	-- Ramps at both ends so players can walk on without jumping
	local deckTop = deckY + 1
	local dir = (flatB - flatA).Unit
	for _, endInfo in ipairs({ { flatA, -dir }, { flatB, dir } }) do
		local endPos, outward = endInfo[1], endInfo[2]
		local rampLength = 16
		local rampCenter = endPos + outward * (rampLength / 2)
		local ground = Builder.GroundY(rampCenter.X, rampCenter.Z, deckY + 40, 80)
		if ground and ground < deckTop - 0.5 then
			local h = deckTop - ground
			local pos = Vector3.new(rampCenter.X, ground + h / 2, rampCenter.Z)
			-- tall face (+Z) toward the bridge
			Builder.Wedge({ Name = "BridgeRamp", Size = Vector3.new(width, h, rampLength), Color = color, Material = material,
				CFrame = CFrame.lookAt(pos, pos + outward) })
		end
	end
	local pillars = math.floor(length / 40)
	for i = 1, pillars do
		local p = flatA:Lerp(flatB, i / (pillars + 1))
		Builder.Part({ Name = "BridgePillar", Size = Vector3.new(width * 0.6, deckY + 30, 5), Color = color, Material = material,
			CFrame = CFrame.lookAt(Vector3.new(p.X, (deckY - 30) / 2, p.Z), Vector3.new(flatB.X, (deckY - 30) / 2, flatB.Z)) })
		Builder.Lamp(Vector3.new(p.X, deckY + 1, p.Z) + cf.RightVector * (width / 2 - 1.5), Color3.fromRGB(255, 220, 150), 8)
	end
end

function Builder.Platform(center, size, color, material)
	return Builder.Part({ Name = "Platform", Size = size, Color = color, Material = material, CFrame = CFrame.new(center - Vector3.new(0, size.Y / 2, 0)) })
end

function Builder.Disc(center, radius, thickness, color, material)
	return Builder.Part({
		Name = "Disc", Shape = Enum.PartType.Cylinder, Size = Vector3.new(thickness, radius * 2, radius * 2), Color = color, Material = material,
		CFrame = CFrame.new(center - Vector3.new(0, thickness / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	})
end

-- Ring of pillars marking a boss arena
function Builder.ArenaRing(center, radius, count, color, material, height)
	for i = 0, count - 1 do
		local a = i / count * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		local y = Builder.GroundY(p.X, p.Z, center.Y + 60, 120) or center.Y
		Builder.Pillar(Vector3.new(p.X, y, p.Z), height or 16, 2.6, color, material, i % 3 == 1)
	end
end

function Builder.Hazard(part, damagePercent)
	CollectionService:AddTag(part, "Hazard")
	part:SetAttribute("DamagePercent", damagePercent)
end

function Builder.Waterfall(top, bottom, width)
	local height = top.Y - bottom.Y
	local fall = Builder.Deco({
		Name = "Waterfall", Size = Vector3.new(width, height, 1.5), Color = Color3.fromRGB(150, 210, 255), Material = Enum.Material.Glass,
		Transparency = 0.35, CanCollide = false, CFrame = CFrame.new((top + bottom) / 2),
	})
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(230, 245, 255))
	emitter.Rate = 25
	emitter.Lifetime = NumberRange.new(1, 1.6)
	emitter.Speed = NumberRange.new(2, 5)
	emitter.SpreadAngle = Vector2.new(180, 30)
	emitter.Size = NumberSequence.new(1.5, 4)
	emitter.Transparency = NumberSequence.new(0.4, 1)
	emitter.Parent = Builder.Deco({ Name = "Mist", Size = Vector3.new(width, 1, 4), Transparency = 1, CanCollide = false, CFrame = CFrame.new(bottom + Vector3.new(0, 1, 0)) })
	return fall
end

return Builder

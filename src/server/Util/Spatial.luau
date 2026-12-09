--[[
	Spatial
	Server-side hit detection helpers. All combat queries go through here so
	line-of-sight rules are applied consistently (no hitting through walls).
]]

local Players = game:GetService("Players")

local Spatial = {}

local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Include
worldParams.IgnoreWater = true

local enemyOverlap = OverlapParams.new()
enemyOverlap.FilterType = Enum.RaycastFilterType.Include

local enemiesFolder = nil
local resolveEnemy = nil -- function(model) -> enemy object or nil

function Spatial.Configure(worldFolder, enemyFolder, resolver)
	worldParams.FilterDescendantsInstances = { worldFolder, workspace.Terrain }
	enemiesFolder = enemyFolder
	enemyOverlap.FilterDescendantsInstances = { enemyFolder }
	resolveEnemy = resolver
end

-- True when nothing solid in the world blocks the segment a -> b
function Spatial.HasLineOfSight(a, b)
	local dir = b - a
	if dir.Magnitude < 0.5 then
		return true
	end
	local result = workspace:Raycast(a, dir, worldParams)
	return result == nil
end

function Spatial.WorldRaycast(origin, direction)
	return workspace:Raycast(origin, direction, worldParams)
end

-- Highest solid ground below a point (terrain or world geometry)
function Spatial.GroundY(x, z, fromY, depth)
	local start = Vector3.new(x, fromY or 900, z)
	local result = workspace:Raycast(start, Vector3.new(0, -(depth or 1800), 0), worldParams)
	if result then
		return result.Position.Y, result
	end
	return nil
end

local function collect(parts, origin, requireSight)
	local seen = {}
	local list = {}
	for _, part in ipairs(parts) do
		local model = part:FindFirstAncestorOfClass("Model")
		while model and model.Parent ~= enemiesFolder do
			model = model:FindFirstAncestorOfClass("Model")
		end
		if model and not seen[model] then
			seen[model] = true
			local enemy = resolveEnemy and resolveEnemy(model)
			if enemy and enemy:IsAlive() then
				if not requireSight or Spatial.HasLineOfSight(origin, enemy:GetPosition()) then
					table.insert(list, enemy)
				end
			end
		end
	end
	return list
end

-- Enemies overlapping an oriented box. origin is used for line-of-sight.
function Spatial.EnemiesInBox(cframe, size, origin)
	local parts = workspace:GetPartBoundsInBox(cframe, size, enemyOverlap)
	return collect(parts, origin or cframe.Position, true)
end

function Spatial.EnemiesInRadius(center, radius, requireSight)
	local parts = workspace:GetPartBoundsInRadius(center, radius, enemyOverlap)
	return collect(parts, center + Vector3.new(0, 2, 0), requireSight ~= false)
end

-- Living player characters within radius of a point
function Spatial.PlayersInRadius(center, radius)
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			if (root.Position - center).Magnitude <= radius then
				table.insert(list, player)
			end
		end
	end
	return list
end

-- Is a world point inside an oriented box (used for telegraphed rect attacks)
function Spatial.PointInBox(point, cframe, size)
	local localPoint = cframe:PointToObjectSpace(point)
	return math.abs(localPoint.X) <= size.X / 2
		and math.abs(localPoint.Y) <= size.Y / 2
		and math.abs(localPoint.Z) <= size.Z / 2
end

-- Flattens a direction onto the XZ plane and normalizes it (safe for bad input)
function Spatial.FlatUnit(direction, fallback)
	if typeof(direction) ~= "Vector3" then
		return fallback
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-3 or flat.Magnitude ~= flat.Magnitude then
		return fallback
	end
	return flat.Unit
end

return Spatial

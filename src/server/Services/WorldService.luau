--[[
	WorldService
	Builds the procedural world and owns every world interaction:
	  * terrain/structures for all 8 regions (World/Regions/*)
	  * waystones (attune -> checkpoint + fast travel destination)
	  * Sunstone shards (per-player collectibles; the client hides the ones a
	    player already owns, the server validates every claim)
	  * portals (level / quest gated)
	  * boss arena signs, lava/void hazards and fall recovery

	Position rules (Regions.luau): offsets are relative to the region centre;
	Y = 0 means "snap to ground", any other Y is an explicit height above the
	region's base height. Underground / sky regions resolve against FlatFloorY.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Regions = require(Shared.Config.Regions)
local Formulas = require(Shared.Util.Formulas)
local Remotes = require(Shared.Remotes)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local Spatial = require(script.Parent.Parent.Util.Spatial)
local Builder = require(script.Parent.Parent.World.Builder)

local WorldService = {}
local S

local SHARD_SKILLPOINT_EVERY = 5
local INTERACT_RANGE = 14
local VOID_DAMAGE = 0.12

local BUILDERS = {
	dawnreach = "Dawnreach",
	solenne = "Solenne",
	whisperwood = "Whisperwood",
	aurelith = "Aurelith",
	emberfall = "Emberfall",
	frostspire = "Frostspire",
	underdeep = "Underdeep",
	rift = "Rift",
}

local worldFolder
local menuFocus
local waystoneParts = {} -- id -> BasePart (the stone)
local shardParts = {} -- id -> BasePart
local shardInfo = {} -- id -> { Region, Hint }
local portalParts = {} -- id -> { Part, Def, Region }
local arenaSigns = {} -- bossId -> BasePart
local anchors = {}
local lastSafe = {} -- player -> Vector3
local hazardCooldown = {} -- player -> os.clock()

---------------------------------------------------------------------------
-- Position helpers
---------------------------------------------------------------------------
function WorldService.GetWorldFolder()
	return worldFolder
end

function WorldService.GetMenuFocus()
	return menuFocus
end

function WorldService.ResolvePosition(region, offset)
	local x = region.Center.X + offset.X
	local z = region.Center.Z + offset.Z
	local base = region.FlatFloorY or region.Center.Y
	if offset.Y ~= 0 then
		return Vector3.new(x, base + offset.Y, z)
	end
	if region.FlatFloorY then
		local y = Spatial.GroundY(x, z, base + 40, 100)
		return Vector3.new(x, y or base, z)
	end
	local y = Spatial.GroundY(x, z, 420, 600)
	return Vector3.new(x, y or (base + 10), z)
end

function WorldService.GetWaystoneSpawn(id)
	local part = waystoneParts[id] or waystoneParts[Regions.StartWaystone]
	if not part then
		return nil
	end
	local forward = part:GetAttribute("Facing") or Vector3.new(0, 0, 1)
	local position = part.Position + forward * 7
	local ground = Spatial.GroundY(position.X, position.Z, position.Y + 20, 60)
	position = Vector3.new(position.X, (ground or (part.Position.Y - part.Size.Y / 2)) + 3.5, position.Z)
	return CFrame.lookAt(position, position + forward)
end

function WorldService.GetArenaSign(bossId)
	return arenaSigns[bossId]
end

function WorldService.GetShardIds()
	local ids = {}
	for id in pairs(shardParts) do
		table.insert(ids, id)
	end
	return ids
end

local function playerNear(player, position, range)
	local _, _, root = S.PlayerService.GetCharacter(player)
	return root ~= nil and (root.Position - position).Magnitude <= range
end

local function prompt(parent, action, object, hold)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object or ""
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.Parent = parent
	return p
end

local function billboard(parent, title, subtitle, color, offsetY)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(220, 56)
	gui.StudsOffset = Vector3.new(0, offsetY or 4, 0)
	gui.MaxDistance = 90
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	local name = Instance.new("TextLabel")
	name.Name = "Title"
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0.55, 0)
	name.Font = Enum.Font.GothamBold
	name.TextScaled = true
	name.TextColor3 = color or Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.4
	name.Text = title
	name.Parent = gui
	local sub = Instance.new("TextLabel")
	sub.Name = "Subtitle"
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.new(0, 0, 0.55, 0)
	sub.Size = UDim2.new(1, 0, 0.45, 0)
	sub.Font = Enum.Font.Gotham
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(220, 220, 230)
	sub.TextStrokeTransparency = 0.5
	sub.Text = subtitle or ""
	sub.Parent = gui
	gui.Parent = parent
	return gui
end

---------------------------------------------------------------------------
-- Lighting (server sets the Dawnreach preset; the client blends per region)
---------------------------------------------------------------------------
local function setupLighting()
	local function ensure(className, name)
		local existing = Lighting:FindFirstChild(name)
		if existing then
			return existing
		end
		local inst = Instance.new(className)
		inst.Name = name
		inst.Parent = Lighting
		return inst
	end
	local preset = Regions.ById.dawnreach.Lighting
	local atmosphere = ensure("Atmosphere", "Atmosphere")
	atmosphere.Density = preset.AtmosphereDensity
	atmosphere.Haze = preset.AtmosphereHaze
	atmosphere.Color = preset.AtmosphereColor
	atmosphere.Decay = preset.AtmosphereDecay
	atmosphere.Glare = 0.2
	local bloom = ensure("BloomEffect", "Bloom")
	bloom.Intensity = 0.6
	bloom.Size = 28
	bloom.Threshold = 1.6
	local cc = ensure("ColorCorrectionEffect", "Grade")
	cc.TintColor = preset.Tint
	cc.Saturation = preset.Saturation
	cc.Contrast = preset.Contrast
	local rays = ensure("SunRaysEffect", "SunRays")
	rays.Intensity = 0.06
	rays.Spread = 0.6
	Lighting.ClockTime = preset.ClockTime
	Lighting.Brightness = preset.Brightness
	Lighting.Ambient = preset.Ambient
	Lighting.OutdoorAmbient = preset.OutdoorAmbient
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
end

---------------------------------------------------------------------------
-- Waystones
---------------------------------------------------------------------------
local function attune(player, id, silent)
	local profile = S.DataService.Get(player)
	if not profile then
		return
	end
	local info = Regions.Waystones[id]
	if not profile.waystones[id] then
		profile.waystones[id] = true
		if not silent then
			S.PlayerService.Notify(player, "Waystone attuned: " .. info.Name, "Discovery")
		end
	end
	if profile.checkpoint ~= id then
		profile.checkpoint = id
		if not silent then
			S.PlayerService.Notify(player, "Checkpoint set: " .. info.Name, "Info")
		end
	end
	S.PlayerService.MarkDirty(player)
end
WorldService.Attune = attune

local function buildWaystone(region, folder)
	local def = region.Waystone
	local base = WorldService.ResolvePosition(region, def.Offset)
	local regionCenter = Vector3.new(region.Center.X, base.Y, region.Center.Z)
	local facing = (regionCenter - base)
	facing = facing.Magnitude > 1 and facing.Unit or Vector3.new(0, 0, 1)
	Builder.SetTarget(folder)
	Builder.Disc(base + Vector3.new(0, 0.6, 0), 7, 1.2, Color3.fromRGB(120, 115, 125), Enum.Material.Slate)
	local stone = Builder.Part({
		Name = "Waystone_" .. def.Id, Size = Vector3.new(3, 9, 3), Color = Color3.fromRGB(90, 90, 105), Material = Enum.Material.Slate,
		CFrame = CFrame.new(base + Vector3.new(0, 5, 0)) * CFrame.Angles(0, math.rad(45), 0),
	})
	local rune = Builder.Deco({
		Name = "Rune", Size = Vector3.new(1.4, 1.4, 1.4), Color = Color3.fromRGB(255, 210, 120), Material = Enum.Material.Neon, CanCollide = false,
		CFrame = CFrame.new(base + Vector3.new(0, 11, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 210, 120)
	light.Range = 16
	light.Brightness = 1.2
	light.Parent = rune
	stone:SetAttribute("WaystoneId", def.Id)
	stone:SetAttribute("Facing", facing)
	CollectionService:AddTag(stone, "Waystone")
	CollectionService:AddTag(rune, "Spin")
	billboard(stone, def.Name, "Waystone", Color3.fromRGB(255, 220, 150), 7)
	local p = prompt(stone, "Attune / Travel", def.Name, 0.4)
	p.Triggered:Connect(function(player)
		if not playerNear(player, stone.Position, INTERACT_RANGE) then
			return
		end
		local profile = S.DataService.Get(player)
		if not profile then
			return
		end
		local wasAttuned = profile.waystones[def.Id]
		attune(player, def.Id, false)
		-- Healing at a waystone (out of combat)
		if not S.PlayerService.InCombat(player) then
			local _, humanoid = S.PlayerService.GetCharacter(player)
			if humanoid then
				S.PlayerService.Heal(player, humanoid.MaxHealth)
			end
		end
		if wasAttuned then
			Remotes.Get("OpenMap"):FireClient(player, def.Id)
		end
	end)
	waystoneParts[def.Id] = stone
end

local function onFastTravel(player, id)
	if not RateLimiter.Check(player, "FastTravel", 0.5, 2) then
		return
	end
	if typeof(id) ~= "string" or not Regions.Waystones[id] then
		return
	end
	local profile = S.DataService.Get(player)
	if not profile or not profile.waystones[id] then
		S.PlayerService.Notify(player, "That waystone is not attuned yet.", "Error")
		return
	end
	if not S.PlayerService.IsAlive(player) then
		return
	end
	if S.PlayerService.InCombat(player) then
		S.PlayerService.Notify(player, "Cannot fast travel while in combat.", "Error")
		return
	end
	local cframe = WorldService.GetWaystoneSpawn(id)
	if cframe and S.PlayerService.Teleport(player, cframe) then
		profile.checkpoint = id
		lastSafe[player] = cframe.Position
		S.PlayerService.MarkDirty(player)
		S.PlayerService.Notify(player, "Travelled to " .. Regions.Waystones[id].Name, "Info")
	end
end

---------------------------------------------------------------------------
-- Sunstone shards
---------------------------------------------------------------------------
local function countShards(profile)
	local n = 0
	for _ in pairs(profile.shards) do
		n += 1
	end
	return n
end

local function buildShard(region, def, folder)
	local position = anchors[def.Id]
	if not position then
		position = WorldService.ResolvePosition(region, def.Offset)
		if def.Offset.Y == 0 then
			position += Vector3.new(0, 2, 0)
		end
	end
	Builder.SetTarget(folder)
	local shard = Builder.Deco({
		Name = "Shard_" .. def.Id, Size = Vector3.new(1.4, 2.6, 1.4), Color = Color3.fromRGB(255, 200, 80), Material = Enum.Material.Neon,
		CanCollide = false, CFrame = CFrame.new(position + Vector3.new(0, 1.3, 0)) * CFrame.Angles(0, 0, math.rad(12)),
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 90)
	light.Range = 12
	light.Brightness = 2
	light.Parent = shard
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = Color3.fromRGB(255, 220, 120)
	sparkle.Parent = shard
	shard:SetAttribute("ShardId", def.Id)
	CollectionService:AddTag(shard, "Shard")
	CollectionService:AddTag(shard, "Spin")
	shardParts[def.Id] = shard
	shardInfo[def.Id] = { Region = region, Hint = def.Hint }

	local p = prompt(shard, "Collect", "Sunstone Shard", 0.6)
	p.Triggered:Connect(function(player)
		if not playerNear(player, shard.Position, INTERACT_RANGE) then
			return
		end
		local profile = S.DataService.Get(player)
		if not profile or profile.shards[def.Id] then
			return
		end
		profile.shards[def.Id] = true
		local total = countShards(profile)
		local level = region.Levels[1]
		local reward = { XP = Formulas.QuestXP(level, 0.35), Gold = Formulas.QuestGold(level, 0.35), Items = {}, Source = "Sunstone Shard" }
		S.LootService.GiveBundle(player, reward)
		if total % SHARD_SKILLPOINT_EVERY == 0 then
			profile.skillPoints += 1
			player:SetAttribute("SkillPoints", profile.skillPoints)
			S.PlayerService.Notify(player, "The shards resonate: +1 Skill Point!", "Reward")
		end
		S.PlayerService.Notify(player, string.format("Sunstone Shard %d / %d", total, Regions.TotalShards), "Discovery")
		S.QuestService.OnShardsChanged(player)
		S.PlayerService.MarkDirty(player)
	end)
end

---------------------------------------------------------------------------
-- Portals
---------------------------------------------------------------------------
local function buildPortal(region, def, folder)
	local base = WorldService.ResolvePosition(region, def.Offset)
	Builder.SetTarget(folder)
	local color = def.Color or Color3.fromRGB(160, 120, 255)
	local frameColor = Color3.fromRGB(60, 55, 70)
	local facing = Vector3.new(region.Center.X, base.Y, region.Center.Z) - base
	facing = facing.Magnitude > 1 and facing.Unit or Vector3.new(0, 0, 1)
	local cf = CFrame.lookAt(base, base + facing)
	Builder.Part({ Name = "PortalPillar", Size = Vector3.new(2.5, 16, 2.5), Color = frameColor, Material = Enum.Material.Slate, CFrame = cf * CFrame.new(-6, 8, 0) })
	Builder.Part({ Name = "PortalPillar", Size = Vector3.new(2.5, 16, 2.5), Color = frameColor, Material = Enum.Material.Slate, CFrame = cf * CFrame.new(6, 8, 0) })
	Builder.Part({ Name = "PortalLintel", Size = Vector3.new(15, 2.5, 3), Color = frameColor, Material = Enum.Material.Slate, CFrame = cf * CFrame.new(0, 17, 0) })
	local surface = Builder.Deco({ Name = "Portal_" .. def.Id, Size = Vector3.new(9.5, 14.5, 0.4), Color = color, Material = Enum.Material.Neon, Transparency = 0.25,
		CanCollide = false, CFrame = cf * CFrame.new(0, 8, 0) })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 20
	light.Parent = surface
	local swirl = Instance.new("ParticleEmitter")
	swirl.Color = ColorSequence.new(color)
	swirl.LightEmission = 1
	swirl.Rate = 20
	swirl.Lifetime = NumberRange.new(1, 1.5)
	swirl.Speed = NumberRange.new(1, 3)
	swirl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	swirl.Parent = surface
	surface:SetAttribute("PortalId", def.Id)
	surface:SetAttribute("MinLevel", def.MinLevel or 1)
	local target = Regions.Waystones[def.Target]
	billboard(surface, def.Name, target and ("To " .. target.Name .. (def.MinLevel and def.MinLevel > 1 and ("  (Lv " .. def.MinLevel .. ")") or "")) or "", color, 10)
	portalParts[def.Id] = { Part = surface, Def = def, Region = region }

	local p = prompt(surface, "Enter", def.Name, 0.5)
	p.Triggered:Connect(function(player)
		if not playerNear(player, surface.Position, INTERACT_RANGE + 4) then
			return
		end
		local profile = S.DataService.Get(player)
		if not profile or not target then
			return
		end
		local bypass = def.QuestBypass and (profile.quests.completed[def.QuestBypass] or profile.quests.active[def.QuestBypass])
		if profile.level < (def.MinLevel or 1) and not bypass then
			S.PlayerService.Notify(player, string.format("The gate rejects you. Reach level %d.", def.MinLevel), "Error")
			return
		end
		local cframe = WorldService.GetWaystoneSpawn(def.Target)
		if cframe and S.PlayerService.Teleport(player, cframe) then
			-- Portal destinations are attuned automatically so the way back is never lost
			attune(player, def.Target, false)
			lastSafe[player] = cframe.Position
		end
	end)
end

---------------------------------------------------------------------------
-- Boss arena signs
---------------------------------------------------------------------------
local function buildArenaSign(region, folder)
	local entry = region.Boss
	if not entry then
		return
	end
	local Bosses = require(Shared.Config.Bosses)
	local def = Bosses.Get(entry.Id)
	if not def then
		return
	end
	local center = WorldService.ResolvePosition(region, entry.Offset)
	local regionCenter = Vector3.new(region.Center.X, center.Y, region.Center.Z)
	local dir = regionCenter - center
	dir = dir.Magnitude > 1 and dir.Unit or Vector3.new(-1, 0, 0)
	local signPos = center + dir * (entry.Radius + 9)
	local ground = Spatial.GroundY(signPos.X, signPos.Z, signPos.Y + 60, 140)
	signPos = Vector3.new(signPos.X, ground or signPos.Y, signPos.Z)
	Builder.SetTarget(folder)
	local post = Builder.Part({ Name = "ArenaSign_" .. def.Id, Size = Vector3.new(1, 6, 1), Color = Color3.fromRGB(70, 55, 45), Material = Enum.Material.Wood,
		CFrame = CFrame.new(signPos + Vector3.new(0, 3, 0)) })
	post:SetAttribute("BossId", def.Id)
	post:SetAttribute("RespawnAt", 0)
	billboard(post, def.Name, string.format("%s - Lv %d", def.Title or "Boss", def.Level or 1), Color3.fromRGB(255, 120, 100), 5)
	CollectionService:AddTag(post, "ArenaSign")
	arenaSigns[def.Id] = post
end

---------------------------------------------------------------------------
-- Hazards & fall recovery
---------------------------------------------------------------------------
local function hookHazard(part)
	part.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		local now = os.clock()
		if (hazardCooldown[player] or 0) > now then
			return
		end
		hazardCooldown[player] = now + 0.6
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			local amount = humanoid.MaxHealth * (part:GetAttribute("DamagePercent") or 0.05)
			humanoid:TakeDamage(amount)
			S.PlayerService.TagCombat(player)
			S.CombatService.SendDamageNumber(hit.Position, amount, false, "Burn")
		end
	end)
end

local function recoveryTick()
	for _, player in ipairs(Players:GetPlayers()) do
		local _, humanoid, root = S.PlayerService.GetCharacter(player)
		if humanoid and root and humanoid.Health > 0 then
			local pos = root.Position
			local safeBase = lastSafe[player]
			local fellFromSky = safeBase and safeBase.Y > 450 and pos.Y < 480
			local fellThrough = pos.Y < -470
			if fellFromSky or fellThrough then
				local destination = safeBase and not fellThrough and safeBase or nil
				local cframe
				if destination then
					cframe = CFrame.new(destination + Vector3.new(0, 4, 0))
				else
					local profile = S.DataService.Get(player)
					cframe = WorldService.GetWaystoneSpawn(profile and profile.checkpoint or Regions.StartWaystone)
				end
				root.AssemblyLinearVelocity = Vector3.zero
				if cframe then
					S.PlayerService.Teleport(player, cframe)
				end
				humanoid:TakeDamage(humanoid.MaxHealth * VOID_DAMAGE)
				S.PlayerService.Notify(player, "The void spits you back out...", "Warning")
			elseif humanoid.FloorMaterial ~= Enum.Material.Air and humanoid.FloorMaterial ~= Enum.Material.Water then
				-- Only remember solid, non-hazard ground
				local floor = Spatial.WorldRaycast(pos, Vector3.new(0, -8, 0))
				if floor and not (floor.Instance and CollectionService:HasTag(floor.Instance, "Hazard")) then
					lastSafe[player] = pos
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
function WorldService.Build()
	local existingBase = workspace:FindFirstChild("Baseplate")
	if existingBase then
		existingBase:Destroy()
	end
	setupLighting()

	-- Ocean covering the whole surface map
	Builder.Sea(-512, 2816, -2048, 512, Regions.SeaLevel)

	local regionsFolder = Builder.Folder("Regions", worldFolder)
	for _, region in ipairs(Regions.List) do
		local folder = Builder.Folder(region.Id, regionsFolder)
		Builder.SetTarget(folder)
		local moduleName = BUILDERS[region.Id]
		local module = moduleName and script.Parent.Parent.World.Regions:FindFirstChild(moduleName)
		if module then
			local ok, result = pcall(function()
				local build = require(module)
				return build(region, Random.new(region.Index * 7919))
			end)
			if ok then
				if typeof(result) == "table" then
					for id, position in pairs(result) do
						anchors[id] = position
					end
				end
			else
				warn(string.format("[WorldService] region %s failed to build: %s", region.Id, tostring(result)))
			end
		else
			warn("[WorldService] no builder for region " .. region.Id)
		end
	end

	-- Interactive objects (after all terrain exists so ground snapping works)
	local interact = Builder.Folder("Interactables", worldFolder)
	for _, region in ipairs(Regions.List) do
		local ok, err = pcall(function()
			buildWaystone(region, interact)
			for _, shard in ipairs(region.Shards) do
				buildShard(region, shard, interact)
			end
			for _, portal in ipairs(region.Portals or {}) do
				buildPortal(region, portal, interact)
			end
			buildArenaSign(region, interact)
		end)
		if not ok then
			warn(string.format("[WorldService] interactables for %s failed: %s", region.Id, tostring(err)))
		end
	end
	Builder.SetTarget(worldFolder)

	for _, part in ipairs(CollectionService:GetTagged("Hazard")) do
		hookHazard(part)
	end

	-- Menu camera focus: overlooking Dawnreach from the sea
	local start = WorldService.GetWaystoneSpawn(Regions.StartWaystone)
	if start then
		menuFocus.CFrame = CFrame.new(start.Position + Vector3.new(0, 30, 0))
	end
	workspace:SetAttribute("MenuCamera", CFrame.lookAt(Vector3.new(-160, 70, 230), Vector3.new(-20, 20, 20)))
	print(string.format("[WorldService] built %d parts, %d shards, %d waystones", Builder.PartCount(), Regions.TotalShards, #Regions.List))
end

function WorldService.Init(registry)
	S = registry
	worldFolder = workspace:FindFirstChild("World") or Instance.new("Folder")
	worldFolder.Name = "World"
	worldFolder.Parent = workspace
	Builder.SetTarget(worldFolder)

	menuFocus = Instance.new("Part")
	menuFocus.Name = "MenuFocus"
	menuFocus.Anchored = true
	menuFocus.CanCollide = false
	menuFocus.CanQuery = false
	menuFocus.Transparency = 1
	menuFocus.Size = Vector3.new(1, 1, 1)
	menuFocus.CFrame = CFrame.new(-40, 40, 40)
	menuFocus.Parent = workspace
end

function WorldService.Start()
	Remotes.Get("FastTravel").OnServerEvent:Connect(onFastTravel)
	Players.PlayerRemoving:Connect(function(player)
		lastSafe[player] = nil
		hazardCooldown[player] = nil
	end)
	CollectionService:GetInstanceAddedSignal("Hazard"):Connect(hookHazard)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(recoveryTick)
			if not ok then
				warn("[WorldService] recovery error: " .. tostring(err))
			end
		end
	end)
end

return WorldService

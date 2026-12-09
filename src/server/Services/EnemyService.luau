--[[
	EnemyService
	Spawners, the enemy registry and the central AI scheduler.

	Performance
	  * One Heartbeat loop drives every enemy. Each enemy thinks on its own
	    schedule: 0.15 s in combat, 0.6 s idle near players, 2 s when dormant.
	  * Spawners only populate while a player is within SpawnerActivationRadius
	    and despawn idle enemies after SpawnerDespawnDelay without players.
	  * Enemy physics are owned by the server (SetNetworkOwner(nil)) so clients
	    can never teleport or freeze them.

	Death pipeline (single path for every cause of death)
	  Humanoid.HealthChanged <= 0 -> onEnemyDied -> LootService (XP, gold,
	  drops, quests) -> BossService (if boss) -> corpse fade -> respawn timer.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Enemies = require(Shared.Config.Enemies)
local Regions = require(Shared.Config.Regions)
local Remotes = require(Shared.Remotes)

local Server = script.Parent.Parent
local Spatial = require(Server.Util.Spatial)
local Enemy = require(Server.Enemies.Enemy)
local Brain = require(Server.Enemies.Brain)
local BossBrain = require(Server.Enemies.BossBrain)
local AttackLibrary = require(Server.Enemies.AttackLibrary)

local EnemyService = {}

local S = nil
local enemiesFolder = nil
local byModel = {} -- [model] = enemy
local active = {} -- list of live enemies
local spawners = {}
local rng = Random.new()

local FX_RADIUS = 220

---------------------------------------------------------------------------
-- Broadcasting
---------------------------------------------------------------------------
local function broadcast(enemy, action, payload)
	if not enemy.Model then
		return
	end
	local data = payload and table.clone(payload) or {}
	data.m = enemy.Model
	data.a = action
	local pos = enemy:GetPosition()
	local remote = Remotes.Get("EnemyFX")
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local focus = root and root.Position or (player.ReplicationFocus and player.ReplicationFocus.Position)
		if focus and (focus - pos).Magnitude <= FX_RADIUS then
			remote:FireClient(player, data)
		end
	end
end

---------------------------------------------------------------------------
-- Registry
---------------------------------------------------------------------------
function EnemyService.Resolve(model)
	return byModel[model]
end

function EnemyService.GetActive()
	return active
end

function EnemyService.EnemiesNear(position, radius)
	local list = {}
	for _, enemy in ipairs(active) do
		if enemy:IsAlive() and (enemy:GetPosition() - position).Magnitude <= radius then
			table.insert(list, enemy)
		end
	end
	return list
end

local function removeFromActive(enemy)
	for i, e in ipairs(active) do
		if e == enemy then
			table.remove(active, i)
			break
		end
	end
	if enemy.Model then
		byModel[enemy.Model] = nil
	end
end

local function onEnemyDied(enemy)
	if enemy.Dead then
		return
	end
	enemy.Dead = true
	enemy.Busy = false
	broadcast(enemy, "Death", { boss = enemy.IsBoss })

	local ok, err = pcall(S.LootService.OnEnemyKilled, enemy)
	if not ok then
		warn("[EnemyService] loot error: " .. tostring(err))
	end
	if enemy.IsBoss then
		local bossOk, bossErr = pcall(S.BossService.OnBossDied, enemy)
		if not bossOk then
			warn("[EnemyService] boss death error: " .. tostring(bossErr))
		end
	end

	-- Minions vanish with their summoner
	for _, minion in ipairs(enemy.Minions) do
		if minion:IsAlive() then
			minion.Humanoid.Health = 0
		end
	end

	local spawner = enemy.Spawner
	if spawner then
		for i, e in ipairs(spawner.Alive) do
			if e == enemy then
				table.remove(spawner.Alive, i)
				break
			end
		end
		local tier = GameConfig.Tiers[enemy.Tier] or GameConfig.Tiers.Normal
		table.insert(spawner.Respawns, os.clock() + tier.Respawn)
	end

	if enemy.Tracks then
		for _, track in pairs(enemy.Tracks) do
			track:Stop(0.1)
		end
	end
	if enemy.Root then
		enemy.Root.Anchored = true
	end
	task.delay(enemy.IsBoss and 6 or GameConfig.Enemies.MaxCorpseTime, function()
		removeFromActive(enemy)
		if enemy.Model then
			enemy.Model:Destroy()
		end
	end)
end

--[[
	Spawn any enemy definition (regular or boss).
	opts: same as Enemy.new plus nothing else
]]
function EnemyService.SpawnEnemy(def, cframe, opts)
	local enemy = Enemy.new(def, opts)
	enemy.OnBroadcast = broadcast
	local ok, err = pcall(function()
		enemy:Spawn(cframe, enemiesFolder)
	end)
	if not ok then
		warn("[EnemyService] failed to spawn " .. tostring(def.Id) .. ": " .. tostring(err))
		if enemy.Model then
			enemy.Model:Destroy()
		end
		return nil
	end
	byModel[enemy.Model] = enemy
	table.insert(active, enemy)
	enemy.NextThink = os.clock() + rng:NextNumber(0, 0.3)
	enemy.Humanoid.HealthChanged:Connect(function(health)
		if health <= 0 and not enemy.Dead then
			onEnemyDied(enemy)
		end
	end)
	return enemy
end

function EnemyService.SpawnMinion(defId, position, summoner)
	local def = Enemies.Get(defId)
	if not def then
		return nil
	end
	local y = Spatial.GroundY(position.X, position.Z, position.Y + 20, 80) or position.Y
	local cframe = CFrame.new(position.X, y + 4, position.Z)
	local level = math.max(def.Level, summoner and summoner.Level - 2 or def.Level)
	local minion = EnemyService.SpawnEnemy(def, cframe, {
		Level = level,
		Minion = true,
		Summoner = summoner,
		Home = cframe.Position,
		HPMult = 0.6,
	})
	if minion and summoner and summoner.Target then
		minion.Target = summoner.Target
	end
	if minion then
		-- Minions expire so arenas never fill up
		task.delay(75, function()
			if minion:IsAlive() and not minion.Target then
				removeFromActive(minion)
				minion:Destroy()
			end
		end)
	end
	return minion
end

---------------------------------------------------------------------------
-- Spawners
---------------------------------------------------------------------------
local function spawnFromSpawner(spawner)
	local angle = rng:NextNumber(0, math.pi * 2)
	local dist = rng:NextNumber(0, spawner.Radius)
	local x = spawner.Position.X + math.cos(angle) * dist
	local z = spawner.Position.Z + math.sin(angle) * dist
	local y = Spatial.GroundY(x, z, spawner.Position.Y + 30, 90) or spawner.Position.Y
	local cframe = CFrame.new(x, y + 5, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local enemy = EnemyService.SpawnEnemy(spawner.Def, cframe, {
		Spawner = spawner,
		Home = Vector3.new(spawner.Position.X, y, spawner.Position.Z),
	})
	if enemy then
		table.insert(spawner.Alive, enemy)
	end
end

local function nearestPlayerDistance(position, players)
	local best = math.huge
	for _, player in ipairs(players) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local d = (root.Position - position).Magnitude
			if d < best then
				best = d
			end
		end
	end
	return best
end

local function spawnerTick()
	local now = os.clock()
	local players = Players:GetPlayers()
	for _, spawner in ipairs(spawners) do
		local near = nearestPlayerDistance(spawner.Position, players) <= GameConfig.Enemies.SpawnerActivationRadius
		if near then
			spawner.LastActive = now
			if not spawner.Active then
				spawner.Active = true
				spawner.Respawns = {}
			end
			-- respawns that are due
			for i = #spawner.Respawns, 1, -1 do
				if spawner.Respawns[i] <= now then
					table.remove(spawner.Respawns, i)
				end
			end
			local missing = spawner.Count - #spawner.Alive - #spawner.Respawns
			for _ = 1, math.max(0, missing) do
				spawnFromSpawner(spawner)
			end
		elseif spawner.Active and now - spawner.LastActive > GameConfig.Enemies.SpawnerDespawnDelay then
			spawner.Active = false
			for i = #spawner.Alive, 1, -1 do
				local enemy = spawner.Alive[i]
				if not enemy.Target then
					table.remove(spawner.Alive, i)
					removeFromActive(enemy)
					enemy:Destroy()
				end
			end
			spawner.Respawns = {}
		end
	end
end

---------------------------------------------------------------------------
-- AI scheduler & statuses
---------------------------------------------------------------------------
local function thinkTick()
	local now = os.clock()
	local players = Players:GetPlayers()
	local cfg = GameConfig.Enemies
	for i = #active, 1, -1 do
		local enemy = active[i]
		if enemy and not enemy.Dead and now >= enemy.NextThink then
			if not enemy.Model.Parent or not enemy.Root or not enemy.Root.Parent then
				table.remove(active, i)
			else
				local nearest = nearestPlayerDistance(enemy:GetPosition(), players)
				local interval
				if enemy.Target or enemy.IsBoss and enemy.Encounter and enemy.Encounter.State == "Fighting" then
					interval = cfg.ActiveThinkInterval
				elseif nearest <= cfg.DormantRadius then
					interval = cfg.IdleThinkInterval
				else
					interval = cfg.DormantThinkInterval
				end
				enemy.NextThink = now + interval
				if nearest <= cfg.DormantRadius or enemy.Target then
					local brain = enemy.IsBoss and BossBrain or Brain
					local ok, err = pcall(brain.Think, enemy, now, players)
					if not ok then
						warn("[EnemyService] think error for " .. enemy.Def.Id .. ": " .. tostring(err))
					end
				end
				-- fell out of the world
				if enemy.Root.Position.Y < -1000 then
					enemy.Humanoid.Health = 0
				end
			end
		end
	end
end

local function statusTick()
	local now = os.clock()
	for _, enemy in ipairs(active) do
		if enemy:IsAlive() then
			local burn = enemy.Statuses.Burn
			if burn then
				if burn.Until <= now then
					enemy.Statuses.Burn = nil
				elseif now >= burn.NextTick then
					burn.NextTick = now + 0.5
					local source = burn.Source
					local amount = burn.DPS * 0.5
					local dealt = enemy:TakeDamage(amount, source and source.Parent and source or nil, { Kind = "Status" })
					if dealt > 0 then
						S.CombatService.SendDamageNumber(enemy:GetPosition(), dealt, false, "Burn")
					end
				end
			end
			local weaken = enemy.Statuses.Weaken
			if weaken and weaken.Until <= now then
				enemy.Statuses.Weaken = nil
			end
			local slow = enemy.Statuses.Slow
			if slow and slow.Until <= now then
				enemy.Statuses.Slow = nil
				enemy:UpdateSpeed()
			end
		end
	end
end

---------------------------------------------------------------------------
-- Init / Start
---------------------------------------------------------------------------
local function registerGroups()
	local function ensure(name)
		local ok, registered = pcall(function()
			return PhysicsService:IsCollisionGroupRegistered(name)
		end)
		if not ok or not registered then
			pcall(function()
				PhysicsService:RegisterCollisionGroup(name)
			end)
		end
	end
	ensure("Players")
	ensure("Enemies")
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable("Players", "Players", false)
		PhysicsService:CollisionGroupSetCollidable("Enemies", "Enemies", false)
		PhysicsService:CollisionGroupSetCollidable("Enemies", "Players", false)
	end)
end

function EnemyService.Init(registry)
	S = registry
	registerGroups()
	enemiesFolder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
	enemiesFolder.Name = "Enemies"
	enemiesFolder.Parent = workspace
	Spatial.Configure(S.WorldService.GetWorldFolder(), enemiesFolder, EnemyService.Resolve)
	AttackLibrary.Init(S)
end

function EnemyService.Start()
	AttackLibrary.Start()

	for _, region in ipairs(Regions.List) do
		for _, entry in ipairs(region.Spawners) do
			local def = Enemies.Get(entry.Enemy)
			if def then
				local position = S.WorldService.ResolvePosition(region, entry.Offset)
				table.insert(spawners, {
					Def = def,
					Region = region.Id,
					Position = position,
					Radius = entry.Radius,
					Count = entry.Count,
					Alive = {},
					Respawns = {},
					Active = false,
					LastActive = 0,
				})
			else
				warn("[EnemyService] unknown enemy in spawner: " .. tostring(entry.Enemy))
			end
		end
	end
	print(string.format("[EnemyService] %d spawners ready", #spawners))

	RunService.Heartbeat:Connect(function()
		thinkTick()
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(spawnerTick)
			if not ok then
				warn("[EnemyService] spawner error: " .. tostring(err))
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			statusTick()
		end
	end)
end

EnemyService.Broadcast = broadcast

return EnemyService

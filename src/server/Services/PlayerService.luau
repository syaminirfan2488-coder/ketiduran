--[[
	PlayerService
	Owns the live (non-persistent) state of every player and everything that
	touches the character: spawning, stats, health/energy/stamina, regen,
	sprinting, levelling, stat allocation, region discovery and death.

	Values the client needs every frame are replicated as Player attributes
	(Energy, Stamina, Ult, Level, XP, Gold ...). The full profile is pushed with
	the DataSync remote (throttled) whenever it changes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Items = require(Shared.Config.Items)
local Abilities = require(Shared.Config.Abilities)
local Regions = require(Shared.Config.Regions)
local Formulas = require(Shared.Util.Formulas)
local Remotes = require(Shared.Remotes)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local Visuals = require(script.Parent.Parent.Util.Visuals)

local PlayerService = {}

local S = nil
local states = {} -- [player] = state
local dirty = {} -- [player] = true when a DataSync is pending

local function newState()
	return {
		stats = nil,
		energy = 0,
		stamina = 0,
		ult = 0,
		lastStaminaUse = 0,
		sprinting = false,
		blocking = false,
		blockStart = 0,
		dodgeStart = -10,
		dodgeUntil = 0,
		lastDodge = -10,
		stunnedUntil = 0,
		inCombatUntil = 0,
		lastLight = 0,
		combo = 0,
		lastHeavy = 0,
		cooldowns = {},
		buffs = {},
		potionReady = 0,
		spawned = false,
		loaded = false,
		region = nil,
		lastHitTaken = 0,
	}
end

---------------------------------------------------------------------------
-- Accessors
---------------------------------------------------------------------------
function PlayerService.GetState(player)
	return states[player]
end

function PlayerService.GetProfile(player)
	return S.DataService.Get(player)
end

function PlayerService.GetCharacter(player)
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil
	end
	return character, humanoid, root
end

function PlayerService.IsAlive(player)
	return PlayerService.GetCharacter(player) ~= nil
end

-- Derived stats with active buffs applied
function PlayerService.GetStats(player)
	local state = states[player]
	if not state or not state.stats then
		return nil
	end
	local now = os.clock()
	local active = {}
	local any = false
	for id, buff in pairs(state.buffs) do
		if buff.Until <= now then
			state.buffs[id] = nil
		else
			active[id] = buff
			any = true
		end
	end
	if not any then
		return state.stats
	end
	return Formulas.ApplyBuffs(state.stats, active)
end

function PlayerService.AddBuff(player, id, duration, stats)
	local state = states[player]
	if not state then
		return
	end
	state.buffs[id] = { Until = os.clock() + duration, Stats = stats }
	PlayerService.ApplyMovement(player)
	player:SetAttribute("Buff_" .. id, os.time() + duration)
	task.delay(duration + 0.05, function()
		if states[player] and states[player].buffs[id] and states[player].buffs[id].Until <= os.clock() then
			states[player].buffs[id] = nil
		end
		if player.Parent then
			player:SetAttribute("Buff_" .. id, nil)
			PlayerService.ApplyMovement(player)
		end
	end)
end

function PlayerService.Notify(player, text, kind)
	Remotes.Get("Notify"):FireClient(player, text, kind or "Info")
end

function PlayerService.MarkDirty(player)
	dirty[player] = true
end

function PlayerService.TagCombat(player)
	local state = states[player]
	if state then
		state.inCombatUntil = os.clock() + GameConfig.Health.CombatTagDuration
	end
end

function PlayerService.InCombat(player)
	local state = states[player]
	return state ~= nil and os.clock() < state.inCombatUntil
end

function PlayerService.IsStunned(player)
	local state = states[player]
	return state ~= nil and os.clock() < state.stunnedUntil
end

function PlayerService.Stun(player, duration)
	local state = states[player]
	if state then
		state.stunnedUntil = math.max(state.stunnedUntil, os.clock() + duration)
		player:SetAttribute("StunnedUntil", workspace:GetServerTimeNow() + duration)
	end
end

---------------------------------------------------------------------------
-- Resources
---------------------------------------------------------------------------
function PlayerService.SpendStamina(player, amount)
	local state = states[player]
	if not state or state.stamina < amount then
		return false
	end
	state.stamina -= amount
	state.lastStaminaUse = os.clock()
	player:SetAttribute("Stamina", math.floor(state.stamina))
	return true
end

function PlayerService.DrainStamina(player, amount)
	local state = states[player]
	if not state then
		return 0
	end
	state.stamina = math.max(0, state.stamina - amount)
	state.lastStaminaUse = os.clock()
	player:SetAttribute("Stamina", math.floor(state.stamina))
	return state.stamina
end

function PlayerService.SpendEnergy(player, amount)
	local state = states[player]
	if not state or state.energy < amount then
		return false
	end
	state.energy -= amount
	player:SetAttribute("Energy", math.floor(state.energy))
	return true
end

function PlayerService.AddEnergy(player, amount)
	local state = states[player]
	if not state or not state.stats then
		return
	end
	state.energy = math.clamp(state.energy + amount, 0, state.stats.MaxEnergy)
	player:SetAttribute("Energy", math.floor(state.energy))
end

function PlayerService.AddUlt(player, amount)
	local state = states[player]
	if not state then
		return
	end
	state.ult = math.clamp(state.ult + amount, 0, GameConfig.Ultimate.Max)
	player:SetAttribute("Ult", math.floor(state.ult))
end

function PlayerService.ConsumeUlt(player)
	local state = states[player]
	if not state or state.ult < GameConfig.Ultimate.Max then
		return false
	end
	state.ult = 0
	player:SetAttribute("Ult", 0)
	return true
end

function PlayerService.Heal(player, amount)
	local _, humanoid = PlayerService.GetCharacter(player)
	if not humanoid then
		return 0
	end
	local before = humanoid.Health
	humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + amount)
	return humanoid.Health - before
end

---------------------------------------------------------------------------
-- Stats & movement
---------------------------------------------------------------------------
function PlayerService.ApplyMovement(player)
	local state = states[player]
	local _, humanoid = PlayerService.GetCharacter(player)
	if not state or not humanoid then
		return
	end
	local stats = PlayerService.GetStats(player)
	local bonus = 1 + (stats and stats.MoveSpeed or 0)
	local speed
	if state.blocking then
		speed = GameConfig.Movement.BlockSpeed
	elseif state.sprinting then
		speed = GameConfig.Movement.SprintSpeed * bonus
	else
		speed = GameConfig.Movement.WalkSpeed * bonus
	end
	humanoid.WalkSpeed = speed
end

function PlayerService.Recalculate(player)
	local state = states[player]
	local profile = S.DataService.Get(player)
	if not state or not profile then
		return
	end
	state.stats = Formulas.DeriveStats(profile, Items, Abilities)
	local stats = state.stats
	state.energy = math.min(state.energy, stats.MaxEnergy)
	state.stamina = math.min(state.stamina, stats.MaxStamina)

	player:SetAttribute("MaxEnergy", stats.MaxEnergy)
	player:SetAttribute("MaxStamina", stats.MaxStamina)
	player:SetAttribute("Energy", math.floor(state.energy))
	player:SetAttribute("Stamina", math.floor(state.stamina))
	player:SetAttribute("Level", profile.level)
	player:SetAttribute("XP", profile.xp)
	player:SetAttribute("XPNext", Formulas.XPToNext(profile.level))
	player:SetAttribute("Gold", profile.gold)
	player:SetAttribute("SkillPoints", profile.skillPoints)
	player:SetAttribute("StatPoints", profile.statPoints)

	local _, humanoid = PlayerService.GetCharacter(player)
	if humanoid then
		local ratio = humanoid.MaxHealth > 0 and humanoid.Health / humanoid.MaxHealth or 1
		humanoid.MaxHealth = stats.MaxHP
		humanoid.Health = math.clamp(stats.MaxHP * ratio, 1, stats.MaxHP)
	end
	PlayerService.ApplyMovement(player)
end

function PlayerService.RefreshWeaponVisual(player)
	local character = player.Character
	local profile = S.DataService.Get(player)
	if not character or not profile then
		return
	end
	local weaponId = nil
	local uid = profile.equipment.Weapon
	if uid then
		for _, entry in ipairs(profile.inventory) do
			if entry.uid == uid then
				weaponId = entry.id
				break
			end
		end
	end
	Visuals.AttachPlayerWeapon(character, weaponId and Items.Get(weaponId) or nil)
	player:SetAttribute("WeaponStyle", weaponId and Items.Get(weaponId).Style or "Fists")
end

function PlayerService.GetWeaponStyle(player)
	return player:GetAttribute("WeaponStyle") or "Fists"
end

---------------------------------------------------------------------------
-- Progression
---------------------------------------------------------------------------
function PlayerService.AddGold(player, amount)
	local profile = S.DataService.Get(player)
	if not profile or amount == 0 then
		return
	end
	profile.gold = math.max(0, profile.gold + math.floor(amount))
	player:SetAttribute("Gold", profile.gold)
	dirty[player] = true
end

function PlayerService.SpendGold(player, amount)
	local profile = S.DataService.Get(player)
	if not profile or profile.gold < amount then
		return false
	end
	profile.gold -= amount
	player:SetAttribute("Gold", profile.gold)
	dirty[player] = true
	return true
end

function PlayerService.AddXP(player, amount)
	local profile = S.DataService.Get(player)
	if not profile or amount <= 0 then
		return
	end
	if profile.level >= GameConfig.MaxLevel then
		return
	end
	profile.xp += math.floor(amount)
	local levelsGained = 0
	while profile.level < GameConfig.MaxLevel and profile.xp >= Formulas.XPToNext(profile.level) do
		profile.xp -= Formulas.XPToNext(profile.level)
		profile.level += 1
		profile.statPoints += GameConfig.StatPointsPerLevel
		profile.skillPoints += GameConfig.SkillPointsPerLevel
		levelsGained += 1
	end
	if profile.level >= GameConfig.MaxLevel then
		profile.xp = 0
	end
	if levelsGained > 0 then
		PlayerService.Recalculate(player)
		local _, humanoid = PlayerService.GetCharacter(player)
		if humanoid then
			humanoid.Health = humanoid.MaxHealth
		end
		local state = states[player]
		if state and state.stats then
			state.energy = state.stats.MaxEnergy
			player:SetAttribute("Energy", math.floor(state.energy))
		end
		Remotes.Get("LevelUp"):FireClient(player, profile.level, levelsGained)
		-- let nearby players see the level-up burst
		local _, _, root = PlayerService.GetCharacter(player)
		if root then
			Remotes.Get("CombatFX"):FireAllClients({ k = "LevelUp", p = player })
		end
		S.QuestService.OnLevel(player)
	end
	player:SetAttribute("XP", profile.xp)
	dirty[player] = true
end

local function onAllocateStat(player, stat, amount)
	if not RateLimiter.Check(player, "AllocateStat", 10, 20) then
		return
	end
	local profile = S.DataService.Get(player)
	if not profile or typeof(stat) ~= "string" or profile.stats[stat] == nil then
		return
	end
	amount = math.floor(tonumber(amount) or 1)
	amount = math.clamp(amount, 1, profile.statPoints)
	if profile.statPoints < amount or amount < 1 then
		return
	end
	profile.statPoints -= amount
	profile.stats[stat] += amount
	PlayerService.Recalculate(player)
	dirty[player] = true
end

---------------------------------------------------------------------------
-- Spawning & death
---------------------------------------------------------------------------
local function setupCharacter(player, character)
	local state = states[player]
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root or not state then
		return
	end
	state.spawned = true
	state.blocking = false
	state.sprinting = false
	state.stunnedUntil = 0
	player:SetAttribute("Blocking", false)

	-- Move to the checkpoint waystone
	local profile = S.DataService.Get(player)
	local spawnCFrame = S.WorldService.GetWaystoneSpawn(profile and profile.checkpoint or Regions.StartWaystone)
	if spawnCFrame then
		character:PivotTo(spawnCFrame)
	end

	humanoid.BreakJointsOnDeath = false
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Players"
		end
	end

	PlayerService.Recalculate(player)
	humanoid.Health = humanoid.MaxHealth
	if state.stats then
		state.energy = state.stats.MaxEnergy
		state.stamina = state.stats.MaxStamina
	end
	PlayerService.RefreshWeaponVisual(player)

	humanoid.Died:Connect(function()
		state.spawned = false
		local data = S.DataService.Get(player)
		if data then
			data.lifetime.deaths += 1
		end
		Remotes.Get("CombatFX"):FireAllClients({ k = "PlayerDeath", p = player })
		task.delay(GameConfig.RespawnTime, function()
			if player.Parent and states[player] then
				PlayerService.Spawn(player)
			end
		end)
	end)
end

function PlayerService.Spawn(player)
	local state = states[player]
	if not state or not state.loaded then
		return
	end
	local profile = S.DataService.Get(player)
	local spawnCFrame = S.WorldService.GetWaystoneSpawn(profile and profile.checkpoint or Regions.StartWaystone)
	if spawnCFrame then
		pcall(function()
			player:RequestStreamAroundAsync(spawnCFrame.Position, 5)
		end)
	end
	player.ReplicationFocus = nil
	player:LoadCharacter()
end

function PlayerService.Teleport(player, cframe)
	local character = PlayerService.GetCharacter(player)
	if not character then
		return false
	end
	pcall(function()
		player:RequestStreamAroundAsync(cframe.Position, 5)
	end)
	character = PlayerService.GetCharacter(player)
	if not character then
		return false
	end
	character:PivotTo(cframe)
	return true
end

---------------------------------------------------------------------------
-- Player lifecycle
---------------------------------------------------------------------------
local function onPlayerAdded(player)
	if states[player] then
		return
	end
	local state = newState()
	states[player] = state
	player:SetAttribute("Loaded", false)

	local focus = S.WorldService.GetMenuFocus()
	if focus then
		player.ReplicationFocus = focus
	end

	player.CharacterAdded:Connect(function(character)
		setupCharacter(player, character)
	end)

	local profile = S.DataService.LoadAsync(player)
	if not profile or not player.Parent then
		return
	end
	state.loaded = true
	PlayerService.Recalculate(player)
	state.energy = state.stats.MaxEnergy
	state.stamina = state.stats.MaxStamina
	player:SetAttribute("Ult", 0)
	player:SetAttribute("Persistent", S.DataService.IsPersistent(player))
	S.QuestService.OnProfileLoaded(player)
	player:SetAttribute("Loaded", true)
	dirty[player] = true
	if not S.DataService.IsPersistent(player) then
		PlayerService.Notify(player, "Studio test mode: progress will NOT be saved.", "Warning")
	end
end

local function onPlayerRemoving(player)
	S.PartyService.OnPlayerRemoving(player)
	S.DataService.Release(player)
	states[player] = nil
	dirty[player] = nil
end

---------------------------------------------------------------------------
-- Loops
---------------------------------------------------------------------------
local function regenTick(dt)
	local now = os.clock()
	for player, state in pairs(states) do
		local stats = state.stats
		local character, humanoid, root = PlayerService.GetCharacter(player)
		if stats and character then
			-- Energy
			local energyBefore = math.floor(state.energy)
			state.energy = math.min(stats.MaxEnergy, state.energy + stats.EnergyRegen * dt)
			if math.floor(state.energy) ~= energyBefore then
				player:SetAttribute("Energy", math.floor(state.energy))
			end

			-- Stamina (sprint drains, otherwise regenerates after a short delay)
			local staminaBefore = math.floor(state.stamina)
			local moving = humanoid.MoveDirection.Magnitude > 0.1
			if state.sprinting and moving then
				state.stamina = math.max(0, state.stamina - GameConfig.Stamina.SprintDrain * dt)
				state.lastStaminaUse = now
				if state.stamina <= 0 then
					state.sprinting = false
					PlayerService.ApplyMovement(player)
				end
			elseif not state.blocking and now - state.lastStaminaUse >= GameConfig.Stamina.RegenDelay then
				state.stamina = math.min(stats.MaxStamina, state.stamina + GameConfig.Stamina.Regen * dt)
			end
			if math.floor(state.stamina) ~= staminaBefore then
				player:SetAttribute("Stamina", math.floor(state.stamina))
			end

			-- Health regen (strong out of combat, trickle in combat)
			if humanoid.Health < humanoid.MaxHealth then
				local rate = now >= state.inCombatUntil and GameConfig.Health.OutOfCombatRegen or GameConfig.Health.InCombatRegen
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * rate * dt)
			end

			local inCombat = now < state.inCombatUntil
			if player:GetAttribute("InCombat") ~= inCombat then
				player:SetAttribute("InCombat", inCombat)
			end

			-- Safety net: fell out of the world
			if root.Position.Y < -900 then
				humanoid.Health = 0
			end
		end
	end
end

local function regionTick()
	for player, state in pairs(states) do
		local _, _, root = PlayerService.GetCharacter(player)
		local profile = S.DataService.Get(player)
		if root and profile then
			local region = Regions.Find(root.Position)
			local id = region and region.Id or ""
			if state.region ~= id then
				state.region = id
				player:SetAttribute("Region", id)
				if region and not profile.discovered[id] then
					profile.discovered[id] = true
					dirty[player] = true
					PlayerService.AddXP(player, Formulas.QuestXP(region.Levels[1], 0.25))
					PlayerService.Notify(player, "Region discovered: " .. region.Name, "Discovery")
					S.QuestService.OnDiscover(player, id)
				end
			end
		end
	end
end

local function syncTick()
	for player in pairs(dirty) do
		dirty[player] = nil
		local profile = S.DataService.Get(player)
		if profile and player.Parent then
			Remotes.Get("DataSync"):FireClient(player, profile)
		end
	end
end

---------------------------------------------------------------------------
-- Init / Start
---------------------------------------------------------------------------
function PlayerService.Init(registry)
	S = registry
end

function PlayerService.Start()
	local PhysicsService = game:GetService("PhysicsService")
	pcall(function()
		PhysicsService:RegisterCollisionGroup("Players")
		PhysicsService:CollisionGroupSetCollidable("Players", "Players", false)
	end)

	Remotes.Get("ReadyToPlay").OnServerEvent:Connect(function(player)
		if not RateLimiter.Check(player, "ReadyToPlay", 0.5, 2) then
			return
		end
		local state = states[player]
		if state and state.loaded and not player.Character then
			PlayerService.Spawn(player)
		end
	end)

	Remotes.Get("SetSprint").OnServerEvent:Connect(function(player, enabled)
		if not RateLimiter.Check(player, "SetSprint", 10, 10) then
			return
		end
		local state = states[player]
		if not state then
			return
		end
		state.sprinting = enabled == true and state.stamina > 5 and not state.blocking
		PlayerService.ApplyMovement(player)
	end)

	Remotes.Get("AllocateStat").OnServerEvent:Connect(onAllocateStat)

	Remotes.Get("GetProfile").OnServerInvoke = function(player)
		if not RateLimiter.Check(player, "GetProfile", 0.5, 3) then
			return nil
		end
		return S.DataService.Get(player)
	end

	Remotes.Get("SaveSettings").OnServerEvent:Connect(function(player, settings)
		if not RateLimiter.Check(player, "SaveSettings", 1, 3) then
			return
		end
		local profile = S.DataService.Get(player)
		if not profile or typeof(settings) ~= "table" then
			return
		end
		local s = profile.settings
		if typeof(settings.shake) == "boolean" then
			s.shake = settings.shake
		end
		if typeof(settings.damageNumbers) == "boolean" then
			s.damageNumbers = settings.damageNumbers
		end
		if settings.vfx == "Low" or settings.vfx == "Medium" or settings.vfx == "High" then
			s.vfx = settings.vfx
		end
		if typeof(settings.sfx) == "number" and settings.sfx == settings.sfx then
			s.sfx = math.clamp(settings.sfx, 0, 1)
		end
		if typeof(settings.music) == "number" and settings.music == settings.music then
			s.music = math.clamp(settings.music, 0, 1)
		end
		if typeof(settings.buttonScale) == "number" and settings.buttonScale == settings.buttonScale then
			s.buttonScale = math.clamp(settings.buttonScale, 0.7, 1.4)
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= 0.1 then
			regenTick(accumulator)
			accumulator = 0
		end
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			regionTick()
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.25)
			syncTick()
		end
	end)
end

return PlayerService

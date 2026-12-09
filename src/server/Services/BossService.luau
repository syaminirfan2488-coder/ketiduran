--[[
	BossService
	World boss encounters, one per region arena.

	Encounter states
	  Waiting  - boss idles at the arena centre (cannot be damaged)
	  Intro    - a player stepped into the arena: cinematic intro for everyone
	             inside, boss invulnerable for IntroDuration
	  Fighting - phases trigger at HP thresholds (with an announcement and a
	             short breather), enrage after EnrageTime, HP scales up when
	             more players join. Empty arena for ResetDelay -> full reset.
	  Dead     - rewards distributed, respawn timer runs

	Rewards: every participant who dealt >= ContributionThreshold of the boss's
	max HP, plus their party members present in the arena, receives personal
	loot (guaranteed equipment roll), XP and gold. First kill of each boss
	grants +50 % XP.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Bosses = require(Shared.Config.Bosses)
local Regions = require(Shared.Config.Regions)
local Formulas = require(Shared.Util.Formulas)
local Remotes = require(Shared.Remotes)

local BossBrain = require(script.Parent.Parent.Enemies.BossBrain)

local BossService = {}

local S = nil
local encounters = {}
local CFG = GameConfig.Bosses

local function sendToArena(encounter, payload, extraRadius)
	local remote = Remotes.Get("BossEvent")
	for _, player in ipairs(Players:GetPlayers()) do
		local _, _, root = S.PlayerService.GetCharacter(player)
		if root then
			local d = ((root.Position - encounter.Center) * Vector3.new(1, 0, 1)).Magnitude
			if d <= encounter.Radius + (extraRadius or 40) and math.abs(root.Position.Y - encounter.Center.Y) < 120 then
				remote:FireClient(player, payload)
			end
		end
	end
end

local function spawnBoss(encounter)
	local def = encounter.Def
	local cframe = CFrame.new(encounter.Center + Vector3.new(0, 8, 0))
	local boss = S.EnemyService.SpawnEnemy(def, cframe, {
		IsBoss = true,
		Tier = "Boss",
		Level = def.Level,
		Home = encounter.Center,
		HPMult = def.HPMult,
	})
	if not boss then
		encounter.State = "Dead"
		encounter.RespawnAt = os.clock() + 30
		return
	end
	boss.Encounter = encounter
	boss.Phase = 1
	boss.Invulnerable = true
	boss.CooldownMult = 1
	local model = boss.Model
	model:SetAttribute("BossId", def.Id)
	model:SetAttribute("Title", def.Title)
	model:SetAttribute("ArenaCenter", encounter.Center)
	model:SetAttribute("ArenaRadius", encounter.Radius)
	model:SetAttribute("Phase", 1)
	model:SetAttribute("PhaseCount", #def.Phases)
	model:SetAttribute("Enraged", false)
	model:SetAttribute("Engaged", false)
	encounter.Boss = boss
	encounter.State = "Waiting"
	encounter.MaxParticipants = 1
	encounter.Sign:SetAttribute("RespawnAt", 0)
end

local function scaleHealth(encounter, count)
	local boss = encounter.Boss
	if not boss or not boss:IsAlive() or count <= encounter.MaxParticipants then
		return
	end
	encounter.MaxParticipants = count
	local humanoid = boss.Humanoid
	local fraction = humanoid.Health / humanoid.MaxHealth
	local newMax = math.floor(boss.BaseMaxHP * (1 + CFG.PlayerHPScaling * (count - 1)))
	humanoid.MaxHealth = newMax
	humanoid.Health = newMax * fraction
	boss.MaxHP = newMax
end

local function resetEncounter(encounter)
	local boss = encounter.Boss
	if boss and boss:IsAlive() then
		boss:ResetHealth()
		boss.Humanoid.MaxHealth = boss.BaseMaxHP
		boss.Humanoid.Health = boss.BaseMaxHP
		boss.MaxHP = boss.BaseMaxHP
		boss.Phase = 1
		boss.Enraged = false
		boss.DamageMult = 1
		boss.SpeedMult = 1
		boss.CooldownMult = 1
		boss.Cooldowns = {}
		boss.Invulnerable = true
		boss.Target = nil
		boss:UpdateSpeed()
		boss.Root.CFrame = CFrame.new(encounter.Center + Vector3.new(0, 6, 0))
		boss.Model:SetAttribute("Phase", 1)
		boss.Model:SetAttribute("Enraged", false)
		boss.Model:SetAttribute("Engaged", false)
	end
	encounter.State = "Waiting"
	encounter.MaxParticipants = 1
	sendToArena(encounter, { t = "Reset", id = encounter.Def.Id }, 120)
end

local function startIntro(encounter, participants)
	local boss = encounter.Boss
	encounter.State = "Intro"
	boss.Invulnerable = true
	boss.Model:SetAttribute("Engaged", true)
	sendToArena(encounter, {
		t = "Intro",
		id = encounter.Def.Id,
		name = encounter.Def.Name,
		title = encounter.Def.Title,
		text = encounter.Def.Intro,
		m = boss.Model,
		d = CFG.IntroDuration,
	})
	boss:Broadcast("Anim", { n = "Roar", w = 1.5 })
	task.delay(CFG.IntroDuration, function()
		if encounter.Boss ~= boss or not boss:IsAlive() then
			return
		end
		encounter.State = "Fighting"
		encounter.FightStart = os.clock()
		encounter.EmptySince = nil
		boss.Invulnerable = false
		boss.NextAttackAt = os.clock() + 0.5
		scaleHealth(encounter, #participants)
		sendToArena(encounter, { t = "Start", id = encounter.Def.Id, m = boss.Model })
	end)
end

local function checkPhase(encounter)
	local boss = encounter.Boss
	local def = encounter.Def
	local nextPhase = def.Phases[boss.Phase + 1]
	if nextPhase and boss:GetHealthFraction() <= nextPhase.Threshold then
		boss.Phase += 1
		boss.Cooldowns = {}
		boss.Model:SetAttribute("Phase", boss.Phase)
		boss.Invulnerable = true
		boss.Interrupted = true
		boss:Broadcast("Anim", { n = "Roar", w = 1.4 })
		sendToArena(encounter, { t = "Phase", id = def.Id, phase = boss.Phase, text = nextPhase.Announce, m = boss.Model })
		task.delay(1.4, function()
			if boss:IsAlive() then
				boss.Invulnerable = false
				boss.NextAttackAt = os.clock() + 0.4
			end
		end)
	end
end

local function checkEnrage(encounter)
	local boss = encounter.Boss
	if boss.Enraged or not encounter.FightStart then
		return
	end
	if os.clock() - encounter.FightStart >= (encounter.Def.EnrageTime or 240) then
		boss.Enraged = true
		boss.DamageMult = CFG.EnrageDamageMult
		boss.SpeedMult = CFG.EnrageSpeedMult
		boss.CooldownMult = 0.8
		boss:UpdateSpeed()
		boss.Model:SetAttribute("Enraged", true)
		sendToArena(encounter, { t = "Enrage", id = encounter.Def.Id, m = boss.Model })
	end
end

local function tick()
	local now = os.clock()
	local players = Players:GetPlayers()
	for _, encounter in ipairs(encounters) do
		local state = encounter.State
		if state == "Dead" then
			if now >= encounter.RespawnAt then
				spawnBoss(encounter)
			end
		elseif encounter.Boss and encounter.Boss:IsAlive() then
			local boss = encounter.Boss
			local participants = BossBrain.PlayersInArena(boss, players)
			if state == "Waiting" then
				if #participants > 0 then
					startIntro(encounter, participants)
				else
					-- keep the idle boss on its spot
					local offset = (boss:GetPosition() - encounter.Center) * Vector3.new(1, 0, 1)
					if offset.Magnitude > 6 then
						boss:MoveTo(encounter.Center)
					end
				end
			elseif state == "Fighting" then
				scaleHealth(encounter, #participants)
				if #participants == 0 then
					encounter.EmptySince = encounter.EmptySince or now
					if now - encounter.EmptySince >= CFG.ResetDelay then
						resetEncounter(encounter)
					end
				else
					encounter.EmptySince = nil
				end
				checkPhase(encounter)
				checkEnrage(encounter)
			end
		elseif state ~= "Dead" then
			-- boss vanished unexpectedly (e.g. fell out of the world)
			encounter.State = "Dead"
			encounter.RespawnAt = now + 10
		end
	end
end

function BossService.OnBossDied(boss)
	local encounter = boss.Encounter
	if not encounter then
		return
	end
	local def = encounter.Def
	encounter.State = "Dead"
	encounter.RespawnAt = os.clock() + GameConfig.Tiers.Boss.Respawn
	encounter.Sign:SetAttribute("RespawnAt", workspace:GetServerTimeNow() + GameConfig.Tiers.Boss.Respawn)

	-- Who qualifies
	local threshold = boss.MaxHP * CFG.ContributionThreshold
	local qualified = {}
	for player, damage in pairs(boss.Contributions) do
		if player.Parent and damage >= threshold then
			qualified[player] = true
		end
	end
	local present = BossBrain.PlayersInArena(boss, Players:GetPlayers())
	for _, player in ipairs(present) do
		if not qualified[player] then
			for _, member in ipairs(S.PartyService.GetMembers(player)) do
				if qualified[member] then
					qualified[player] = true
					break
				end
			end
			-- solo players who fought but fell just short still get credit in small fights
			if not qualified[player] and (boss.Contributions[player] or 0) > 0 and encounter.MaxParticipants <= 2 then
				qualified[player] = true
			end
		end
	end

	local base = Formulas.KillRewards(def.Level, "Boss")
	for player in pairs(qualified) do
		local profile = S.DataService.Get(player)
		if profile then
			local firstKill = not profile.bossKills[def.Id]
			profile.bossKills[def.Id] = (profile.bossKills[def.Id] or 0) + 1
			profile.lifetime.bosses += 1
			local gap = Formulas.LevelGapMultiplier(profile.level, def.Level)
			local xp = math.floor(base.XP * gap * (firstKill and 1.5 or 1))
			local items = S.LootService.RollBossLoot(def, def.Level)
			S.LootService.GiveBundle(player, { XP = xp, Gold = base.Gold, Items = items, Source = def.Name })
			S.QuestService.OnKill(player, def.Id, "Boss", true)
			if firstKill then
				S.PlayerService.Notify(player, "First victory over " .. def.Name .. "! Bonus XP awarded.", "Legendary")
			end
		end
	end

	sendToArena(encounter, {
		t = "Defeated",
		id = def.Id,
		name = def.Name,
		m = boss.Model,
		respawn = GameConfig.Tiers.Boss.Respawn,
	}, 200)
	encounter.Boss = nil
end

function BossService.GetEncounters()
	return encounters
end

function BossService.Init(registry)
	S = registry
end

function BossService.Start()
	for _, region in ipairs(Regions.List) do
		local entry = region.Boss
		local def = entry and Bosses.Get(entry.Id)
		if def then
			local center = S.WorldService.ResolvePosition(region, entry.Offset)
			local sign = S.WorldService.GetArenaSign(def.Id)
			local encounter = {
				Def = def,
				Region = region.Id,
				Center = center,
				Radius = entry.Radius,
				State = "Dead",
				RespawnAt = 0,
				Sign = sign or Instance.new("Configuration"),
				MaxParticipants = 1,
			}
			table.insert(encounters, encounter)
		end
	end
	print(string.format("[BossService] %d boss arenas ready", #encounters))
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(tick)
			if not ok then
				warn("[BossService] tick error: " .. tostring(err))
			end
		end
	end)
end

return BossService

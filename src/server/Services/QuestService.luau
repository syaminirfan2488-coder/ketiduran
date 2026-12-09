--[[
	QuestService
	Quest acceptance, objective tracking, turn-in and rewards.

	Flow: NPC dialogue offers available quests -> Accept -> objectives advance
	from game events (kills, items, discovery, talking, shards, level) -> when
	all objectives are complete the quest is "ready" -> turn in at the TurnIn
	NPC (dailies complete instantly) -> rewards granted.

	Daily quests: three per UTC day, chosen deterministically per player, with
	rewards scaled to the player's level when assigned.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Quests = require(Shared.Config.Quests)
local NPCs = require(Shared.Config.NPCs)
local Formulas = require(Shared.Util.Formulas)
local Remotes = require(Shared.Remotes)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local QuestService = {}

local S = nil

local function currentDay()
	return math.floor(os.time() / 86400)
end

function QuestService.IsReady(profile, id)
	local state = profile.quests.active[id]
	local def = Quests.Get(id)
	if not state or not def then
		return false
	end
	for i, objective in ipairs(def.Objectives) do
		if (state.progress[i] or 0) < (objective.Count or 1) then
			return false
		end
	end
	return true
end

local function grantRewards(player, def, state)
	local profile = S.DataService.Get(player)
	local rewards = (state and state.rewards) or def.Rewards or {}
	if rewards.SkillPoints and rewards.SkillPoints > 0 then
		profile.skillPoints += rewards.SkillPoints
		player:SetAttribute("SkillPoints", profile.skillPoints)
		S.PlayerService.Notify(player, string.format("+%d Skill Point%s", rewards.SkillPoints, rewards.SkillPoints > 1 and "s" or ""), "Skill")
	end
	S.LootService.GiveBundle(player, {
		XP = rewards.XP or 0,
		Gold = rewards.Gold or 0,
		Items = rewards.Items,
		Source = def.Name,
	})
end

local function complete(player, id)
	local profile = S.DataService.Get(player)
	local def = Quests.Get(id)
	local state = profile.quests.active[id]
	if not def or not state then
		return false
	end
	-- Collect objectives consume their items
	for _, objective in ipairs(def.Objectives) do
		if objective.Type == "Collect" then
			if not S.InventoryService.RemoveItemById(player, objective.Item, objective.Count) then
				S.PlayerService.Notify(player, "You no longer have the required items", "Error")
				return false
			end
		end
	end
	profile.quests.active[id] = nil
	if def.Type ~= "Daily" then
		profile.quests.completed[id] = true
	end
	grantRewards(player, def, state)
	Remotes.Get("QuestComplete"):FireClient(player, id, def.Complete)

	-- Track the next main quest automatically
	if profile.quests.tracked == id then
		profile.quests.tracked = ""
		for activeId in pairs(profile.quests.active) do
			local activeDef = Quests.Get(activeId)
			if activeDef and activeDef.Type == "Main" then
				profile.quests.tracked = activeId
				break
			end
		end
	end
	if id == "main_16" then
		S.PlayerService.Notify(player, "THE ECLIPSE IS BROKEN. Thank you for playing PROJECT ECLIPSE!", "Legendary")
	end
	S.PlayerService.MarkDirty(player)
	return true
end

local function onProgress(player, id)
	local profile = S.DataService.Get(player)
	local def = Quests.Get(id)
	if not profile or not def then
		return
	end
	if QuestService.IsReady(profile, id) then
		if def.Type == "Daily" or not def.TurnIn then
			complete(player, id)
		elseif not profile.quests.active[id].notified then
			profile.quests.active[id].notified = true
			local npc = NPCs.Get(def.TurnIn)
			S.PlayerService.Notify(player, string.format("%s complete! Return to %s.", def.Name, npc and npc.Name or "the quest giver"), "Quest")
		end
	end
	S.PlayerService.MarkDirty(player)
end

-- Generic objective advancement. fn(objective) -> new progress or nil
local function advance(player, fn)
	local profile = S.DataService.Get(player)
	if not profile then
		return
	end
	local changed = {}
	for id, state in pairs(profile.quests.active) do
		local def = Quests.Get(id)
		if def then
			for i, objective in ipairs(def.Objectives) do
				local current = state.progress[i] or 0
				local target = objective.Count or 1
				if current < target or objective.Type == "Collect" then
					local value = fn(objective, current)
					if value and value ~= current then
						state.progress[i] = math.clamp(value, 0, target)
						changed[id] = true
					end
				end
			end
		end
	end
	for id in pairs(changed) do
		onProgress(player, id)
	end
end

---------------------------------------------------------------------------
-- Event hooks
---------------------------------------------------------------------------
function QuestService.OnKill(player, enemyId, tier, isBoss)
	advance(player, function(objective, current)
		local t = objective.Type
		if t == "Kill" and objective.Target == enemyId and not isBoss then
			return current + 1
		elseif t == "Boss" and objective.Target == enemyId and isBoss then
			return current + 1
		elseif t == "KillTier" and objective.Tier == tier then
			return current + 1
		elseif t == "KillAny" then
			return current + 1
		end
		return nil
	end)
end

function QuestService.OnItemsChanged(player)
	advance(player, function(objective)
		if objective.Type == "Collect" then
			return S.InventoryService.CountItem(player, objective.Item)
		end
		return nil
	end)
end

function QuestService.OnDiscover(player, regionId)
	advance(player, function(objective)
		if objective.Type == "Discover" and objective.Region == regionId then
			return 1
		end
		return nil
	end)
end

function QuestService.OnTalk(player, npcId)
	advance(player, function(objective)
		if objective.Type == "Talk" and objective.Npc == npcId then
			return 1
		end
		return nil
	end)
end

function QuestService.OnShardsChanged(player)
	local profile = S.DataService.Get(player)
	local count = 0
	for _ in pairs(profile.shards) do
		count += 1
	end
	advance(player, function(objective)
		if objective.Type == "Shards" then
			return count
		end
		return nil
	end)
end

function QuestService.OnLevel(player)
	local profile = S.DataService.Get(player)
	advance(player, function(objective)
		if objective.Type == "Level" then
			return profile.level >= objective.Level and 1 or 0
		end
		return nil
	end)
end

-- Re-evaluate objectives that depend on current state (items, discovery, shards)
local function refreshStateObjectives(player, id)
	local profile = S.DataService.Get(player)
	local def = Quests.Get(id)
	local state = profile.quests.active[id]
	if not def or not state then
		return
	end
	local shardCount = 0
	for _ in pairs(profile.shards) do
		shardCount += 1
	end
	for i, objective in ipairs(def.Objectives) do
		if objective.Type == "Collect" then
			state.progress[i] = math.min(objective.Count, S.InventoryService.CountItem(player, objective.Item))
		elseif objective.Type == "Discover" and profile.discovered[objective.Region] then
			state.progress[i] = 1
		elseif objective.Type == "Shards" then
			state.progress[i] = math.min(objective.Count, shardCount)
		elseif objective.Type == "Level" then
			state.progress[i] = profile.level >= objective.Level and 1 or 0
		end
	end
	onProgress(player, id)
end

---------------------------------------------------------------------------
-- Accept / turn in (called from NPC dialogue)
---------------------------------------------------------------------------
function QuestService.Accept(player, id)
	local profile = S.DataService.Get(player)
	if not profile or not Quests.IsAvailable(profile, id) then
		return false
	end
	local def = Quests.Get(id)
	local progress = {}
	for i = 1, #def.Objectives do
		progress[i] = 0
	end
	profile.quests.active[id] = { progress = progress }
	if profile.quests.tracked == "" or def.Type == "Main" then
		profile.quests.tracked = id
	end
	S.PlayerService.Notify(player, "Quest accepted: " .. def.Name, "Quest")
	refreshStateObjectives(player, id)
	S.PlayerService.MarkDirty(player)
	return true
end

function QuestService.TurnIn(player, id, npcId)
	local profile = S.DataService.Get(player)
	local def = Quests.Get(id)
	if not profile or not def or def.TurnIn ~= npcId then
		return false
	end
	if not QuestService.IsReady(profile, id) then
		return false
	end
	return complete(player, id)
end

-- Quests this NPC can offer / accept right now
function QuestService.OptionsForNpc(player, npcId)
	local profile = S.DataService.Get(player)
	local offers, turnIns, inProgress = {}, {}, {}
	if not profile then
		return offers, turnIns, inProgress
	end
	for id, def in pairs(Quests.List) do
		if def.Giver == npcId and Quests.IsAvailable(profile, id) then
			table.insert(offers, id)
		end
		if def.TurnIn == npcId and profile.quests.active[id] then
			if QuestService.IsReady(profile, id) then
				table.insert(turnIns, id)
			else
				table.insert(inProgress, id)
			end
		end
	end
	table.sort(offers)
	table.sort(turnIns)
	return offers, turnIns, inProgress
end

---------------------------------------------------------------------------
-- Dailies
---------------------------------------------------------------------------
function QuestService.RefreshDailies(player)
	local profile = S.DataService.Get(player)
	if not profile then
		return
	end
	local day = currentDay()
	if profile.quests.dailyDay == day then
		return
	end
	profile.quests.dailyDay = day
	for id in pairs(profile.quests.active) do
		local def = Quests.Get(id)
		if def and def.Type == "Daily" then
			profile.quests.active[id] = nil
		end
	end
	local pool = {}
	for id in pairs(Quests.DailyPool) do
		table.insert(pool, id)
	end
	table.sort(pool)
	local rng = Random.new(day * 7919 + player.UserId % 100000)
	for _ = 1, math.min(GameConfig.Daily.Count, #pool) do
		local index = rng:NextInteger(1, #pool)
		local id = table.remove(pool, index)
		local def = Quests.DailyPool[id]
		local progress = {}
		for i = 1, #def.Objectives do
			progress[i] = 0
		end
		profile.quests.active[id] = {
			progress = progress,
			rewards = {
				XP = Formulas.QuestXP(profile.level, def.RewardFactor),
				Gold = Formulas.QuestGold(profile.level, def.RewardFactor * 2),
			},
		}
	end
	S.PlayerService.Notify(player, "New daily quests are available!", "Quest")
	S.PlayerService.MarkDirty(player)
end

function QuestService.OnProfileLoaded(player)
	local profile = S.DataService.Get(player)
	QuestService.RefreshDailies(player)
	-- repair "ready" quests that were saved mid-way
	for id in pairs(profile.quests.active) do
		refreshStateObjectives(player, id)
	end
	if profile.quests.tracked ~= "" and not profile.quests.active[profile.quests.tracked] then
		profile.quests.tracked = ""
	end
end

function QuestService.Init(registry)
	S = registry
end

function QuestService.Start()
	Remotes.Get("TrackQuest").OnServerEvent:Connect(function(player, id)
		if not RateLimiter.Check(player, "Track", 4, 6) then
			return
		end
		local profile = S.DataService.Get(player)
		if profile and typeof(id) == "string" and (id == "" or profile.quests.active[id]) then
			profile.quests.tracked = id
			S.PlayerService.MarkDirty(player)
		end
	end)
	-- Day rollover check for long sessions
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
				if S.DataService.Get(player) then
					QuestService.RefreshDailies(player)
				end
			end
		end
	end)
end

return QuestService

--[[
	DataService
	Persistent player profiles on DataStoreService.

	Guarantees
	  * Session locking: a profile is locked to one server (JobId) while in use,
	    so two servers can never overwrite each other's progress.
	  * Retries with exponential backoff for every DataStore call.
	  * A profile that failed to load is NEVER saved (no default-data overwrite).
	    The player is kicked with a clear message instead of playing on data
	    that would be thrown away / clobber their real save.
	  * Data is validated and reconciled against the default schema on load
	    (missing fields filled, bad types repaired, unknown items dropped).
	  * Autosave every GameConfig.Data.AutosaveInterval, save on leave and on
	    server shutdown (BindToClose).
	  * In Studio without API access the service falls back to a temporary
	    in-memory profile and clearly warns that progress will not persist.
]]

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Items = require(Shared.Config.Items)
local Abilities = require(Shared.Config.Abilities)
local Quests = require(Shared.Config.Quests)
local Regions = require(Shared.Config.Regions)

local DataService = {}

local S = nil
local store = nil
local storeAvailable = true
local profiles = {} -- [player] = { data, loaded, saving, lastSave, persistent }
local VALID_STATS = { STR = true, VIT = true, SPI = true, AGI = true }

local function defaultProfile()
	return {
		version = GameConfig.Data.SchemaVersion,
		level = 1,
		xp = 0,
		gold = GameConfig.StartingGold,
		statPoints = 0,
		skillPoints = GameConfig.StartingSkillPoints,
		stats = { STR = 0, VIT = 0, SPI = 0, AGI = 0 },
		inventory = {
			{ uid = "1", id = "driftwood_blade", qty = 1, enh = 0 },
			{ uid = "2", id = "minor_potion", qty = 3, enh = 0 },
		},
		nextUid = 3,
		equipment = { Weapon = "1" },
		abilities = {
			unlocked = { [Abilities.StartingAbility] = true },
			hotbar = { Abilities.StartingAbility, "", "", "" },
			ultimate = "",
		},
		quests = {
			active = {},
			completed = {},
			tracked = "",
			dailyDay = 0,
		},
		discovered = {},
		waystones = {},
		shards = {},
		bossKills = {},
		checkpoint = Regions.StartWaystone,
		settings = {
			shake = true,
			damageNumbers = true,
			vfx = "High",
			sfx = 0.8,
			music = 0.5,
			buttonScale = 1,
		},
		lifetime = { kills = 0, deaths = 0, bosses = 0, playtime = 0 },
		created = os.time(),
	}
end
DataService.DefaultProfile = defaultProfile

---------------------------------------------------------------------------
-- Validation / reconciliation
---------------------------------------------------------------------------
local function reconcile(target, template)
	for key, value in pairs(template) do
		if target[key] == nil then
			target[key] = typeof(value) == "table" and table.clone(value) or value
		elseif typeof(value) == "table" and typeof(target[key]) == "table" then
			-- only recurse into dictionaries with fixed keys
			if key == "stats" or key == "settings" or key == "lifetime" or key == "abilities" or key == "quests" then
				reconcile(target[key], value)
			end
		elseif typeof(value) ~= typeof(target[key]) then
			target[key] = typeof(value) == "table" and table.clone(value) or value
		end
	end
end

local function num(value, default, min, max)
	if typeof(value) ~= "number" or value ~= value then
		return default
	end
	return math.clamp(value, min, max)
end

function DataService.Sanitize(data)
	local defaults = defaultProfile()
	if typeof(data) ~= "table" then
		return defaults
	end
	reconcile(data, defaults)

	data.level = math.floor(num(data.level, 1, 1, GameConfig.MaxLevel))
	data.xp = math.floor(num(data.xp, 0, 0, 1e9))
	data.gold = math.floor(num(data.gold, 0, 0, 1e12))
	data.statPoints = math.floor(num(data.statPoints, 0, 0, 10000))
	data.skillPoints = math.floor(num(data.skillPoints, 0, 0, 10000))
	for stat in pairs(data.stats) do
		if not VALID_STATS[stat] then
			data.stats[stat] = nil
		else
			data.stats[stat] = math.floor(num(data.stats[stat], 0, 0, 10000))
		end
	end

	-- Inventory: drop unknown items, fix quantities, guarantee unique uids
	local cleaned = {}
	local seenUid = {}
	local maxUid = 0
	for _, entry in ipairs(data.inventory) do
		if typeof(entry) == "table" and typeof(entry.id) == "string" and Items.Get(entry.id) then
			local def = Items.Get(entry.id)
			local uid = tostring(entry.uid)
			if seenUid[uid] or uid == "" then
				uid = tostring(data.nextUid + #cleaned + 1000)
			end
			seenUid[uid] = true
			local n = tonumber(uid)
			if n and n > maxUid then
				maxUid = n
			end
			table.insert(cleaned, {
				uid = uid,
				id = entry.id,
				qty = math.floor(num(entry.qty, 1, 1, def.Stack)),
				enh = math.floor(num(entry.enh, 0, 0, GameConfig.Shop.EnhanceMax)),
			})
		end
	end
	data.inventory = cleaned
	data.nextUid = math.max(math.floor(num(data.nextUid, 1, 1, 1e12)), maxUid + 1)

	-- Equipment must reference owned items in the matching slot
	local byUid = {}
	for _, entry in ipairs(cleaned) do
		byUid[entry.uid] = entry
	end
	local equipment = {}
	for _, slot in ipairs(Items.Slots) do
		local uid = data.equipment[slot]
		local entry = uid and byUid[tostring(uid)]
		local def = entry and Items.Get(entry.id)
		if def and def.Slot == slot then
			equipment[slot] = entry.uid
		end
	end
	data.equipment = equipment

	-- Abilities
	local unlocked = {}
	for id, value in pairs(data.abilities.unlocked) do
		if value == true and Abilities.Get(id) then
			unlocked[id] = true
		end
	end
	unlocked[Abilities.StartingAbility] = true
	data.abilities.unlocked = unlocked
	local hotbar = {}
	for i = 1, Abilities.HotbarSize do
		local id = data.abilities.hotbar[i]
		local def = typeof(id) == "string" and Abilities.Get(id)
		if def and unlocked[id] and not def.Ultimate and def.Kind ~= "Passive" then
			hotbar[i] = id
		else
			hotbar[i] = ""
		end
	end
	data.abilities.hotbar = hotbar
	local ult = data.abilities.ultimate
	local ultDef = typeof(ult) == "string" and Abilities.Get(ult)
	if not (ultDef and ultDef.Ultimate and unlocked[ult]) then
		data.abilities.ultimate = ""
	end

	-- Quests
	local active = {}
	for id, state in pairs(data.quests.active) do
		local def = Quests.Get(id)
		if def and typeof(state) == "table" and typeof(state.progress) == "table" then
			local progress = {}
			for i, objective in ipairs(def.Objectives) do
				progress[i] = math.floor(num(state.progress[i], 0, 0, objective.Count or 1))
			end
			active[id] = { progress = progress, rewards = state.rewards }
		end
	end
	data.quests.active = active
	local completed = {}
	for id, value in pairs(data.quests.completed) do
		if value == true and Quests.List[id] then
			completed[id] = true
		end
	end
	data.quests.completed = completed
	if typeof(data.quests.tracked) ~= "string" then
		data.quests.tracked = ""
	end

	-- World progress maps: keep only known ids with value true
	local knownShards = {}
	for _, region in ipairs(Regions.List) do
		for _, shard in ipairs(region.Shards) do
			knownShards[shard.Id] = true
		end
	end
	local function cleanMap(map, valid)
		local out = {}
		if typeof(map) == "table" then
			for id, value in pairs(map) do
				if typeof(id) == "string" and value == true and valid(id) then
					out[id] = true
				end
			end
		end
		return out
	end
	data.waystones = cleanMap(data.waystones, function(id)
		return Regions.Waystones[id] ~= nil
	end)
	data.waystones[Regions.StartWaystone] = true
	data.shards = cleanMap(data.shards, function(id)
		return knownShards[id] == true
	end)
	data.discovered = cleanMap(data.discovered, function(id)
		return Regions.ById[id] ~= nil
	end)
	local kills = {}
	for id, value in pairs(data.bossKills) do
		if typeof(id) == "string" and typeof(value) == "number" and value >= 0 then
			kills[id] = math.floor(value)
		end
	end
	data.bossKills = kills

	if not Regions.Waystones[data.checkpoint] or not data.waystones[data.checkpoint] then
		data.checkpoint = Regions.StartWaystone
	end
	local vfx = data.settings.vfx
	if vfx ~= "Low" and vfx ~= "Medium" and vfx ~= "High" then
		data.settings.vfx = "High"
	end
	data.settings.sfx = num(data.settings.sfx, 0.8, 0, 1)
	data.settings.music = num(data.settings.music, 0.5, 0, 1)
	data.settings.buttonScale = num(data.settings.buttonScale, 1, 0.7, 1.4)
	data.version = GameConfig.Data.SchemaVersion
	return data
end

---------------------------------------------------------------------------
-- DataStore helpers
---------------------------------------------------------------------------
local function keyFor(player)
	return "player_" .. player.UserId
end

local function retry(label, fn)
	local delay = 1
	local lastErr = nil
	for attempt = 1, GameConfig.Data.MaxRetries do
		local ok, a, b = pcall(fn)
		if ok then
			return true, a, b
		end
		lastErr = a
		warn(string.format("[DataService] %s failed (attempt %d): %s", label, attempt, tostring(a)))
		-- Only an unpublished / API-disabled Studio session is a permanent failure.
		-- In live servers every error is retried (a transient error must never
		-- disable saving for everyone on the server).
		local message = tostring(a)
		if RunService:IsStudio() and (string.find(message, "StudioAccessToApisNotAllowed", 1, true)
			or string.find(message, "403", 1, true)) then
			storeAvailable = false
			break
		end
		task.wait(delay)
		delay = math.min(delay * 2, 8)
	end
	return false, lastErr
end

-- Returns profile data (or nil + reason). Acquires the session lock.
local function loadProfile(player)
	if not storeAvailable then
		return nil, "unavailable"
	end
	local key = keyFor(player)
	for lockAttempt = 1, GameConfig.Data.LockWaitAttempts do
		local lockedElsewhere = false
		local ok, result = retry("Load " .. key, function()
			return store:UpdateAsync(key, function(old)
				old = old or {}
				local lock = old.lock
				if lock and lock.job ~= game.JobId and os.time() - (lock.time or 0) < GameConfig.Data.SessionLockStale then
					lockedElsewhere = true
					return nil -- cancel the write; another server owns this profile
				end
				lockedElsewhere = false
				old.lock = { job = game.JobId, time = os.time() }
				return old
			end)
		end)
		if not ok then
			return nil, storeAvailable and "error" or "unavailable"
		end
		if not lockedElsewhere then
			return (result and result.profile) or nil, "ok"
		end
		if not player.Parent then
			return nil, "left"
		end
		task.wait(5) -- the previous server is probably still saving; wait for it
	end
	return nil, "locked"
end

-- Clears our session lock without touching the saved profile (used when the
-- player leaves before their profile finished loading).
local function releaseLockOnly(player)
	local key = keyFor(player)
	retry("Unlock " .. key, function()
		return store:UpdateAsync(key, function(old)
			if not old or not old.lock or old.lock.job ~= game.JobId then
				return nil -- not ours; leave it alone
			end
			old.lock = nil
			return old
		end)
	end)
end

local function saveProfile(player, release)
	local record = profiles[player]
	if not record or not record.loaded or not record.persistent then
		return false
	end
	if record.saving then
		-- Another save is in flight; wait for it so the final (release) save is not lost
		local waited = 0
		while record.saving and waited < 30 do
			task.wait(0.2)
			waited += 0.2
		end
	end
	record.saving = true
	local key = keyFor(player)
	local payload = record.data
	local lostLock = false
	local ok = retry("Save " .. key, function()
		return store:UpdateAsync(key, function(old)
			old = old or {}
			local lock = old.lock
			if lock and lock.job ~= game.JobId and os.time() - (lock.time or 0) < GameConfig.Data.SessionLockStale then
				lostLock = true
				return nil
			end
			return {
				profile = payload,
				lock = (not release) and { job = game.JobId, time = os.time() } or nil,
				savedAt = os.time(),
			}
		end)
	end)
	record.saving = false
	if lostLock then
		warn("[DataService] Session lock lost for " .. key .. "; save skipped to protect newer data")
		return false
	end
	if ok then
		record.lastSave = os.clock()
	end
	return ok
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------
function DataService.Init(registry)
	S = registry
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.Data.StoreName)
	end)
	if ok then
		store = result
	else
		storeAvailable = false
		warn("[DataService] DataStore unavailable: " .. tostring(result))
	end
end

-- Yields. Returns the profile data table or nil (player kicked / left).
function DataService.LoadAsync(player)
	local data, status = loadProfile(player)
	if not player.Parent then
		if status == "ok" then
			task.spawn(releaseLockOnly, player)
		end
		return nil
	end
	local persistent = true
	if status == "ok" then
		data = DataService.Sanitize(data or defaultProfile())
	elseif status == "unavailable" and RunService:IsStudio() then
		warn("[DataService] Studio has no DataStore access (enable 'Studio Access to API Services' to test saving). Using a temporary profile.")
		data = DataService.Sanitize(defaultProfile())
		persistent = false
	elseif status == "locked" then
		player:Kick("Your profile is still in use on another server. Please wait a moment and rejoin.")
		return nil
	else
		-- Never continue with default data: it would overwrite real progress.
		player:Kick("We couldn't load your save data (Roblox DataStores may be down). Your progress is safe - please rejoin shortly.")
		return nil
	end
	profiles[player] = {
		data = data,
		loaded = true,
		saving = false,
		lastSave = os.clock(),
		persistent = persistent,
		joined = os.clock(),
	}
	return data
end

function DataService.Get(player)
	local record = profiles[player]
	return record and record.loaded and record.data or nil
end

function DataService.IsPersistent(player)
	local record = profiles[player]
	return record ~= nil and record.persistent
end

function DataService.Save(player)
	return saveProfile(player, false)
end

-- Unique id for a new inventory entry
function DataService.NewUid(player)
	local data = DataService.Get(player)
	local uid = tostring(data.nextUid)
	data.nextUid += 1
	return uid
end

function DataService.Release(player)
	local record = profiles[player]
	if not record then
		return
	end
	if record.loaded then
		record.data.lifetime.playtime += math.floor(os.clock() - record.joined)
		saveProfile(player, true)
	end
	profiles[player] = nil
end

function DataService.Start()
	-- Autosave loop
	task.spawn(function()
		while true do
			task.wait(15)
			for player, record in pairs(profiles) do
				if record.loaded and record.persistent and os.clock() - record.lastSave >= GameConfig.Data.AutosaveInterval then
					task.spawn(saveProfile, player, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		if RunService:IsStudio() and not storeAvailable then
			return
		end
		local pending = 0
		for player in pairs(profiles) do
			pending += 1
			task.spawn(function()
				DataService.Release(player)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.2)
		end
	end)
end

return DataService

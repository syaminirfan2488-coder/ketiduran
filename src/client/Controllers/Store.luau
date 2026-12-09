--[[
	Store (client)
	Read-only mirror of the player's profile. The server pushes the full profile
	through DataSync whenever it changes (throttled); live values that change
	every frame (energy, stamina, ult) come from Player attributes instead.
	Nothing here is trusted by the server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Items = require(Shared.Config.Items)
local Abilities = require(Shared.Config.Abilities)
local Formulas = require(Shared.Util.Formulas)
local Signal = require(script.Parent.Parent.Util.Signal)

local player = Players.LocalPlayer

local Store = {}
Store.Profile = nil
Store.Changed = Signal.new() -- (profile)
Store.Cooldowns = {} -- abilityId -> { ends = os.clock(), total = seconds }
Store.CooldownsChanged = Signal.new()
Store.Party = nil
Store.PartyChanged = Signal.new()

local DEFAULT_SETTINGS = { shake = true, damageNumbers = true, vfx = "High", sfx = 0.8, music = 0.5, buttonScale = 1 }

function Store.Get()
	return Store.Profile
end

function Store.Settings()
	return Store.Profile and Store.Profile.settings or DEFAULT_SETTINGS
end

function Store.Attr(name, default)
	local value = player:GetAttribute(name)
	if value == nil then
		return default
	end
	return value
end

function Store.FindEntry(uid)
	local profile = Store.Profile
	if not profile then
		return nil
	end
	for _, entry in ipairs(profile.inventory) do
		if entry.uid == uid then
			return entry
		end
	end
	return nil
end

function Store.IsEquipped(uid)
	local profile = Store.Profile
	if not profile then
		return false
	end
	for _, slot in ipairs(Items.Slots) do
		if profile.equipment[slot] == uid then
			return true
		end
	end
	return false
end

function Store.CountItem(id)
	local total = 0
	if Store.Profile then
		for _, entry in ipairs(Store.Profile.inventory) do
			if entry.id == id then
				total += entry.qty
			end
		end
	end
	return total
end

function Store.Stats()
	if not Store.Profile then
		return nil
	end
	local ok, stats = pcall(Formulas.DeriveStats, Store.Profile, Items, Abilities)
	return ok and stats or nil
end

function Store.SetCooldown(id, duration)
	Store.Cooldowns[id] = { ends = os.clock() + duration, total = duration }
	Store.CooldownsChanged:Fire()
end

function Store.CooldownLeft(id)
	local cd = Store.Cooldowns[id]
	if not cd then
		return 0, 1
	end
	return math.max(0, cd.ends - os.clock()), cd.total
end

function Store.Init()
	Remotes.Get("DataSync").OnClientEvent:Connect(function(profile)
		if typeof(profile) == "table" then
			Store.Profile = profile
			Store.Changed:Fire(profile)
		end
	end)
	Remotes.Get("PartyUpdate").OnClientEvent:Connect(function(data)
		Store.Party = data
		Store.PartyChanged:Fire(data)
	end)
end

function Store.Start()
	task.spawn(function()
		while not player:GetAttribute("Loaded") do
			player:GetAttributeChangedSignal("Loaded"):Wait()
		end
		if Store.Profile then
			return
		end
		local ok, profile = pcall(function()
			return Remotes.Get("GetProfile"):InvokeServer()
		end)
		if ok and typeof(profile) == "table" and not Store.Profile then
			Store.Profile = profile
			Store.Changed:Fire(profile)
		end
	end)
end

return Store

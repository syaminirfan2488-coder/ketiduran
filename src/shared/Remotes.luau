--[[
	Remotes
	Single source of truth for every network channel. The server creates the
	instances in Init(); clients fetch them with Get(name).

	Security model: clients only ever send *intents* (attack, use ability with
	an aim direction, equip item X). The server validates every request and
	owns all damage, rewards, stats and inventory changes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

-- Reliable client -> server and server -> client events
Remotes.Events = {
	-- Client -> Server
	"ReadyToPlay",
	"RequestAttack",
	"RequestAbility",
	"RequestDodge",
	"SetBlock",
	"SetSprint",
	"UseItem",
	"EquipItem",
	"UnequipItem",
	"SortInventory",
	"SellItem",
	"BuyItem",
	"EnhanceItem",
	"AllocateStat",
	"UnlockSkill",
	"SetHotbar",
	"DialogueChoice",
	"TrackQuest",
	"FastTravel",
	"PartyInvite",
	"PartyRespond",
	"PartyLeave",
	"PartyKick",
	"SaveSettings",
	-- Server -> Client
	"DataSync",
	"Notify",
	"OpenDialogue",
	"OpenShop",
	"PartyUpdate",
	"PartyInviteReceived",
	"BossEvent",
	"LevelUp",
	"Loot",
	"Knockback",
	"PerfectDodge",
	"AbilityAck",
	"QuestComplete",
	"OpenMap",
	"EnemyFX", -- telegraphs must never be dropped, so this one is reliable
	"AbilityFX",
}

-- High-frequency cosmetic traffic; losing a packet is harmless
Remotes.Unreliable = {
	"CombatFX",
	"DamageFX",
}

Remotes.Functions = {
	"GetProfile",
}

local folder = nil
local cache = {}

local function getFolder()
	if folder then
		return folder
	end
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild("Remotes")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "Remotes"
			folder.Parent = ReplicatedStorage
		end
	else
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return folder
end

function Remotes.Init()
	assert(RunService:IsServer(), "Remotes.Init is server-only")
	local root = getFolder()
	local function make(className, name)
		local existing = root:FindFirstChild(name)
		if existing then
			return existing
		end
		local remote = Instance.new(className)
		remote.Name = name
		remote.Parent = root
		return remote
	end
	for _, name in ipairs(Remotes.Events) do
		cache[name] = make("RemoteEvent", name)
	end
	for _, name in ipairs(Remotes.Unreliable) do
		cache[name] = make("UnreliableRemoteEvent", name)
	end
	for _, name in ipairs(Remotes.Functions) do
		cache[name] = make("RemoteFunction", name)
	end
end

function Remotes.Get(name)
	local remote = cache[name]
	if remote then
		return remote
	end
	local root = getFolder()
	if RunService:IsServer() then
		remote = root:FindFirstChild(name)
		assert(remote, "Unknown remote '" .. tostring(name) .. "' (did Remotes.Init run?)")
	else
		remote = root:WaitForChild(name, 30)
		assert(remote, "Remote '" .. tostring(name) .. "' never replicated")
	end
	cache[name] = remote
	return remote
end

return Remotes

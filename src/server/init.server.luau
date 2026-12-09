--[[
	PROJECT ECLIPSE - Server bootstrap

	Boot order:
	  1. Create all network remotes
	  2. Require every service and call Init(S) (wire-up only, no yielding work)
	  3. Build the world (terrain, structures) - other services need it
	  4. Call Start() on every service

	Services talk to each other through the shared registry table `S`
	(e.g. S.PlayerService.AddXP(player, 50)). This avoids circular requires.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

Remotes.Init()

local SERVICE_ORDER = {
	"DataService",
	"PlayerService",
	"InventoryService",
	"QuestService",
	"PartyService",
	"CombatService",
	"AbilityService",
	"LootService",
	"WorldService",
	"NPCService",
	"EnemyService",
	"BossService",
	"ShopService",
}

local S = {}
for _, name in ipairs(SERVICE_ORDER) do
	local module = script.Services:FindFirstChild(name)
	assert(module, "Missing service module " .. name)
	S[name] = require(module)
end

for _, name in ipairs(SERVICE_ORDER) do
	local service = S[name]
	if service.Init then
		local ok, err = pcall(service.Init, S)
		if not ok then
			warn(string.format("[Eclipse] %s.Init failed: %s", name, tostring(err)))
		end
	end
end

local buildStart = os.clock()
local ok, err = pcall(S.WorldService.Build)
if not ok then
	warn("[Eclipse] World build failed: " .. tostring(err))
end
print(string.format("[Eclipse] World built in %.2fs", os.clock() - buildStart))

for _, name in ipairs(SERVICE_ORDER) do
	local service = S[name]
	if service.Start then
		task.spawn(function()
			local started, startErr = pcall(service.Start)
			if not started then
				warn(string.format("[Eclipse] %s.Start failed: %s", name, tostring(startErr)))
			end
		end)
	end
end

workspace:SetAttribute("WorldReady", true)
print("[Eclipse] Server ready - PROJECT ECLIPSE")

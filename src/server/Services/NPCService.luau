--[[
	NPCService
	Spawns every NPC listed in Regions.luau and runs server-driven dialogue.

	Flow: ProximityPrompt -> QuestService.OnTalk -> OpenDialogue(payload).
	The payload lists the options the server will accept for this player right
	now (accept quest X, turn in Y, shop, enhance, lore, goodbye). The client
	sends back DialogueChoice(optionId); the server re-validates the option
	against a freshly generated list, so a client can never accept a quest or
	open a shop it was not offered, or from far away.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NPCs = require(Shared.Config.NPCs)
local Quests = require(Shared.Config.Quests)
local Regions = require(Shared.Config.Regions)
local Shops = require(Shared.Config.Shops)
local Items = require(Shared.Config.Items)
local Remotes = require(Shared.Remotes)
local GameConfig = require(Shared.Config.GameConfig)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local ModelFactory = require(script.Parent.Parent.Enemies.ModelFactory)

local NPCService = {}
local S

local TALK_RANGE = 16
local npcModels = {} -- npcId -> model
local npcPositions = {} -- npcId -> Vector3
local sessions = {} -- player -> { npc = id, view = "root" | ... }

function NPCService.GetPosition(npcId)
	return npcPositions[npcId]
end

function NPCService.IsNear(player, npcId, range)
	local position = npcPositions[npcId]
	if not position then
		return false
	end
	local _, _, root = S.PlayerService.GetCharacter(player)
	return root ~= nil and (root.Position - position).Magnitude <= (range or TALK_RANGE)
end

-- Which NPC runs a shop, so ShopService can validate proximity
function NPCService.ShopOwner(shopId)
	for id, def in pairs(NPCs.List) do
		if def.Shop == shopId then
			return id
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Dialogue payloads
---------------------------------------------------------------------------
local function rewardSummary(def)
	local r = def.Rewards or {}
	local items = {}
	for _, item in ipairs(r.Items or {}) do
		local itemDef = Items.Get(item.Id)
		if itemDef then
			table.insert(items, { id = item.Id, qty = item.Qty or 1 })
		end
	end
	return { xp = r.XP or 0, gold = r.Gold or 0, items = items, skillPoints = r.SkillPoints or 0 }
end

local function questSummary(id, profile)
	local def = Quests.Get(id)
	local objectives = {}
	local state = profile and profile.quests.active[id]
	for i, objective in ipairs(def.Objectives) do
		table.insert(objectives, {
			text = objective.Text or objective.Type,
			count = objective.Count or 1,
			progress = state and state.progress[i] or 0,
		})
	end
	return { id = id, name = def.Name, type = def.Type, level = def.Level or 1, objectives = objectives, rewards = rewardSummary(def) }
end

-- Build the option list for the current view; also returns the set of valid ids
local function buildView(player, npcId, view)
	local def = NPCs.Get(npcId)
	local profile = S.DataService.Get(player)
	if not def or not profile then
		return nil
	end
	local payload = { npc = npcId, name = def.Name, title = def.Title or "", text = def.Greeting or "...", options = {}, quest = nil }
	local function add(id, label, kind)
		table.insert(payload.options, { id = id, label = label, kind = kind or "Talk" })
	end

	local viewKind, arg = string.match(view, "^(%w+):?(.*)$")
	if viewKind == "offer" then
		local qdef = Quests.Get(arg)
		payload.text = qdef.Offer or qdef.Name
		payload.quest = questSummary(arg, profile)
		add("accept:" .. arg, "Accept", "Accept")
		add("root", "Not now", "Back")
	elseif viewKind == "progress" then
		local qdef = Quests.Get(arg)
		payload.text = "Have you finished? (" .. qdef.Name .. ")"
		payload.quest = questSummary(arg, profile)
		add("root", "Not yet", "Back")
	elseif viewKind == "done" then
		local qdef = Quests.Get(arg)
		payload.text = qdef and qdef.Complete or "Well done."
		add("root", "Continue", "Back")
	elseif viewKind == "lore" then
		local index = tonumber(arg) or 1
		local lore = def.Lore or {}
		payload.text = lore[index] or def.Greeting
		if lore[index + 1] then
			add("lore:" .. (index + 1), "Go on...", "Lore")
		end
		add("root", "Back", "Back")
	else
		local offers, turnIns, inProgress = S.QuestService.OptionsForNpc(player, npcId)
		for _, id in ipairs(turnIns) do
			add("turnin:" .. id, "Complete: " .. Quests.Get(id).Name, "TurnIn")
		end
		for _, id in ipairs(offers) do
			local qdef = Quests.Get(id)
			add("offer:" .. id, (qdef.Type == "Main" and "[Story] " or "[Quest] ") .. qdef.Name, "Offer")
		end
		for _, id in ipairs(inProgress) do
			add("progress:" .. id, "About: " .. Quests.Get(id).Name, "Progress")
		end
		if def.Shop and Shops.Get(def.Shop) then
			add("shop", "Browse wares", "Shop")
			if Shops.Get(def.Shop).Blacksmith then
				add("enhance", "Enhance equipment", "Enhance")
			end
		end
		if def.Lore and #def.Lore > 0 then
			add("lore:1", "Tell me about this place", "Lore")
		end
		add("bye", "Goodbye", "Bye")
	end
	local valid = {}
	for _, option in ipairs(payload.options) do
		valid[option.id] = true
	end
	return payload, valid
end

local function show(player, npcId, view)
	local payload, valid = buildView(player, npcId, view)
	if not payload then
		return
	end
	sessions[player] = { npc = npcId, valid = valid }
	Remotes.Get("OpenDialogue"):FireClient(player, payload)
end

local function openShop(player, npcId, tab)
	local def = NPCs.Get(npcId)
	local shop = def and def.Shop and Shops.Get(def.Shop)
	if not shop then
		return
	end
	local items = {}
	for _, id in ipairs(shop.Items) do
		local itemDef = Items.Get(id)
		if itemDef then
			table.insert(items, { id = id, price = itemDef.Price })
		end
	end
	Remotes.Get("OpenShop"):FireClient(player, {
		shop = def.Shop, npc = npcId, name = shop.Name, items = items,
		blacksmith = shop.Blacksmith == true, tab = tab or "Buy", sellRatio = GameConfig.Shop.SellRatio,
		enhanceMax = GameConfig.Shop.EnhanceMax,
	})
end

local function onChoice(player, optionId)
	if not RateLimiter.Check(player, "Dialogue", 6, 10) then
		return
	end
	local session = sessions[player]
	if not session or typeof(optionId) ~= "string" or not session.valid[optionId] then
		return
	end
	local npcId = session.npc
	if not NPCService.IsNear(player, npcId, TALK_RANGE + 6) then
		sessions[player] = nil
		Remotes.Get("OpenDialogue"):FireClient(player, nil)
		return
	end
	local kind, arg = string.match(optionId, "^(%w+):?(.*)$")
	if kind == "bye" then
		sessions[player] = nil
		Remotes.Get("OpenDialogue"):FireClient(player, nil)
	elseif kind == "root" or kind == "offer" or kind == "progress" or kind == "lore" then
		show(player, npcId, optionId)
	elseif kind == "accept" then
		if S.QuestService.Accept(player, arg) then
			sessions[player] = nil
			Remotes.Get("OpenDialogue"):FireClient(player, nil)
		else
			show(player, npcId, "root")
		end
	elseif kind == "turnin" then
		if S.QuestService.TurnIn(player, arg, npcId) then
			show(player, npcId, "done:" .. arg)
		else
			show(player, npcId, "root")
		end
	elseif kind == "shop" then
		sessions[player] = nil
		Remotes.Get("OpenDialogue"):FireClient(player, nil)
		openShop(player, npcId, "Buy")
	elseif kind == "enhance" then
		sessions[player] = nil
		Remotes.Get("OpenDialogue"):FireClient(player, nil)
		openShop(player, npcId, "Enhance")
	end
end

local function onTalk(player, npcId)
	if not RateLimiter.Check(player, "Talk", 3, 4) then
		return
	end
	if not S.DataService.Get(player) or not NPCService.IsNear(player, npcId, TALK_RANGE) then
		return
	end
	S.QuestService.OnTalk(player, npcId)
	show(player, npcId, "root")
end

---------------------------------------------------------------------------
-- Spawning
---------------------------------------------------------------------------
local function spawnNpc(region, entry, folder)
	local def = NPCs.Get(entry.Id)
	if not def then
		warn("[NPCService] unknown npc " .. tostring(entry.Id))
		return
	end
	local position = S.WorldService.ResolvePosition(region, entry.Offset)
	local model = ModelFactory.BuildNPC(entry.Id, def.Name, def.Look)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not root then
		model:Destroy()
		return
	end
	-- Face the region centre (towns are laid out around it)
	local lookAt = Vector3.new(region.Center.X, position.Y, region.Center.Z)
	if (lookAt - position).Magnitude < 1 then
		lookAt = position + Vector3.new(0, 0, 1)
	end
	local hip = humanoid and humanoid.HipHeight or 2
	local height = hip + root.Size.Y / 2
	model:PivotTo(CFrame.lookAt(position + Vector3.new(0, height, 0), lookAt + Vector3.new(0, height, 0)))
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = part == root
			part.CanCollide = false
		end
	end
	root.Anchored = true
	model:SetAttribute("NpcId", entry.Id)
	model:SetAttribute("DisplayName", def.Name)
	model:SetAttribute("Title", def.Title or "")
	model:SetAttribute("HasShop", def.Shop ~= nil)
	model.Parent = folder

	-- Idle animation (default Roblox idle, owned by Roblox, always available)
	if humanoid then
		local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. tostring(GameConfig.Animations.Idle)
		local ok, track = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if ok and track then
			track.Looped = true
			track:Play()
		end
	end

	local promptPart = root
	local p = Instance.new("ProximityPrompt")
	p.ActionText = def.Shop and "Talk / Trade" or "Talk"
	p.ObjectText = def.Name
	p.MaxActivationDistance = 11
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.Parent = promptPart
	p.Triggered:Connect(function(player)
		onTalk(player, entry.Id)
	end)

	npcModels[entry.Id] = model
	npcPositions[entry.Id] = position
end

function NPCService.Init(registry)
	S = registry
end

function NPCService.Start()
	local folder = Instance.new("Folder")
	folder.Name = "NPCs"
	folder.Parent = workspace
	for _, region in ipairs(Regions.List) do
		for _, entry in ipairs(region.Npcs or {}) do
			local ok, err = pcall(spawnNpc, region, entry, folder)
			if not ok then
				warn(string.format("[NPCService] failed to spawn %s: %s", tostring(entry.Id), tostring(err)))
			end
		end
	end
	Remotes.Get("DialogueChoice").OnServerEvent:Connect(onChoice)
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
	end)
	print(string.format("[NPCService] %d NPCs spawned", (function()
		local n = 0
		for _ in pairs(npcModels) do
			n += 1
		end
		return n
	end)()))
end

return NPCService

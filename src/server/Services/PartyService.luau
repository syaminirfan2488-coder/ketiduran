--[[
	PartyService
	Parties of up to GameConfig.Party.MaxSize players. Party members share
	kill credit (XP, quest progress, personal loot rolls) when within
	Party.ShareRadius, get an XP bonus, see each other on the HUD and map, and
	qualify for boss loot together.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local PartyService = {}

local S = nil
local parties = {} -- [id] = {Id, Leader, Members = {player...}}
local partyOf = {} -- [player] = party
local invites = {} -- [invitee] = {From = player, Expires = time}
local nextPartyId = 0

local function sync(party)
	local members = {}
	for _, member in ipairs(party.Members) do
		table.insert(members, member)
	end
	for _, member in ipairs(party.Members) do
		if member.Parent then
			Remotes.Get("PartyUpdate"):FireClient(member, { leader = party.Leader, members = members })
		end
	end
end

local function clearFor(player)
	Remotes.Get("PartyUpdate"):FireClient(player, nil)
end

function PartyService.GetParty(player)
	return partyOf[player]
end

-- Other members of the player's party
function PartyService.GetMembers(player)
	local party = partyOf[player]
	local list = {}
	if party then
		for _, member in ipairs(party.Members) do
			if member ~= player and member.Parent then
				table.insert(list, member)
			end
		end
	end
	return list
end

function PartyService.AreAllies(a, b)
	local party = partyOf[a]
	return party ~= nil and party == partyOf[b]
end

local function removeMember(player)
	local party = partyOf[player]
	if not party then
		return
	end
	partyOf[player] = nil
	for i, member in ipairs(party.Members) do
		if member == player then
			table.remove(party.Members, i)
			break
		end
	end
	if player.Parent then
		clearFor(player)
	end
	if #party.Members <= 1 then
		for _, member in ipairs(party.Members) do
			partyOf[member] = nil
			if member.Parent then
				clearFor(member)
				S.PlayerService.Notify(member, "Your party was disbanded", "Party")
			end
		end
		parties[party.Id] = nil
		return
	end
	if party.Leader == player then
		party.Leader = party.Members[1]
	end
	for _, member in ipairs(party.Members) do
		S.PlayerService.Notify(member, player.DisplayName .. " left the party", "Party")
	end
	sync(party)
end

local function onInvite(player, target)
	if not RateLimiter.Check(player, "PartyInvite", 1, 4) then
		return
	end
	if typeof(target) ~= "Instance" or not target:IsA("Player") or target == player or not target.Parent then
		return
	end
	local party = partyOf[player]
	if party and party.Leader ~= player then
		S.PlayerService.Notify(player, "Only the party leader can invite", "Error")
		return
	end
	if party and #party.Members >= GameConfig.Party.MaxSize then
		S.PlayerService.Notify(player, "Your party is full", "Error")
		return
	end
	if partyOf[target] then
		S.PlayerService.Notify(player, target.DisplayName .. " is already in a party", "Error")
		return
	end
	invites[target] = { From = player, Expires = os.clock() + GameConfig.Party.InviteTimeout }
	Remotes.Get("PartyInviteReceived"):FireClient(target, player)
	S.PlayerService.Notify(player, "Invited " .. target.DisplayName, "Party")
end

local function onRespond(player, accept)
	local invite = invites[player]
	invites[player] = nil
	if not invite or os.clock() > invite.Expires then
		return
	end
	local inviter = invite.From
	if not inviter.Parent then
		return
	end
	if not accept then
		S.PlayerService.Notify(inviter, player.DisplayName .. " declined your invite", "Party")
		return
	end
	if partyOf[player] then
		return
	end
	local party = partyOf[inviter]
	if not party then
		nextPartyId += 1
		party = { Id = nextPartyId, Leader = inviter, Members = { inviter } }
		parties[party.Id] = party
		partyOf[inviter] = party
	end
	if #party.Members >= GameConfig.Party.MaxSize then
		S.PlayerService.Notify(player, "That party is full", "Error")
		return
	end
	table.insert(party.Members, player)
	partyOf[player] = party
	for _, member in ipairs(party.Members) do
		S.PlayerService.Notify(member, player.DisplayName .. " joined the party", "Party")
	end
	sync(party)
end

local function onKick(player, target)
	local party = partyOf[player]
	if not party or party.Leader ~= player or typeof(target) ~= "Instance" or partyOf[target] ~= party or target == player then
		return
	end
	S.PlayerService.Notify(target, "You were removed from the party", "Party")
	removeMember(target)
end

function PartyService.OnPlayerRemoving(player)
	invites[player] = nil
	removeMember(player)
end

function PartyService.Init(registry)
	S = registry
end

function PartyService.Start()
	Remotes.Get("PartyInvite").OnServerEvent:Connect(onInvite)
	Remotes.Get("PartyRespond").OnServerEvent:Connect(function(player, accept)
		if RateLimiter.Check(player, "PartyRespond", 2, 4) then
			onRespond(player, accept == true)
		end
	end)
	Remotes.Get("PartyLeave").OnServerEvent:Connect(function(player)
		if RateLimiter.Check(player, "PartyLeave", 1, 2) then
			removeMember(player)
		end
	end)
	Remotes.Get("PartyKick").OnServerEvent:Connect(function(player, target)
		if RateLimiter.Check(player, "PartyKick", 1, 3) then
			onKick(player, target)
		end
	end)
	local _ = Players
end

return PartyService

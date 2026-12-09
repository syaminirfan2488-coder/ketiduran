--[[
	LootService
	Kill rewards. Loot is personal: every eligible player gets their own XP,
	gold and drop rolls, so nobody can steal loot and group play is never
	punished.

	Eligibility for a regular kill: anyone who damaged the enemy, plus party
	members of a contributor within Party.ShareRadius. Party members also get
	a small XP bonus per member. Boss rewards are distributed by BossService
	through GiveBundle().
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Items = require(Shared.Config.Items)
local Rarity = require(Shared.Config.Rarity)
local Formulas = require(Shared.Util.Formulas)
local Remotes = require(Shared.Remotes)

local LootService = {}

local S = nil
local rng = Random.new()

local BONUS_GEAR_CHANCE = { Normal = 0.015, Veteran = 0.07, Elite = 0.22, Boss = 0.6 }
local equipmentByLevel = {}

-- Roll a random equipment piece near a level (bonus "world drop")
local function rollWorldGear(level, maxRarity)
	local pool = {}
	for _, entry in ipairs(equipmentByLevel) do
		if entry.Level >= level - 7 and entry.Level <= level + 2 and Rarity.Rank(entry.Rarity) <= Rarity.Rank(maxRarity) then
			table.insert(pool, entry)
		end
	end
	if #pool == 0 then
		return nil
	end
	-- weight lower rarities higher
	local total = 0
	for _, entry in ipairs(pool) do
		entry.Weight = 1 / (Rarity.Rank(entry.Rarity) ^ 1.6)
		total += entry.Weight
	end
	local roll = rng:NextNumber(0, total)
	for _, entry in ipairs(pool) do
		roll -= entry.Weight
		if roll <= 0 then
			return entry.Id
		end
	end
	return pool[#pool].Id
end

local function rollTable(drops, luck)
	local result = {}
	for _, drop in ipairs(drops or {}) do
		if rng:NextNumber() < math.min(1, drop.Chance * (luck or 1)) then
			local qty = rng:NextInteger(drop.Min or 1, drop.Max or drop.Min or 1)
			table.insert(result, { Id = drop.Item, Qty = qty })
		end
	end
	return result
end

--[[
	Grants a reward bundle and shows the loot toast.
	bundle: {XP, Gold, Items = {{Id, Qty}}, Source}
]]
function LootService.GiveBundle(player, bundle)
	if not player.Parent or not S.DataService.Get(player) then
		return
	end
	local granted = {}
	for _, item in ipairs(bundle.Items or {}) do
		if Items.Get(item.Id) then
			local leftover = S.InventoryService.AddItem(player, item.Id, item.Qty or 1)
			local added = (item.Qty or 1) - leftover
			if added > 0 then
				table.insert(granted, { Id = item.Id, Qty = added })
			end
			if leftover > 0 then
				-- inventory full: convert to gold instead of silently losing it
				local def = Items.Get(item.Id)
				local value = math.floor(def.Price * GameConfig.Shop.SellRatio) * leftover
				S.PlayerService.AddGold(player, value)
				S.PlayerService.Notify(player, string.format("Inventory full! %s sold for %d gold", def.Name, value), "Warning")
			end
		end
	end
	if (bundle.Gold or 0) > 0 then
		S.PlayerService.AddGold(player, bundle.Gold)
	end
	if (bundle.XP or 0) > 0 then
		S.PlayerService.AddXP(player, bundle.XP)
	end
	Remotes.Get("Loot"):FireClient(player, {
		xp = bundle.XP or 0,
		gold = bundle.Gold or 0,
		items = granted,
		source = bundle.Source,
	})
end

local function eligiblePlayers(enemy)
	local list = {}
	local seen = {}
	local pos = enemy:GetPosition()
	for player, damage in pairs(enemy.Contributions) do
		if damage > 0 and player.Parent and not seen[player] then
			seen[player] = true
			table.insert(list, player)
			for _, member in ipairs(S.PartyService.GetMembers(player)) do
				if not seen[member] then
					local _, _, root = S.PlayerService.GetCharacter(member)
					if root and (root.Position - pos).Magnitude <= GameConfig.Party.ShareRadius then
						seen[member] = true
						table.insert(list, member)
					end
				end
			end
		end
	end
	return list
end

function LootService.OnEnemyKilled(enemy)
	if enemy.IsBoss then
		return -- BossService handles boss rewards
	end
	local def = enemy.Def
	local base = Formulas.KillRewards(enemy.Level, enemy.Tier)
	for _, player in ipairs(eligiblePlayers(enemy)) do
		local profile = S.DataService.Get(player)
		if profile then
			local partySize = #S.PartyService.GetMembers(player) + 1
			local partyBonus = 1 + (partySize - 1) * GameConfig.Party.XPBonusPerMember
			local gap = Formulas.LevelGapMultiplier(profile.level, enemy.Level)
			local minionMult = enemy.Minion and 0.3 or 1
			local xp = math.floor(base.XP * gap * partyBonus * minionMult)
			local gold = math.floor(base.Gold * minionMult * rng:NextNumber(0.85, 1.15))

			local items = {}
			if not enemy.Minion then
				items = rollTable(def.Drops)
				if rng:NextNumber() < (BONUS_GEAR_CHANCE[enemy.Tier] or 0) then
					local maxRarity = enemy.Tier == "Elite" and "Epic" or (enemy.Tier == "Veteran" and "Rare" or "Uncommon")
					local gear = rollWorldGear(enemy.Level, maxRarity)
					if gear then
						table.insert(items, { Id = gear, Qty = 1 })
					end
				end
				-- generous potion sustain for early levels
				if profile.level < 20 and rng:NextNumber() < 0.06 then
					table.insert(items, { Id = "minor_potion", Qty = 1 })
				end
			end
			profile.lifetime.kills += 1
			LootService.GiveBundle(player, { XP = xp, Gold = gold, Items = items, Source = def.Name })
			S.QuestService.OnKill(player, def.Id, enemy.Tier, false)
		end
	end
end

-- Boss loot roll for one participant
function LootService.RollBossLoot(bossDef, level)
	local items = rollTable(bossDef.Drops, 1)
	if rng:NextNumber() < BONUS_GEAR_CHANCE.Boss then
		local gear = rollWorldGear(level, "Epic")
		if gear then
			table.insert(items, { Id = gear, Qty = 1 })
		end
	end
	-- guarantee at least one piece of equipment from the boss table
	local hasGear = false
	for _, item in ipairs(items) do
		if Items.IsEquipment(item.Id) then
			hasGear = true
			break
		end
	end
	if not hasGear then
		local gearDrops = {}
		for _, drop in ipairs(bossDef.Drops) do
			if Items.IsEquipment(drop.Item) and Rarity.Rank(Items.Get(drop.Item).Rarity) <= 5 then
				table.insert(gearDrops, drop.Item)
			end
		end
		if #gearDrops > 0 then
			table.insert(items, { Id = gearDrops[rng:NextInteger(1, #gearDrops)], Qty = 1 })
		end
	end
	return items
end

function LootService.Init(registry)
	S = registry
	for id, def in pairs(Items.List) do
		if def.Type == "Equipment" and def.Rarity ~= "Mythic" and def.Rarity ~= "Legendary" then
			table.insert(equipmentByLevel, { Id = id, Level = def.Level, Rarity = def.Rarity })
		end
	end
	local _ = Players
end

return LootService

--[[
	InventoryService
	Server-authoritative inventory: adding/removing items, stacking, equipping,
	unequipping, consumables, sorting and selling. Clients only send uids; every
	request is validated against the profile.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Items = require(Shared.Config.Items)
local Remotes = require(Shared.Remotes)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local InventoryService = {}

local S = nil

local function findEntry(profile, uid)
	if typeof(uid) ~= "string" then
		return nil, nil
	end
	for index, entry in ipairs(profile.inventory) do
		if entry.uid == uid then
			return entry, index
		end
	end
	return nil, nil
end
InventoryService.FindEntry = findEntry

local function isEquipped(profile, uid)
	for _, slot in ipairs(Items.Slots) do
		if profile.equipment[slot] == uid then
			return true
		end
	end
	return false
end
InventoryService.IsEquipped = isEquipped

function InventoryService.CountItem(player, id)
	local profile = S.DataService.Get(player)
	if not profile then
		return 0
	end
	local total = 0
	for _, entry in ipairs(profile.inventory) do
		if entry.id == id then
			total += entry.qty
		end
	end
	return total
end

function InventoryService.FreeSlots(player)
	local profile = S.DataService.Get(player)
	if not profile then
		return 0
	end
	return GameConfig.InventoryCapacity - #profile.inventory
end

-- Adds qty of an item. Returns the amount that did not fit.
function InventoryService.AddItem(player, id, qty)
	local profile = S.DataService.Get(player)
	local def = Items.Get(id)
	if not profile or not def then
		return qty or 1
	end
	qty = math.max(1, math.floor(qty or 1))
	local remaining = qty
	if def.Stack > 1 then
		for _, entry in ipairs(profile.inventory) do
			if entry.id == id and entry.qty < def.Stack then
				local add = math.min(def.Stack - entry.qty, remaining)
				entry.qty += add
				remaining -= add
				if remaining <= 0 then
					break
				end
			end
		end
	end
	while remaining > 0 and #profile.inventory < GameConfig.InventoryCapacity do
		local add = math.min(def.Stack, remaining)
		table.insert(profile.inventory, {
			uid = S.DataService.NewUid(player),
			id = id,
			qty = add,
			enh = 0,
		})
		remaining -= add
	end
	S.PlayerService.MarkDirty(player)
	S.QuestService.OnItemsChanged(player)
	return remaining
end

-- Removes qty of an item id (any stacks, never equipped gear). Returns success.
function InventoryService.RemoveItemById(player, id, qty)
	local profile = S.DataService.Get(player)
	if not profile or InventoryService.CountItem(player, id) < qty then
		return false
	end
	local remaining = qty
	for index = #profile.inventory, 1, -1 do
		local entry = profile.inventory[index]
		if entry.id == id and not isEquipped(profile, entry.uid) then
			local take = math.min(entry.qty, remaining)
			entry.qty -= take
			remaining -= take
			if entry.qty <= 0 then
				table.remove(profile.inventory, index)
			end
			if remaining <= 0 then
				break
			end
		end
	end
	S.PlayerService.MarkDirty(player)
	S.QuestService.OnItemsChanged(player)
	return remaining <= 0
end

function InventoryService.RemoveEntry(player, uid, qty)
	local profile = S.DataService.Get(player)
	local entry, index = findEntry(profile, uid)
	if not entry then
		return false
	end
	qty = math.clamp(math.floor(qty or 1), 1, entry.qty)
	entry.qty -= qty
	if entry.qty <= 0 then
		table.remove(profile.inventory, index)
	end
	S.PlayerService.MarkDirty(player)
	S.QuestService.OnItemsChanged(player)
	return true
end

---------------------------------------------------------------------------
-- Equipment
---------------------------------------------------------------------------
function InventoryService.Equip(player, uid)
	local profile = S.DataService.Get(player)
	if not profile then
		return false
	end
	local entry = findEntry(profile, uid)
	local def = entry and Items.Get(entry.id)
	if not def or def.Type ~= "Equipment" then
		return false
	end
	if profile.level < def.Level then
		S.PlayerService.Notify(player, string.format("Requires level %d", def.Level), "Error")
		return false
	end
	profile.equipment[def.Slot] = entry.uid
	S.PlayerService.Recalculate(player)
	if def.Slot == "Weapon" then
		S.PlayerService.RefreshWeaponVisual(player)
	end
	S.PlayerService.MarkDirty(player)
	return true
end

function InventoryService.Unequip(player, slot)
	local profile = S.DataService.Get(player)
	if not profile or typeof(slot) ~= "string" or not profile.equipment[slot] then
		return false
	end
	profile.equipment[slot] = nil
	S.PlayerService.Recalculate(player)
	if slot == "Weapon" then
		S.PlayerService.RefreshWeaponVisual(player)
	end
	S.PlayerService.MarkDirty(player)
	return true
end

---------------------------------------------------------------------------
-- Consumables
---------------------------------------------------------------------------
function InventoryService.Use(player, uid)
	local profile = S.DataService.Get(player)
	local state = S.PlayerService.GetState(player)
	if not profile or not state then
		return false
	end
	local entry = findEntry(profile, uid)
	local def = entry and Items.Get(entry.id)
	if not def or def.Type ~= "Consumable" or not def.Use then
		return false
	end
	local character, humanoid = S.PlayerService.GetCharacter(player)
	if not character then
		return false
	end
	local now = os.clock()
	if now < state.potionReady then
		S.PlayerService.Notify(player, string.format("Potion ready in %.1fs", state.potionReady - now), "Error")
		return false
	end
	local use = def.Use
	local stats = state.stats
	if use.Heal then
		if humanoid.Health >= humanoid.MaxHealth then
			S.PlayerService.Notify(player, "Health is already full", "Error")
			return false
		end
		S.PlayerService.Heal(player, humanoid.MaxHealth * use.Heal)
	end
	if use.Energy and stats then
		S.PlayerService.AddEnergy(player, stats.MaxEnergy * use.Energy)
	end
	if use.Stamina and stats then
		state.stamina = stats.MaxStamina * use.Stamina
		player:SetAttribute("Stamina", math.floor(state.stamina))
	end
	if use.Buff then
		S.PlayerService.AddBuff(player, use.Buff.Id, use.Buff.Duration, use.Buff.Stats)
	end
	state.potionReady = now + (use.Cooldown or 1)
	player:SetAttribute("PotionReadyAt", workspace:GetServerTimeNow() + (use.Cooldown or 1))
	InventoryService.RemoveEntry(player, uid, 1)
	Remotes.Get("CombatFX"):FireAllClients({ k = "Potion", p = player, c = def.Color })
	return true
end

-- Quick-use: best healing potion the player can use
function InventoryService.QuickHeal(player)
	local profile = S.DataService.Get(player)
	if not profile then
		return
	end
	local best, bestHeal = nil, 0
	for _, entry in ipairs(profile.inventory) do
		local def = Items.Get(entry.id)
		if def and def.Type == "Consumable" and def.Use and def.Use.Heal and def.Use.Heal > bestHeal and profile.level >= def.Level then
			best, bestHeal = entry, def.Use.Heal
		end
	end
	if best then
		InventoryService.Use(player, best.uid)
	else
		S.PlayerService.Notify(player, "No healing potions", "Error")
	end
end

---------------------------------------------------------------------------
-- Selling & sorting
---------------------------------------------------------------------------
function InventoryService.SellValue(entry)
	local def = Items.Get(entry.id)
	if not def then
		return 0
	end
	local enhBonus = 1 + (entry.enh or 0) * 0.15
	return math.max(1, math.floor(def.Price * GameConfig.Shop.SellRatio * enhBonus))
end

function InventoryService.Sell(player, uid, qty)
	local profile = S.DataService.Get(player)
	if not profile then
		return false
	end
	local entry = findEntry(profile, uid)
	if not entry then
		return false
	end
	if isEquipped(profile, uid) then
		S.PlayerService.Notify(player, "Unequip the item before selling it", "Error")
		return false
	end
	local def = Items.Get(entry.id)
	if def.Rarity == "Mythic" or entry.id == "sunstone_shard" then
		S.PlayerService.Notify(player, "This item is too precious to sell", "Error")
		return false
	end
	qty = math.clamp(math.floor(tonumber(qty) or 1), 1, entry.qty)
	local value = InventoryService.SellValue(entry) * qty
	InventoryService.RemoveEntry(player, uid, qty)
	S.PlayerService.AddGold(player, value)
	S.PlayerService.Notify(player, string.format("Sold %s x%d for %d gold", def.Name, qty, value), "Gold")
	return true
end

function InventoryService.Sort(player, mode)
	local profile = S.DataService.Get(player)
	if not profile or (mode ~= "Rarity" and mode ~= "Level" and mode ~= "Type") then
		return
	end
	table.sort(profile.inventory, function(a, b)
		local ka, kb = Items.SortKey(mode, a.id), Items.SortKey(mode, b.id)
		if ka == kb then
			if a.id == b.id then
				return (a.enh or 0) > (b.enh or 0)
			end
			return a.id < b.id
		end
		return ka < kb
	end)
	S.PlayerService.MarkDirty(player)
end

function InventoryService.Init(registry)
	S = registry
end

function InventoryService.Start()
	Remotes.Get("EquipItem").OnServerEvent:Connect(function(player, uid)
		if RateLimiter.Check(player, "Equip", 6, 10) then
			InventoryService.Equip(player, uid)
		end
	end)
	Remotes.Get("UnequipItem").OnServerEvent:Connect(function(player, slot)
		if RateLimiter.Check(player, "Equip", 6, 10) then
			InventoryService.Unequip(player, slot)
		end
	end)
	Remotes.Get("UseItem").OnServerEvent:Connect(function(player, uid)
		if not RateLimiter.Check(player, "UseItem", 4, 6) then
			return
		end
		if uid == "QuickHeal" then
			InventoryService.QuickHeal(player)
		else
			InventoryService.Use(player, uid)
		end
	end)
	Remotes.Get("SellItem").OnServerEvent:Connect(function(player, uid, qty)
		if RateLimiter.Check(player, "Sell", 5, 10) then
			InventoryService.Sell(player, uid, qty)
		end
	end)
	Remotes.Get("SortInventory").OnServerEvent:Connect(function(player, mode)
		if RateLimiter.Check(player, "Sort", 2, 4) then
			InventoryService.Sort(player, mode)
		end
	end)
end

return InventoryService

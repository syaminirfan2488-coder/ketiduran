--[[
	ShopService
	Buying from merchants and enhancing gear at blacksmiths.
	Every request names the shop; the server checks that the player stands
	near the NPC who owns it, that the item is actually sold there, and that
	the player can pay. Selling is handled by InventoryService (anywhere).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shops = require(Shared.Config.Shops)
local Items = require(Shared.Config.Items)
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Util.Formulas)
local Remotes = require(Shared.Remotes)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local ShopService = {}
local S

local SHOP_RANGE = 24

local function nearShop(player, shopId)
	local owner = S.NPCService.ShopOwner(shopId)
	return owner ~= nil and S.NPCService.IsNear(player, owner, SHOP_RANGE)
end

local function sells(shop, itemId)
	for _, id in ipairs(shop.Items) do
		if id == itemId then
			return true
		end
	end
	return false
end

function ShopService.Buy(player, shopId, itemId, qty)
	local profile = S.DataService.Get(player)
	local shop = typeof(shopId) == "string" and Shops.Get(shopId)
	if not profile or not shop or typeof(itemId) ~= "string" then
		return false
	end
	if not nearShop(player, shopId) then
		S.PlayerService.Notify(player, "You are too far from the merchant.", "Error")
		return false
	end
	local def = Items.Get(itemId)
	if not def or not sells(shop, itemId) then
		return false
	end
	qty = math.clamp(math.floor(tonumber(qty) or 1), 1, math.max(1, def.Stack))
	local cost = def.Price * qty
	if profile.gold < cost then
		S.PlayerService.Notify(player, "Not enough gold.", "Error")
		return false
	end
	-- Check room before charging (stackables may fit in existing stacks)
	local room = 0
	if def.Stack > 1 then
		for _, entry in ipairs(profile.inventory) do
			if entry.id == itemId then
				room += def.Stack - entry.qty
			end
		end
	end
	room += (GameConfig.InventoryCapacity - #profile.inventory) * def.Stack
	if room < qty then
		S.PlayerService.Notify(player, "Inventory full.", "Error")
		return false
	end
	if not S.PlayerService.SpendGold(player, cost) then
		return false
	end
	local leftover = S.InventoryService.AddItem(player, itemId, qty)
	if leftover > 0 then
		-- refund anything that did not fit (should not happen after the room check)
		S.PlayerService.AddGold(player, def.Price * leftover)
	end
	S.PlayerService.Notify(player, string.format("Bought %s x%d", def.Name, qty - leftover), "Gold")
	return true
end

function ShopService.Enhance(player, shopId, uid)
	local profile = S.DataService.Get(player)
	local shop = typeof(shopId) == "string" and Shops.Get(shopId)
	if not profile or not shop or not shop.Blacksmith then
		return false
	end
	if not nearShop(player, shopId) then
		S.PlayerService.Notify(player, "You are too far from the blacksmith.", "Error")
		return false
	end
	local entry = S.InventoryService.FindEntry(profile, uid)
	local def = entry and Items.Get(entry.id)
	if not def or def.Type ~= "Equipment" then
		return false
	end
	local enh = entry.enh or 0
	if enh >= GameConfig.Shop.EnhanceMax then
		S.PlayerService.Notify(player, "Already at maximum enhancement.", "Error")
		return false
	end
	local gold, matQty = Formulas.EnhanceCost(def, enh)
	local material = Items.EnhanceMaterial(def.Level)
	local matDef = Items.Get(material)
	if profile.gold < gold then
		S.PlayerService.Notify(player, string.format("Need %d gold.", gold), "Error")
		return false
	end
	if S.InventoryService.CountItem(player, material) < matQty then
		S.PlayerService.Notify(player, string.format("Need %d x %s.", matQty, matDef and matDef.Name or material), "Error")
		return false
	end
	if not S.PlayerService.SpendGold(player, gold) then
		return false
	end
	if not S.InventoryService.RemoveItemById(player, material, matQty) then
		S.PlayerService.AddGold(player, gold) -- refund; should not happen after the count check
		return false
	end
	entry.enh = enh + 1
	if S.InventoryService.IsEquipped(profile, uid) then
		S.PlayerService.Recalculate(player)
		S.PlayerService.RefreshWeaponVisual(player)
	end
	S.PlayerService.MarkDirty(player)
	S.PlayerService.Notify(player, string.format("%s enhanced to +%d!", def.Name, entry.enh), "Reward")
	Remotes.Get("CombatFX"):FireClient(player, { k = "Enhance", p = player })
	return true
end

function ShopService.Init(registry)
	S = registry
end

function ShopService.Start()
	Remotes.Get("BuyItem").OnServerEvent:Connect(function(player, shopId, itemId, qty)
		if RateLimiter.Check(player, "Buy", 5, 8) then
			ShopService.Buy(player, shopId, itemId, qty)
		end
	end)
	Remotes.Get("EnhanceItem").OnServerEvent:Connect(function(player, shopId, uid)
		if RateLimiter.Check(player, "Enhance", 3, 5) then
			ShopService.Enhance(player, shopId, uid)
		end
	end)
end

return ShopService

--[[
	Rarity tiers. Order is used for sorting and loot rolls.
]]

local Rarity = {}

Rarity.Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

Rarity.Info = {
	Common = { Rank = 1, Color = Color3.fromRGB(200, 200, 205), StatMult = 1.0, PriceMult = 1.0 },
	Uncommon = { Rank = 2, Color = Color3.fromRGB(90, 220, 110), StatMult = 1.12, PriceMult = 1.6 },
	Rare = { Rank = 3, Color = Color3.fromRGB(70, 150, 255), StatMult = 1.26, PriceMult = 2.6 },
	Epic = { Rank = 4, Color = Color3.fromRGB(185, 90, 255), StatMult = 1.42, PriceMult = 4.2 },
	Legendary = { Rank = 5, Color = Color3.fromRGB(255, 170, 30), StatMult = 1.6, PriceMult = 7.0 },
	Mythic = { Rank = 6, Color = Color3.fromRGB(255, 60, 110), StatMult = 1.85, PriceMult = 12.0 },
}

function Rarity.Rank(name)
	local info = Rarity.Info[name]
	return info and info.Rank or 0
end

function Rarity.Color(name)
	local info = Rarity.Info[name]
	return info and info.Color or Color3.new(1, 1, 1)
end

return Rarity

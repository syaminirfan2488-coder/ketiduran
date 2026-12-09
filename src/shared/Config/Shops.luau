--[[
	Shops
	Shopkeepers sell the listed items at their configured Price. Any merchant
	buys any sellable item at Price * GameConfig.Shop.SellRatio.
	Blacksmiths additionally offer enhancement (+1 .. +10).
]]

local Shops = {}

Shops.List = {
	dawnreach_general = {
		Name = "Tobin's Supplies",
		Items = { "minor_potion", "energy_tonic", "stamina_draught", "novice_helm", "novice_chest", "novice_boots", "tidecutter", "shell_ring" },
	},
	solenne_market = {
		Name = "Odette's Market",
		Items = { "minor_potion", "greater_potion", "energy_tonic", "stamina_draught", "fury_elixir", "iron_elixir",
			"mariner_helm", "mariner_chest", "mariner_boots", "corsair_cutlass", "harbor_pike", "tide_pendant" },
	},
	solenne_forge = {
		Name = "Garrick's Forge",
		Blacksmith = true,
		Items = { "corsair_cutlass", "harbor_pike", "bandit_cleaver", "mariner_chest" },
	},
	wildkin_goods = {
		Name = "Wildkin Barter",
		Items = { "greater_potion", "energy_tonic", "stamina_draught", "warden_helm", "warden_chest", "warden_boots", "thornfang_spear", "spiritmoss_band" },
	},
	aurelith_quartermaster = {
		Name = "Order Quartermaster",
		Blacksmith = true,
		Items = { "greater_potion", "energy_tonic", "fury_elixir", "iron_elixir", "aurelian_helm", "aurelian_chest", "aurelian_boots", "aurelian_longsword" },
	},
	emberfall_forge = {
		Name = "Hale's Caldera Forge",
		Blacksmith = true,
		Items = { "greater_potion", "supreme_potion", "energy_tonic", "emberforged_helm", "emberforged_chest", "emberforged_boots", "emberbrand", "magma_knuckles" },
	},
	frostspire_trader = {
		Name = "Sigrid's Furs & Steel",
		Items = { "supreme_potion", "energy_tonic", "stamina_draught", "fury_elixir", "iron_elixir", "frostward_helm", "frostward_chest", "frostward_boots", "frostbite_katana", "rime_loop" },
	},
	underdeep_cache = {
		Name = "Fenn's Salvage",
		Blacksmith = true,
		Items = { "supreme_potion", "energy_tonic", "deepstone_maul", "void_band" },
	},
	rift_vault = {
		Name = "Seer's Vault",
		Blacksmith = true,
		Items = { "supreme_potion", "energy_tonic", "fury_elixir", "iron_elixir", "rift_glaive" },
	},
}

function Shops.Get(id)
	return Shops.List[id]
end

return Shops

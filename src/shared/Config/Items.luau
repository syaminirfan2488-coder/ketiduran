--[[
	Items
	Every item in PROJECT ECLIPSE. Equipment stats are generated from level and
	rarity so that progression stays smooth; hand-authored "signature" items
	(boss drops, legendaries, mythics) add bonus stats on top.

	Item fields:
		Name, Type ("Equipment" | "Consumable" | "Material"), Slot (equipment only),
		Rarity, Level (requirement), Stats {StatName = value}, Style (weapon style),
		Price (buy price; sell = Price * GameConfig.Shop.SellRatio), Stack (max stack),
		Use (consumable effect), Color (visual tint), Description
]]

local Rarity = require(script.Parent.Rarity)

local Items = {}

Items.Slots = { "Weapon", "Helm", "Chest", "Boots", "Ring", "Amulet" }

Items.StatNames = {
	Attack = "Attack",
	AbilityPower = "Ability Power",
	Defense = "Defense",
	MaxHP = "Max HP",
	MaxEnergy = "Max Energy",
	MaxStamina = "Max Stamina",
	CritChance = "Crit Chance",
	CritDamage = "Crit Damage",
	MoveSpeed = "Move Speed",
	Lifesteal = "Lifesteal",
	CooldownReduction = "Cooldown Reduction",
	DamageReduction = "Damage Reduction",
	EnergyRegen = "Energy Regen",
}

-- Stats displayed as percentages
Items.PercentStats = {
	CritChance = true,
	CritDamage = true,
	MoveSpeed = true,
	Lifesteal = true,
	CooldownReduction = true,
	DamageReduction = true,
}

local list = {}

local function priceFor(level, rarity)
	local info = Rarity.Info[rarity]
	return math.floor((25 + level * level * 1.1 + level * 14) * info.PriceMult)
end

local function addStats(base, extra)
	if extra then
		for k, v in pairs(extra) do
			base[k] = (base[k] or 0) + v
		end
	end
	return base
end

local function weapon(id, name, style, level, rarity, color, extra, desc)
	local mult = Rarity.Info[rarity].StatMult
	local stats = { Attack = math.floor((5 + 3.1 * level) * mult) }
	if style == "Staff" then
		stats.Attack = math.floor(stats.Attack * 0.7)
		stats.AbilityPower = math.floor((4 + 2.6 * level) * mult)
	end
	list[id] = {
		Name = name,
		Type = "Equipment",
		Slot = "Weapon",
		Style = style,
		Rarity = rarity,
		Level = level,
		Stats = addStats(stats, extra),
		Price = priceFor(level, rarity),
		Stack = 1,
		Color = color,
		Description = desc,
	}
end

local function armorSet(prefix, setName, level, rarity, color, desc)
	local mult = Rarity.Info[rarity].StatMult
	local chestDef = (3 + 1.35 * level) * mult
	local chestHP = (12 + 5.2 * level) * mult
	list[prefix .. "_helm"] = {
		Name = setName .. " Helm",
		Type = "Equipment",
		Slot = "Helm",
		Rarity = rarity,
		Level = level,
		Stats = { Defense = math.floor(chestDef * 0.6), MaxHP = math.floor(chestHP * 0.55) },
		Price = math.floor(priceFor(level, rarity) * 0.7),
		Stack = 1,
		Color = color,
		Description = desc,
	}
	list[prefix .. "_chest"] = {
		Name = setName .. " Cuirass",
		Type = "Equipment",
		Slot = "Chest",
		Rarity = rarity,
		Level = level,
		Stats = { Defense = math.floor(chestDef), MaxHP = math.floor(chestHP) },
		Price = priceFor(level, rarity),
		Stack = 1,
		Color = color,
		Description = desc,
	}
	list[prefix .. "_boots"] = {
		Name = setName .. " Greaves",
		Type = "Equipment",
		Slot = "Boots",
		Rarity = rarity,
		Level = level,
		Stats = {
			Defense = math.floor(chestDef * 0.45),
			MaxHP = math.floor(chestHP * 0.35),
			MaxStamina = math.floor(6 + level * 0.4),
			MoveSpeed = 0.02,
		},
		Price = math.floor(priceFor(level, rarity) * 0.6),
		Stack = 1,
		Color = color,
		Description = desc,
	}
end

local function accessory(id, name, slot, level, rarity, color, stats, desc)
	list[id] = {
		Name = name,
		Type = "Equipment",
		Slot = slot,
		Rarity = rarity,
		Level = level,
		Stats = stats,
		Price = math.floor(priceFor(level, rarity) * 0.8),
		Stack = 1,
		Color = color,
		Description = desc,
	}
end

local function consumable(id, name, rarity, level, price, use, desc)
	list[id] = {
		Name = name,
		Type = "Consumable",
		Rarity = rarity,
		Level = level,
		Price = price,
		Stack = 99,
		Use = use,
		Color = Rarity.Color(rarity),
		Description = desc,
	}
end

local function material(id, name, rarity, price, desc)
	list[id] = {
		Name = name,
		Type = "Material",
		Rarity = rarity,
		Level = 1,
		Price = price,
		Stack = 999,
		Color = Rarity.Color(rarity),
		Description = desc,
	}
end

---------------------------------------------------------------------------
-- WEAPONS
---------------------------------------------------------------------------
local C = Color3.fromRGB

weapon("driftwood_blade", "Driftwood Blade", "Sword", 1, "Common", C(150, 120, 90), nil,
	"A practice blade carved from shipwreck timber. Every Dawnborn's first weapon.")
weapon("tidecutter", "Tidecutter", "Sword", 5, "Uncommon", C(80, 170, 220), nil,
	"Forged by Dawnreach fishers to slice through crab shell.")
weapon("bandit_cleaver", "Bluff Bandit Cleaver", "Greatsword", 6, "Common", C(120, 110, 100), nil,
	"Heavy, ugly and surprisingly effective.")
weapon("rootbound_greatclub", "Rootbound Greatclub", "Greatsword", 9, "Rare", C(90, 140, 60), { MaxHP = 40 },
	"Torn from Gravemaw's living bark. It still hums with old growth.")
weapon("corsair_cutlass", "Corsair Cutlass", "Sword", 11, "Uncommon", C(200, 190, 150), nil,
	"Standard issue of the Free Corsairs of Solenne.")
weapon("harbor_pike", "Harbor Watch Pike", "Spear", 12, "Uncommon", C(170, 170, 190), nil,
	"Long reach for keeping smugglers at bay.")
weapon("acolyte_staff", "Umbral Acolyte Staff", "Staff", 13, "Rare", C(110, 60, 160), { MaxEnergy = 15 },
	"Pulsing with stolen eclipse-light.")
weapon("thornhull_saber", "Thornhull's Saber", "Katana", 18, "Epic", C(220, 60, 60), { CritChance = 0.04 },
	"The Admiral's prized blade. Its edge never dulls on salt.")
weapon("thornfang_spear", "Thornfang Spear", "Spear", 19, "Rare", C(70, 150, 70), nil,
	"Tipped with a thornwolf fang.")
weapon("wildheart_gauntlets", "Wildheart Gauntlets", "Gauntlet", 23, "Epic", C(120, 200, 90), { CritChance = 0.05 },
	"Wildkin battle-fists bound with living vine.")
weapon("sylthra_bough", "Bough of the Thornqueen", "Staff", 28, "Legendary", C(170, 255, 140), { Lifesteal = 0.03 },
	"Mother Sylthra's sceptre. Blossoms where it strikes.")
weapon("aurelian_longsword", "Aurelian Longsword", "Sword", 29, "Rare", C(230, 210, 130), nil,
	"Standard of the fallen kingdom's royal guard.")
weapon("gravewarden_halberd", "Gravewarden Halberd", "Spear", 34, "Epic", C(160, 160, 120), { Defense = 20 },
	"Carried by the dead who still guard Aurelith.")
weapon("hollow_crown_blade", "Blade of the Hollow Crown", "Greatsword", 39, "Legendary", C(255, 215, 90),
	{ CritDamage = 0.25, MaxHP = 120 }, "King Caedric's oathblade, cracked when he broke the sun.")
weapon("emberbrand", "Emberbrand", "Sword", 43, "Epic", C(255, 110, 40), { AbilityPower = 40 },
	"Its blade never cools.")
weapon("magma_knuckles", "Magma Knuckles", "Gauntlet", 46, "Epic", C(255, 80, 30), { CritChance = 0.04 },
	"Molten rock cooled around a fighter's fists.")
weapon("pyrrhax_fang", "Fang of Pyrrhax", "Katana", 52, "Legendary", C(255, 140, 0),
	{ CritChance = 0.08, Attack = 25 }, "A tooth of the Molten Tyrant, honed into a blade.")
weapon("frostbite_katana", "Frostbite Katana", "Katana", 56, "Epic", C(150, 220, 255), nil,
	"Cold enough to burn.")
weapon("oracle_staff", "Staff of the Glacial Oracle", "Staff", 65, "Legendary", C(180, 240, 255),
	{ AbilityPower = 120, CooldownReduction = 0.08 }, "Ysolde saw the Eclipse coming. She saw everything.")
weapon("deepstone_maul", "Deepstone Maul", "Greatsword", 68, "Epic", C(80, 80, 110), nil,
	"Hewn from Underdeep bedrock.")
weapon("lightless_edge", "The Lightless Edge", "Katana", 75, "Legendary", C(60, 20, 90),
	{ CritChance = 0.1, CritDamage = 0.3 }, "Drawn from Nyxmaw's heart. It drinks the light around it.")
weapon("rift_glaive", "Rift Glaive", "Spear", 82, "Epic", C(200, 90, 255), nil,
	"Forged in a place where the sky has teeth.")
weapon("eclipse_requiem", "Eclipse Requiem", "Greatsword", 90, "Mythic", C(255, 40, 120),
	{ CritChance = 0.1, CritDamage = 0.5, AbilityPower = 150 }, "The Herald's own blade. It sings of the end of days.")
weapon("dawnblade", "Dawnblade of Aurelith", "Sword", 96, "Mythic", C(255, 240, 160),
	{ AbilityPower = 250, Lifesteal = 0.05, MaxHP = 400 }, "The reforged sunblade. Light answers its call.")

---------------------------------------------------------------------------
-- ARMOR SETS (Helm, Chest, Boots)
---------------------------------------------------------------------------
armorSet("novice", "Novice", 1, "Common", C(150, 130, 110), "Simple leathers for a new Dawnborn.")
armorSet("mariner", "Mariner", 8, "Uncommon", C(70, 120, 170), "Sea-blue leathers favored by Solenne sailors.")
armorSet("warden", "Thornwarden", 17, "Rare", C(70, 120, 60), "Bark-plated armor of the Whisperwood wardens.")
armorSet("aurelian", "Aurelian Royal", 28, "Rare", C(220, 190, 110), "Gilded plate of a kingdom that no longer exists.")
armorSet("emberforged", "Emberforged", 40, "Epic", C(170, 60, 30), "Plate tempered in the Caldera's heart.")
armorSet("frostward", "Frostward", 52, "Epic", C(160, 210, 240), "Layered furs and rimesteel.")
armorSet("abyssal", "Abyssal", 65, "Legendary", C(60, 40, 90), "Woven from void silk in the lightless deep.")
armorSet("eclipse", "Eclipse-Touched", 80, "Legendary", C(120, 30, 70), "Armor that drinks starlight.")

---------------------------------------------------------------------------
-- ACCESSORIES
---------------------------------------------------------------------------
accessory("shell_ring", "Shell Ring", "Ring", 2, "Common", C(240, 220, 200), { MaxHP = 25 },
	"A ring of polished seashell.")
accessory("tide_pendant", "Tide Pendant", "Amulet", 4, "Uncommon", C(80, 170, 230), { MaxEnergy = 15, EnergyRegen = 0.5 },
	"Moves with the tide, even out of water.")
accessory("corsair_signet", "Corsair Signet", "Ring", 12, "Rare", C(220, 180, 60), { Attack = 12, CritChance = 0.02 },
	"Proof of rank among the Free Corsairs.")
accessory("umbral_charm", "Umbral Charm", "Amulet", 15, "Rare", C(110, 50, 160), { AbilityPower = 22, MaxEnergy = 20 },
	"Cultist trinket. Whispers when no one is listening.")
accessory("spiritmoss_band", "Spiritmoss Band", "Ring", 22, "Rare", C(120, 220, 140), { MaxHP = 120, Lifesteal = 0.015 },
	"Living moss coiled into a ring.")
accessory("thornqueen_heart", "Heart of the Thornqueen", "Amulet", 28, "Legendary", C(200, 255, 160),
	{ MaxHP = 300, AbilityPower = 50, Lifesteal = 0.03 }, "Still beating.")
accessory("royal_seal", "Aurelian Royal Seal", "Ring", 33, "Epic", C(255, 220, 120), { Attack = 40, Defense = 20 },
	"Grants authority over the dead—or so they say.")
accessory("hollow_kings_circlet", "Circlet of the Hollow King", "Amulet", 39, "Legendary", C(255, 230, 140),
	{ Attack = 60, CritDamage = 0.2, MaxHP = 200 }, "The crown Caedric wore when he shattered the sun.")
accessory("ember_core_ring", "Ember Core Ring", "Ring", 45, "Epic", C(255, 120, 40), { AbilityPower = 70, CritChance = 0.03 },
	"A ring with a still-burning heart.")
accessory("tyrant_scale", "Tyrant's Scale", "Amulet", 52, "Legendary", C(255, 90, 20),
	{ Defense = 80, MaxHP = 450, DamageReduction = 0.04 }, "Shed by Pyrrhax. Nothing burns through it.")
accessory("rime_loop", "Rime Loop", "Ring", 57, "Epic", C(170, 230, 255), { CooldownReduction = 0.06, MaxEnergy = 40 },
	"Frozen time, worn on a finger.")
accessory("oracle_eye", "Eye of the Oracle", "Amulet", 65, "Legendary", C(200, 250, 255),
	{ AbilityPower = 160, CooldownReduction = 0.1 }, "Ysolde's last vision is trapped inside.")
accessory("void_band", "Void Band", "Ring", 70, "Epic", C(70, 30, 110), { Attack = 90, Lifesteal = 0.02 },
	"Lighter than nothing.")
accessory("nyx_fang_amulet", "Nyxmaw Fang", "Amulet", 75, "Legendary", C(90, 40, 140),
	{ Attack = 120, CritChance = 0.06, CritDamage = 0.25 }, "Torn from the Lightless one.")
accessory("eclipse_sigil", "Sigil of the Eclipse", "Ring", 90, "Mythic", C(255, 50, 130),
	{ Attack = 160, AbilityPower = 160, CritChance = 0.06, CooldownReduction = 0.1 }, "The mark of the Herald.")
accessory("sunheart_locket", "Sunheart Locket", "Amulet", 95, "Mythic", C(255, 245, 170),
	{ MaxHP = 1200, DamageReduction = 0.08, Lifesteal = 0.03, EnergyRegen = 3 }, "A fragment of the old sun, kept warm.")

---------------------------------------------------------------------------
-- CONSUMABLES
---------------------------------------------------------------------------
consumable("minor_potion", "Minor Healing Potion", "Common", 1, 15, { Heal = 0.3, Cooldown = 6 },
	"Restores 30% of your maximum HP.")
consumable("greater_potion", "Greater Healing Potion", "Uncommon", 20, 60, { Heal = 0.5, Cooldown = 6 },
	"Restores 50% of your maximum HP.")
consumable("supreme_potion", "Supreme Healing Potion", "Rare", 45, 180, { Heal = 0.75, Cooldown = 6 },
	"Restores 75% of your maximum HP.")
consumable("energy_tonic", "Aether Tonic", "Uncommon", 1, 30, { Energy = 0.6, Cooldown = 6 },
	"Restores 60% of your maximum Energy.")
consumable("stamina_draught", "Windrunner Draught", "Uncommon", 1, 25, { Stamina = 1.0, Cooldown = 4 },
	"Fully restores Stamina.")
consumable("fury_elixir", "Elixir of Fury", "Rare", 10, 140,
	{ Buff = { Id = "fury", Duration = 90, Stats = { AttackMult = 0.15, AbilityMult = 0.15 } }, Cooldown = 2 },
	"+15% damage for 90 seconds.")
consumable("iron_elixir", "Elixir of Iron", "Rare", 10, 140,
	{ Buff = { Id = "iron", Duration = 90, Stats = { DamageReduction = 0.15 } }, Cooldown = 2 },
	"+15% damage reduction for 90 seconds.")

---------------------------------------------------------------------------
-- MATERIALS (used for quests and enhancement)
---------------------------------------------------------------------------
material("brine_scale", "Brine Scale", "Common", 4, "Shimmering scale from coastal creatures.")
material("bandit_insignia", "Bandit Insignia", "Common", 6, "Torn from the coats of Bluff bandits.")
material("corsair_coin", "Corsair Doubloon", "Uncommon", 12, "Old coin minted by the Free Corsairs.")
material("umbral_cloth", "Umbral Cloth", "Uncommon", 14, "Cloth dyed with something darker than ink.")
material("spirit_moss", "Spirit Moss", "Uncommon", 18, "Glowing moss that grows only in Whisperwood.")
material("thornwood_bark", "Thornwood Bark", "Common", 15, "Bark that bites back.")
material("royal_sigil", "Royal Sigil", "Rare", 30, "Emblem of the fallen kingdom of Aurelith.")
material("hollow_essence", "Hollow Essence", "Rare", 34, "The leftover will of the restless dead.")
material("ember_core", "Ember Core", "Rare", 45, "A stone that refuses to stop burning.")
material("obsidian_shard", "Obsidian Shard", "Uncommon", 38, "Volcanic glass, razor sharp.")
material("frost_crystal", "Frost Crystal", "Rare", 55, "Never melts.")
material("rime_fang", "Rime Fang", "Uncommon", 48, "Fang of a Frostspire predator.")
material("void_silk", "Void Silk", "Epic", 80, "Thread spun in absolute darkness.")
material("abyss_pearl", "Abyss Pearl", "Rare", 70, "Formed under unimaginable pressure.")
material("eclipse_fragment", "Eclipse Fragment", "Epic", 120, "A shard of the black sun itself.")
material("sunstone_shard", "Sunstone Shard", "Legendary", 400, "A piece of the shattered sun of Aurelith.")

Items.List = list

function Items.Get(id)
	return list[id]
end

function Items.IsEquipment(id)
	local def = list[id]
	return def ~= nil and def.Type == "Equipment"
end

-- Material required for enhancing gear of a given level
function Items.EnhanceMaterial(level)
	if level < 8 then
		return "brine_scale"
	elseif level < 17 then
		return "corsair_coin"
	elseif level < 28 then
		return "spirit_moss"
	elseif level < 40 then
		return "hollow_essence"
	elseif level < 52 then
		return "ember_core"
	elseif level < 65 then
		return "frost_crystal"
	elseif level < 80 then
		return "abyss_pearl"
	end
	return "eclipse_fragment"
end

-- Sort comparison used by inventory sorting (server and client agree on this)
function Items.SortKey(mode, id)
	local def = list[id]
	if not def then
		return 0
	end
	if mode == "Rarity" then
		return -Rarity.Rank(def.Rarity) * 1000 - def.Level
	elseif mode == "Level" then
		return -def.Level * 10 - Rarity.Rank(def.Rarity)
	elseif mode == "Type" then
		local typeRank = { Equipment = 0, Consumable = 1, Material = 2 }
		return (typeRank[def.Type] or 3) * 10000 - Rarity.Rank(def.Rarity) * 100 - def.Level / 10
	end
	return 0
end

return Items

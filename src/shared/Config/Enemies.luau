--[[
	Enemies
	Regular world enemies in four tiers (Normal, Veteran, Elite; Bosses are in
	Bosses.luau). Stats are generated from Level + Tier via Formulas.EnemyStats.

	Body = "Humanoid" -> R15 rig built from a HumanoidDescription + part gear
	Body = "Beast"    -> custom rig built from parts (see server/Enemies/ModelFactory)

	Attack entries are executed by server/Enemies/AttackLibrary. Damage values
	are multipliers of the enemy's base damage. Windup is the telegraph time the
	player gets to react (dodge / block / step out).
]]

local Enemies = {}

local C = Color3.fromRGB

local function melee(range, windup, damage, cooldown, extra)
	local a = { Type = "Melee", Range = range, Windup = windup, Damage = damage, Cooldown = cooldown }
	if extra then
		for k, v in pairs(extra) do
			a[k] = v
		end
	end
	return a
end

Enemies.List = {
	------------------------------------------------------------ DAWNREACH
	tidecrab = {
		Name = "Tidecrab", Tier = "Normal", Level = 2, Region = "dawnreach", Body = "Beast",
		Look = { Shape = "Crab", Size = 1.0, Primary = C(220, 90, 60), Secondary = C(250, 200, 170) },
		Speed = 12, DetectRange = 38,
		Attacks = { melee(5.5, 0.55, 1.0, 1.8) },
		Drops = { { Item = "brine_scale", Chance = 0.55, Min = 1, Max = 2 }, { Item = "minor_potion", Chance = 0.08 } },
	},
	driftwood_bandit = {
		Name = "Driftwood Bandit", Tier = "Normal", Level = 4, Region = "dawnreach", Body = "Humanoid",
		Look = { Skin = C(204, 160, 120), Shirt = C(130, 80, 50), Pants = C(70, 60, 50), Weapon = "Sword", WeaponColor = C(150, 140, 130), Helmet = "Bandana", HelmetColor = C(170, 40, 40) },
		Speed = 15, DetectRange = 45,
		Attacks = { melee(6, 0.5, 1.0, 1.6), { Type = "Lunge", Distance = 14, Width = 5, Windup = 0.6, Damage = 1.3, Cooldown = 6 } },
		Drops = { { Item = "bandit_insignia", Chance = 0.5 }, { Item = "minor_potion", Chance = 0.1 }, { Item = "novice_helm", Chance = 0.03 } },
	},
	bristleback_boar = {
		Name = "Bristleback Boar", Tier = "Normal", Level = 5, Region = "dawnreach", Body = "Beast",
		Look = { Shape = "Quad", Size = 1.2, Primary = C(110, 75, 50), Secondary = C(230, 220, 200), Tusks = true },
		Speed = 17, DetectRange = 40,
		Attacks = { melee(6, 0.5, 1.0, 1.6), { Type = "Lunge", Distance = 22, Width = 6, Windup = 0.75, Damage = 1.5, Cooldown = 5 } },
		Drops = { { Item = "brine_scale", Chance = 0.3 }, { Item = "minor_potion", Chance = 0.1 }, { Item = "novice_boots", Chance = 0.04 } },
	},
	bandit_brute = {
		Name = "Bandit Brute", Tier = "Veteran", Level = 7, Region = "dawnreach", Body = "Humanoid",
		Look = { Skin = C(190, 140, 100), Shirt = C(90, 60, 40), Pants = C(50, 45, 40), Weapon = "Greatsword", WeaponColor = C(120, 110, 100), Helmet = "Helm", HelmetColor = C(90, 90, 95), Scale = 1.25 },
		Speed = 14, DetectRange = 50,
		Attacks = {
			{ Type = "Combo", Hits = 2, Interval = 0.45, Range = 7.5, Windup = 0.55, Damage = 0.9, Cooldown = 3.5 },
			{ Type = "Slam", Radius = 11, Windup = 0.9, Damage = 1.6, Cooldown = 7 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "bandit_insignia", Chance = 1, Min = 2, Max = 3 }, { Item = "bandit_cleaver", Chance = 0.15 }, { Item = "shell_ring", Chance = 0.12 } },
	},
	saltreaver_captain = {
		Name = "Saltreaver Captain", Tier = "Elite", Level = 9, Region = "dawnreach", Body = "Humanoid",
		Look = { Skin = C(170, 200, 190), Shirt = C(40, 70, 90), Pants = C(30, 40, 50), Weapon = "Sword", WeaponColor = C(80, 200, 220), Helmet = "Tricorn", HelmetColor = C(30, 30, 40), Cape = C(20, 60, 80), Eyes = C(90, 255, 230), Scale = 1.2 },
		Speed = 16, DetectRange = 55,
		Attacks = {
			{ Type = "Combo", Hits = 3, Interval = 0.35, Range = 7, Windup = 0.45, Damage = 0.8, Cooldown = 3 },
			{ Type = "Projectile", Speed = 60, Range = 70, Radius = 2.5, Count = 3, Spread = 18, Windup = 0.7, Damage = 1.0, Cooldown = 6, Color = C(80, 220, 255) },
			{ Type = "Guard", Duration = 2.5, Reduction = 0.8, Cooldown = 10 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "tidecutter", Chance = 0.35 }, { Item = "tide_pendant", Chance = 0.25 }, { Item = "brine_scale", Chance = 1, Min = 3, Max = 5 }, { Item = "mariner_chest", Chance = 0.1 } },
	},

	------------------------------------------------------------ SOLENNE
	corsair_cutthroat = {
		Name = "Corsair Cutthroat", Tier = "Normal", Level = 10, Region = "solenne", Body = "Humanoid",
		Look = { Skin = C(200, 150, 110), Shirt = C(200, 200, 190), Pants = C(60, 50, 90), Weapon = "Sword", WeaponColor = C(200, 190, 150), Helmet = "Bandana", HelmetColor = C(40, 60, 140) },
		Speed = 16, DetectRange = 45,
		Attacks = { melee(6, 0.45, 1.0, 1.4), { Type = "Combo", Hits = 2, Interval = 0.3, Range = 6, Windup = 0.45, Damage = 0.7, Cooldown = 5 } },
		Drops = { { Item = "corsair_coin", Chance = 0.5 }, { Item = "minor_potion", Chance = 0.1 }, { Item = "corsair_cutlass", Chance = 0.03 } },
	},
	dockhound = {
		Name = "Dockhound", Tier = "Normal", Level = 11, Region = "solenne", Body = "Beast",
		Look = { Shape = "Quad", Size = 0.9, Primary = C(90, 80, 70), Secondary = C(160, 140, 120) },
		Speed = 20, DetectRange = 45,
		Attacks = { melee(5.5, 0.4, 0.9, 1.2), { Type = "Lunge", Distance = 18, Width = 5, Windup = 0.6, Damage = 1.2, Cooldown = 5 } },
		Drops = { { Item = "brine_scale", Chance = 0.4 }, { Item = "minor_potion", Chance = 0.1 } },
	},
	umbral_acolyte = {
		Name = "Umbral Acolyte", Tier = "Normal", Level = 13, Region = "solenne", Body = "Humanoid",
		Look = { Skin = C(180, 170, 190), Shirt = C(40, 20, 60), Pants = C(30, 15, 45), Weapon = "Staff", WeaponColor = C(120, 50, 200), Helmet = "Hood", HelmetColor = C(35, 15, 55), Eyes = C(190, 90, 255) },
		Speed = 14, DetectRange = 55, PreferredRange = 24,
		Attacks = {
			{ Type = "Projectile", Speed = 55, Range = 60, Radius = 2, Count = 1, Spread = 0, Windup = 0.6, Damage = 1.1, Cooldown = 2.2, Color = C(170, 80, 255) },
			melee(5, 0.5, 0.8, 2),
		},
		Drops = { { Item = "umbral_cloth", Chance = 0.5 }, { Item = "energy_tonic", Chance = 0.1 }, { Item = "acolyte_staff", Chance = 0.03 } },
	},
	corsair_bruiser = {
		Name = "Corsair Bruiser", Tier = "Veteran", Level = 14, Region = "solenne", Body = "Humanoid",
		Look = { Skin = C(150, 100, 70), Shirt = C(120, 30, 30), Pants = C(40, 40, 40), Weapon = "Axe", WeaponColor = C(140, 140, 150), Helmet = "Bandana", HelmetColor = C(20, 20, 20), Scale = 1.3 },
		Speed = 15, DetectRange = 50,
		Attacks = {
			{ Type = "Combo", Hits = 3, Interval = 0.4, Range = 7.5, Windup = 0.55, Damage = 0.8, Cooldown = 3.5 },
			{ Type = "Lunge", Distance = 20, Width = 7, Windup = 0.8, Damage = 1.5, Cooldown = 6 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "corsair_coin", Chance = 1, Min = 2, Max = 4 }, { Item = "corsair_signet", Chance = 0.12 }, { Item = "harbor_pike", Chance = 0.1 } },
	},
	umbral_inquisitor = {
		Name = "Umbral Inquisitor", Tier = "Elite", Level = 17, Region = "solenne", Body = "Humanoid",
		Look = { Skin = C(170, 160, 180), Shirt = C(25, 10, 40), Pants = C(20, 10, 30), Weapon = "Staff", WeaponColor = C(200, 60, 255), Helmet = "Horns", HelmetColor = C(60, 20, 90), Cape = C(60, 10, 80), Eyes = C(220, 120, 255), Scale = 1.2 },
		Speed = 15, DetectRange = 60, PreferredRange = 20,
		Attacks = {
			{ Type = "Projectile", Speed = 60, Range = 70, Radius = 2.5, Count = 5, Spread = 30, Windup = 0.8, Damage = 0.9, Cooldown = 5, Color = C(180, 60, 255) },
			{ Type = "Slam", Radius = 10, Windup = 1.0, Damage = 1.6, Cooldown = 7, AtTarget = true },
			{ Type = "Heal", Amount = 0.12, Radius = 30, Cooldown = 14 },
			melee(6, 0.5, 1.0, 2),
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "umbral_charm", Chance = 0.3 }, { Item = "umbral_cloth", Chance = 1, Min = 3, Max = 5 }, { Item = "fury_elixir", Chance = 0.25 } },
	},

	------------------------------------------------------------ WHISPERWOOD
	thornwolf = {
		Name = "Thornwolf", Tier = "Normal", Level = 17, Region = "whisperwood", Body = "Beast",
		Look = { Shape = "Quad", Size = 1.0, Primary = C(70, 90, 60), Secondary = C(150, 200, 100), Spikes = true },
		Speed = 21, DetectRange = 48,
		Attacks = { melee(5.5, 0.4, 1.0, 1.2), { Type = "Lunge", Distance = 20, Width = 5, Windup = 0.6, Damage = 1.3, Cooldown = 5 } },
		Drops = { { Item = "thornwood_bark", Chance = 0.4 }, { Item = "spirit_moss", Chance = 0.25 } },
	},
	bramble_stalker = {
		Name = "Bramble Stalker", Tier = "Normal", Level = 19, Region = "whisperwood", Body = "Humanoid",
		Look = { Skin = C(90, 120, 70), Shirt = C(60, 80, 40), Pants = C(50, 60, 30), Weapon = "Spear", WeaponColor = C(110, 90, 60), Helmet = "Horns", HelmetColor = C(80, 60, 40), Eyes = C(170, 255, 110) },
		Speed = 17, DetectRange = 50,
		Attacks = { melee(8, 0.5, 1.0, 1.5), { Type = "Lunge", Distance = 18, Width = 5, Windup = 0.55, Damage = 1.2, Cooldown = 6 } },
		Drops = { { Item = "thornwood_bark", Chance = 0.4 }, { Item = "spirit_moss", Chance = 0.3 }, { Item = "warden_helm", Chance = 0.03 } },
	},
	sporeling = {
		Name = "Sporeling", Tier = "Normal", Level = 21, Region = "whisperwood", Body = "Beast",
		Look = { Shape = "Blob", Size = 1.1, Primary = C(200, 80, 160), Secondary = C(250, 230, 200), Glow = C(255, 120, 220) },
		Speed = 13, DetectRange = 40,
		Attacks = { melee(5, 0.5, 0.9, 1.6), { Type = "Slam", Radius = 9, Windup = 0.9, Damage = 1.2, Cooldown = 6 } },
		Drops = { { Item = "spirit_moss", Chance = 0.5 }, { Item = "energy_tonic", Chance = 0.08 } },
	},
	elder_thornwolf = {
		Name = "Elder Thornwolf", Tier = "Veteran", Level = 23, Region = "whisperwood", Body = "Beast",
		Look = { Shape = "Quad", Size = 1.6, Primary = C(50, 70, 40), Secondary = C(190, 240, 120), Spikes = true, Glow = C(200, 255, 120) },
		Speed = 22, DetectRange = 55,
		Attacks = {
			{ Type = "Combo", Hits = 3, Interval = 0.3, Range = 7, Windup = 0.45, Damage = 0.75, Cooldown = 3 },
			{ Type = "Lunge", Distance = 26, Width = 7, Windup = 0.7, Damage = 1.5, Cooldown = 5 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "thornfang_spear", Chance = 0.2 }, { Item = "spirit_moss", Chance = 1, Min = 2, Max = 3 }, { Item = "spiritmoss_band", Chance = 0.1 } },
	},
	wildkin_shaman = {
		Name = "Wildkin Shaman", Tier = "Elite", Level = 26, Region = "whisperwood", Body = "Humanoid",
		Look = { Skin = C(110, 140, 90), Shirt = C(90, 60, 30), Pants = C(60, 40, 20), Weapon = "Staff", WeaponColor = C(140, 255, 120), Helmet = "Antlers", HelmetColor = C(200, 190, 160), Cape = C(60, 100, 40), Eyes = C(140, 255, 140), Scale = 1.25 },
		Speed = 15, DetectRange = 60, PreferredRange = 22,
		Attacks = {
			{ Type = "Slam", Radius = 12, Windup = 1.0, Damage = 1.5, Cooldown = 5, AtTarget = true },
			{ Type = "Projectile", Speed = 70, Range = 70, Radius = 2.5, Count = 3, Spread = 20, Windup = 0.7, Damage = 1.0, Cooldown = 4, Color = C(140, 255, 100) },
			{ Type = "Heal", Amount = 0.15, Radius = 35, Cooldown = 12 },
			{ Type = "Summon", Enemy = "sporeling", Count = 2, Cooldown = 20, Windup = 1.0 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "wildheart_gauntlets", Chance = 0.3 }, { Item = "warden_chest", Chance = 0.25 }, { Item = "spirit_moss", Chance = 1, Min = 4, Max = 6 } },
	},

	------------------------------------------------------------ AURELITH
	hollow_soldier = {
		Name = "Hollow Soldier", Tier = "Normal", Level = 28, Region = "aurelith", Body = "Humanoid",
		Look = { Skin = C(140, 140, 130), Shirt = C(150, 130, 90), Pants = C(90, 80, 60), Weapon = "Sword", WeaponColor = C(200, 180, 120), Helmet = "Helm", HelmetColor = C(170, 150, 100), Eyes = C(120, 220, 255) },
		Speed = 15, DetectRange = 48,
		Attacks = { melee(6.5, 0.5, 1.0, 1.5), { Type = "Combo", Hits = 2, Interval = 0.4, Range = 6.5, Windup = 0.5, Damage = 0.8, Cooldown = 5 } },
		Drops = { { Item = "royal_sigil", Chance = 0.35 }, { Item = "hollow_essence", Chance = 0.25 }, { Item = "aurelian_helm", Chance = 0.03 } },
	},
	hollow_archer = {
		Name = "Hollow Archer", Tier = "Normal", Level = 30, Region = "aurelith", Body = "Humanoid",
		Look = { Skin = C(140, 140, 130), Shirt = C(120, 110, 80), Pants = C(80, 70, 50), Weapon = "Bow", WeaponColor = C(150, 120, 80), Helmet = "Hood", HelmetColor = C(100, 90, 60), Eyes = C(120, 220, 255) },
		Speed = 14, DetectRange = 65, PreferredRange = 30,
		Attacks = {
			{ Type = "Projectile", Speed = 90, Range = 80, Radius = 1.5, Count = 1, Spread = 0, Windup = 0.75, Damage = 1.2, Cooldown = 2.4, Color = C(255, 230, 160) },
			melee(5, 0.5, 0.7, 2),
		},
		Drops = { { Item = "royal_sigil", Chance = 0.35 }, { Item = "hollow_essence", Chance = 0.25 } },
	},
	cursed_hound = {
		Name = "Cursed Hound", Tier = "Normal", Level = 32, Region = "aurelith", Body = "Beast",
		Look = { Shape = "Quad", Size = 1.1, Primary = C(60, 60, 70), Secondary = C(130, 200, 255), Glow = C(120, 220, 255) },
		Speed = 22, DetectRange = 50,
		Attacks = { melee(5.5, 0.4, 1.0, 1.2), { Type = "Lunge", Distance = 22, Width = 6, Windup = 0.6, Damage = 1.3, Cooldown = 5 } },
		Drops = { { Item = "hollow_essence", Chance = 0.4 } },
	},
	hollow_knight = {
		Name = "Hollow Knight", Tier = "Veteran", Level = 34, Region = "aurelith", Body = "Humanoid",
		Look = { Skin = C(120, 120, 110), Shirt = C(190, 170, 110), Pants = C(140, 120, 80), Weapon = "Greatsword", WeaponColor = C(220, 200, 140), Helmet = "Helm", HelmetColor = C(200, 180, 120), Cape = C(120, 30, 30), Eyes = C(120, 220, 255), Scale = 1.3 },
		Speed = 15, DetectRange = 55,
		Attacks = {
			{ Type = "Combo", Hits = 3, Interval = 0.45, Range = 8, Windup = 0.6, Damage = 0.85, Cooldown = 3.5 },
			{ Type = "Slam", Radius = 12, Windup = 0.95, Damage = 1.7, Cooldown = 7 },
			{ Type = "Guard", Duration = 2.2, Reduction = 0.75, Cooldown = 9 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "aurelian_longsword", Chance = 0.15 }, { Item = "royal_seal", Chance = 0.08 }, { Item = "royal_sigil", Chance = 1, Min = 2, Max = 3 } },
	},
	gravewarden_paladin = {
		Name = "Gravewarden Paladin", Tier = "Elite", Level = 38, Region = "aurelith", Body = "Humanoid",
		Look = { Skin = C(110, 110, 100), Shirt = C(230, 210, 140), Pants = C(170, 150, 100), Weapon = "Spear", WeaponColor = C(255, 230, 150), Helmet = "Crown", HelmetColor = C(255, 210, 90), Cape = C(220, 200, 150), Eyes = C(150, 240, 255), Scale = 1.35 },
		Speed = 16, DetectRange = 60,
		Attacks = {
			{ Type = "Combo", Hits = 3, Interval = 0.4, Range = 9, Windup = 0.55, Damage = 0.9, Cooldown = 3 },
			{ Type = "Lunge", Distance = 28, Width = 7, Windup = 0.75, Damage = 1.6, Cooldown = 6 },
			{ Type = "Slam", Radius = 14, Windup = 1.1, Damage = 1.9, Cooldown = 9 },
			{ Type = "Guard", Duration = 2.5, Reduction = 0.85, Cooldown = 10 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "gravewarden_halberd", Chance = 0.3 }, { Item = "aurelian_chest", Chance = 0.25 }, { Item = "hollow_essence", Chance = 1, Min = 4, Max = 6 } },
	},

	------------------------------------------------------------ EMBERFALL
	magma_imp = {
		Name = "Magma Imp", Tier = "Normal", Level = 40, Region = "emberfall", Body = "Beast",
		Look = { Shape = "Imp", Size = 1.0, Primary = C(60, 30, 25), Secondary = C(255, 110, 30), Glow = C(255, 140, 40) },
		Speed = 19, DetectRange = 48,
		Attacks = { melee(5, 0.4, 1.0, 1.3), { Type = "Projectile", Speed = 60, Range = 50, Radius = 2, Count = 1, Spread = 0, Windup = 0.6, Damage = 1.0, Cooldown = 4, Color = C(255, 120, 30) } },
		Drops = { { Item = "ember_core", Chance = 0.3 }, { Item = "obsidian_shard", Chance = 0.35 } },
	},
	cinder_cultist = {
		Name = "Cinder Cultist", Tier = "Normal", Level = 43, Region = "emberfall", Body = "Humanoid",
		Look = { Skin = C(160, 110, 90), Shirt = C(120, 30, 20), Pants = C(50, 20, 15), Weapon = "Axe", WeaponColor = C(255, 120, 40), Helmet = "Hood", HelmetColor = C(90, 20, 10), Eyes = C(255, 150, 50) },
		Speed = 16, DetectRange = 50,
		Attacks = { melee(6.5, 0.5, 1.0, 1.4), { Type = "Slam", Radius = 9, Windup = 0.85, Damage = 1.3, Cooldown = 6 } },
		Drops = { { Item = "ember_core", Chance = 0.35 }, { Item = "greater_potion", Chance = 0.06 }, { Item = "emberforged_helm", Chance = 0.03 } },
	},
	obsidian_golem = {
		Name = "Obsidian Golem", Tier = "Veteran", Level = 46, Region = "emberfall", Body = "Beast",
		Look = { Shape = "Golem", Size = 1.6, Primary = C(30, 25, 30), Secondary = C(255, 90, 20), Glow = C(255, 110, 30) },
		Speed = 12, DetectRange = 50,
		Attacks = {
			{ Type = "Combo", Hits = 2, Interval = 0.6, Range = 9, Windup = 0.7, Damage = 1.0, Cooldown = 3.5 },
			{ Type = "Slam", Radius = 15, Windup = 1.1, Damage = 1.8, Cooldown = 7 },
			{ Type = "Guard", Duration = 3, Reduction = 0.7, Cooldown = 12 },
		},
		Drops = { { Item = "obsidian_shard", Chance = 1, Min = 2, Max = 4 }, { Item = "magma_knuckles", Chance = 0.12 }, { Item = "ember_core_ring", Chance = 0.08 } },
	},
	flamecaller_zealot = {
		Name = "Flamecaller Zealot", Tier = "Elite", Level = 50, Region = "emberfall", Body = "Humanoid",
		Look = { Skin = C(150, 100, 80), Shirt = C(170, 40, 20), Pants = C(70, 20, 10), Weapon = "Staff", WeaponColor = C(255, 160, 40), Helmet = "Horns", HelmetColor = C(40, 20, 20), Cape = C(200, 60, 20), Eyes = C(255, 200, 60), Scale = 1.3 },
		Speed = 16, DetectRange = 62, PreferredRange = 22,
		Attacks = {
			{ Type = "Meteor", Count = 4, Radius = 9, Spread = 22, Windup = 1.2, Damage = 1.5, Cooldown = 8 },
			{ Type = "Projectile", Speed = 70, Range = 70, Radius = 3, Count = 3, Spread = 24, Windup = 0.7, Damage = 1.0, Cooldown = 4, Color = C(255, 130, 30) },
			{ Type = "Nova", Inner = 0, Outer = 13, Windup = 0.9, Damage = 1.4, Cooldown = 9 },
			melee(6, 0.5, 1.0, 2),
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "emberbrand", Chance = 0.3 }, { Item = "emberforged_chest", Chance = 0.25 }, { Item = "ember_core", Chance = 1, Min = 3, Max = 5 } },
	},

	------------------------------------------------------------ FROSTSPIRE
	frost_wolf = {
		Name = "Frost Wolf", Tier = "Normal", Level = 52, Region = "frostspire", Body = "Beast",
		Look = { Shape = "Quad", Size = 1.1, Primary = C(220, 230, 240), Secondary = C(130, 190, 255), Glow = C(150, 220, 255) },
		Speed = 22, DetectRange = 50,
		Attacks = { melee(5.5, 0.4, 1.0, 1.2), { Type = "Lunge", Distance = 22, Width = 6, Windup = 0.6, Damage = 1.3, Cooldown = 5 } },
		Drops = { { Item = "rime_fang", Chance = 0.45 } },
	},
	rime_raider = {
		Name = "Rime Raider", Tier = "Normal", Level = 55, Region = "frostspire", Body = "Humanoid",
		Look = { Skin = C(190, 200, 210), Shirt = C(90, 110, 140), Pants = C(70, 80, 100), Weapon = "Axe", WeaponColor = C(170, 230, 255), Helmet = "Horns", HelmetColor = C(230, 230, 230) },
		Speed = 16, DetectRange = 50,
		Attacks = { melee(6.5, 0.5, 1.0, 1.4), { Type = "Combo", Hits = 2, Interval = 0.35, Range = 6.5, Windup = 0.5, Damage = 0.8, Cooldown = 5 } },
		Drops = { { Item = "rime_fang", Chance = 0.3 }, { Item = "frost_crystal", Chance = 0.2 }, { Item = "frostward_helm", Chance = 0.03 } },
	},
	ice_wraith = {
		Name = "Ice Wraith", Tier = "Normal", Level = 58, Region = "frostspire", Body = "Beast",
		Look = { Shape = "Wraith", Size = 1.2, Primary = C(180, 230, 255), Secondary = C(240, 250, 255), Glow = C(150, 230, 255) },
		Speed = 16, DetectRange = 60, PreferredRange = 24,
		Attacks = {
			{ Type = "Projectile", Speed = 70, Range = 65, Radius = 2.5, Count = 2, Spread = 12, Windup = 0.7, Damage = 1.0, Cooldown = 2.8, Color = C(160, 230, 255) },
			{ Type = "Nova", Inner = 0, Outer = 10, Windup = 0.9, Damage = 1.2, Cooldown = 7 },
		},
		Drops = { { Item = "frost_crystal", Chance = 0.4 }, { Item = "supreme_potion", Chance = 0.04 } },
	},
	glacier_troll = {
		Name = "Glacier Troll", Tier = "Veteran", Level = 60, Region = "frostspire", Body = "Beast",
		Look = { Shape = "Golem", Size = 1.8, Primary = C(150, 180, 200), Secondary = C(230, 245, 255), Glow = C(170, 230, 255) },
		Speed = 13, DetectRange = 55,
		Attacks = {
			{ Type = "Combo", Hits = 2, Interval = 0.6, Range = 10, Windup = 0.7, Damage = 1.0, Cooldown = 3.5 },
			{ Type = "Slam", Radius = 16, Windup = 1.1, Damage = 1.8, Cooldown = 7 },
			{ Type = "Projectile", Speed = 55, Range = 60, Radius = 4, Count = 1, Spread = 0, Windup = 1.0, Damage = 1.5, Cooldown = 8, Color = C(220, 240, 255) },
		},
		Drops = { { Item = "frost_crystal", Chance = 1, Min = 2, Max = 3 }, { Item = "frostbite_katana", Chance = 0.12 }, { Item = "rime_loop", Chance = 0.08 } },
	},
	frostbound_warlord = {
		Name = "Frostbound Warlord", Tier = "Elite", Level = 63, Region = "frostspire", Body = "Humanoid",
		Look = { Skin = C(170, 190, 210), Shirt = C(60, 90, 130), Pants = C(40, 60, 90), Weapon = "Greatsword", WeaponColor = C(180, 240, 255), Helmet = "Horns", HelmetColor = C(240, 240, 250), Cape = C(220, 230, 240), Eyes = C(130, 220, 255), Scale = 1.45 },
		Speed = 16, DetectRange = 60,
		Attacks = {
			{ Type = "Combo", Hits = 3, Interval = 0.45, Range = 9, Windup = 0.55, Damage = 0.95, Cooldown = 3 },
			{ Type = "Lunge", Distance = 28, Width = 8, Windup = 0.75, Damage = 1.6, Cooldown = 6 },
			{ Type = "Nova", Inner = 6, Outer = 22, Windup = 1.1, Damage = 1.8, Cooldown = 10 },
			{ Type = "Guard", Duration = 2.5, Reduction = 0.85, Cooldown = 10 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "frostward_chest", Chance = 0.3 }, { Item = "frostbite_katana", Chance = 0.25 }, { Item = "frost_crystal", Chance = 1, Min = 4, Max = 6 } },
	},

	------------------------------------------------------------ UNDERDEEP
	abyss_crawler = {
		Name = "Abyss Crawler", Tier = "Normal", Level = 64, Region = "underdeep", Body = "Beast",
		Look = { Shape = "Crawler", Size = 1.2, Primary = C(40, 30, 50), Secondary = C(160, 70, 255), Glow = C(180, 90, 255) },
		Speed = 20, DetectRange = 45,
		Attacks = { melee(5.5, 0.4, 1.0, 1.2), { Type = "Lunge", Distance = 20, Width = 6, Windup = 0.55, Damage = 1.3, Cooldown = 5 } },
		Drops = { { Item = "abyss_pearl", Chance = 0.3 }, { Item = "void_silk", Chance = 0.08 } },
	},
	lightless_thrall = {
		Name = "Lightless Thrall", Tier = "Normal", Level = 67, Region = "underdeep", Body = "Humanoid",
		Look = { Skin = C(60, 55, 70), Shirt = C(30, 25, 40), Pants = C(20, 15, 30), Weapon = "Sword", WeaponColor = C(110, 60, 180), Helmet = "Hood", HelmetColor = C(15, 10, 20), Eyes = C(200, 100, 255) },
		Speed = 17, DetectRange = 48,
		Attacks = { melee(6.5, 0.45, 1.0, 1.3), { Type = "Combo", Hits = 3, Interval = 0.3, Range = 6.5, Windup = 0.5, Damage = 0.7, Cooldown = 5 } },
		Drops = { { Item = "abyss_pearl", Chance = 0.3 }, { Item = "void_silk", Chance = 0.08 }, { Item = "abyssal_helm", Chance = 0.02 } },
	},
	void_weaver = {
		Name = "Void Weaver", Tier = "Normal", Level = 69, Region = "underdeep", Body = "Beast",
		Look = { Shape = "Wraith", Size = 1.3, Primary = C(50, 20, 80), Secondary = C(140, 60, 220), Glow = C(200, 100, 255) },
		Speed = 15, DetectRange = 60, PreferredRange = 26,
		Attacks = {
			{ Type = "Projectile", Speed = 65, Range = 70, Radius = 2.5, Count = 3, Spread = 25, Windup = 0.7, Damage = 0.9, Cooldown = 3, Color = C(180, 80, 255) },
			{ Type = "Slam", Radius = 10, Windup = 1.0, Damage = 1.4, Cooldown = 7, AtTarget = true },
		},
		Drops = { { Item = "void_silk", Chance = 0.15 }, { Item = "abyss_pearl", Chance = 0.3 } },
	},
	deep_horror = {
		Name = "Deep Horror", Tier = "Veteran", Level = 71, Region = "underdeep", Body = "Beast",
		Look = { Shape = "Golem", Size = 1.8, Primary = C(30, 20, 40), Secondary = C(120, 40, 200), Glow = C(170, 60, 255) },
		Speed = 14, DetectRange = 55,
		Attacks = {
			{ Type = "Combo", Hits = 3, Interval = 0.5, Range = 10, Windup = 0.65, Damage = 0.9, Cooldown = 3.5 },
			{ Type = "Nova", Inner = 0, Outer = 16, Windup = 1.0, Damage = 1.7, Cooldown = 8 },
		},
		Drops = { { Item = "void_silk", Chance = 1, Min = 1, Max = 2 }, { Item = "deepstone_maul", Chance = 0.12 }, { Item = "void_band", Chance = 0.08 } },
	},
	nyx_herald = {
		Name = "Nyx Herald", Tier = "Elite", Level = 74, Region = "underdeep", Body = "Humanoid",
		Look = { Skin = C(50, 40, 60), Shirt = C(20, 10, 30), Pants = C(15, 5, 25), Weapon = "Greatsword", WeaponColor = C(140, 40, 255), Helmet = "Horns", HelmetColor = C(30, 10, 40), Cape = C(50, 10, 80), Eyes = C(220, 100, 255), Scale = 1.4 },
		Speed = 17, DetectRange = 60,
		Attacks = {
			{ Type = "Combo", Hits = 3, Interval = 0.4, Range = 9, Windup = 0.5, Damage = 0.95, Cooldown = 3 },
			{ Type = "Meteor", Count = 5, Radius = 9, Spread = 24, Windup = 1.2, Damage = 1.4, Cooldown = 9 },
			{ Type = "Lunge", Distance = 28, Width = 8, Windup = 0.7, Damage = 1.6, Cooldown = 6 },
			{ Type = "Guard", Duration = 2.5, Reduction = 0.85, Cooldown = 10 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "abyssal_chest", Chance = 0.3 }, { Item = "void_silk", Chance = 1, Min = 2, Max = 4 }, { Item = "abyssal_boots", Chance = 0.25 } },
	},

	------------------------------------------------------------ ECLIPSE RIFT
	eclipsed_sentinel = {
		Name = "Eclipsed Sentinel", Tier = "Normal", Level = 78, Region = "rift", Body = "Humanoid",
		Look = { Skin = C(40, 20, 40), Shirt = C(120, 20, 70), Pants = C(60, 10, 40), Weapon = "Spear", WeaponColor = C(255, 60, 140), Helmet = "Helm", HelmetColor = C(40, 10, 30), Eyes = C(255, 80, 160) },
		Speed = 17, DetectRange = 52,
		Attacks = { melee(8, 0.45, 1.0, 1.3), { Type = "Lunge", Distance = 22, Width = 6, Windup = 0.55, Damage = 1.3, Cooldown = 5 } },
		Drops = { { Item = "eclipse_fragment", Chance = 0.2 }, { Item = "eclipse_helm", Chance = 0.02 } },
	},
	starless_hound = {
		Name = "Starless Hound", Tier = "Normal", Level = 82, Region = "rift", Body = "Beast",
		Look = { Shape = "Quad", Size = 1.3, Primary = C(20, 10, 25), Secondary = C(255, 60, 150), Glow = C(255, 80, 170), Spikes = true },
		Speed = 24, DetectRange = 55,
		Attacks = { melee(6, 0.4, 1.0, 1.1), { Type = "Lunge", Distance = 26, Width = 6, Windup = 0.55, Damage = 1.4, Cooldown = 4.5 } },
		Drops = { { Item = "eclipse_fragment", Chance = 0.2 } },
	},
	rift_reaver = {
		Name = "Rift Reaver", Tier = "Veteran", Level = 86, Region = "rift", Body = "Humanoid",
		Look = { Skin = C(30, 15, 30), Shirt = C(160, 30, 90), Pants = C(60, 10, 40), Weapon = "Greatsword", WeaponColor = C(255, 80, 160), Helmet = "Horns", HelmetColor = C(20, 5, 15), Cape = C(120, 10, 60), Eyes = C(255, 100, 180), Scale = 1.35 },
		Speed = 17, DetectRange = 58,
		Attacks = {
			{ Type = "Combo", Hits = 3, Interval = 0.4, Range = 9, Windup = 0.55, Damage = 0.9, Cooldown = 3 },
			{ Type = "Nova", Inner = 0, Outer = 15, Windup = 0.95, Damage = 1.6, Cooldown = 7 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "eclipse_fragment", Chance = 1, Min = 1, Max = 2 }, { Item = "rift_glaive", Chance = 0.15 } },
	},
	eclipse_archon = {
		Name = "Eclipse Archon", Tier = "Elite", Level = 92, Region = "rift", Body = "Humanoid",
		Look = { Skin = C(255, 220, 240), Shirt = C(40, 10, 30), Pants = C(30, 5, 20), Weapon = "Staff", WeaponColor = C(255, 60, 150), Helmet = "Crown", HelmetColor = C(255, 70, 150), Cape = C(80, 10, 50), Eyes = C(255, 120, 200), Scale = 1.45 },
		Speed = 17, DetectRange = 65, PreferredRange = 22,
		Attacks = {
			{ Type = "Meteor", Count = 6, Radius = 10, Spread = 26, Windup = 1.2, Damage = 1.5, Cooldown = 8 },
			{ Type = "Projectile", Speed = 80, Range = 75, Radius = 3, Count = 5, Spread = 34, Windup = 0.7, Damage = 1.0, Cooldown = 4, Color = C(255, 60, 150) },
			{ Type = "Nova", Inner = 7, Outer = 24, Windup = 1.1, Damage = 1.8, Cooldown = 10 },
			{ Type = "Heal", Amount = 0.1, Radius = 30, Cooldown = 15 },
		},
		Tactics = { Strafe = true },
		Drops = { { Item = "eclipse_chest", Chance = 0.3 }, { Item = "eclipse_boots", Chance = 0.3 }, { Item = "eclipse_fragment", Chance = 1, Min = 3, Max = 5 } },
	},
}

for id, def in pairs(Enemies.List) do
	def.Id = id
end

function Enemies.Get(id)
	return Enemies.List[id]
end

return Enemies

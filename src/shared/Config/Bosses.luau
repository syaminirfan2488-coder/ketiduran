--[[
	World Bosses
	Each boss has phases (entered when HP fraction drops below Threshold), a
	list of attacks per phase, an enrage timer and a loot table. Attacks reuse
	the primitives in server/Enemies/AttackLibrary and always have a visible
	telegraph (Windup) so they can be learned and avoided.
]]

local Bosses = {}

local C = Color3.fromRGB

Bosses.List = {
	gravemaw = {
		Name = "Gravemaw", Title = "the Rootbound", Level = 10, Region = "dawnreach",
		Body = "Beast", Look = { Shape = "Treant", Size = 3.2, Primary = C(70, 55, 40), Secondary = C(110, 170, 70), Glow = C(180, 255, 100) },
		Speed = 13, EnrageTime = 240, HPMult = 1.0,
		Intro = "The rotting grove stirs. Something ancient pulls its roots from the earth.",
		Phases = {
			{ Threshold = 1.0, Attacks = {
				{ Type = "Melee", Range = 13, Windup = 0.8, Damage = 1.0, Cooldown = 2.2, Arc = 0.2 },
				{ Type = "Slam", Radius = 16, Windup = 1.4, Damage = 1.4, Cooldown = 7 },
				{ Type = "Meteor", Count = 3, Radius = 8, Spread = 20, Windup = 1.5, Damage = 1.1, Cooldown = 9, Style = "Roots" },
			} },
			{ Threshold = 0.5, Announce = "Gravemaw's roots burst from the ground!", Attacks = {
				{ Type = "Melee", Range = 13, Windup = 0.75, Damage = 1.0, Cooldown = 2.0, Arc = 0.2 },
				{ Type = "Slam", Radius = 18, Windup = 1.3, Damage = 1.5, Cooldown = 6 },
				{ Type = "Meteor", Count = 5, Radius = 8, Spread = 24, Windup = 1.4, Damage = 1.1, Cooldown = 8, Style = "Roots" },
				{ Type = "Summon", Enemy = "tidecrab", Count = 2, Cooldown = 25, Windup = 1.0 },
			} },
		},
		Drops = {
			{ Item = "rootbound_greatclub", Chance = 0.35 },
			{ Item = "mariner_helm", Chance = 0.3 },
			{ Item = "shell_ring", Chance = 0.3 },
			{ Item = "minor_potion", Chance = 1, Min = 2, Max = 3 },
		},
	},
	admiral_vexx = {
		Name = "Admiral Vexx Thornhull", Title = "Scourge of the Shattered Coast", Level = 18, Region = "solenne",
		Body = "Humanoid", Look = { Skin = C(190, 150, 120), Shirt = C(150, 20, 30), Pants = C(30, 30, 40), Weapon = "Sword", WeaponColor = C(230, 60, 60), Helmet = "Tricorn", HelmetColor = C(25, 20, 25), Cape = C(120, 10, 20), Eyes = C(255, 90, 90), Scale = 2.0 },
		Speed = 18, EnrageTime = 240, HPMult = 1.0,
		Intro = "\"You've sunk your last ship, Dawnborn. Now you sink with mine.\"",
		Phases = {
			{ Threshold = 1.0, Attacks = {
				{ Type = "Combo", Hits = 3, Interval = 0.38, Range = 10, Windup = 0.6, Damage = 0.8, Cooldown = 3 },
				{ Type = "Charge", Distance = 45, Width = 9, Windup = 1.1, Damage = 1.5, Cooldown = 7 },
				{ Type = "Projectile", Speed = 70, Range = 80, Radius = 3, Count = 5, Spread = 40, Windup = 0.9, Damage = 1.0, Cooldown = 6, Color = C(255, 200, 80) },
			} },
			{ Threshold = 0.6, Announce = "Vexx calls his crew: \"All hands, BOARD THEM!\"", Attacks = {
				{ Type = "Combo", Hits = 3, Interval = 0.35, Range = 10, Windup = 0.55, Damage = 0.85, Cooldown = 2.8 },
				{ Type = "Charge", Distance = 50, Width = 9, Windup = 1.0, Damage = 1.5, Cooldown = 6 },
				{ Type = "Summon", Enemy = "corsair_cutthroat", Count = 2, Cooldown = 22, Windup = 1.0 },
				{ Type = "Meteor", Count = 6, Radius = 8, Spread = 30, Windup = 1.4, Damage = 1.2, Cooldown = 9, Style = "Cannon" },
			} },
			{ Threshold = 0.25, Announce = "Vexx's blade burns crimson!", Attacks = {
				{ Type = "Combo", Hits = 4, Interval = 0.3, Range = 10, Windup = 0.5, Damage = 0.8, Cooldown = 2.5 },
				{ Type = "Charge", Distance = 50, Width = 10, Windup = 0.95, Damage = 1.6, Cooldown = 5 },
				{ Type = "Nova", Inner = 0, Outer = 20, Windup = 1.2, Damage = 1.6, Cooldown = 8 },
				{ Type = "Meteor", Count = 8, Radius = 8, Spread = 32, Windup = 1.3, Damage = 1.2, Cooldown = 8, Style = "Cannon" },
			} },
		},
		Drops = {
			{ Item = "thornhull_saber", Chance = 0.3 },
			{ Item = "corsair_signet", Chance = 0.35 },
			{ Item = "mariner_chest", Chance = 0.3 },
			{ Item = "fury_elixir", Chance = 0.5 },
		},
	},
	sylthra = {
		Name = "Mother Sylthra", Title = "the Thornqueen", Level = 28, Region = "whisperwood",
		Body = "Humanoid", Look = { Skin = C(120, 170, 100), Shirt = C(60, 110, 50), Pants = C(40, 80, 30), Weapon = "Staff", WeaponColor = C(200, 255, 150), Helmet = "Antlers", HelmetColor = C(230, 220, 180), Cape = C(80, 140, 60), Eyes = C(220, 255, 140), Scale = 2.3 },
		Speed = 15, EnrageTime = 260, HPMult = 1.0,
		Intro = "The forest holds its breath. The Thornqueen has awoken, and she is not alone.",
		Phases = {
			{ Threshold = 1.0, Attacks = {
				{ Type = "Projectile", Speed = 70, Range = 80, Radius = 3, Count = 3, Spread = 24, Windup = 0.8, Damage = 1.0, Cooldown = 3.5, Color = C(170, 255, 100) },
				{ Type = "Meteor", Count = 5, Radius = 9, Spread = 26, Windup = 1.4, Damage = 1.2, Cooldown = 7, Style = "Roots" },
				{ Type = "Melee", Range = 12, Windup = 0.7, Damage = 1.0, Cooldown = 2.5 },
			} },
			{ Threshold = 0.65, Announce = "\"Rise, my children!\"", Attacks = {
				{ Type = "Summon", Enemy = "sporeling", Count = 3, Cooldown = 24, Windup = 1.2 },
				{ Type = "Nova", Inner = 9, Outer = 28, Windup = 1.4, Damage = 1.6, Cooldown = 10 },
				{ Type = "Projectile", Speed = 75, Range = 80, Radius = 3, Count = 5, Spread = 34, Windup = 0.8, Damage = 1.0, Cooldown = 4, Color = C(170, 255, 100) },
				{ Type = "Melee", Range = 12, Windup = 0.7, Damage = 1.0, Cooldown = 2.5 },
			} },
			{ Threshold = 0.3, Announce = "The Thornqueen's heart blooms with poison!", Attacks = {
				{ Type = "Meteor", Count = 8, Radius = 9, Spread = 32, Windup = 1.3, Damage = 1.3, Cooldown = 7, Style = "Roots" },
				{ Type = "Nova", Inner = 8, Outer = 30, Windup = 1.3, Damage = 1.7, Cooldown = 9 },
				{ Type = "Heal", Amount = 0.05, Radius = 10, Cooldown = 20 },
				{ Type = "Projectile", Speed = 80, Range = 80, Radius = 3, Count = 7, Spread = 50, Windup = 0.8, Damage = 1.0, Cooldown = 4, Color = C(200, 255, 120) },
			} },
		},
		Drops = {
			{ Item = "sylthra_bough", Chance = 0.25 },
			{ Item = "thornqueen_heart", Chance = 0.2 },
			{ Item = "warden_boots", Chance = 0.35 },
			{ Item = "greater_potion", Chance = 1, Min = 2, Max = 3 },
		},
	},
	caedric = {
		Name = "King Caedric", Title = "the Hollow King", Level = 40, Region = "aurelith",
		Body = "Humanoid", Look = { Skin = C(130, 130, 120), Shirt = C(220, 190, 110), Pants = C(170, 140, 80), Weapon = "Greatsword", WeaponColor = C(255, 220, 120), Helmet = "Crown", HelmetColor = C(255, 210, 80), Cape = C(140, 20, 30), Eyes = C(140, 230, 255), Scale = 2.3 },
		Speed = 17, EnrageTime = 280, HPMult = 1.0,
		Intro = "\"I broke the sun to save my people. What will you break, little light?\"",
		Phases = {
			{ Threshold = 1.0, Attacks = {
				{ Type = "Combo", Hits = 3, Interval = 0.45, Range = 12, Windup = 0.65, Damage = 0.9, Cooldown = 3 },
				{ Type = "Slam", Radius = 18, Windup = 1.2, Damage = 1.5, Cooldown = 7 },
				{ Type = "Charge", Distance = 45, Width = 10, Windup = 1.0, Damage = 1.5, Cooldown = 8 },
			} },
			{ Threshold = 0.6, Announce = "The Hollow King calls his eternal guard!", Attacks = {
				{ Type = "Combo", Hits = 3, Interval = 0.42, Range = 12, Windup = 0.6, Damage = 0.9, Cooldown = 3 },
				{ Type = "Summon", Enemy = "hollow_soldier", Count = 3, Cooldown = 24, Windup = 1.2 },
				{ Type = "Nova", Inner = 10, Outer = 30, Windup = 1.3, Damage = 1.7, Cooldown = 10 },
				{ Type = "Charge", Distance = 50, Width = 10, Windup = 0.95, Damage = 1.6, Cooldown = 7 },
			} },
			{ Threshold = 0.25, Announce = "Shattered sunlight pours from the crown!", Attacks = {
				{ Type = "Meteor", Count = 9, Radius = 9, Spread = 34, Windup = 1.3, Damage = 1.4, Cooldown = 7, Style = "Sun" },
				{ Type = "Combo", Hits = 4, Interval = 0.35, Range = 12, Windup = 0.55, Damage = 0.85, Cooldown = 2.6 },
				{ Type = "Nova", Inner = 0, Outer = 22, Windup = 1.2, Damage = 1.8, Cooldown = 9 },
			} },
		},
		Drops = {
			{ Item = "hollow_crown_blade", Chance = 0.25 },
			{ Item = "hollow_kings_circlet", Chance = 0.2 },
			{ Item = "aurelian_boots", Chance = 0.35 },
			{ Item = "sunstone_shard", Chance = 0.5 },
		},
	},
	pyrrhax = {
		Name = "Pyrrhax", Title = "the Molten Tyrant", Level = 52, Region = "emberfall",
		Body = "Beast", Look = { Shape = "Drake", Size = 3.4, Primary = C(50, 25, 20), Secondary = C(255, 100, 20), Glow = C(255, 150, 40) },
		Speed = 16, EnrageTime = 280, HPMult = 1.0,
		Intro = "The caldera roars. Pyrrhax rises from the lava, older than the kingdom itself.",
		Phases = {
			{ Threshold = 1.0, Attacks = {
				{ Type = "Melee", Range = 15, Windup = 0.75, Damage = 1.1, Cooldown = 2.4, Arc = 0.2 },
				{ Type = "Projectile", Speed = 65, Range = 90, Radius = 4, Count = 3, Spread = 30, Windup = 0.9, Damage = 1.2, Cooldown = 5, Color = C(255, 120, 20) },
				{ Type = "Meteor", Count = 6, Radius = 10, Spread = 30, Windup = 1.5, Damage = 1.3, Cooldown = 8, Style = "Fire" },
			} },
			{ Threshold = 0.6, Announce = "Pyrrhax's scales crack, spilling magma!", Attacks = {
				{ Type = "Charge", Distance = 55, Width = 14, Windup = 1.1, Damage = 1.6, Cooldown = 7 },
				{ Type = "Nova", Inner = 12, Outer = 34, Windup = 1.4, Damage = 1.7, Cooldown = 9 },
				{ Type = "Meteor", Count = 8, Radius = 10, Spread = 34, Windup = 1.4, Damage = 1.3, Cooldown = 7, Style = "Fire" },
				{ Type = "Melee", Range = 15, Windup = 0.7, Damage = 1.1, Cooldown = 2.2, Arc = 0.2 },
			} },
			{ Threshold = 0.3, Announce = "THE TYRANT IS ENRAGED BY ITS WOUNDS!", Attacks = {
				{ Type = "Meteor", Count = 12, Radius = 10, Spread = 38, Windup = 1.3, Damage = 1.4, Cooldown = 7, Style = "Fire" },
				{ Type = "Nova", Inner = 0, Outer = 24, Windup = 1.2, Damage = 1.9, Cooldown = 8 },
				{ Type = "Charge", Distance = 60, Width = 14, Windup = 1.0, Damage = 1.6, Cooldown = 6 },
				{ Type = "Summon", Enemy = "magma_imp", Count = 3, Cooldown = 25, Windup = 1.0 },
			} },
		},
		Drops = {
			{ Item = "pyrrhax_fang", Chance = 0.25 },
			{ Item = "tyrant_scale", Chance = 0.2 },
			{ Item = "emberforged_boots", Chance = 0.35 },
			{ Item = "sunstone_shard", Chance = 0.6 },
		},
	},
	ysolde = {
		Name = "Ysolde", Title = "the Glacial Oracle", Level = 65, Region = "frostspire",
		Body = "Humanoid", Look = { Skin = C(210, 230, 245), Shirt = C(130, 190, 240), Pants = C(90, 140, 200), Weapon = "Staff", WeaponColor = C(200, 245, 255), Helmet = "Crown", HelmetColor = C(200, 240, 255), Cape = C(220, 240, 255), Eyes = C(160, 240, 255), Scale = 2.2 },
		Speed = 16, EnrageTime = 280, HPMult = 1.0,
		Intro = "\"I have seen this moment ten thousand times. In every vision, you fall.\"",
		Phases = {
			{ Threshold = 1.0, Attacks = {
				{ Type = "Projectile", Speed = 80, Range = 90, Radius = 3, Count = 5, Spread = 36, Windup = 0.8, Damage = 1.0, Cooldown = 3.5, Color = C(170, 235, 255) },
				{ Type = "Nova", Inner = 0, Outer = 18, Windup = 1.1, Damage = 1.5, Cooldown = 7 },
				{ Type = "Meteor", Count = 6, Radius = 9, Spread = 30, Windup = 1.4, Damage = 1.3, Cooldown = 8, Style = "Ice" },
			} },
			{ Threshold = 0.6, Announce = "The Oracle shatters time—her visions become real!", Attacks = {
				{ Type = "Nova", Inner = 10, Outer = 32, Windup = 1.3, Damage = 1.7, Cooldown = 8 },
				{ Type = "Summon", Enemy = "ice_wraith", Count = 2, Cooldown = 24, Windup = 1.2 },
				{ Type = "Meteor", Count = 8, Radius = 9, Spread = 34, Windup = 1.3, Damage = 1.3, Cooldown = 7, Style = "Ice" },
				{ Type = "Charge", Distance = 50, Width = 10, Windup = 1.0, Damage = 1.5, Cooldown = 8 },
			} },
			{ Threshold = 0.25, Announce = "\"Then let the prophecy END!\"", Attacks = {
				{ Type = "Meteor", Count = 12, Radius = 9, Spread = 38, Windup = 1.3, Damage = 1.4, Cooldown = 7, Style = "Ice" },
				{ Type = "Nova", Inner = 0, Outer = 24, Windup = 1.1, Damage = 1.9, Cooldown = 8 },
				{ Type = "Projectile", Speed = 90, Range = 90, Radius = 3, Count = 9, Spread = 70, Windup = 0.8, Damage = 1.0, Cooldown = 4, Color = C(200, 245, 255) },
			} },
		},
		Drops = {
			{ Item = "oracle_staff", Chance = 0.25 },
			{ Item = "oracle_eye", Chance = 0.2 },
			{ Item = "frostward_boots", Chance = 0.35 },
			{ Item = "sunstone_shard", Chance = 0.7 },
		},
	},
	nyxmaw = {
		Name = "Nyxmaw", Title = "the Lightless", Level = 76, Region = "underdeep",
		Body = "Beast", Look = { Shape = "Horror", Size = 3.4, Primary = C(20, 10, 30), Secondary = C(150, 50, 255), Glow = C(190, 90, 255) },
		Speed = 16, EnrageTime = 300, HPMult = 1.0,
		Intro = "The darkness has a mouth. And it is hungry.",
		Phases = {
			{ Threshold = 1.0, Attacks = {
				{ Type = "Melee", Range = 15, Windup = 0.7, Damage = 1.1, Cooldown = 2.2, Arc = 0.2 },
				{ Type = "Nova", Inner = 0, Outer = 20, Windup = 1.1, Damage = 1.6, Cooldown = 7 },
				{ Type = "Projectile", Speed = 70, Range = 80, Radius = 3.5, Count = 6, Spread = 50, Windup = 0.85, Damage = 1.0, Cooldown = 5, Color = C(170, 70, 255) },
			} },
			{ Threshold = 0.55, Announce = "Nyxmaw devours the light! Stay close to its glow!", Attacks = {
				{ Type = "Nova", Inner = 14, Outer = 40, Windup = 1.5, Damage = 1.9, Cooldown = 9 },
				{ Type = "Charge", Distance = 55, Width = 14, Windup = 1.0, Damage = 1.6, Cooldown = 7 },
				{ Type = "Summon", Enemy = "abyss_crawler", Count = 3, Cooldown = 24, Windup = 1.0 },
				{ Type = "Melee", Range = 15, Windup = 0.65, Damage = 1.1, Cooldown = 2.2, Arc = 0.2 },
			} },
			{ Threshold = 0.25, Announce = "THE LIGHTLESS ONE OPENS ALL OF ITS EYES!", Attacks = {
				{ Type = "Meteor", Count = 12, Radius = 10, Spread = 38, Windup = 1.3, Damage = 1.4, Cooldown = 7, Style = "Void" },
				{ Type = "Nova", Inner = 0, Outer = 26, Windup = 1.1, Damage = 2.0, Cooldown = 8 },
				{ Type = "Projectile", Speed = 85, Range = 85, Radius = 3.5, Count = 10, Spread = 90, Windup = 0.8, Damage = 1.0, Cooldown = 4, Color = C(200, 90, 255) },
			} },
		},
		Drops = {
			{ Item = "lightless_edge", Chance = 0.25 },
			{ Item = "nyx_fang_amulet", Chance = 0.2 },
			{ Item = "abyssal_boots", Chance = 0.35 },
			{ Item = "sunstone_shard", Chance = 0.8 },
		},
	},
	vaelzarith = {
		Name = "Vael'Zarith", Title = "Herald of the Eclipse", Level = 95, Region = "rift",
		Body = "Humanoid", Look = { Skin = C(30, 10, 30), Shirt = C(20, 5, 15), Pants = C(15, 0, 10), Weapon = "Greatsword", WeaponColor = C(255, 40, 120), Helmet = "Crown", HelmetColor = C(255, 40, 120), Cape = C(60, 0, 30), Eyes = C(255, 60, 150), Scale = 2.6, Wings = C(120, 10, 60) },
		Speed = 19, EnrageTime = 320, HPMult = 1.1,
		Intro = "\"The sun was a lie your ancestors told. I am the truth that follows it.\"",
		Phases = {
			{ Threshold = 1.0, Attacks = {
				{ Type = "Combo", Hits = 4, Interval = 0.35, Range = 13, Windup = 0.6, Damage = 0.85, Cooldown = 2.8 },
				{ Type = "Charge", Distance = 55, Width = 12, Windup = 1.0, Damage = 1.6, Cooldown = 7 },
				{ Type = "Projectile", Speed = 85, Range = 90, Radius = 3.5, Count = 7, Spread = 60, Windup = 0.85, Damage = 1.0, Cooldown = 5, Color = C(255, 50, 140) },
			} },
			{ Threshold = 0.7, Announce = "\"Kneel before the black sun!\"", Attacks = {
				{ Type = "Nova", Inner = 12, Outer = 38, Windup = 1.4, Damage = 1.9, Cooldown = 9 },
				{ Type = "Meteor", Count = 10, Radius = 10, Spread = 36, Windup = 1.4, Damage = 1.4, Cooldown = 7, Style = "Eclipse" },
				{ Type = "Combo", Hits = 4, Interval = 0.33, Range = 13, Windup = 0.55, Damage = 0.85, Cooldown = 2.6 },
				{ Type = "Summon", Enemy = "eclipsed_sentinel", Count = 2, Cooldown = 24, Windup = 1.0 },
			} },
			{ Threshold = 0.4, Announce = "The Eclipse widens. The Herald draws power from the dying sky!", Attacks = {
				{ Type = "Charge", Distance = 60, Width = 12, Windup = 0.95, Damage = 1.7, Cooldown = 6 },
				{ Type = "Nova", Inner = 0, Outer = 26, Windup = 1.15, Damage = 2.0, Cooldown = 8 },
				{ Type = "Meteor", Count = 12, Radius = 10, Spread = 40, Windup = 1.3, Damage = 1.5, Cooldown = 7, Style = "Eclipse" },
				{ Type = "Heal", Amount = 0.04, Radius = 10, Cooldown = 25 },
			} },
			{ Threshold = 0.15, Announce = "\"IF I FALL, THE SKY FALLS WITH ME!\"", Attacks = {
				{ Type = "Meteor", Count = 16, Radius = 10, Spread = 44, Windup = 1.25, Damage = 1.5, Cooldown = 6, Style = "Eclipse" },
				{ Type = "Nova", Inner = 14, Outer = 44, Windup = 1.3, Damage = 2.0, Cooldown = 8 },
				{ Type = "Combo", Hits = 5, Interval = 0.3, Range = 13, Windup = 0.5, Damage = 0.8, Cooldown = 2.5 },
				{ Type = "Projectile", Speed = 95, Range = 95, Radius = 3.5, Count = 12, Spread = 120, Windup = 0.8, Damage = 1.0, Cooldown = 4, Color = C(255, 70, 160) },
			} },
		},
		Drops = {
			{ Item = "eclipse_requiem", Chance = 0.15 },
			{ Item = "eclipse_sigil", Chance = 0.12 },
			{ Item = "dawnblade", Chance = 0.06 },
			{ Item = "sunheart_locket", Chance = 0.06 },
			{ Item = "eclipse_helm", Chance = 0.4 },
			{ Item = "eclipse_fragment", Chance = 1, Min = 4, Max = 8 },
		},
	},
}

for id, def in pairs(Bosses.List) do
	def.Id = id
	def.Tier = "Boss"
end

function Bosses.Get(id)
	return Bosses.List[id]
end

return Bosses

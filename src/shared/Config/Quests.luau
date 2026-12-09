--[[
	Quests
	Main story, side quests and the daily pool.

	Objective types (progress tracked by server/Services/QuestService):
		Kill     {Target = enemyId, Count}
		KillTier {Tier = "Veteran" | "Elite", Count}
		KillAny  {Count}
		Boss     {Target = bossId, Count}
		Collect  {Item = itemId, Count}   (items are removed on turn-in)
		Discover {Region = regionId}
		Talk     {Npc = npcId}
		Shards   {Count}
		Level    {Level}

	Rewards: XPLevel/XPFactor are converted to XP with Formulas.QuestXP.
]]

local Shared = script.Parent.Parent
local Formulas = require(Shared.Util.Formulas)

local Quests = {}

local function rewards(level, xpFactor, goldFactor, extra)
	local r = {
		XP = Formulas.QuestXP(level, xpFactor),
		Gold = Formulas.QuestGold(level, goldFactor or 1),
	}
	if extra then
		for k, v in pairs(extra) do
			r[k] = v
		end
	end
	return r
end

Quests.List = {
	------------------------------------------------------------------ MAIN STORY
	main_01 = {
		Name = "The Marked One", Type = "Main", Giver = "elder_maren", TurnIn = "elder_maren", Level = 1,
		Offer = "You woke on our shore with the Eclipse Mark burning on your hand. Show me you can fight—the tidecrabs have gone mad.",
		Complete = "Strong. Stronger than you know. The Mark answers your will.",
		Objectives = { { Type = "Kill", Target = "tidecrab", Count = 4, Text = "Defeat Tidecrabs" } },
		Rewards = rewards(1, 1.6, 1, { Items = { { Id = "minor_potion", Qty = 5 }, { Id = "novice_chest", Qty = 1 } }, SkillPoints = 1 }),
	},
	main_02 = {
		Name = "Bandits of the Bluff", Type = "Main", Giver = "elder_maren", TurnIn = "elder_maren", Level = 3, Requires = "main_01",
		Offer = "Bandits camp on the western bluff. They've been raiding our stores... and they've been talking to strangers in dark robes.",
		Complete = "Umbral robes, you say? So the Covenant has reached even our little isle.",
		Objectives = {
			{ Type = "Kill", Target = "driftwood_bandit", Count = 6, Text = "Defeat Driftwood Bandits" },
			{ Type = "Kill", Target = "bandit_brute", Count = 1, Text = "Defeat the Bandit Brute" },
		},
		Rewards = rewards(5, 1.4, 1, { Items = { { Id = "tidecutter", Qty = 1 } } }),
	},
	main_03 = {
		Name = "Roots of Ruin", Type = "Main", Giver = "elder_maren", TurnIn = "elder_maren", Level = 7, Requires = "main_02",
		Offer = "The old guardian of the grove, Gravemaw, has been twisted by the Eclipse. Free its spirit. Bring friends if you can.",
		Complete = "The grove breathes again. Inside the guardian you found... a sunstone shard! Take it to Port Solenne. The Radiant Order must see this.",
		Objectives = { { Type = "Boss", Target = "gravemaw", Count = 1, Text = "Defeat Gravemaw the Rootbound" } },
		Rewards = rewards(9, 1.6, 1.5, { Items = { { Id = "sunstone_shard", Qty = 1 } }, SkillPoints = 1 }),
	},
	main_04 = {
		Name = "The Bridge to Solenne", Type = "Main", Giver = "elder_maren", TurnIn = "captain_lyra", Level = 8, Requires = "main_03",
		Offer = "Cross the old stone bridge east to Port Solenne and find Captain Lyra of the Radiant Order.",
		Complete = "A sunstone shard... in the hands of a Dawnborn. Maren was right to send you.",
		Objectives = {
			{ Type = "Discover", Region = "solenne", Text = "Travel to Port Solenne" },
			{ Type = "Talk", Npc = "captain_lyra", Text = "Speak with Captain Lyra" },
		},
		Rewards = rewards(9, 1.0, 1),
	},
	main_05 = {
		Name = "Shadows at the Docks", Type = "Main", Giver = "captain_lyra", TurnIn = "captain_lyra", Level = 10, Requires = "main_04",
		Offer = "Umbral Acolytes have taken the old warehouses in the northwest. Drive them out and recover what they've stolen.",
		Complete = "These ledgers... the Covenant is paying the Corsairs. Admiral Vexx is in their pocket.",
		Objectives = {
			{ Type = "Kill", Target = "umbral_acolyte", Count = 8, Text = "Defeat Umbral Acolytes" },
			{ Type = "Collect", Item = "umbral_cloth", Count = 4, Text = "Recover Umbral Cloth" },
		},
		Rewards = rewards(13, 1.4, 1.2, { Items = { { Id = "mariner_helm", Qty = 1 } } }),
	},
	main_06 = {
		Name = "The Admiral's Debt", Type = "Main", Giver = "captain_lyra", TurnIn = "captain_lyra", Level = 15, Requires = "main_05",
		Offer = "Admiral Vexx Thornhull waits on his flagship at the southern pier. End his alliance with the Covenant—permanently.",
		Complete = "Vexx carried a second shard! The Covenant was collecting them. We must find the rest before they do. The druids of Whisperwood may know more.",
		Objectives = { { Type = "Boss", Target = "admiral_vexx", Count = 1, Text = "Defeat Admiral Vexx Thornhull" } },
		Rewards = rewards(18, 1.6, 1.5, { Items = { { Id = "sunstone_shard", Qty = 1 } }, SkillPoints = 1 }),
	},
	main_07 = {
		Name = "Into Whisperwood", Type = "Main", Giver = "captain_lyra", TurnIn = "druid_oaken", Level = 17, Requires = "main_06",
		Offer = "Head north into Whisperwood. Druid Oaken will need spirit moss to read the forest's memories.",
		Complete = "The moss remembers... a shard fell into the forest's heart. And the Thornqueen swallowed it.",
		Objectives = {
			{ Type = "Discover", Region = "whisperwood", Text = "Enter Whisperwood" },
			{ Type = "Collect", Item = "spirit_moss", Count = 5, Text = "Gather Spirit Moss" },
		},
		Rewards = rewards(20, 1.3, 1.2),
	},
	main_08 = {
		Name = "The Thornqueen", Type = "Main", Giver = "druid_oaken", TurnIn = "druid_oaken", Level = 24, Requires = "main_07",
		Offer = "Mother Sylthra waits at the Heart of the Wood. Free her from the Eclipse's poison.",
		Complete = "She is at peace. The shard she held points east... toward the ruins of Aurelith.",
		Objectives = { { Type = "Boss", Target = "sylthra", Count = 1, Text = "Defeat Mother Sylthra" } },
		Rewards = rewards(28, 1.6, 1.5, { Items = { { Id = "sunstone_shard", Qty = 1 } }, SkillPoints = 1 }),
	},
	main_09 = {
		Name = "Ashes of Aurelith", Type = "Main", Giver = "druid_oaken", TurnIn = "sir_aldric", Level = 26, Requires = "main_08",
		Offer = "East of the forest lie the Ruins of Aurelith. A knight still keeps watch there: Sir Aldric. Find him.",
		Complete = "You cut through the Hollow like a sunbeam. Perhaps... perhaps the King can be stopped.",
		Objectives = {
			{ Type = "Discover", Region = "aurelith", Text = "Reach the Ruins of Aurelith" },
			{ Type = "Kill", Target = "hollow_soldier", Count = 10, Text = "Defeat Hollow Soldiers" },
		},
		Rewards = rewards(30, 1.4, 1.2),
	},
	main_10 = {
		Name = "The Hollow King", Type = "Main", Giver = "sir_aldric", TurnIn = "sir_aldric", Level = 34, Requires = "main_09",
		Offer = "King Caedric sits on his shattered throne. Give him the rest he denied himself.",
		Complete = "My King is free. He kept the largest shard... and with his last breath he spoke of a fire beneath the world. Emberfall.",
		Objectives = { { Type = "Boss", Target = "caedric", Count = 1, Text = "Defeat King Caedric, the Hollow King" } },
		Rewards = rewards(40, 1.6, 1.6, { Items = { { Id = "sunstone_shard", Qty = 1 } }, SkillPoints = 2 }),
	},
	main_11 = {
		Name = "Fire Beneath", Type = "Main", Giver = "sir_aldric", TurnIn = "ashen_monk_teru", Level = 38, Requires = "main_10",
		Offer = "Travel south from the ruins to the Emberfall Caldera. The Ashen Monks there have been fighting a cult of flame.",
		Complete = "The Zealot is ash. Now you are ready to face what he served.",
		Objectives = {
			{ Type = "Discover", Region = "emberfall", Text = "Reach Emberfall Caldera" },
			{ Type = "Kill", Target = "flamecaller_zealot", Count = 1, Text = "Defeat the Flamecaller Zealot" },
		},
		Rewards = rewards(42, 1.3, 1.2),
	},
	main_12 = {
		Name = "The Molten Tyrant", Type = "Main", Giver = "ashen_monk_teru", TurnIn = "ashen_monk_teru", Level = 46, Requires = "main_11",
		Offer = "Pyrrhax swallowed a shard centuries ago. It has grown fat on its power. Cut it out.",
		Complete = "The mountain quiets. Five shards now. The Oracle of Frostspire foresaw this day. Go to her.",
		Objectives = { { Type = "Boss", Target = "pyrrhax", Count = 1, Text = "Defeat Pyrrhax, the Molten Tyrant" } },
		Rewards = rewards(52, 1.6, 1.6, { Items = { { Id = "sunstone_shard", Qty = 1 } }, SkillPoints = 2 }),
	},
	main_13 = {
		Name = "Oracle of Frost", Type = "Main", Giver = "ashen_monk_teru", TurnIn = "chieftain_brann", Level = 50, Requires = "main_12",
		Offer = "Frostspire lies east of Aurelith. Chieftain Brann's clan guards the path to the Oracle's summit.",
		Complete = "You fight like a storm. The summit is yours to climb, Dawnborn.",
		Objectives = {
			{ Type = "Discover", Region = "frostspire", Text = "Reach Frostspire Peaks" },
			{ Type = "Kill", Target = "rime_raider", Count = 10, Text = "Defeat Rime Raiders" },
		},
		Rewards = rewards(55, 1.3, 1.2),
	},
	main_14 = {
		Name = "Glacial Prophecy", Type = "Main", Giver = "chieftain_brann", TurnIn = "chieftain_brann", Level = 58, Requires = "main_13",
		Offer = "Ysolde has gone mad with visions. She holds the sixth shard, and she will not give it willingly.",
		Complete = "Her last prophecy, carved in the ice: 'The seventh shard lies beneath the dead king, in the lightless deep.' And beyond... a gate to the sky.",
		Objectives = { { Type = "Boss", Target = "ysolde", Count = 1, Text = "Defeat Ysolde, the Glacial Oracle" } },
		Rewards = rewards(65, 1.6, 1.6, { Items = { { Id = "sunstone_shard", Qty = 1 } }, SkillPoints = 2 }),
	},
	main_15 = {
		Name = "The Lightless Deep", Type = "Main", Giver = "chieftain_brann", TurnIn = "explorer_fenn", Level = 62, Requires = "main_14",
		Offer = "Return to Aurelith and descend through the Sealed Catacomb Gate into the Underdeep. Destroy what waits in the dark.",
		Complete = "You killed it? You actually killed it! And you're glowing. Is that... sunlight?",
		Objectives = {
			{ Type = "Discover", Region = "underdeep", Text = "Descend into the Underdeep" },
			{ Type = "Boss", Target = "nyxmaw", Count = 1, Text = "Defeat Nyxmaw, the Lightless" },
		},
		Rewards = rewards(76, 1.6, 1.6, { Items = { { Id = "sunstone_shard", Qty = 1 } }, SkillPoints = 2 }),
	},
	main_16 = {
		Name = "Herald of the Eclipse", Type = "Main", Giver = "explorer_fenn", TurnIn = "seer_ilyra", Level = 72, Requires = "main_15",
		Offer = "Seven shards, Dawnborn. Take the Rift Gate in Frostspire and end this. Vael'Zarith waits at the edge of the sky.",
		Complete = "The black sun is breaking! The seven shards rise... the Sunstone is whole again. Dawnborn, you have given the world a dawn.",
		Objectives = {
			{ Type = "Discover", Region = "rift", Text = "Enter the Eclipse Rift" },
			{ Type = "Boss", Target = "vaelzarith", Count = 1, Text = "Defeat Vael'Zarith, Herald of the Eclipse" },
		},
		Rewards = rewards(95, 2.0, 3, { Items = { { Id = "sunheart_locket", Qty = 1 } }, SkillPoints = 3 }),
	},

	------------------------------------------------------------------ SIDE QUESTS
	side_wren_crabs = {
		Name = "Shell Shock", Type = "Side", Giver = "fisher_wren", TurnIn = "fisher_wren", Level = 2,
		Offer = "Bring me brine scales from those crabs. I'll make you something nice.",
		Complete = "Perfect! Here—a ring of the finest shell.",
		Objectives = { { Type = "Collect", Item = "brine_scale", Count = 6, Text = "Collect Brine Scales" } },
		Rewards = rewards(3, 1.0, 1, { Items = { { Id = "shell_ring", Qty = 1 } } }),
	},
	side_wren_captain = {
		Name = "The Drowned Captain", Type = "Side", Giver = "fisher_wren", TurnIn = "fisher_wren", Level = 7, Requires = "side_wren_crabs",
		Offer = "A drowned captain walks the wreck on the southeast shore. An elite foe. Be careful.",
		Complete = "The sea is quiet again. Thank you, Dawnborn.",
		Objectives = { { Type = "Kill", Target = "saltreaver_captain", Count = 1, Text = "Defeat the Saltreaver Captain" } },
		Rewards = rewards(9, 1.2, 1.5, { Items = { { Id = "fury_elixir", Qty = 1 } } }),
	},
	side_maren_shards = {
		Name = "Echoes of the Sun", Type = "Side", Giver = "elder_maren", TurnIn = "elder_maren", Level = 4,
		Offer = "Glowing Eclipse Shards are hidden around the world. Find three—they strengthen your Mark.",
		Complete = "You feel it too, don't you? The Mark grows brighter with every shard.",
		Objectives = { { Type = "Shards", Count = 3, Text = "Find hidden Eclipse Shards" } },
		Rewards = rewards(8, 1.0, 1, { SkillPoints = 1 }),
	},
	side_ines_hounds = {
		Name = "Dogs of the Docks", Type = "Side", Giver = "harbor_master_ines", TurnIn = "harbor_master_ines", Level = 10,
		Offer = "Dockhounds are biting my workers. Thin the pack.",
		Complete = "My docks thank you. Here's your pay.",
		Objectives = { { Type = "Kill", Target = "dockhound", Count = 8, Text = "Defeat Dockhounds" } },
		Rewards = rewards(12, 1.0, 1.2, { Items = { { Id = "greater_potion", Qty = 2 } } }),
	},
	side_ines_corsairs = {
		Name = "Corsair Cleanup", Type = "Side", Giver = "harbor_master_ines", TurnIn = "harbor_master_ines", Level = 12, Requires = "side_ines_hounds",
		Offer = "Corsairs hold the northeast warehouses. Their bruiser leads them. Take him down and bring me their doubloons.",
		Complete = "Ha! I'll melt these doubloons into a statue of you.",
		Objectives = {
			{ Type = "Kill", Target = "corsair_bruiser", Count = 1, Text = "Defeat the Corsair Bruiser" },
			{ Type = "Collect", Item = "corsair_coin", Count = 6, Text = "Collect Corsair Doubloons" },
		},
		Rewards = rewards(15, 1.2, 1.5, { Items = { { Id = "corsair_signet", Qty = 1 } } }),
	},
	side_pell_inquisitor = {
		Name = "The Inquisitor's Tome", Type = "Side", Giver = "scholar_pell", TurnIn = "scholar_pell", Level = 15,
		Offer = "An Umbral Inquisitor guards the cult hideout. They carry a tome I simply must read. For science!",
		Complete = "Oh, this is horrifying. Wonderful! Here, take this charm—I found it in the binding.",
		Objectives = { { Type = "Kill", Target = "umbral_inquisitor", Count = 1, Text = "Defeat the Umbral Inquisitor" } },
		Rewards = rewards(17, 1.3, 1.5, { Items = { { Id = "umbral_charm", Qty = 1 } } }),
	},
	side_kaela_wolves = {
		Name = "Thorns and Fangs", Type = "Side", Giver = "ranger_kaela", TurnIn = "ranger_kaela", Level = 17,
		Offer = "The thornwolves are led by an elder. Kill the pack and their alpha.",
		Complete = "Clean work. The forest owes you.",
		Objectives = {
			{ Type = "Kill", Target = "thornwolf", Count = 8, Text = "Defeat Thornwolves" },
			{ Type = "Kill", Target = "elder_thornwolf", Count = 1, Text = "Defeat the Elder Thornwolf" },
		},
		Rewards = rewards(22, 1.3, 1.3, { Items = { { Id = "thornfang_spear", Qty = 1 } } }),
	},
	side_kaela_shaman = {
		Name = "Corrupted Wisdom", Type = "Side", Giver = "ranger_kaela", TurnIn = "ranger_kaela", Level = 24, Requires = "side_kaela_wolves",
		Offer = "A Wildkin shaman has fallen to the Eclipse. They summon spores to protect them. End it.",
		Complete = "It had to be done. Take these gauntlets; the shaman would want them used well.",
		Objectives = { { Type = "Kill", Target = "wildkin_shaman", Count = 1, Text = "Defeat the Wildkin Shaman" } },
		Rewards = rewards(26, 1.3, 1.5, { Items = { { Id = "wildheart_gauntlets", Qty = 1 } } }),
	},
	side_vespera_rest = {
		Name = "A Spirit's Rest", Type = "Side", Giver = "lady_vespera", TurnIn = "lady_vespera", Level = 30,
		Offer = "My husband is a Gravewarden Paladin, bound to the ruins. Please... set him free. And quiet the hounds that guard my grave.",
		Complete = "I can feel him... waiting for me. Thank you. Take my seal.",
		Objectives = {
			{ Type = "Kill", Target = "cursed_hound", Count = 8, Text = "Defeat Cursed Hounds" },
			{ Type = "Kill", Target = "gravewarden_paladin", Count = 1, Text = "Free the Gravewarden Paladin" },
		},
		Rewards = rewards(36, 1.4, 1.5, { Items = { { Id = "royal_seal", Qty = 1 } } }),
	},
	side_dusk_golems = {
		Name = "Rock Bottom", Type = "Side", Giver = "miner_dusk", TurnIn = "miner_dusk", Level = 42,
		Offer = "Two obsidian golems in the western flows. Smash them and bring me the shards.",
		Complete = "Beautiful shards. Ugly golems. Good trade.",
		Objectives = {
			{ Type = "Kill", Target = "obsidian_golem", Count = 2, Text = "Defeat Obsidian Golems" },
			{ Type = "Collect", Item = "obsidian_shard", Count = 6, Text = "Collect Obsidian Shards" },
		},
		Rewards = rewards(46, 1.3, 1.5, { Items = { { Id = "magma_knuckles", Qty = 1 } } }),
	},
	side_olav_trolls = {
		Name = "The Troll Problem", Type = "Side", Giver = "hermit_olav", TurnIn = "hermit_olav", Level = 54,
		Offer = "Trolls. On MY mountain. Kill them. Kill them all.",
		Complete = "Finally, some peace and quiet. Now go away.",
		Objectives = {
			{ Type = "Kill", Target = "glacier_troll", Count = 3, Text = "Defeat Glacier Trolls" },
			{ Type = "Kill", Target = "ice_wraith", Count = 6, Text = "Defeat Ice Wraiths" },
		},
		Rewards = rewards(60, 1.3, 1.5, { Items = { { Id = "rime_loop", Qty = 1 } } }),
	},
	side_brann_warlord = {
		Name = "Clan Honor", Type = "Side", Giver = "chieftain_brann", TurnIn = "chieftain_brann", Level = 60,
		Offer = "My brother became the Frostbound Warlord. Our clan's honor demands he be stopped.",
		Complete = "He died a warrior. That is all I could have asked.",
		Objectives = { { Type = "Kill", Target = "frostbound_warlord", Count = 1, Text = "Defeat the Frostbound Warlord" } },
		Rewards = rewards(63, 1.4, 1.6, { Items = { { Id = "frostward_chest", Qty = 1 } } }),
	},
	side_fenn_deep = {
		Name = "Mapping the Dark", Type = "Side", Giver = "explorer_fenn", TurnIn = "explorer_fenn", Level = 64,
		Offer = "The Nyx Herald commands the thralls. Kill the herald and its servants so I can finish my map.",
		Complete = "My map is complete! Nobody will ever buy it, but it's complete.",
		Objectives = {
			{ Type = "Kill", Target = "lightless_thrall", Count = 8, Text = "Defeat Lightless Thralls" },
			{ Type = "Kill", Target = "nyx_herald", Count = 1, Text = "Defeat the Nyx Herald" },
		},
		Rewards = rewards(72, 1.4, 1.6, { Items = { { Id = "abyssal_helm", Qty = 1 } } }),
	},
	side_ilyra_archon = {
		Name = "Breaking the Choir", Type = "Side", Giver = "seer_ilyra", TurnIn = "seer_ilyra", Level = 85,
		Offer = "The Eclipse Archons sing the black sun's hymn. Silence them.",
		Complete = "The song falters. You have bought the world time.",
		Objectives = {
			{ Type = "Kill", Target = "eclipse_archon", Count = 2, Text = "Defeat Eclipse Archons" },
			{ Type = "Kill", Target = "rift_reaver", Count = 4, Text = "Defeat Rift Reavers" },
		},
		Rewards = rewards(90, 1.4, 2, { Items = { { Id = "eclipse_chest", Qty = 1 } } }),
	},
	side_shard_hunter = {
		Name = "Shard Seeker", Type = "Side", Giver = "scholar_pell", TurnIn = "scholar_pell", Level = 12, Requires = "side_maren_shards",
		Offer = "You've found a few shards already? Find twelve and I'll give you something truly special.",
		Complete = "Twelve! The resonance is extraordinary. You deserve this.",
		Objectives = { { Type = "Shards", Count = 12, Text = "Find hidden Eclipse Shards" } },
		Rewards = rewards(40, 1.5, 2, { SkillPoints = 2, Items = { { Id = "fury_elixir", Qty = 3 } } }),
	},
}

---------------------------------------------------------------------- DAILIES
-- Daily quests are assigned automatically (3 per UTC day) and complete on the
-- spot. Rewards scale with the player's level when assigned.
Quests.DailyPool = {
	daily_hunter = {
		Name = "Daily: Hunter's Contract", Type = "Daily",
		Objectives = { { Type = "KillAny", Count = 25, Text = "Defeat any enemies" } },
		RewardFactor = 0.5,
	},
	daily_veteran = {
		Name = "Daily: Veteran Bounty", Type = "Daily",
		Objectives = { { Type = "KillTier", Tier = "Veteran", Count = 3, Text = "Defeat Veteran enemies" } },
		RewardFactor = 0.55,
	},
	daily_elite = {
		Name = "Daily: Elite Bounty", Type = "Daily",
		Objectives = { { Type = "KillTier", Tier = "Elite", Count = 2, Text = "Defeat Elite enemies" } },
		RewardFactor = 0.7,
	},
	daily_boss = {
		Name = "Daily: World Boss Hunt", Type = "Daily",
		Objectives = { { Type = "KillTier", Tier = "Boss", Count = 1, Text = "Defeat any World Boss" } },
		RewardFactor = 1.0,
	},
	daily_slayer = {
		Name = "Daily: Slayer", Type = "Daily",
		Objectives = { { Type = "KillAny", Count = 50, Text = "Defeat any enemies" } },
		RewardFactor = 0.8,
	},
	daily_explorer = {
		Name = "Daily: Wanderer", Type = "Daily",
		Objectives = { { Type = "KillTier", Tier = "Normal", Count = 15, Text = "Defeat Normal enemies" } },
		RewardFactor = 0.35,
	},
}

for id, def in pairs(Quests.List) do
	def.Id = id
end
for id, def in pairs(Quests.DailyPool) do
	def.Id = id
end

Quests.MainOrder = {}
for i = 1, 16 do
	table.insert(Quests.MainOrder, string.format("main_%02d", i))
end

function Quests.Get(id)
	return Quests.List[id] or Quests.DailyPool[id]
end

-- Can this profile accept the quest right now?
function Quests.IsAvailable(profile, id)
	local def = Quests.List[id]
	if not def then
		return false
	end
	if profile.quests.completed[id] or profile.quests.active[id] then
		return false
	end
	if profile.level < def.Level then
		return false
	end
	if def.Requires and not profile.quests.completed[def.Requires] then
		return false
	end
	return true
end

return Quests

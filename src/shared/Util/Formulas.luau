--[[
	Formulas
	Pure math shared by server and client: XP curve, derived player stats,
	enemy stats, damage mitigation and rewards. No Roblox side effects, so the
	same numbers drive the UI preview and the authoritative server.
	(tools/balance_sim.py mirrors these formulas for offline balance testing.)
]]

local Shared = script.Parent.Parent
local GameConfig = require(Shared.Config.GameConfig)

local Formulas = {}

function Formulas.XPToNext(level)
	if level >= GameConfig.MaxLevel then
		return math.huge
	end
	return math.floor(60 * level ^ 1.35 + 40)
end

--[[
	Damage multiplier from a defense value (diminishing returns, never below 15 %).
	Defense is rated against the defender's own level (K = 60 + 9 * level), so
	gear keeps the same relative value from level 1 to 100 instead of making
	high-level players nearly immune. Tuned with tools/balance_sim.py.
]]
function Formulas.Mitigation(defense, level)
	defense = math.max(0, defense)
	local k = 60 + 9 * math.max(1, level or 1)
	return math.max(0.15, k / (k + defense))
end

local STAT_DEFAULTS = {
	MaxHP = 0,
	MaxEnergy = 0,
	MaxStamina = 0,
	Attack = 0,
	AbilityPower = 0,
	Defense = 0,
	CritChance = 0,
	CritDamage = 0,
	MoveSpeed = 0,
	Lifesteal = 0,
	CooldownReduction = 0,
	DamageReduction = 0,
	EnergyRegen = 0,
	AttackMult = 0,
	AbilityMult = 0,
}

--[[
	DeriveStats(profile, Items, Abilities) -> stats table
	Combines base growth, allocated attributes, equipment (with enhancement)
	and unlocked passives.
]]
function Formulas.DeriveStats(profile, Items, Abilities)
	local level = profile.level
	local attr = profile.stats
	local s = table.clone(STAT_DEFAULTS)

	local STR, VIT, SPI, AGI = attr.STR or 0, attr.VIT or 0, attr.SPI or 0, attr.AGI or 0

	s.MaxHP = 100 + level * 9 + VIT * 14
	s.MaxEnergy = GameConfig.Energy.Base + SPI * GameConfig.Energy.PerSpirit
	s.MaxStamina = GameConfig.Stamina.Base + AGI * GameConfig.Stamina.PerAgility
	s.Attack = 8 + level * 1.6 + STR * 2.2
	s.AbilityPower = 8 + level * 1.6 + SPI * 2.4
	s.Defense = VIT * 0.6 + level * 0.4
	s.CritChance = GameConfig.Combat.BaseCritChance + AGI * 0.0025
	s.CritDamage = GameConfig.Combat.BaseCritDamage + STR * 0.002
	s.EnergyRegen = GameConfig.Energy.Regen + SPI * GameConfig.Energy.RegenPerSpirit
	s.MoveSpeed = math.min(AGI * 0.001, 0.1)

	-- Build a lookup of inventory items by uid for equipment
	local byUid = {}
	for _, entry in ipairs(profile.inventory) do
		byUid[entry.uid] = entry
	end

	local enhanceStep = GameConfig.Shop.EnhanceStatPerLevel
	for _, slot in ipairs(Items.Slots) do
		local uid = profile.equipment[slot]
		local entry = uid and byUid[uid]
		local def = entry and Items.Get(entry.id)
		if def and def.Stats then
			local mult = 1 + (entry.enh or 0) * enhanceStep
			for stat, value in pairs(def.Stats) do
				if s[stat] ~= nil then
					if Items.PercentStats[stat] then
						s[stat] += value -- percentages are not multiplied by enhancement
					else
						s[stat] += value * mult
					end
				end
			end
		end
	end

	for id in pairs(profile.abilities.unlocked) do
		local def = Abilities.Get(id)
		if def and def.Kind == "Passive" and def.Stats then
			for stat, value in pairs(def.Stats) do
				if s[stat] ~= nil then
					s[stat] += value
				end
			end
		end
	end

	-- Clamp exotic stats to sane ranges
	s.CritChance = math.clamp(s.CritChance, 0, 0.75)
	s.CooldownReduction = math.clamp(s.CooldownReduction, 0, 0.4)
	s.DamageReduction = math.clamp(s.DamageReduction, 0, 0.6)
	s.Lifesteal = math.clamp(s.Lifesteal, 0, 0.25)
	s.MoveSpeed = math.clamp(s.MoveSpeed, 0, 0.35)

	s.MaxHP = math.floor(s.MaxHP)
	s.MaxEnergy = math.floor(s.MaxEnergy)
	s.MaxStamina = math.floor(s.MaxStamina)
	return s
end

-- Applies temporary buff stats (a list of {Stats = {...}}) on top of derived stats
function Formulas.ApplyBuffs(stats, buffs)
	local s = table.clone(stats)
	for _, buff in pairs(buffs) do
		for stat, value in pairs(buff.Stats) do
			if s[stat] ~= nil then
				s[stat] += value
			end
		end
	end
	s.CritChance = math.clamp(s.CritChance, 0, 0.9)
	s.DamageReduction = math.clamp(s.DamageReduction, 0, 0.75)
	return s
end

--[[
	Enemy stats from level and tier.
	Tuned so a player at the enemy's level with level-appropriate gear kills a
	Normal enemy in roughly 6-9 basic hits and survives ~12-16 of its hits.
]]
function Formulas.EnemyStats(level, tierName, hpMult)
	local tier = GameConfig.Tiers[tierName] or GameConfig.Tiers.Normal
	local hp = (105 + level * 50 + level ^ 1.55 * 3) * tier.HP * (hpMult or 1)
	local damage = (7 + level * 2.6 + level ^ 1.3 * 0.25) * tier.Damage
	local defense = level * 1.4
	return {
		MaxHP = math.floor(hp),
		Damage = damage,
		Defense = defense,
		Poise = tier.Poise,
	}
end

function Formulas.KillRewards(level, tierName)
	local tier = GameConfig.Tiers[tierName] or GameConfig.Tiers.Normal
	return {
		XP = math.floor((18 + level * 5.5 + level ^ 1.3 * 0.6) * tier.XP),
		Gold = math.floor((4 + level * 1.6) * tier.Gold),
	}
end

-- XP penalty when killing enemies far below your level (anti-farming)
function Formulas.LevelGapMultiplier(playerLevel, enemyLevel)
	local gap = playerLevel - enemyLevel
	if gap <= 5 then
		return 1
	end
	return math.max(0.1, 1 - (gap - 5) * 0.12)
end

function Formulas.QuestXP(level, factor)
	return math.floor(Formulas.XPToNext(level) * (factor or 1))
end

function Formulas.QuestGold(level, factor)
	return math.floor((40 + level * 18) * (factor or 1))
end

-- Cost to enhance an item from +enh to +enh+1 (gold, material quantity).
-- The material id comes from Items.EnhanceMaterial(def.Level).
function Formulas.EnhanceCost(itemDef, enh)
	local base = math.max(itemDef.Price or 50, 50)
	local gold = math.floor(base * 0.2 * (enh + 1) ^ 1.35 + itemDef.Level * 12)
	local qty = 1 + math.floor(enh / 2)
	return gold, qty
end

return Formulas

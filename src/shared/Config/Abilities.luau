--[[
	Abilities & Skill Tree
	Five original power paths. Each path holds four active abilities, one
	ultimate and three passives. Abilities are data-driven: the server executes
	them through a small set of primitives (see server/Services/AbilityService).

	Ability fields
		Name, Path, Kind, Level (required level), Cost (skill points), Energy,
		Cooldown, Ultimate (needs full Eclipse gauge), Scaling ("Attack" | "Ability"),
		Damage (multiplier of the scaling stat), Requires (node ids), Node {Col, Row},
		Color, Pose (procedural animation), Status (on-hit effects), plus kind params.
	Kinds
		Projectile {Speed, Range, Radius, Count, Spread, Pierce, Explode}
		Area       {Radius, Offset, Delay, Ticks, TickInterval}
		Cone       {Length, Width}
		Dash       {Distance, Width}
		Beam       {Length, Width, Delay}
		Leap       {Distance, Radius}
		Buff       {Duration, Stats}
		Heal       {Amount, Radius}
		Passive    {Stats}
]]

local Abilities = {}

local C = Color3.fromRGB

Abilities.Paths = {
	{ Id = "Elements", Name = "Path of Elements", Color = C(255, 130, 50), Description = "Command flame, frost and storm. High ability damage and crowd control." },
	{ Id = "Blade", Name = "Path of the Blade", Color = C(200, 220, 255), Description = "Weapon mastery. Reliable cleaving damage that scales with Attack." },
	{ Id = "Fist", Name = "Path of the Fist", Color = C(255, 200, 80), Description = "Martial arts. Mobility, knockback and toughness." },
	{ Id = "Shadow", Name = "Path of Shadows", Color = C(150, 80, 255), Description = "Strike from the dark. Critical hits, lifesteal and evasion." },
	{ Id = "Aether", Name = "Path of Aether", Color = C(80, 230, 255), Description = "Raw energy manipulation. Explosive power and healing for allies." },
}

local list = {
	---------------------------------------------------------------- ELEMENTS
	ember_bolt = {
		Name = "Ember Bolt", Path = "Elements", Kind = "Projectile", Level = 1, Cost = 1,
		Energy = 14, Cooldown = 2.5, Scaling = "Ability", Damage = 1.6,
		Speed = 110, Range = 120, Radius = 2.5, Count = 1, Spread = 0, Explode = 6,
		Status = { Burn = { Mult = 0.15, Duration = 3 } },
		Color = C(255, 120, 40), Pose = "Cast", Node = { Col = 2, Row = 1 },
		Description = "Hurl a bolt of fire that explodes on impact and sets enemies ablaze.",
	},
	frost_nova = {
		Name = "Frost Nova", Path = "Elements", Kind = "Area", Level = 6, Cost = 1,
		Energy = 26, Cooldown = 9, Scaling = "Ability", Damage = 2.2,
		Radius = 16, Offset = 0, Delay = 0.15, Ticks = 1,
		Status = { Slow = { Amount = 0.5, Duration = 4 } },
		Color = C(150, 220, 255), Pose = "Slam", Node = { Col = 1, Row = 2 }, Requires = { "ember_bolt" },
		Description = "Release a ring of frost that damages and slows all nearby enemies.",
	},
	storm_lance = {
		Name = "Storm Lance", Path = "Elements", Kind = "Beam", Level = 12, Cost = 2,
		Energy = 30, Cooldown = 8, Scaling = "Ability", Damage = 3.0,
		Length = 60, Width = 5, Delay = 0.2,
		Status = { Stun = 0.8 },
		Color = C(160, 140, 255), Pose = "Thrust", Node = { Col = 3, Row = 3 }, Requires = { "ember_bolt" },
		Description = "Call down a lance of lightning in a line, stunning everything it pierces.",
	},
	magma_eruption = {
		Name = "Magma Eruption", Path = "Elements", Kind = "Area", Level = 20, Cost = 2,
		Energy = 38, Cooldown = 12, Scaling = "Ability", Damage = 1.15,
		Radius = 14, Offset = 18, Delay = 0.5, Ticks = 5, TickInterval = 0.4,
		Status = { Burn = { Mult = 0.2, Duration = 4 } },
		Color = C(255, 70, 20), Pose = "Slam", Node = { Col = 2, Row = 4 }, Requires = { "frost_nova", "storm_lance" },
		Description = "The ground ahead erupts in repeated bursts of magma.",
	},
	cataclysm = {
		Name = "Cataclysm", Path = "Elements", Kind = "Area", Level = 30, Cost = 3, Ultimate = true,
		Energy = 50, Cooldown = 45, Scaling = "Ability", Damage = 2.4,
		Radius = 26, Offset = 14, Delay = 0.8, Ticks = 6, TickInterval = 0.35,
		Status = { Burn = { Mult = 0.3, Duration = 5 }, Knockup = 30 },
		Color = C(255, 90, 30), Pose = "Ultimate", Node = { Col = 2, Row = 6 }, Requires = { "magma_eruption" },
		Description = "ULTIMATE. Tear open the sky and rain meteors on a huge area.",
	},
	kindled_soul = {
		Name = "Kindled Soul", Path = "Elements", Kind = "Passive", Level = 8, Cost = 1,
		Stats = { AbilityMult = 0.1 }, Node = { Col = 3, Row = 2 }, Requires = { "ember_bolt" },
		Color = C(255, 150, 80), Description = "+10% ability damage.",
	},
	elemental_flow = {
		Name = "Elemental Flow", Path = "Elements", Kind = "Passive", Level = 16, Cost = 1,
		Stats = { MaxEnergy = 40, EnergyRegen = 1.5 }, Node = { Col = 1, Row = 3 }, Requires = { "frost_nova" },
		Color = C(255, 150, 80), Description = "+40 max Energy and +1.5 Energy regeneration.",
	},
	primordial_focus = {
		Name = "Primordial Focus", Path = "Elements", Kind = "Passive", Level = 25, Cost = 2,
		Stats = { CooldownReduction = 0.1, AbilityMult = 0.08 }, Node = { Col = 3, Row = 5 }, Requires = { "magma_eruption" },
		Color = C(255, 150, 80), Description = "-10% cooldowns and +8% ability damage.",
	},

	---------------------------------------------------------------- BLADE
	rising_slash = {
		Name = "Rising Slash", Path = "Blade", Kind = "Cone", Level = 1, Cost = 1,
		Energy = 12, Cooldown = 4, Scaling = "Attack", Damage = 2.0,
		Length = 11, Width = 9,
		Status = { Knockup = 38 },
		Color = C(220, 235, 255), Pose = "Uppercut", Node = { Col = 2, Row = 1 },
		Description = "An upward slash that launches enemies into the air.",
	},
	whirlwind = {
		Name = "Whirlwind", Path = "Blade", Kind = "Area", Level = 6, Cost = 1,
		Energy = 24, Cooldown = 8, Scaling = "Attack", Damage = 0.75,
		Radius = 12, Offset = 0, Delay = 0, Ticks = 5, TickInterval = 0.25,
		Color = C(200, 220, 255), Pose = "Spin", Node = { Col = 1, Row = 2 }, Requires = { "rising_slash" },
		Description = "Spin with your weapon extended, striking all around you five times.",
	},
	piercing_thrust = {
		Name = "Piercing Thrust", Path = "Blade", Kind = "Dash", Level = 10, Cost = 1,
		Energy = 20, Cooldown = 6, Scaling = "Attack", Damage = 2.6,
		Distance = 26, Width = 6,
		Status = { Knockback = 25 },
		Color = C(235, 245, 255), Pose = "Thrust", Node = { Col = 3, Row = 2 }, Requires = { "rising_slash" },
		Description = "Lunge forward, piercing every enemy in your path.",
	},
	blade_barrage = {
		Name = "Blade Barrage", Path = "Blade", Kind = "Cone", Level = 18, Cost = 2,
		Energy = 34, Cooldown = 11, Scaling = "Attack", Damage = 0.7, Hits = 7, HitInterval = 0.1,
		Length = 13, Width = 10,
		Color = C(255, 255, 255), Pose = "Barrage", Node = { Col = 2, Row = 4 }, Requires = { "whirlwind", "piercing_thrust" },
		Description = "Unleash a flurry of seven rapid strikes ahead of you.",
	},
	thousand_cuts = {
		Name = "Thousand Cuts", Path = "Blade", Kind = "Area", Level = 30, Cost = 3, Ultimate = true,
		Energy = 45, Cooldown = 40, Scaling = "Attack", Damage = 1.0,
		Radius = 20, Offset = 10, Delay = 0.3, Ticks = 12, TickInterval = 0.12,
		Status = { Stun = 1.5 },
		Color = C(230, 240, 255), Pose = "Ultimate", Node = { Col = 2, Row = 6 }, Requires = { "blade_barrage" },
		Description = "ULTIMATE. Vanish and carve the air ahead into a storm of blades.",
	},
	keen_edge = {
		Name = "Keen Edge", Path = "Blade", Kind = "Passive", Level = 8, Cost = 1,
		Stats = { CritChance = 0.05 }, Node = { Col = 3, Row = 3 }, Requires = { "piercing_thrust" },
		Color = C(220, 230, 255), Description = "+5% critical hit chance.",
	},
	weapon_master = {
		Name = "Weapon Master", Path = "Blade", Kind = "Passive", Level = 14, Cost = 1,
		Stats = { AttackMult = 0.1 }, Node = { Col = 1, Row = 3 }, Requires = { "whirlwind" },
		Color = C(220, 230, 255), Description = "+10% attack damage.",
	},
	executioner = {
		Name = "Executioner", Path = "Blade", Kind = "Passive", Level = 24, Cost = 2,
		Stats = { CritDamage = 0.3 }, Node = { Col = 3, Row = 5 }, Requires = { "blade_barrage" },
		Color = C(220, 230, 255), Description = "+30% critical hit damage.",
	},

	---------------------------------------------------------------- FIST
	palm_strike = {
		Name = "Palm Strike", Path = "Fist", Kind = "Cone", Level = 1, Cost = 1,
		Energy = 10, Cooldown = 3.5, Scaling = "Attack", Damage = 1.9,
		Length = 9, Width = 7,
		Status = { Knockback = 55, Stun = 0.6 },
		Color = C(255, 210, 120), Pose = "Palm", Node = { Col = 2, Row = 1 },
		Description = "A focused palm strike that blasts an enemy away.",
	},
	cyclone_kick = {
		Name = "Cyclone Kick", Path = "Fist", Kind = "Area", Level = 6, Cost = 1,
		Energy = 22, Cooldown = 7, Scaling = "Attack", Damage = 2.1,
		Radius = 12, Offset = 0, Delay = 0.1, Ticks = 1,
		Status = { Knockback = 45 },
		Color = C(255, 220, 140), Pose = "Spin", Node = { Col = 1, Row = 2 }, Requires = { "palm_strike" },
		Description = "A spinning kick that knocks back everything around you.",
	},
	dragon_rush = {
		Name = "Dragon Rush", Path = "Fist", Kind = "Dash", Level = 10, Cost = 1,
		Energy = 22, Cooldown = 7, Scaling = "Attack", Damage = 2.4,
		Distance = 30, Width = 7,
		Status = { Stun = 0.8 },
		Color = C(255, 180, 60), Pose = "Thrust", Node = { Col = 3, Row = 2 }, Requires = { "palm_strike" },
		Description = "Charge forward like a dragon, stunning enemies in your path.",
	},
	iron_body = {
		Name = "Iron Body", Path = "Fist", Kind = "Buff", Level = 16, Cost = 2,
		Energy = 30, Cooldown = 24, Duration = 8,
		Stats = { DamageReduction = 0.4, AttackMult = 0.15 },
		Color = C(255, 230, 150), Pose = "Focus", Node = { Col = 2, Row = 4 }, Requires = { "cyclone_kick", "dragon_rush" },
		Description = "Harden your body: 40% damage reduction and +15% attack for 8 seconds.",
	},
	heavenfall_fist = {
		Name = "Heavenfall Fist", Path = "Fist", Kind = "Leap", Level = 30, Cost = 3, Ultimate = true,
		Energy = 45, Cooldown = 40, Scaling = "Attack", Damage = 7.5,
		Distance = 28, Radius = 22,
		Status = { Knockup = 45, Stun = 1.4 },
		Color = C(255, 200, 60), Pose = "Ultimate", Node = { Col = 2, Row = 6 }, Requires = { "iron_body" },
		Description = "ULTIMATE. Leap into the sky and crash down with a fist that shakes the earth.",
	},
	iron_skin = {
		Name = "Iron Skin", Path = "Fist", Kind = "Passive", Level = 8, Cost = 1,
		Stats = { DamageReduction = 0.06, MaxHP = 80 }, Node = { Col = 1, Row = 3 }, Requires = { "cyclone_kick" },
		Color = C(255, 220, 140), Description = "+6% damage reduction and +80 max HP.",
	},
	tireless = {
		Name = "Tireless", Path = "Fist", Kind = "Passive", Level = 12, Cost = 1,
		Stats = { MaxStamina = 40, MoveSpeed = 0.05 }, Node = { Col = 3, Row = 3 }, Requires = { "dragon_rush" },
		Color = C(255, 220, 140), Description = "+40 max Stamina and +5% move speed.",
	},
	inner_dragon = {
		Name = "Inner Dragon", Path = "Fist", Kind = "Passive", Level = 24, Cost = 2,
		Stats = { AttackMult = 0.12, Lifesteal = 0.02 }, Node = { Col = 3, Row = 5 }, Requires = { "iron_body" },
		Color = C(255, 220, 140), Description = "+12% attack damage and 2% lifesteal.",
	},

	---------------------------------------------------------------- SHADOW
	shadow_step = {
		Name = "Shadow Step", Path = "Shadow", Kind = "Dash", Level = 1, Cost = 1,
		Energy = 14, Cooldown = 5, Scaling = "Attack", Damage = 1.7,
		Distance = 24, Width = 6, IFrames = 0.4,
		Color = C(140, 70, 255), Pose = "Thrust", Node = { Col = 2, Row = 1 },
		Description = "Melt into shadow and reappear ahead, cutting through enemies. Brief invulnerability.",
	},
	umbral_daggers = {
		Name = "Umbral Daggers", Path = "Shadow", Kind = "Projectile", Level = 6, Cost = 1,
		Energy = 18, Cooldown = 5, Scaling = "Attack", Damage = 1.1,
		Speed = 140, Range = 90, Radius = 2, Count = 3, Spread = 14, Pierce = true,
		Status = { Weaken = { Amount = 0.2, Duration = 5 } },
		Color = C(120, 50, 220), Pose = "Throw", Node = { Col = 1, Row = 2 }, Requires = { "shadow_step" },
		Description = "Throw three piercing daggers that weaken enemies' attacks.",
	},
	night_veil = {
		Name = "Night Veil", Path = "Shadow", Kind = "Buff", Level = 12, Cost = 1,
		Energy = 25, Cooldown = 22, Duration = 8,
		Stats = { CritChance = 0.25, MoveSpeed = 0.2 },
		Color = C(90, 40, 170), Pose = "Focus", Node = { Col = 3, Row = 2 }, Requires = { "shadow_step" },
		Description = "Shroud yourself in night: +25% crit chance and +20% move speed for 8 seconds.",
	},
	soul_rend = {
		Name = "Soul Rend", Path = "Shadow", Kind = "Cone", Level = 18, Cost = 2,
		Energy = 30, Cooldown = 10, Scaling = "Attack", Damage = 3.4,
		Length = 12, Width = 10,
		Status = { Lifesteal = 0.35 },
		Color = C(170, 60, 255), Pose = "Slash", Node = { Col = 2, Row = 4 }, Requires = { "umbral_daggers", "night_veil" },
		Description = "Tear at your enemies' souls, healing for 35% of the damage dealt.",
	},
	eclipse_domain = {
		Name = "Eclipse Domain", Path = "Shadow", Kind = "Area", Level = 30, Cost = 3, Ultimate = true,
		Energy = 50, Cooldown = 45, Scaling = "Attack", Damage = 1.1,
		Radius = 28, Offset = 0, Delay = 0.4, Ticks = 10, TickInterval = 0.4,
		Status = { Weaken = { Amount = 0.35, Duration = 6 }, Slow = { Amount = 0.4, Duration = 3 } },
		Color = C(110, 20, 200), Pose = "Ultimate", Node = { Col = 2, Row = 6 }, Requires = { "soul_rend" },
		Description = "ULTIMATE. Summon a miniature eclipse that devours everything nearby.",
	},
	assassin_instinct = {
		Name = "Assassin's Instinct", Path = "Shadow", Kind = "Passive", Level = 8, Cost = 1,
		Stats = { CritChance = 0.04, CritDamage = 0.15 }, Node = { Col = 1, Row = 3 }, Requires = { "umbral_daggers" },
		Color = C(160, 100, 255), Description = "+4% crit chance and +15% crit damage.",
	},
	blood_pact = {
		Name = "Blood Pact", Path = "Shadow", Kind = "Passive", Level = 14, Cost = 1,
		Stats = { Lifesteal = 0.03 }, Node = { Col = 3, Row = 3 }, Requires = { "night_veil" },
		Color = C(160, 100, 255), Description = "3% lifesteal on all damage.",
	},
	umbral_mastery = {
		Name = "Umbral Mastery", Path = "Shadow", Kind = "Passive", Level = 24, Cost = 2,
		Stats = { AttackMult = 0.08, CooldownReduction = 0.08 }, Node = { Col = 3, Row = 5 }, Requires = { "soul_rend" },
		Color = C(160, 100, 255), Description = "+8% attack damage and -8% cooldowns.",
	},

	---------------------------------------------------------------- AETHER
	aether_orb = {
		Name = "Aether Orb", Path = "Aether", Kind = "Projectile", Level = 1, Cost = 1,
		Energy = 16, Cooldown = 3, Scaling = "Ability", Damage = 1.9,
		Speed = 65, Range = 100, Radius = 3.5, Count = 1, Spread = 0, Explode = 10,
		Color = C(90, 230, 255), Pose = "Cast", Node = { Col = 2, Row = 1 },
		Description = "Launch a slow orb of pure aether that detonates on impact.",
	},
	kinetic_burst = {
		Name = "Kinetic Burst", Path = "Aether", Kind = "Area", Level = 6, Cost = 1,
		Energy = 22, Cooldown = 8, Scaling = "Ability", Damage = 1.9,
		Radius = 14, Offset = 0, Delay = 0.05, Ticks = 1,
		Status = { Knockback = 60 },
		Color = C(120, 240, 255), Pose = "Slam", Node = { Col = 1, Row = 2 }, Requires = { "aether_orb" },
		Description = "Release a shockwave that hurls enemies away from you.",
	},
	radiant_beam = {
		Name = "Radiant Beam", Path = "Aether", Kind = "Beam", Level = 12, Cost = 2,
		Energy = 32, Cooldown = 9, Scaling = "Ability", Damage = 3.3,
		Length = 75, Width = 6, Delay = 0.35,
		Color = C(170, 250, 255), Pose = "Thrust", Node = { Col = 3, Row = 2 }, Requires = { "aether_orb" },
		Description = "Fire a concentrated beam of aether across a long distance.",
	},
	restoration_field = {
		Name = "Restoration Field", Path = "Aether", Kind = "Heal", Level = 16, Cost = 2,
		Energy = 35, Cooldown = 20, Amount = 0.35, Radius = 30,
		Color = C(120, 255, 180), Pose = "Focus", Node = { Col = 2, Row = 4 }, Requires = { "kinetic_burst", "radiant_beam" },
		Description = "Heal yourself and every ally within 30 studs for 35% of max HP.",
	},
	supernova = {
		Name = "Supernova", Path = "Aether", Kind = "Area", Level = 30, Cost = 3, Ultimate = true,
		Energy = 55, Cooldown = 45, Scaling = "Ability", Damage = 9.0,
		Radius = 32, Offset = 0, Delay = 1.0, Ticks = 1,
		Status = { Knockback = 70, Stun = 1.5 },
		Color = C(150, 250, 255), Pose = "Ultimate", Node = { Col = 2, Row = 6 }, Requires = { "restoration_field" },
		Description = "ULTIMATE. Compress all your energy into a single star, then let it explode.",
	},
	aether_well = {
		Name = "Aether Well", Path = "Aether", Kind = "Passive", Level = 8, Cost = 1,
		Stats = { MaxEnergy = 50 }, Node = { Col = 1, Row = 3 }, Requires = { "kinetic_burst" },
		Color = C(120, 240, 255), Description = "+50 max Energy.",
	},
	overcharge = {
		Name = "Overcharge", Path = "Aether", Kind = "Passive", Level = 14, Cost = 1,
		Stats = { AbilityMult = 0.12 }, Node = { Col = 3, Row = 3 }, Requires = { "radiant_beam" },
		Color = C(120, 240, 255), Description = "+12% ability damage.",
	},
	lifebloom = {
		Name = "Lifebloom", Path = "Aether", Kind = "Passive", Level = 24, Cost = 2,
		Stats = { MaxHP = 200, DamageReduction = 0.05 }, Node = { Col = 3, Row = 5 }, Requires = { "restoration_field" },
		Color = C(120, 240, 255), Description = "+200 max HP and +5% damage reduction.",
	},
}

for id, def in pairs(list) do
	def.Id = id
end

Abilities.List = list
Abilities.StartingAbility = "rising_slash"
Abilities.HotbarSize = 4

function Abilities.Get(id)
	return list[id]
end

function Abilities.ForPath(pathId)
	local result = {}
	for _, def in pairs(list) do
		if def.Path == pathId then
			table.insert(result, def)
		end
	end
	table.sort(result, function(a, b)
		if a.Node.Row == b.Node.Row then
			return a.Node.Col < b.Node.Col
		end
		return a.Node.Row < b.Node.Row
	end)
	return result
end

-- Returns (ok, reason) for whether a node can be unlocked by this profile
function Abilities.CanUnlock(profile, id)
	local def = list[id]
	if not def then
		return false, "Unknown skill"
	end
	if profile.abilities.unlocked[id] then
		return false, "Already unlocked"
	end
	if profile.level < def.Level then
		return false, "Requires level " .. def.Level
	end
	if profile.skillPoints < def.Cost then
		return false, "Not enough skill points"
	end
	if def.Requires then
		-- Any one prerequisite unlocks the branch (trees converge)
		local anyMet = false
		for _, req in ipairs(def.Requires) do
			if profile.abilities.unlocked[req] then
				anyMet = true
				break
			end
		end
		if not anyMet then
			return false, "Requires a connected skill"
		end
	end
	return true
end

return Abilities

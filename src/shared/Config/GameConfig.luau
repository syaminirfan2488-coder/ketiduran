--[[
	GameConfig
	Global tuning values for PROJECT ECLIPSE. Every gameplay number that is not
	specific to a single item / enemy / ability lives here so balance passes only
	touch one file.
]]

local GameConfig = {}

GameConfig.Version = "1.0.0"
GameConfig.MaxLevel = 100
GameConfig.StatPointsPerLevel = 3
GameConfig.SkillPointsPerLevel = 1
GameConfig.StartingGold = 75
GameConfig.StartingSkillPoints = 1
GameConfig.InventoryCapacity = 120
GameConfig.RespawnTime = 5
GameConfig.PvPEnabled = false

GameConfig.Movement = {
	WalkSpeed = 16,
	SprintSpeed = 26,
	BlockSpeed = 7,
	DodgeDistance = 22,
	DodgeDuration = 0.28,
	DodgeCooldown = 0.55,
	IFrameDuration = 0.36, -- server-side invulnerability window (includes a little latency slack)
	PerfectDodgeWindow = 0.22, -- a hit negated during the first X seconds of a dodge is "perfect"
}

GameConfig.Stamina = {
	Base = 100,
	PerAgility = 3,
	Regen = 30, -- per second
	RegenDelay = 0.9, -- seconds after spending before regen resumes
	SprintDrain = 12, -- per second
	DodgeCost = 22,
	HeavyCost = 12,
	BlockDrainPerDamage = 0.55, -- stamina lost per point of damage blocked (before mitigation)
	MinBlockDrain = 4,
	GuardBreakStun = 1.2,
}

GameConfig.Energy = {
	Base = 100,
	PerSpirit = 5,
	Regen = 5, -- per second
	RegenPerSpirit = 0.06,
	GainOnHit = 1.5, -- energy gained per landed basic attack
}

GameConfig.Health = {
	OutOfCombatDelay = 6, -- seconds without combat before regen starts
	OutOfCombatRegen = 0.04, -- fraction of max HP per second
	InCombatRegen = 0.002,
	CombatTagDuration = 6,
}

GameConfig.Ultimate = {
	Max = 100,
	GainPerBasicHit = 1.2,
	GainPerAbilityHit = 2,
	GainOnPerfectDodge = 12,
	GainOnParry = 10,
	GainOnDamageTaken = 0.15, -- per percent of max HP taken
}

GameConfig.Combat = {
	ComboResetTime = 0.95,
	ComboLength = 4,
	ComboMultipliers = { 1.0, 1.08, 1.18, 1.65 },
	HeavyMultiplier = 2.1,
	HeavyCooldown = 1.1,
	AirMultiplier = 1.12,
	BaseCritChance = 0.05,
	BaseCritDamage = 1.5,
	DamageVariance = 0.08, -- +/- 8 %
	BlockReduction = 0.75, -- frontal damage reduction while blocking
	ParryWindow = 0.22, -- seconds after raising guard that count as a perfect block
	ParryStun = 1.6,
	AttackRateTolerance = 0.06, -- seconds of slack allowed for latency jitter
	MaxAttackReach = 14, -- hard cap on hitbox reach (anti-exploit)
	LightKnockback = 6,
	FinisherKnockback = 38,
	HeavyKnockback = 30,
	EnemyHitStun = 0.32,
	StunLockProtection = 3, -- consecutive hits before a normal enemy ignores hit-stun briefly
	DamageNumberRadius = 160, -- players further away do not receive damage-number packets
}

-- Weapon styles change how basic attacks feel. Every weapon has a style.
GameConfig.WeaponStyles = {
	Sword = { Interval = 0.32, Range = 7.5, Width = 7, DamageMult = 1.0, CritBonus = 0, Trail = true },
	Katana = { Interval = 0.27, Range = 7.5, Width = 6, DamageMult = 0.9, CritBonus = 0.05, Trail = true },
	Greatsword = { Interval = 0.44, Range = 9, Width = 9, DamageMult = 1.32, CritBonus = 0, Trail = true },
	Spear = { Interval = 0.34, Range = 10.5, Width = 5, DamageMult = 1.02, CritBonus = 0.02, Trail = true },
	Gauntlet = { Interval = 0.24, Range = 6, Width = 6, DamageMult = 0.82, CritBonus = 0.03, Trail = false },
	Staff = { Interval = 0.36, Range = 8, Width = 7, DamageMult = 0.88, CritBonus = 0, Trail = true, AbilityBonus = 0.1 },
	Fists = { Interval = 0.3, Range = 6, Width = 6, DamageMult = 0.7, CritBonus = 0, Trail = false },
}

GameConfig.Party = {
	MaxSize = 4,
	ShareRadius = 220, -- members within this distance share kill credit
	XPBonusPerMember = 0.08,
	InviteTimeout = 30,
}

GameConfig.Data = {
	StoreName = "ProjectEclipse_PlayerData_v1",
	SchemaVersion = 1,
	AutosaveInterval = 120,
	MaxRetries = 5,
	SessionLockStale = 600, -- seconds before another server's lock is considered abandoned
	LockWaitAttempts = 4,
}

GameConfig.Enemies = {
	ActiveThinkInterval = 0.15,
	IdleThinkInterval = 0.6,
	DormantThinkInterval = 2.0,
	SpawnerActivationRadius = 340, -- spawners only populate when a player is this close
	SpawnerDespawnDelay = 45,
	DormantRadius = 260,
	LeashRadius = 130,
	PathRecomputeInterval = 1.2,
	MaxCorpseTime = 2.5,
}

GameConfig.Tiers = {
	Normal = { HP = 1.0, Damage = 1.0, XP = 1.0, Gold = 1.0, Poise = 0, Color = Color3.fromRGB(230, 230, 230), Respawn = 24 },
	Veteran = { HP = 2.7, Damage = 1.3, XP = 2.6, Gold = 2.6, Poise = 60, Color = Color3.fromRGB(90, 200, 255), Respawn = 55 },
	Elite = { HP = 6.0, Damage = 1.6, XP = 6.5, Gold = 7.0, Poise = 140, Color = Color3.fromRGB(255, 170, 40), Respawn = 120 },
	Boss = { HP = 34, Damage = 1.9, XP = 40, Gold = 45, Poise = 600, Color = Color3.fromRGB(255, 60, 80), Respawn = 240 },
}

GameConfig.Bosses = {
	PlayerHPScaling = 0.65, -- +65 % boss HP per extra participant
	ResetDelay = 15, -- seconds with no players in arena before the boss resets
	EnrageDamageMult = 1.35,
	EnrageSpeedMult = 1.2,
	ContributionThreshold = 0.03, -- 3 % of boss HP dealt to qualify for loot
	IntroDuration = 3.2,
}

GameConfig.Shop = {
	SellRatio = 0.3,
	EnhanceMax = 10,
	EnhanceStatPerLevel = 0.08,
}

GameConfig.Daily = {
	Count = 3,
}

-- Default Roblox-owned R15 animations (always available to every experience).
GameConfig.Animations = {
	Idle = "rbxassetid://507766388",
	Walk = "rbxassetid://507777826",
	Run = "rbxassetid://507767714",
	Jump = "rbxassetid://507765000",
	Fall = "rbxassetid://507767968",
}

return GameConfig

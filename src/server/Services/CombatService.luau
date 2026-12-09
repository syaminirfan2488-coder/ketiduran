--[[
	CombatService
	Server-authoritative combat.

	Player -> enemy
	  The client sends RequestAttack("Light" | "Heavy", aimDirection). The
	  server enforces attack intervals (per weapon style), stamina costs and
	  combo state, builds the hitbox from the SERVER's view of the character,
	  checks line of sight, rolls crits and applies damage. Clients never send
	  damage numbers or targets.

	Enemy -> player
	  DamagePlayer() applies, in order: dodge i-frames (perfect dodge reward),
	  parry (perfect block), frontal block with stamina drain and guard break,
	  defense mitigation and damage reduction, then knockback.

	Combo system: Light x4 (4th is a finisher with knockback). A Heavy right
	after the 3rd light hit becomes a Launcher (knock-up). Attacks while
	airborne become aerial strikes (bonus damage).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Util.Formulas)
local Remotes = require(Shared.Remotes)

local Server = script.Parent.Parent
local Spatial = require(Server.Util.Spatial)
local RateLimiter = require(Server.Util.RateLimiter)

local CombatService = {}

local S = nil
local rng = Random.new()
local COMBAT = GameConfig.Combat

---------------------------------------------------------------------------
-- Feedback
---------------------------------------------------------------------------
function CombatService.SendDamageNumber(position, amount, crit, kind, exclude)
	local remote = Remotes.Get("DamageFX")
	local payload = { p = position, n = math.floor(amount), c = crit == true, k = kind }
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= exclude then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - position).Magnitude <= COMBAT.DamageNumberRadius then
				remote:FireClient(player, payload)
			end
		end
	end
end

local function broadcastCombat(payload, exclude)
	local remote = Remotes.Get("CombatFX")
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= exclude then
			remote:FireClient(player, payload)
		end
	end
end
CombatService.BroadcastCombat = broadcastCombat

---------------------------------------------------------------------------
-- Player -> Enemy
---------------------------------------------------------------------------
--[[
	info:
		Kind ("Light" | "Heavy" | "Finisher" | "Launcher" | "Ability"),
		Scaling ("Attack" | "Ability"), CritBonus, Knockback, Knockup,
		Status (ability statuses), Poise, GuardBreak, Stagger, Element,
		Lifesteal (extra fraction), UltGain
	Returns damage dealt.
]]
function CombatService.DamageEnemy(player, enemy, mult, info)
	local stats = S.PlayerService.GetStats(player)
	local _, _, root = S.PlayerService.GetCharacter(player)
	if not stats or not root or not enemy:IsAlive() then
		return 0
	end
	info = info or {}
	local scale
	if info.Scaling == "Ability" then
		scale = stats.AbilityPower * (1 + stats.AbilityMult)
		local style = GameConfig.WeaponStyles[S.PlayerService.GetWeaponStyle(player)]
		if style and style.AbilityBonus then
			scale *= 1 + style.AbilityBonus
		end
	else
		scale = stats.Attack * (1 + stats.AttackMult)
	end
	local variance = 1 + rng:NextNumber(-COMBAT.DamageVariance, COMBAT.DamageVariance)
	local crit = rng:NextNumber() < (stats.CritChance + (info.CritBonus or 0))
	local raw = scale * mult * variance * (crit and stats.CritDamage or 1)
	local amount = raw * Formulas.Mitigation(enemy.Defense, enemy.Level)

	local dealt, killed = enemy:TakeDamage(amount, player, {
		Kind = info.Kind,
		Poise = info.Poise,
		GuardBreak = info.GuardBreak,
		Stagger = info.Stagger,
		FromPosition = root.Position,
	})
	if dealt <= 0 then
		return 0
	end

	-- Lifesteal
	local lifesteal = stats.Lifesteal + (info.Lifesteal or 0)
	if lifesteal > 0 then
		S.PlayerService.Heal(player, dealt * lifesteal)
	end

	-- Physics reactions
	if not killed then
		if info.Knockup and info.Knockup > 0 then
			enemy:Knockback(root.Position, 4, info.Knockup)
		elseif info.Knockback and info.Knockback > 0 then
			enemy:Knockback(root.Position, info.Knockback, info.Knockback * 0.25)
		end
	end

	-- Status effects from abilities
	local status = info.Status
	if status and not killed then
		if status.Burn then
			enemy:ApplyStatus("Burn", { Duration = status.Burn.Duration, DPS = scale * status.Burn.Mult, Source = player })
		end
		if status.Slow then
			enemy:ApplyStatus("Slow", { Duration = status.Slow.Duration, Amount = status.Slow.Amount })
		end
		if status.Weaken then
			enemy:ApplyStatus("Weaken", { Duration = status.Weaken.Duration, Amount = status.Weaken.Amount })
		end
		if status.Stun and not enemy.IsBoss and enemy.Tier ~= "Elite" then
			enemy:Stun(status.Stun)
		elseif status.Stun then
			enemy:_damagePoise(status.Stun * 20, enemy.IsBoss and 2.6 or 1.8)
		end
	end

	CombatService.SendDamageNumber(enemy:GetPosition() + Vector3.new(0, 2, 0), dealt, crit, info.Element or info.Kind)
	S.PlayerService.TagCombat(player)
	S.PlayerService.AddUlt(player, info.UltGain or GameConfig.Ultimate.GainPerBasicHit)
	return dealt
end

local function onAttack(player, kind, aim)
	if kind ~= "Light" and kind ~= "Heavy" then
		return
	end
	if not RateLimiter.Check(player, "Attack", 14, 14) then
		return
	end
	local state = S.PlayerService.GetState(player)
	local _, humanoid, root = S.PlayerService.GetCharacter(player)
	if not state or not root or state.blocking or S.PlayerService.IsStunned(player) then
		return
	end
	local style = GameConfig.WeaponStyles[S.PlayerService.GetWeaponStyle(player)] or GameConfig.WeaponStyles.Fists
	local now = os.clock()
	local tolerance = COMBAT.AttackRateTolerance

	local mult, attackKind, combo
	local knockback, knockup, guardBreak, stagger = COMBAT.LightKnockback, nil, false, false
	if kind == "Light" then
		if now - state.lastLight < style.Interval - tolerance then
			return
		end
		if now - state.lastLight > COMBAT.ComboResetTime then
			state.combo = 1
		else
			state.combo = state.combo % COMBAT.ComboLength + 1
		end
		state.lastLight = now
		combo = state.combo
		mult = COMBAT.ComboMultipliers[combo]
		attackKind = combo == COMBAT.ComboLength and "Finisher" or "Light"
		if attackKind == "Finisher" then
			knockback = COMBAT.FinisherKnockback
			stagger = true
		end
	else
		if now - state.lastHeavy < COMBAT.HeavyCooldown - tolerance then
			return
		end
		if not S.PlayerService.SpendStamina(player, GameConfig.Stamina.HeavyCost) then
			return
		end
		local launcher = state.combo == 3 and now - state.lastLight < COMBAT.ComboResetTime
		state.lastHeavy = now
		state.combo = 0
		combo = 0
		mult = COMBAT.HeavyMultiplier
		attackKind = launcher and "Launcher" or "Heavy"
		guardBreak = true
		stagger = true
		knockback = COMBAT.HeavyKnockback
		if launcher then
			knockup = 42
			knockback = 0
		end
	end

	local airborne = humanoid.FloorMaterial == Enum.Material.Air
	if airborne then
		mult *= COMBAT.AirMultiplier
	end

	local dir = Spatial.FlatUnit(aim, root.CFrame.LookVector)
	local reach = math.min(style.Range, COMBAT.MaxAttackReach)
	local origin = root.Position
	local boxCF = CFrame.lookAt(origin, origin + dir) * CFrame.new(0, airborne and -1.5 or 0, -reach / 2)
	local boxSize = Vector3.new(style.Width, airborne and 11 or 7.5, reach)
	local targets = Spatial.EnemiesInBox(boxCF, boxSize, origin)

	local hits = 0
	for _, enemy in ipairs(targets) do
		local dealt = CombatService.DamageEnemy(player, enemy, mult * style.DamageMult, {
			Kind = attackKind,
			Scaling = "Attack",
			CritBonus = style.CritBonus,
			Knockback = knockback,
			Knockup = knockup,
			GuardBreak = guardBreak,
			Stagger = stagger,
		})
		if dealt > 0 then
			hits += 1
		end
	end
	if hits > 0 then
		S.PlayerService.AddEnergy(player, GameConfig.Energy.GainOnHit * math.min(hits, 3))
	end
	S.PlayerService.TagCombat(player)
	broadcastCombat({ k = attackKind, p = player, i = combo, air = airborne }, player)
end

---------------------------------------------------------------------------
-- Defensive actions
---------------------------------------------------------------------------
local function onDodge(player, direction)
	if not RateLimiter.Check(player, "Dodge", 4, 4) then
		return
	end
	local state = S.PlayerService.GetState(player)
	local _, _, root = S.PlayerService.GetCharacter(player)
	if not state or not root or S.PlayerService.IsStunned(player) then
		return
	end
	local now = os.clock()
	if now - state.lastDodge < GameConfig.Movement.DodgeCooldown - COMBAT.AttackRateTolerance then
		return
	end
	if not S.PlayerService.SpendStamina(player, GameConfig.Stamina.DodgeCost) then
		return
	end
	state.lastDodge = now
	state.dodgeStart = now
	state.dodgeUntil = now + GameConfig.Movement.IFrameDuration
	state.perfectAwarded = false
	if state.blocking then
		state.blocking = false
		player:SetAttribute("Blocking", false)
		S.PlayerService.ApplyMovement(player)
	end
	broadcastCombat({ k = "Dodge", p = player }, player)
end

local function onBlock(player, enabled)
	if not RateLimiter.Check(player, "Block", 10, 10) then
		return
	end
	local state = S.PlayerService.GetState(player)
	if not state then
		return
	end
	local want = enabled == true and S.PlayerService.IsAlive(player) and not S.PlayerService.IsStunned(player) and state.stamina > 1
	if want and not state.blocking then
		state.blockStart = os.clock()
		state.sprinting = false
	end
	state.blocking = want
	player:SetAttribute("Blocking", want)
	S.PlayerService.ApplyMovement(player)
end

---------------------------------------------------------------------------
-- Enemy -> Player
---------------------------------------------------------------------------
--[[
	info: Source (enemy), FromPosition, Kind, Knockback, Unblockable
	Returns the damage actually taken.
]]
function CombatService.DamagePlayer(player, amount, info)
	local state = S.PlayerService.GetState(player)
	local _, humanoid, root = S.PlayerService.GetCharacter(player)
	if not state or not humanoid or not root then
		return 0
	end
	info = info or {}
	local now = os.clock()
	local source = info.Source

	-- 1. Dodge i-frames
	if now < state.dodgeUntil or now < (state.iframesUntil or 0) then
		if now - state.dodgeStart <= GameConfig.Movement.PerfectDodgeWindow and not state.perfectAwarded then
			state.perfectAwarded = true
			S.PlayerService.AddEnergy(player, 15)
			S.PlayerService.AddUlt(player, GameConfig.Ultimate.GainOnPerfectDodge)
			Remotes.Get("PerfectDodge"):FireClient(player)
		end
		CombatService.SendDamageNumber(root.Position + Vector3.new(0, 3, 0), 0, false, "Dodge")
		return 0
	end

	-- 2. Block / parry (frontal only)
	local blocked = false
	if state.blocking and not info.Unblockable then
		local frontal = true
		if info.FromPosition then
			local toSource = (info.FromPosition - root.Position) * Vector3.new(1, 0, 1)
			if toSource.Magnitude > 0.5 then
				frontal = root.CFrame.LookVector:Dot(toSource.Unit) > 0.1
			end
		end
		if frontal then
			if now - state.blockStart <= COMBAT.ParryWindow then
				-- Perfect block: negate and punish
				if source and source.IsAlive and source:IsAlive() then
					if source.IsBoss or source.Tier == "Elite" then
						source:_damagePoise(45, source.IsBoss and 2.6 or 1.8)
					else
						source:Stun(COMBAT.ParryStun)
					end
				end
				S.PlayerService.AddUlt(player, GameConfig.Ultimate.GainOnParry)
				S.PlayerService.AddEnergy(player, 10)
				broadcastCombat({ k = "Parry", p = player })
				CombatService.SendDamageNumber(root.Position + Vector3.new(0, 3, 0), 0, false, "Parry")
				return 0
			end
			local drain = math.max(GameConfig.Stamina.MinBlockDrain, amount * GameConfig.Stamina.BlockDrainPerDamage)
			amount *= (1 - COMBAT.BlockReduction)
			blocked = true
			if S.PlayerService.DrainStamina(player, drain) <= 0 then
				-- Guard break
				state.blocking = false
				player:SetAttribute("Blocking", false)
				S.PlayerService.Stun(player, GameConfig.Stamina.GuardBreakStun)
				S.PlayerService.ApplyMovement(player)
				broadcastCombat({ k = "GuardBreak", p = player })
				blocked = false
			end
		end
	end

	-- 3. Mitigation
	local stats = S.PlayerService.GetStats(player)
	if stats then
		amount *= Formulas.Mitigation(stats.Defense, player:GetAttribute("Level") or 1) * (1 - stats.DamageReduction)
	end
	amount = math.max(1, math.floor(amount))
	humanoid:TakeDamage(amount)
	state.lastHitTaken = now
	S.PlayerService.TagCombat(player)
	if humanoid.MaxHealth > 0 then
		S.PlayerService.AddUlt(player, (amount / humanoid.MaxHealth) * 100 * GameConfig.Ultimate.GainOnDamageTaken)
	end
	CombatService.SendDamageNumber(root.Position + Vector3.new(0, 3, 0), amount, false, blocked and "Blocked" or "Player")

	-- 4. Knockback (client owns its character's physics, so ask it to apply)
	if info.Knockback and info.Knockback > 0 and not blocked and info.FromPosition then
		local away = (root.Position - info.FromPosition) * Vector3.new(1, 0, 1)
		if away.Magnitude > 0.1 then
			local velocity = away.Unit * info.Knockback + Vector3.new(0, info.Knockback * 0.35, 0)
			Remotes.Get("Knockback"):FireClient(player, velocity, blocked)
		end
	end
	return amount
end

function CombatService.Init(registry)
	S = registry
end

function CombatService.Start()
	Remotes.Get("RequestAttack").OnServerEvent:Connect(onAttack)
	Remotes.Get("RequestDodge").OnServerEvent:Connect(onDodge)
	Remotes.Get("SetBlock").OnServerEvent:Connect(onBlock)
end

return CombatService

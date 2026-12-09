--[[
	Enemy
	One live enemy (regular or boss). Owns the model, health, statuses,
	hit-stun / poise / guard rules and damage bookkeeping. Decision making lives
	in Brain.luau (regular enemies) and BossBrain.luau (bosses).

	Health is stored on the Humanoid so it replicates instantly to every client
	(health bars read Humanoid.Health directly).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Util.Formulas)

local ModelFactory = require(script.Parent.ModelFactory)

local Enemy = {}
Enemy.__index = Enemy

local nextId = 0

--[[
	opts:
		Level, Tier, IsBoss, HPMult, Spawner, Home (Vector3), Minion (bool)
]]
function Enemy.new(def, opts)
	opts = opts or {}
	nextId += 1
	local self = setmetatable({}, Enemy)
	self.Id = nextId
	self.Def = def
	self.Level = opts.Level or def.Level
	self.Tier = opts.Tier or def.Tier
	self.IsBoss = opts.IsBoss == true
	self.Spawner = opts.Spawner
	self.Home = opts.Home
	self.Minion = opts.Minion == true
	self.Summoner = opts.Summoner

	local stats = Formulas.EnemyStats(self.Level, self.Tier, (opts.HPMult or 1) * (def.HPMult or 1))
	self.BaseMaxHP = stats.MaxHP
	self.MaxHP = stats.MaxHP
	self.Damage = stats.Damage
	self.Defense = stats.Defense
	self.MaxPoise = stats.Poise
	self.Poise = stats.Poise
	self.BaseSpeed = def.Speed or 15

	-- runtime state
	self.Dead = false
	self.Busy = false
	self.Interrupted = false
	self.Target = nil
	self.LastAttacker = nil
	self.LastDamagedAt = 0
	self.StunnedUntil = 0
	self.SuperArmorUntil = 0
	self.RecentHits = 0
	self.RecentHitWindow = 0
	self.GuardUntil = 0
	self.GuardReduction = 0
	self.Cooldowns = {}
	self.NextAttackAt = 0
	self.NextThink = 0
	self.NextPatrol = 0
	self.Contributions = {}
	self.Statuses = {} -- name -> {Until, ...}
	self.Minions = {}
	self.Path = nil
	self.PathIndex = 0
	self.LastPathTime = 0
	self.LastProgressPos = nil
	self.LastProgressTime = 0
	self.DamageMult = 1
	self.SpeedMult = 1
	return self
end

function Enemy:Spawn(cframe, parent)
	local def = self.Def
	local model = ModelFactory.Build(def.Id, def.Name, def.Body, def.Look, def.Look.Scale)
	self.Model = model
	self.Humanoid = model:FindFirstChildOfClass("Humanoid")
	self.Root = model:FindFirstChild("HumanoidRootPart")

	model:SetAttribute("EnemyId", def.Id)
	model:SetAttribute("DisplayName", def.Name)
	model:SetAttribute("Level", self.Level)
	model:SetAttribute("Tier", self.Tier)
	model:SetAttribute("IsBoss", self.IsBoss)
	model:SetAttribute("Body", def.Body)
	model:SetAttribute("UID", self.Id)

	self.Humanoid.MaxHealth = self.MaxHP
	self.Humanoid.Health = self.MaxHP
	self.Humanoid.WalkSpeed = self.BaseSpeed
	model:PivotTo(cframe)
	model.Parent = parent
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and not part.Anchored then
			pcall(function()
				part:SetNetworkOwner(nil)
			end)
		end
	end
	self.Home = self.Home or cframe.Position
	self:_loadAnimations()
	return model
end

function Enemy:_loadAnimations()
	if self.Def.Body ~= "Humanoid" then
		return
	end
	local animator = self.Humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local anims = GameConfig.Animations
	local tracks = {}
	for _, name in ipairs({ "Idle", "Walk", "Run" }) do
		local ok, track = pcall(function()
			local animation = Instance.new("Animation")
			animation.AnimationId = anims[name]
			return animator:LoadAnimation(animation)
		end)
		if ok and track then
			track.Looped = true
			tracks[name] = track
		end
	end
	self.Tracks = tracks
	if tracks.Idle then
		tracks.Idle:Play(0.2)
	end
	self.Humanoid.Running:Connect(function(speed)
		if self.Dead or not self.Tracks then
			return
		end
		local moving = speed > 1
		local runTrack = self.Tracks.Run or self.Tracks.Walk
		if moving then
			if runTrack and not runTrack.IsPlaying then
				runTrack:Play(0.15)
			end
			if runTrack then
				runTrack:AdjustSpeed(math.clamp(speed / 16, 0.6, 1.6))
			end
		elseif runTrack and runTrack.IsPlaying then
			runTrack:Stop(0.2)
		end
	end)
end

---------------------------------------------------------------------------
-- Queries
---------------------------------------------------------------------------
function Enemy:IsAlive()
	return not self.Dead and self.Humanoid ~= nil and self.Humanoid.Health > 0 and self.Model.Parent ~= nil
end

function Enemy:GetPosition()
	return self.Root and self.Root.Position or Vector3.zero
end

function Enemy:GetHealthFraction()
	return self.Humanoid.Health / self.Humanoid.MaxHealth
end

function Enemy:IsStunned()
	return os.clock() < self.StunnedUntil
end

function Enemy:GetRadius()
	if not self.Root then
		return 2
	end
	local size = self.Root.Size
	return math.max(size.X, size.Z) / 2
end

---------------------------------------------------------------------------
-- Movement helpers
---------------------------------------------------------------------------
function Enemy:MoveTo(position)
	if self.Dead or not self.Humanoid then
		return
	end
	self.Humanoid:MoveTo(position)
end

function Enemy:Stop()
	if self.Humanoid and self.Root then
		self.Humanoid:MoveTo(self.Root.Position)
	end
end

function Enemy:Face(position)
	if not self.Root or self.Dead then
		return
	end
	local pos = self.Root.Position
	local flat = Vector3.new(position.X, pos.Y, position.Z)
	if (flat - pos).Magnitude < 0.1 then
		return
	end
	self.Root.CFrame = CFrame.lookAt(pos, flat)
end

function Enemy:UpdateSpeed()
	if not self.Humanoid or self.Dead then
		return
	end
	local slow = self.Statuses.Slow
	local mult = self.SpeedMult
	if slow and slow.Until > os.clock() then
		mult *= (1 - slow.Amount)
	end
	if self:IsStunned() then
		mult = 0
	end
	self.Humanoid.WalkSpeed = self.BaseSpeed * mult
end

---------------------------------------------------------------------------
-- Damage intake
---------------------------------------------------------------------------
--[[
	info:
		Kind         "Light" | "Heavy" | "Finisher" | "Ability" | "Status"
		Poise        poise damage (defaults by kind)
		GuardBreak   bypasses guard and staggers guarding enemies
		Stagger      forces hit-stun on Normal/Veteran enemies
		FromPosition attacker position (for guard facing / knockback)
	Returns finalDamage, killed
]]
function Enemy:TakeDamage(amount, attacker, info)
	if not self:IsAlive() or self.Invulnerable then
		return 0, false
	end
	info = info or {}
	local now = os.clock()

	-- Guard stance: frontal damage heavily reduced unless guard-broken
	if now < self.GuardUntil and info.FromPosition and info.Kind ~= "Status" then
		local toAttacker = (info.FromPosition - self.Root.Position) * Vector3.new(1, 0, 1)
		local facing = self.Root.CFrame.LookVector
		if toAttacker.Magnitude > 0.1 and facing:Dot(toAttacker.Unit) > 0.2 then
			if info.GuardBreak then
				self.GuardUntil = 0
				self:Stun(1.4)
				self:Broadcast("GuardBreak")
			else
				amount *= (1 - self.GuardReduction)
				self:Broadcast("Blocked")
			end
		end
	end

	-- Statuses that amplify damage taken
	amount = math.max(1, math.floor(amount))
	local humanoid = self.Humanoid
	local before = humanoid.Health
	humanoid.Health = math.max(0, before - amount)
	local dealt = before - humanoid.Health

	if attacker then
		self.Contributions[attacker] = (self.Contributions[attacker] or 0) + dealt
		self.LastAttacker = attacker
		self.LastDamagedAt = now
		if not self.Target then
			self.Target = attacker
		end
	end

	-- Hit reactions
	if info.Kind ~= "Status" then
		self:_hitReaction(info, now)
	end

	if humanoid.Health <= 0 then
		return dealt, true
	end
	return dealt, false
end

function Enemy:_hitReaction(info, now)
	local tier = self.Tier
	local kind = info.Kind or "Light"
	local poiseDamage = info.Poise or (kind == "Heavy" and 28 or kind == "Finisher" and 22 or kind == "Ability" and 18 or 9)

	if tier == "Normal" then
		-- Stun-lock protection: after N quick hits the enemy shrugs off hit-stun
		if now - self.RecentHitWindow > 2 then
			self.RecentHits = 0
		end
		self.RecentHitWindow = now
		self.RecentHits += 1
		if now < self.SuperArmorUntil then
			return
		end
		if self.RecentHits >= GameConfig.Combat.StunLockProtection + 1 then
			self.SuperArmorUntil = now + 1.6
			self.RecentHits = 0
			return
		end
		self:Stun(GameConfig.Combat.EnemyHitStun)
	elseif tier == "Veteran" then
		if info.Stagger or kind == "Heavy" or kind == "Finisher" then
			self:Stun(0.45)
		end
		self:_damagePoise(poiseDamage, 1.4)
	else
		-- Elite / Boss: only poise breaks interrupt them
		self:_damagePoise(poiseDamage, self.IsBoss and 2.6 or 1.8)
	end
end

function Enemy:_damagePoise(amount, staggerTime)
	if self.MaxPoise <= 0 then
		return
	end
	self.Poise -= amount
	if self.Poise <= 0 then
		self.Poise = self.MaxPoise
		self:Stun(staggerTime)
		self:Broadcast("Stagger")
	end
	if self.Model then
		self.Model:SetAttribute("Poise", math.max(0, self.Poise) / self.MaxPoise)
	end
end

function Enemy:Stun(duration)
	if self.Dead then
		return
	end
	local now = os.clock()
	if now + duration > self.StunnedUntil then
		self.StunnedUntil = now + duration
	end
	if self.Busy then
		self.Interrupted = true
	end
	self:Stop()
	self:UpdateSpeed()
	if self.Model then
		self.Model:SetAttribute("StunnedUntil", workspace:GetServerTimeNow() + duration)
	end
	task.delay(duration + 0.05, function()
		if not self.Dead then
			self:UpdateSpeed()
		end
	end)
end

function Enemy:Knockback(fromPosition, power, up)
	if self.Dead or not self.Root or self.IsBoss then
		return
	end
	if self.Tier == "Elite" then
		power *= 0.35
	elseif self.Tier == "Veteran" then
		power *= 0.6
	end
	local dir = (self.Root.Position - fromPosition) * Vector3.new(1, 0, 1)
	if dir.Magnitude < 0.05 then
		dir = -self.Root.CFrame.LookVector
	end
	local velocity = dir.Unit * power + Vector3.new(0, up or power * 0.3, 0)
	self.Root.AssemblyLinearVelocity = velocity
end

function Enemy:ApplyStatus(name, data)
	if self.Dead then
		return
	end
	local now = os.clock()
	if name == "Burn" then
		self.Statuses.Burn = { Until = now + data.Duration, DPS = data.DPS, Source = data.Source, NextTick = now + 0.5 }
	elseif name == "Slow" then
		self.Statuses.Slow = { Until = now + data.Duration, Amount = data.Amount }
		self:UpdateSpeed()
		task.delay(data.Duration + 0.05, function()
			self:UpdateSpeed()
		end)
	elseif name == "Weaken" then
		self.Statuses.Weaken = { Until = now + data.Duration, Amount = data.Amount }
	end
	if self.Model then
		self.Model:SetAttribute("Status_" .. name, workspace:GetServerTimeNow() + data.Duration)
	end
end

-- Outgoing damage multiplier (weaken / enrage)
function Enemy:OutgoingMultiplier()
	local mult = self.DamageMult
	local weaken = self.Statuses.Weaken
	if weaken and weaken.Until > os.clock() then
		mult *= (1 - weaken.Amount)
	end
	return mult
end

function Enemy:Heal(fraction)
	if not self:IsAlive() then
		return
	end
	local humanoid = self.Humanoid
	humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * fraction)
end

function Enemy:ResetHealth()
	if not self.Humanoid then
		return
	end
	self.Humanoid.Health = self.Humanoid.MaxHealth
	self.Contributions = {}
	self.Statuses = {}
	self.Poise = self.MaxPoise
end

-- Fire-and-forget visual event for clients near this enemy
function Enemy:Broadcast(action, payload)
	if self.OnBroadcast then
		self.OnBroadcast(self, action, payload)
	end
end

function Enemy:Destroy()
	self.Dead = true
	if self.Model then
		self.Model:Destroy()
	end
end

return Enemy

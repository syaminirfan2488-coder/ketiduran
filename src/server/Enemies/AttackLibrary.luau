--[[
	AttackLibrary
	Telegraphed attack primitives shared by enemies and bosses. Every attack:
	  1. Faces the target and broadcasts a telegraph (shape + windup) so
	     clients draw a warning on the ground and play the wind-up pose.
	  2. Waits the windup. If the enemy is stunned or dies meanwhile the attack
	     is cancelled (players can interrupt enemies).
	  3. Resolves hits on the SERVER using positions + line of sight, then
	     calls CombatService.DamagePlayer (which handles dodge/block/parry).

	Shapes sent to clients:
		{k = "circle", p = Vector3, r = radius}
		{k = "ring",   p = Vector3, ri = inner, ro = outer}
		{k = "rect",   cf = CFrame (centre, facing), w = width, l = length}
]]

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Spatial = require(script.Parent.Parent.Util.Spatial)

local AttackLibrary = {}

local S = nil
local projectiles = {}

function AttackLibrary.Init(registry)
	S = registry
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function targetRoot(player)
	local character = player and player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function flatDir(from, to, fallback)
	local d = (to - from) * Vector3.new(1, 0, 1)
	if d.Magnitude < 0.05 then
		return fallback
	end
	return d.Unit
end

-- Waits t seconds; returns false if the enemy died or was interrupted
local function windup(enemy, t)
	enemy.Interrupted = false
	local elapsed = 0
	while elapsed < t do
		local step = math.min(0.1, t - elapsed)
		task.wait(step)
		elapsed += step
		if enemy.Dead or enemy.Interrupted then
			enemy:Broadcast("Cancel")
			return false
		end
	end
	return true
end

local function damageFor(enemy, attack)
	return enemy.Damage * (attack.Damage or 1) * enemy:OutgoingMultiplier()
end

local function hitPlayer(enemy, player, amount, extra)
	local info = {
		Source = enemy,
		FromPosition = enemy:GetPosition(),
		Kind = extra and extra.Kind or "Melee",
		Knockback = extra and extra.Knockback,
		Unblockable = extra and extra.Unblockable,
	}
	S.CombatService.DamagePlayer(player, amount, info)
end

local function feetY(enemy)
	local root = enemy.Root
	local humanoid = enemy.Humanoid
	return root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
end

local function groundPoint(position, fallbackY)
	local y = Spatial.GroundY(position.X, position.Z, position.Y + 12, 60)
	return Vector3.new(position.X, y or fallbackY, position.Z)
end

local function playersInCircle(center, radius, heightTolerance)
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local root = targetRoot(player)
		if root then
			local offset = root.Position - center
			local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if flat <= radius + 1 and math.abs(offset.Y) <= (heightTolerance or 10) then
				if Spatial.HasLineOfSight(center + Vector3.new(0, 3, 0), root.Position) then
					table.insert(list, player)
				end
			end
		end
	end
	return list
end

---------------------------------------------------------------------------
-- Melee: a frontal swing
---------------------------------------------------------------------------
local function meleeHit(enemy, attack)
	local root = enemy.Root
	local look = root.CFrame.LookVector
	local reach = attack.Range + enemy:GetRadius() * 0.5
	local arc = attack.Arc or 0.3
	local hits = 0
	for _, player in ipairs(Players:GetPlayers()) do
		local pRoot = targetRoot(player)
		if pRoot then
			local offset = pRoot.Position - root.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local dist = flat.Magnitude
			if dist <= reach + 1.5 and math.abs(offset.Y) < 6 + enemy:GetRadius() then
				local inFront = dist < 2.5 or look:Dot(flat.Unit) >= arc
				if inFront and Spatial.HasLineOfSight(root.Position + Vector3.new(0, 1, 0), pRoot.Position) then
					hitPlayer(enemy, player, damageFor(enemy, attack), { Kind = "Melee", Knockback = attack.Knockback or 12 })
					hits += 1
				end
			end
		end
	end
	return hits
end

function AttackLibrary.Melee(enemy, attack, target)
	local tRoot = targetRoot(target)
	if tRoot then
		enemy:Face(tRoot.Position)
	end
	enemy:Stop()
	enemy:Broadcast("Anim", { n = "Swing", w = attack.Windup })
	if not windup(enemy, attack.Windup) then
		return
	end
	-- re-aim slightly at release so attacks track a little (fair but not 180-degree tracking)
	tRoot = targetRoot(target)
	if tRoot then
		local current = enemy.Root.CFrame.LookVector
		local desired = flatDir(enemy.Root.Position, tRoot.Position, current)
		if current:Dot(desired) > 0.6 then
			enemy:Face(tRoot.Position)
		end
	end
	enemy:Broadcast("Anim", { n = "Strike", w = 0.2 })
	meleeHit(enemy, attack)
	task.wait(0.25)
end

function AttackLibrary.Combo(enemy, attack, target)
	local tRoot = targetRoot(target)
	if tRoot then
		enemy:Face(tRoot.Position)
	end
	enemy:Stop()
	enemy:Broadcast("Anim", { n = "Swing", w = attack.Windup })
	if not windup(enemy, attack.Windup) then
		return
	end
	for i = 1, attack.Hits do
		if enemy.Dead or enemy.Interrupted then
			return
		end
		tRoot = targetRoot(target)
		if tRoot then
			enemy:Face(tRoot.Position)
			-- step into the swing
			local dir = enemy.Root.CFrame.LookVector
			local stepped = enemy.Root.Position + dir * 1.5
			if not Spatial.WorldRaycast(enemy.Root.Position, dir * 2.5) then
				enemy.Root.CFrame = CFrame.lookAt(stepped, stepped + dir)
			end
		end
		enemy:Broadcast("Anim", { n = (i % 2 == 0) and "StrikeAlt" or "Strike", w = 0.2 })
		meleeHit(enemy, attack)
		if i < attack.Hits then
			task.wait(attack.Interval)
		end
	end
	task.wait(0.35)
end

---------------------------------------------------------------------------
-- Dashes: Lunge (regular) and Charge (boss)
---------------------------------------------------------------------------
local function dashAttack(enemy, attack, target, isCharge)
	local root = enemy.Root
	local tRoot = targetRoot(target)
	local dir = tRoot and flatDir(root.Position, tRoot.Position, root.CFrame.LookVector) or root.CFrame.LookVector
	enemy:Face(root.Position + dir)
	enemy:Stop()

	-- Clamp the dash so it never passes through walls
	local distance = attack.Distance
	local hit = Spatial.WorldRaycast(root.Position, dir * distance)
	if hit then
		distance = math.max(0, (hit.Position - root.Position).Magnitude - enemy:GetRadius() - 1)
	end
	local startPos = root.Position
	local center = startPos + dir * (distance / 2)
	local y = feetY(enemy)
	local telegraphCF = CFrame.lookAt(Vector3.new(center.X, y, center.Z), Vector3.new(center.X, y, center.Z) + dir)
	enemy:Broadcast("Telegraph", {
		w = attack.Windup,
		shapes = { { k = "rect", cf = telegraphCF, w = attack.Width, l = distance + enemy:GetRadius() } },
	})
	enemy:Broadcast("Anim", { n = isCharge and "Roar" or "Crouch", w = attack.Windup })
	if not windup(enemy, attack.Windup) then
		return
	end

	enemy:Broadcast("Anim", { n = "Lunge", w = 0.3 })
	local steps = isCharge and 10 or 7
	local duration = isCharge and 0.45 or 0.25
	local damaged = {}
	local amount = damageFor(enemy, attack)
	for i = 1, steps do
		if enemy.Dead then
			return
		end
		local pos = startPos + dir * (distance * i / steps)
		root.CFrame = CFrame.lookAt(pos, pos + dir)
		enemy.Humanoid:MoveTo(pos)
		for _, player in ipairs(Players:GetPlayers()) do
			local pRoot = targetRoot(player)
			if pRoot and not damaged[player] then
				local offset = pRoot.Position - pos
				if Vector3.new(offset.X, 0, offset.Z).Magnitude <= attack.Width / 2 + enemy:GetRadius() and math.abs(offset.Y) < 8 then
					damaged[player] = true
					hitPlayer(enemy, player, amount, { Kind = "Dash", Knockback = isCharge and 55 or 30 })
				end
			end
		end
		task.wait(duration / steps)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	enemy:Stop()
	task.wait(isCharge and 0.6 or 0.35)
end

function AttackLibrary.Lunge(enemy, attack, target)
	dashAttack(enemy, attack, target, false)
end

function AttackLibrary.Charge(enemy, attack, target)
	dashAttack(enemy, attack, target, true)
end

---------------------------------------------------------------------------
-- Projectiles (server simulated, client rendered)
---------------------------------------------------------------------------
function AttackLibrary.Projectile(enemy, attack, target)
	local root = enemy.Root
	local tRoot = targetRoot(target)
	if tRoot then
		enemy:Face(tRoot.Position)
	end
	enemy:Stop()
	enemy:Broadcast("Anim", { n = "Cast", w = attack.Windup })
	if not windup(enemy, attack.Windup) then
		return
	end
	tRoot = targetRoot(target)
	local origin = root.Position + root.CFrame.LookVector * (enemy:GetRadius() + 1) + Vector3.new(0, 1, 0)
	local aimPoint = tRoot and tRoot.Position or (origin + root.CFrame.LookVector * 20)
	local baseDir = (aimPoint - origin)
	if baseDir.Magnitude < 0.1 then
		baseDir = root.CFrame.LookVector
	end
	baseDir = baseDir.Unit
	local count = attack.Count or 1
	local spread = math.rad(attack.Spread or 0)
	local amount = damageFor(enemy, attack)
	for i = 1, count do
		local angle = 0
		if count > 1 then
			angle = -spread / 2 + spread * (i - 1) / (count - 1)
		end
		local dir = (CFrame.fromAxisAngle(Vector3.yAxis, angle) * baseDir).Unit
		table.insert(projectiles, {
			Position = origin,
			Direction = dir,
			Speed = attack.Speed,
			Remaining = attack.Range,
			Radius = attack.Radius or 2,
			Damage = amount,
			Enemy = enemy,
		})
		enemy:Broadcast("Projectile", { o = origin, d = dir, sp = attack.Speed, r = attack.Range, rad = attack.Radius or 2, c = attack.Color })
	end
	task.wait(0.35)
end

local function stepProjectiles(dt)
	for i = #projectiles, 1, -1 do
		local p = projectiles[i]
		local step = math.min(p.Speed * dt, p.Remaining)
		local nextPos = p.Position + p.Direction * step
		local done = false
		local wallHit = Spatial.WorldRaycast(p.Position, p.Direction * step)
		if wallHit then
			nextPos = wallHit.Position
			done = true
		end
		for _, player in ipairs(Players:GetPlayers()) do
			local pRoot = targetRoot(player)
			if pRoot then
				-- distance from player to the segment travelled this frame
				local seg = nextPos - p.Position
				local t = 0
				if seg.Magnitude > 0 then
					t = math.clamp((pRoot.Position - p.Position):Dot(seg) / seg:Dot(seg), 0, 1)
				end
				local closest = p.Position + seg * t
				if (pRoot.Position - closest).Magnitude <= p.Radius + 1.5 then
					if p.Enemy and not p.Enemy.Dead then
						hitPlayer(p.Enemy, player, p.Damage, { Kind = "Projectile", Knockback = 10 })
					elseif p.Enemy then
						hitPlayer(p.Enemy, player, p.Damage * 0.5, { Kind = "Projectile", Knockback = 10 })
					end
					done = true
					break
				end
			end
		end
		p.Position = nextPos
		p.Remaining -= step
		if done or p.Remaining <= 0 then
			table.remove(projectiles, i)
		end
	end
end

---------------------------------------------------------------------------
-- Area attacks
---------------------------------------------------------------------------
function AttackLibrary.Slam(enemy, attack, target)
	local root = enemy.Root
	local tRoot = targetRoot(target)
	local center
	if attack.AtTarget and tRoot then
		center = groundPoint(tRoot.Position, feetY(enemy))
	else
		center = Vector3.new(root.Position.X, feetY(enemy), root.Position.Z)
	end
	if tRoot then
		enemy:Face(tRoot.Position)
	end
	enemy:Stop()
	enemy:Broadcast("Telegraph", { w = attack.Windup, shapes = { { k = "circle", p = center, r = attack.Radius } } })
	enemy:Broadcast("Anim", { n = attack.AtTarget and "Cast" or "Slam", w = attack.Windup })
	if not windup(enemy, attack.Windup) then
		return
	end
	enemy:Broadcast("Impact", { p = center, r = attack.Radius })
	local amount = damageFor(enemy, attack)
	for _, player in ipairs(playersInCircle(center, attack.Radius, 9)) do
		hitPlayer(enemy, player, amount, { Kind = "Area", Knockback = 30 })
	end
	task.wait(0.4)
end

function AttackLibrary.Nova(enemy, attack)
	local root = enemy.Root
	local center = Vector3.new(root.Position.X, feetY(enemy), root.Position.Z)
	enemy:Stop()
	enemy:Broadcast("Telegraph", { w = attack.Windup, shapes = { { k = "ring", p = center, ri = attack.Inner or 0, ro = attack.Outer } } })
	enemy:Broadcast("Anim", { n = "Roar", w = attack.Windup })
	if not windup(enemy, attack.Windup) then
		return
	end
	enemy:Broadcast("Impact", { p = center, r = attack.Outer, ring = attack.Inner or 0 })
	local amount = damageFor(enemy, attack)
	for _, player in ipairs(playersInCircle(center, attack.Outer, 12)) do
		local pRoot = targetRoot(player)
		if pRoot then
			local d = ((pRoot.Position - center) * Vector3.new(1, 0, 1)).Magnitude
			if d >= (attack.Inner or 0) - 0.5 then
				hitPlayer(enemy, player, amount, { Kind = "Area", Knockback = 40 })
			end
		end
	end
	task.wait(0.5)
end

function AttackLibrary.Meteor(enemy, attack, target)
	local root = enemy.Root
	local baseY = feetY(enemy)
	local points = {}
	local tRoot = targetRoot(target)
	local anchor = tRoot and tRoot.Position or root.Position
	-- Target real players first (max half the meteors), then scatter the rest
	local playerTargets = Spatial.PlayersInRadius(root.Position, 70)
	for _, player in ipairs(playerTargets) do
		if #points >= math.ceil(attack.Count / 2) then
			break
		end
		local pRoot = targetRoot(player)
		if pRoot then
			table.insert(points, groundPoint(pRoot.Position, baseY))
		end
	end
	local rng = Random.new()
	local attempts = 0
	while #points < attack.Count and attempts < attack.Count * 4 do
		attempts += 1
		local angle = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(4, attack.Spread)
		local p = anchor + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
		table.insert(points, groundPoint(p, baseY))
	end
	if tRoot then
		enemy:Face(tRoot.Position)
	end
	enemy:Stop()
	local shapes = {}
	for _, p in ipairs(points) do
		table.insert(shapes, { k = "circle", p = p, r = attack.Radius })
	end
	enemy:Broadcast("Telegraph", { w = attack.Windup, shapes = shapes, style = attack.Style or "Fire" })
	enemy:Broadcast("Anim", { n = "Cast", w = attack.Windup })
	if not windup(enemy, attack.Windup) then
		return
	end
	local amount = damageFor(enemy, attack)
	local hitOnce = {}
	for _, p in ipairs(points) do
		enemy:Broadcast("Impact", { p = p, r = attack.Radius, style = attack.Style or "Fire" })
		for _, player in ipairs(playersInCircle(p, attack.Radius, 10)) do
			if not hitOnce[player] then
				hitOnce[player] = true
				hitPlayer(enemy, player, amount, { Kind = "Area", Knockback = 20 })
			end
		end
	end
	task.wait(0.4)
end

---------------------------------------------------------------------------
-- Utility attacks
---------------------------------------------------------------------------
function AttackLibrary.Guard(enemy, attack)
	enemy:Stop()
	enemy.GuardUntil = os.clock() + attack.Duration
	enemy.GuardReduction = attack.Reduction or 0.75
	enemy:Broadcast("Guard", { w = attack.Duration })
	task.wait(math.min(0.8, attack.Duration))
end

function AttackLibrary.Heal(enemy, attack)
	enemy:Stop()
	enemy:Broadcast("Anim", { n = "Cast", w = 0.8 })
	if not windup(enemy, 0.8) then
		return
	end
	enemy:Heal(attack.Amount)
	for _, ally in ipairs(S.EnemyService.EnemiesNear(enemy:GetPosition(), attack.Radius)) do
		if ally ~= enemy and not ally.IsBoss then
			ally:Heal(attack.Amount)
		end
	end
	enemy:Broadcast("Heal", { r = attack.Radius })
	task.wait(0.3)
end

function AttackLibrary.Summon(enemy, attack)
	-- prune dead minions
	for i = #enemy.Minions, 1, -1 do
		if not enemy.Minions[i]:IsAlive() then
			table.remove(enemy.Minions, i)
		end
	end
	local toSpawn = math.max(0, attack.Count - #enemy.Minions)
	if toSpawn == 0 then
		return
	end
	enemy:Stop()
	enemy:Broadcast("Anim", { n = "Roar", w = attack.Windup or 1 })
	if not windup(enemy, attack.Windup or 1) then
		return
	end
	local root = enemy.Root
	for i = 1, toSpawn do
		local angle = (i / toSpawn) * math.pi * 2
		local pos = root.Position + Vector3.new(math.cos(angle) * 8, 0, math.sin(angle) * 8)
		local minion = S.EnemyService.SpawnMinion(attack.Enemy, pos, enemy)
		if minion then
			table.insert(enemy.Minions, minion)
		end
	end
	enemy:Broadcast("Summon", {})
	task.wait(0.4)
end

-- Can this attack be used from the current distance?
function AttackLibrary.InRange(enemy, attack, dist, hasSight)
	local t = attack.Type
	local radius = enemy:GetRadius()
	if t == "Melee" or t == "Combo" then
		return dist <= attack.Range + radius * 0.5 + 1 and hasSight
	elseif t == "Lunge" or t == "Charge" then
		return dist >= 7 + radius and dist <= attack.Distance * 0.9 and hasSight
	elseif t == "Projectile" then
		return dist <= attack.Range * 0.85 and hasSight
	elseif t == "Slam" then
		if attack.AtTarget then
			return dist <= 45 and hasSight
		end
		return dist <= attack.Radius * 0.8 + radius
	elseif t == "Nova" then
		return dist <= attack.Outer * 0.9 and dist >= (attack.Inner or 0) * 0.8
	elseif t == "Meteor" then
		return dist <= 55
	elseif t == "Guard" then
		return dist <= 16
	elseif t == "Heal" then
		return enemy:GetHealthFraction() < 0.6
	elseif t == "Summon" then
		return dist <= 60
	end
	return false
end

function AttackLibrary.Run(enemy, attack, target)
	local fn = AttackLibrary[attack.Type]
	if fn then
		fn(enemy, attack, target)
	end
end

function AttackLibrary.Start()
	RunService.Heartbeat:Connect(function(dt)
		if #projectiles > 0 then
			stepProjectiles(dt)
		end
	end)
end

return AttackLibrary

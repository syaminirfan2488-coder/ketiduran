--[[
	AbilityService
	Validates and executes abilities, manages the skill tree and hotbar.

	Validation per cast: ability exists, is unlocked and slotted, player is
	alive / not stunned / not blocking, cooldown elapsed (server clock), enough
	Energy, and a full Eclipse gauge for ultimates. Aim directions from the
	client are flattened and normalized; the server derives every position from
	its own copy of the character.

	Execution primitives: Projectile, Area, Cone, Dash, Beam, Leap, Buff, Heal
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Abilities = require(Shared.Config.Abilities)
local Remotes = require(Shared.Remotes)

local Server = script.Parent.Parent
local Spatial = require(Server.Util.Spatial)
local RateLimiter = require(Server.Util.RateLimiter)

local AbilityService = {}

local S = nil
local projectiles = {}

local function hitInfo(def)
	local status = def.Status or {}
	return {
		Kind = "Ability",
		Scaling = def.Scaling or "Attack",
		Status = status,
		Knockback = status.Knockback,
		Knockup = status.Knockup,
		Lifesteal = status.Lifesteal,
		Element = def.Path,
		UltGain = def.Ultimate and 0 or GameConfig.Ultimate.GainPerAbilityHit,
		Poise = def.Ultimate and 60 or 20,
		GuardBreak = def.Ultimate == true,
	}
end

local function damageList(player, enemies, def, mult, info)
	for _, enemy in ipairs(enemies) do
		S.CombatService.DamageEnemy(player, enemy, mult, info)
	end
end

local function groundAt(position)
	local y = Spatial.GroundY(position.X, position.Z, position.Y + 15, 60)
	return Vector3.new(position.X, y or position.Y - 3, position.Z)
end

-- Clamp a straight move so it stops before walls
local function clampTravel(origin, dir, distance)
	local hit = Spatial.WorldRaycast(origin, dir * distance)
	if hit then
		return math.max(0, (hit.Position - origin).Magnitude - 2.5)
	end
	return distance
end

---------------------------------------------------------------------------
-- Primitives
---------------------------------------------------------------------------
local Execute = {}

function Execute.Projectile(player, def, root, dir)
	local count = def.Count or 1
	local spread = math.rad(def.Spread or 0)
	local origin = root.Position + dir * 2 + Vector3.new(0, 1, 0)
	for i = 1, count do
		local angle = 0
		if count > 1 then
			angle = -spread / 2 + spread * (i - 1) / (count - 1)
		end
		local d = (CFrame.fromAxisAngle(Vector3.yAxis, angle) * dir).Unit
		table.insert(projectiles, {
			Player = player,
			Def = def,
			Position = origin,
			Direction = d,
			Remaining = def.Range,
			Hit = {},
		})
	end
end

local function explode(p, position)
	local def = p.Def
	if def.Explode then
		local enemies = Spatial.EnemiesInRadius(position, def.Explode, true)
		local info = hitInfo(def)
		for _, enemy in ipairs(enemies) do
			if not p.Hit[enemy] then
				p.Hit[enemy] = true
				S.CombatService.DamageEnemy(p.Player, enemy, def.Damage, info)
			end
		end
	end
end

local function stepProjectiles(dt)
	for i = #projectiles, 1, -1 do
		local p = projectiles[i]
		local def = p.Def
		local step = math.min(def.Speed * dt, p.Remaining)
		local nextPos = p.Position + p.Direction * step
		local finished = false
		local wall = Spatial.WorldRaycast(p.Position, p.Direction * step)
		if wall then
			nextPos = wall.Position
			finished = true
		end
		if not p.Player.Parent then
			finished = true
		else
			local enemies = Spatial.EnemiesInRadius(nextPos, def.Radius + 2, false)
			for _, enemy in ipairs(enemies) do
				if not p.Hit[enemy] then
					p.Hit[enemy] = true
					S.CombatService.DamageEnemy(p.Player, enemy, def.Damage, hitInfo(def))
					if not def.Pierce then
						explode(p, nextPos)
						finished = true
						break
					end
				end
			end
		end
		if finished and wall then
			explode(p, nextPos)
		end
		p.Position = nextPos
		p.Remaining -= step
		if not finished and p.Remaining <= 0 then
			explode(p, nextPos)
			finished = true
		end
		if finished then
			table.remove(projectiles, i)
		end
	end
end

function Execute.Area(player, def, root, dir)
	local center = groundAt(root.Position + dir * (def.Offset or 0))
	if def.Delay and def.Delay > 0 then
		task.wait(def.Delay)
	end
	local info = hitInfo(def)
	for tick = 1, def.Ticks or 1 do
		if not player.Parent then
			return
		end
		-- self-centred areas follow the caster (Whirlwind, Eclipse Domain)
		if (def.Offset or 0) == 0 then
			local _, _, currentRoot = S.PlayerService.GetCharacter(player)
			if not currentRoot then
				return
			end
			center = currentRoot.Position
		end
		damageList(player, Spatial.EnemiesInRadius(center + Vector3.new(0, 2, 0), def.Radius, true), def, def.Damage, info)
		if tick < (def.Ticks or 1) then
			task.wait(def.TickInterval or 0.3)
		end
	end
end

function Execute.Cone(player, def, root, dir)
	local hits = def.Hits or 1
	local info = hitInfo(def)
	for i = 1, hits do
		local _, _, currentRoot = S.PlayerService.GetCharacter(player)
		if not currentRoot then
			return
		end
		local origin = currentRoot.Position
		local cf = CFrame.lookAt(origin, origin + dir) * CFrame.new(0, 0, -def.Length / 2)
		local enemies = Spatial.EnemiesInBox(cf, Vector3.new(def.Width, 8, def.Length), origin)
		damageList(player, enemies, def, def.Damage, info)
		if i < hits then
			task.wait(def.HitInterval or 0.1)
		end
	end
end

function Execute.Dash(player, def, root, dir)
	local state = S.PlayerService.GetState(player)
	if def.IFrames and state then
		state.iframesUntil = os.clock() + def.IFrames
	end
	local origin = root.Position
	local distance = clampTravel(origin, dir, def.Distance)
	local center = origin + dir * (distance / 2)
	local cf = CFrame.lookAt(center, center + dir)
	local enemies = Spatial.EnemiesInBox(cf, Vector3.new(def.Width, 8, distance + 4), origin)
	-- small delay so the hit lines up with the client's dash animation
	task.wait(0.12)
	damageList(player, enemies, def, def.Damage, hitInfo(def))
end

function Execute.Beam(player, def, root, dir)
	if def.Delay then
		task.wait(def.Delay)
	end
	local _, _, currentRoot = S.PlayerService.GetCharacter(player)
	if not currentRoot then
		return
	end
	local origin = currentRoot.Position
	local length = clampTravel(origin, dir, def.Length)
	local center = origin + dir * (length / 2)
	local cf = CFrame.lookAt(center, center + dir)
	local enemies = Spatial.EnemiesInBox(cf, Vector3.new(def.Width, 8, length), origin)
	damageList(player, enemies, def, def.Damage, hitInfo(def))
end

function Execute.Leap(player, def, root, dir)
	local state = S.PlayerService.GetState(player)
	if state then
		state.iframesUntil = os.clock() + 0.7
	end
	local origin = root.Position
	local distance = clampTravel(origin + Vector3.new(0, 3, 0), dir, def.Distance)
	local landing = groundAt(origin + dir * distance)
	task.wait(0.65)
	damageList(player, Spatial.EnemiesInRadius(landing + Vector3.new(0, 2, 0), def.Radius, true), def, def.Damage, hitInfo(def))
end

function Execute.Buff(player, def)
	S.PlayerService.AddBuff(player, def.Id, def.Duration, def.Stats)
end

function Execute.Heal(player, def, root)
	local healed = 0
	for _, other in ipairs(Players:GetPlayers()) do
		local _, humanoid, otherRoot = S.PlayerService.GetCharacter(other)
		if humanoid and (otherRoot.Position - root.Position).Magnitude <= def.Radius then
			S.PlayerService.Heal(other, humanoid.MaxHealth * def.Amount)
			healed += 1
			if other ~= player then
				S.PlayerService.Notify(other, player.DisplayName .. " healed you", "Heal")
			end
		end
	end
	return healed
end

---------------------------------------------------------------------------
-- Casting
---------------------------------------------------------------------------
local function fail(player, reason)
	Remotes.Get("AbilityAck"):FireClient(player, false, reason)
end

local function onAbility(player, slot, aim)
	if not RateLimiter.Check(player, "Ability", 8, 8) then
		return
	end
	if typeof(slot) ~= "number" or slot ~= slot then
		return
	end
	slot = math.floor(slot)
	local profile = S.DataService.Get(player)
	local state = S.PlayerService.GetState(player)
	local _, _, root = S.PlayerService.GetCharacter(player)
	if not profile or not state or not root then
		return
	end
	local id
	if slot >= 1 and slot <= Abilities.HotbarSize then
		id = profile.abilities.hotbar[slot]
	elseif slot == Abilities.HotbarSize + 1 then
		id = profile.abilities.ultimate
	end
	local def = id and id ~= "" and Abilities.Get(id)
	if not def or not profile.abilities.unlocked[id] or def.Kind == "Passive" then
		return fail(player, "No ability in that slot")
	end
	if S.PlayerService.IsStunned(player) then
		return fail(player, "Stunned")
	end
	if state.blocking then
		return fail(player, "Can't cast while blocking")
	end
	local now = os.clock()
	local readyAt = state.cooldowns[id] or 0
	if now < readyAt - 0.05 then
		return fail(player, string.format("%s ready in %.1fs", def.Name, readyAt - now))
	end
	if def.Ultimate and (player:GetAttribute("Ult") or 0) < GameConfig.Ultimate.Max then
		return fail(player, "Eclipse gauge not full")
	end
	if not S.PlayerService.SpendEnergy(player, def.Energy or 0) then
		return fail(player, "Not enough energy")
	end
	if def.Ultimate then
		S.PlayerService.ConsumeUlt(player)
	end
	local stats = S.PlayerService.GetStats(player)
	local cooldown = (def.Cooldown or 1) * (1 - (stats and stats.CooldownReduction or 0))
	state.cooldowns[id] = now + cooldown
	S.PlayerService.TagCombat(player)

	local dir = Spatial.FlatUnit(aim, root.CFrame.LookVector)
	Remotes.Get("AbilityAck"):FireClient(player, true, id, cooldown, dir)

	-- Visuals for everyone nearby (caster included; the server is the source of truth)
	local payload = { p = player, id = id, o = root.Position, d = dir }
	if def.Kind == "Area" and (def.Offset or 0) > 0 then
		payload.t = groundAt(root.Position + dir * def.Offset)
	end
	local fx = Remotes.Get("AbilityFX")
	for _, other in ipairs(Players:GetPlayers()) do
		local _, _, otherRoot = S.PlayerService.GetCharacter(other)
		if other == player or (otherRoot and (otherRoot.Position - root.Position).Magnitude < 250) then
			fx:FireClient(other, payload)
		end
	end

	local executor = Execute[def.Kind]
	if executor then
		task.spawn(function()
			local ok, err = pcall(executor, player, def, root, dir)
			if not ok then
				warn("[AbilityService] " .. id .. " failed: " .. tostring(err))
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Skill tree & hotbar
---------------------------------------------------------------------------
local function autoSlot(profile, id)
	local def = Abilities.Get(id)
	if not def or def.Kind == "Passive" then
		return
	end
	if def.Ultimate then
		if profile.abilities.ultimate == "" then
			profile.abilities.ultimate = id
		end
		return
	end
	for i = 1, Abilities.HotbarSize do
		if profile.abilities.hotbar[i] == "" then
			profile.abilities.hotbar[i] = id
			return
		end
	end
end

local function onUnlock(player, id)
	if not RateLimiter.Check(player, "Unlock", 4, 6) then
		return
	end
	local profile = S.DataService.Get(player)
	if not profile or typeof(id) ~= "string" then
		return
	end
	local ok, reason = Abilities.CanUnlock(profile, id)
	if not ok then
		S.PlayerService.Notify(player, reason, "Error")
		return
	end
	local def = Abilities.Get(id)
	profile.skillPoints -= def.Cost
	profile.abilities.unlocked[id] = true
	autoSlot(profile, id)
	S.PlayerService.Recalculate(player)
	S.PlayerService.MarkDirty(player)
	S.PlayerService.Notify(player, "Learned " .. def.Name .. "!", "Skill")
end

local function onSetHotbar(player, slot, id)
	if not RateLimiter.Check(player, "Hotbar", 8, 10) then
		return
	end
	local profile = S.DataService.Get(player)
	if not profile or typeof(slot) ~= "number" or typeof(id) ~= "string" then
		return
	end
	slot = math.floor(slot)
	local def = Abilities.Get(id)
	if id ~= "" and (not def or not profile.abilities.unlocked[id] or def.Kind == "Passive") then
		return
	end
	if slot == Abilities.HotbarSize + 1 then
		if id == "" or def.Ultimate then
			profile.abilities.ultimate = id
		end
	elseif slot >= 1 and slot <= Abilities.HotbarSize then
		if id ~= "" and def.Ultimate then
			return
		end
		-- moving an ability removes it from its previous slot
		for i = 1, Abilities.HotbarSize do
			if profile.abilities.hotbar[i] == id then
				profile.abilities.hotbar[i] = ""
			end
		end
		profile.abilities.hotbar[slot] = id
	end
	S.PlayerService.MarkDirty(player)
end

function AbilityService.Init(registry)
	S = registry
end

function AbilityService.Start()
	Remotes.Get("RequestAbility").OnServerEvent:Connect(onAbility)
	Remotes.Get("UnlockSkill").OnServerEvent:Connect(onUnlock)
	Remotes.Get("SetHotbar").OnServerEvent:Connect(onSetHotbar)
	RunService.Heartbeat:Connect(function(dt)
		if #projectiles > 0 then
			stepProjectiles(dt)
		end
	end)
end

return AbilityService

--[[
	Brain
	AI for Normal / Veteran / Elite enemies.

	States (implicit):
	  IDLE/PATROL  - wander inside the spawner radius
	  CHASE        - a player was detected (in range + line of sight) or the
	                 enemy was damaged; move with direct MoveTo when the path is
	                 clear, otherwise with PathfindingService
	  ATTACK       - pick a ready attack whose range condition holds and run it
	  REPOSITION   - ranged enemies keep their preferred distance; veterans and
	                 elites strafe / back-step while abilities cool down
	  RETURN       - target lost or leashed: walk home and reset HP
	  STUNNED      - hit-stun / stagger / guard-break; no actions

	An enemy that sees a player inside DetectRange ALWAYS engages - it never
	stays passive. If it cannot reach the target it jumps, re-paths, and uses
	any ranged / dash option it has.
]]

local PathfindingService = game:GetService("PathfindingService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local Spatial = require(script.Parent.Parent.Util.Spatial)
local AttackLibrary = require(script.Parent.AttackLibrary)

local Brain = {}

local ATTACK_GAP = { Normal = 1.1, Veteran = 0.75, Elite = 0.5, Boss = 0.6 }
local rng = Random.new()

local function playerRoot(player)
	local character = player and player.Parent and player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil
	end
	return root
end
Brain.PlayerRoot = playerRoot

local function eye(enemy)
	return enemy.Root.Position + Vector3.new(0, 1.5, 0)
end

-- Nearest visible player inside the detection radius
local function acquireTarget(enemy, players)
	local best, bestDist = nil, enemy.Def.DetectRange or 45
	local pos = enemy.Root.Position
	for _, player in ipairs(players) do
		local root = playerRoot(player)
		if root then
			local dist = (root.Position - pos).Magnitude
			if dist < bestDist and math.abs(root.Position.Y - pos.Y) < 40 then
				if Spatial.HasLineOfSight(eye(enemy), root.Position) then
					best, bestDist = player, dist
				end
			end
		end
	end
	return best
end

local function targetStillValid(enemy, now)
	local target = enemy.Target
	local root = playerRoot(target)
	if not root then
		return false
	end
	local pos = enemy.Root.Position
	local dist = (root.Position - pos).Magnitude
	local maxChase = math.max((enemy.Def.DetectRange or 45) * 2, 70)
	if dist > maxChase then
		return false
	end
	if enemy.Home and not enemy.Minion then
		local fromHome = ((pos - enemy.Home) * Vector3.new(1, 0, 1)).Magnitude
		if fromHome > GameConfig.Enemies.LeashRadius then
			return false
		end
	end
	-- Lost sight for a long time while not being hit: give up
	if not Spatial.HasLineOfSight(eye(enemy), root.Position) then
		enemy.LostSightSince = enemy.LostSightSince or now
		if now - enemy.LostSightSince > 6 and now - enemy.LastDamagedAt > 6 then
			return false
		end
	else
		enemy.LostSightSince = nil
	end
	return true
end

---------------------------------------------------------------------------
-- Movement
---------------------------------------------------------------------------
local function computePath(enemy, goal)
	if enemy.ComputingPath then
		return
	end
	enemy.ComputingPath = true
	enemy.LastPathTime = os.clock()
	task.spawn(function()
		local radius = math.max(2, enemy:GetRadius())
		local path = PathfindingService:CreatePath({
			AgentRadius = radius,
			AgentHeight = math.max(5, radius * 2.5),
			AgentCanJump = true,
			WaypointSpacing = 6,
		})
		local ok = pcall(function()
			path:ComputeAsync(enemy.Root.Position, goal)
		end)
		enemy.ComputingPath = false
		if enemy.Dead then
			return
		end
		if ok and path.Status == Enum.PathStatus.Success then
			enemy.Path = path:GetWaypoints()
			enemy.PathIndex = 2
		else
			enemy.Path = nil
		end
	end)
end

local function followPath(enemy)
	local waypoints = enemy.Path
	if not waypoints then
		return false
	end
	local waypoint = waypoints[enemy.PathIndex]
	if not waypoint then
		enemy.Path = nil
		return false
	end
	local pos = enemy.Root.Position
	if ((waypoint.Position - pos) * Vector3.new(1, 0, 1)).Magnitude < 3.5 then
		enemy.PathIndex += 1
		waypoint = waypoints[enemy.PathIndex]
		if not waypoint then
			enemy.Path = nil
			return false
		end
	end
	if waypoint.Action == Enum.PathWaypointAction.Jump then
		enemy.Humanoid.Jump = true
	end
	enemy:MoveTo(waypoint.Position)
	return true
end

-- Move toward a goal: direct when clear, pathfinding when blocked
function Brain.MoveToward(enemy, goal, now)
	local pos = enemy.Root.Position
	local flatGoal = Vector3.new(goal.X, pos.Y, goal.Z)
	local direct = Spatial.HasLineOfSight(pos + Vector3.new(0, 1, 0), flatGoal + Vector3.new(0, 1, 0))
		and math.abs(goal.Y - pos.Y) < 6
	if direct then
		enemy.Path = nil
		enemy:MoveTo(goal)
	else
		if not enemy.Path or now - enemy.LastPathTime > GameConfig.Enemies.PathRecomputeInterval then
			computePath(enemy, goal)
		end
		if not followPath(enemy) then
			enemy:MoveTo(goal)
		end
	end

	-- Stuck detection: no progress for 2.5 s -> jump & force a re-path
	if not enemy.LastProgressPos or (pos - enemy.LastProgressPos).Magnitude > 2 then
		enemy.LastProgressPos = pos
		enemy.LastProgressTime = now
	elseif now - enemy.LastProgressTime > 2.5 then
		enemy.Humanoid.Jump = true
		enemy.LastPathTime = 0
		enemy.LastProgressTime = now
	end
end

local function strafe(enemy, targetPos)
	local pos = enemy.Root.Position
	local toTarget = (targetPos - pos) * Vector3.new(1, 0, 1)
	if toTarget.Magnitude < 0.1 then
		return
	end
	local side = toTarget.Unit:Cross(Vector3.yAxis) * (enemy.StrafeSide or 1)
	local goal = pos + side * 8 + toTarget.Unit * 1.5
	if Spatial.WorldRaycast(pos, side * 9) then
		enemy.StrafeSide = -(enemy.StrafeSide or 1)
		return
	end
	enemy:MoveTo(goal)
end

local function backstep(enemy, targetPos, distance)
	local pos = enemy.Root.Position
	local away = (pos - targetPos) * Vector3.new(1, 0, 1)
	if away.Magnitude < 0.1 then
		return
	end
	local goal = pos + away.Unit * distance
	if not Spatial.WorldRaycast(pos, away.Unit * (distance + 2)) then
		enemy:MoveTo(goal)
	end
end

---------------------------------------------------------------------------
-- Attack selection
---------------------------------------------------------------------------
local function chooseAttack(enemy, attacks, dist, hasSight, now)
	if now < enemy.NextAttackAt then
		return nil
	end
	-- Abilities (non-basic) get priority, basic melee is the fallback
	local candidates = {}
	local basic = nil
	for _, attack in ipairs(attacks) do
		local ready = now >= (enemy.Cooldowns[attack] or 0)
		if ready and AttackLibrary.InRange(enemy, attack, dist, hasSight) then
			if attack.Type == "Melee" then
				basic = basic or attack
			elseif attack.Type == "Guard" then
				-- guard reactively when recently hit
				if now - enemy.LastDamagedAt < 1.5 and rng:NextNumber() < 0.5 then
					table.insert(candidates, attack)
				end
			else
				table.insert(candidates, attack)
			end
		end
	end
	if #candidates > 0 then
		return candidates[rng:NextInteger(1, #candidates)]
	end
	return basic
end

function Brain.StartAttack(enemy, attack, target, now)
	enemy.Busy = true
	enemy.Cooldowns[attack] = now + (attack.Cooldown or 2) * (enemy.CooldownMult or 1)
	task.spawn(function()
		local ok, err = pcall(AttackLibrary.Run, enemy, attack, target)
		if not ok then
			warn("[Brain] attack error (" .. tostring(attack.Type) .. "): " .. tostring(err))
		end
		enemy.Busy = false
		enemy.Interrupted = false
		local gap = ATTACK_GAP[enemy.Tier] or 1
		enemy.NextAttackAt = os.clock() + gap * (enemy.CooldownMult or 1)
	end)
end

---------------------------------------------------------------------------
-- Think
---------------------------------------------------------------------------
function Brain.Think(enemy, now, players)
	if enemy.Dead or enemy.Busy then
		return
	end
	if enemy:IsStunned() then
		return
	end

	-- Target maintenance
	if enemy.Target and not targetStillValid(enemy, now) then
		enemy.Target = nil
		enemy.Path = nil
	end
	if not enemy.Target then
		enemy.Target = acquireTarget(enemy, players)
		if not enemy.Target and enemy.LastAttacker and now - enemy.LastDamagedAt < 3 then
			-- retaliate against whoever just hit us (e.g. a sniper out of sight)
			if playerRoot(enemy.LastAttacker) then
				enemy.Target = enemy.LastAttacker
			end
		end
		if enemy.Target then
			enemy:Broadcast("Alert")
		end
	end

	local pos = enemy.Root.Position
	local target = enemy.Target
	if not target then
		enemy.InCombat = false
		-- Return home and reset when far away
		if enemy.Home and not enemy.Minion then
			local fromHome = ((pos - enemy.Home) * Vector3.new(1, 0, 1)).Magnitude
			if fromHome > 8 then
				enemy.Returning = true
				Brain.MoveToward(enemy, enemy.Home, now)
				return
			end
			if enemy.Returning then
				enemy.Returning = false
				enemy:ResetHealth()
			end
			-- Patrol
			if now >= enemy.NextPatrol then
				enemy.NextPatrol = now + rng:NextNumber(3, 7)
				local radius = enemy.Spawner and enemy.Spawner.Radius or 10
				local angle = rng:NextNumber(0, math.pi * 2)
				local dist = rng:NextNumber(0, radius)
				local goal = enemy.Home + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
				enemy.Humanoid.WalkSpeed = enemy.BaseSpeed * 0.45
				enemy:MoveTo(goal)
			end
		end
		return
	end

	-- Combat
	if not enemy.InCombat then
		enemy.InCombat = true
		enemy:UpdateSpeed()
	end
	local tRoot = playerRoot(target)
	local tPos = tRoot.Position
	local dist = ((tPos - pos) * Vector3.new(1, 0, 1)).Magnitude
	local hasSight = Spatial.HasLineOfSight(eye(enemy), tPos)

	local attack = chooseAttack(enemy, enemy.Def.Attacks, dist, hasSight, now)
	if attack then
		Brain.StartAttack(enemy, attack, target, now)
		return
	end

	local preferred = enemy.Def.PreferredRange
	local tactics = enemy.Def.Tactics
	if preferred then
		if dist < preferred * 0.55 then
			backstep(enemy, tPos, 10)
		elseif dist > preferred or not hasSight then
			Brain.MoveToward(enemy, tPos, now)
		elseif tactics and tactics.Strafe then
			strafe(enemy, tPos)
		else
			enemy:Stop()
			enemy:Face(tPos)
		end
		return
	end

	local meleeRange = 6 + enemy:GetRadius() * 0.5
	if dist <= meleeRange + 1 and tactics and tactics.Strafe and now < enemy.NextAttackAt then
		-- Waiting for the attack gap: circle the target instead of standing still
		if rng:NextNumber() < 0.25 then
			backstep(enemy, tPos, 5)
		else
			strafe(enemy, tPos)
		end
		return
	end
	if dist > meleeRange - 1.5 or not hasSight then
		Brain.MoveToward(enemy, tPos, now)
	else
		enemy:Stop()
		enemy:Face(tPos)
	end
end

return Brain

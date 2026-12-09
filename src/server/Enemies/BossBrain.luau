--[[
	BossBrain
	AI for world bosses. Bosses fight only inside their arena, rotate targets
	between participants (fair in multiplayer), use the attack list of their
	current phase, never repeat the same special back-to-back and get faster
	when enraged. Phase changes and enrage are driven by BossService.
]]

local Spatial = require(script.Parent.Parent.Util.Spatial)
local AttackLibrary = require(script.Parent.AttackLibrary)
local Brain = require(script.Parent.Brain)

local BossBrain = {}

local rng = Random.new()

local function playersInArena(boss, players)
	local encounter = boss.Encounter
	local list = {}
	for _, player in ipairs(players) do
		local root = Brain.PlayerRoot(player)
		if root then
			local offset = (root.Position - encounter.Center) * Vector3.new(1, 0, 1)
			if offset.Magnitude <= encounter.Radius + 8 and math.abs(root.Position.Y - encounter.Center.Y) < 60 then
				table.insert(list, player)
			end
		end
	end
	return list
end
BossBrain.PlayersInArena = playersInArena

function BossBrain.Think(boss, now, players)
	if boss.Dead or boss.Busy or boss:IsStunned() then
		return
	end
	local encounter = boss.Encounter
	if not encounter or encounter.State ~= "Fighting" then
		return
	end

	local pos = boss.Root.Position
	local fromCenter = ((pos - encounter.Center) * Vector3.new(1, 0, 1)).Magnitude
	if fromCenter > encounter.Radius + 6 then
		-- Never leave the arena
		boss.Target = nil
		Brain.MoveToward(boss, encounter.Center, now)
		return
	end

	local inArena = playersInArena(boss, players)
	if #inArena == 0 then
		boss.Target = nil
		boss:Stop()
		return
	end

	-- Target rotation every 7-11 seconds, or when the current target leaves
	local targetValid = false
	for _, player in ipairs(inArena) do
		if player == boss.Target then
			targetValid = true
			break
		end
	end
	if not targetValid or now >= (boss.NextTargetSwap or 0) then
		boss.Target = inArena[rng:NextInteger(1, #inArena)]
		boss.NextTargetSwap = now + rng:NextNumber(7, 11)
	end

	local target = boss.Target
	local tRoot = Brain.PlayerRoot(target)
	if not tRoot then
		return
	end
	local tPos = tRoot.Position
	local dist = ((tPos - pos) * Vector3.new(1, 0, 1)).Magnitude
	local hasSight = Spatial.HasLineOfSight(pos + Vector3.new(0, 2, 0), tPos)

	if now >= boss.NextAttackAt then
		local phase = boss.Def.Phases[boss.Phase] or boss.Def.Phases[1]
		local candidates = {}
		local basic = nil
		for _, attack in ipairs(phase.Attacks) do
			local ready = now >= (boss.Cooldowns[attack] or 0)
			if ready and AttackLibrary.InRange(boss, attack, dist, hasSight) then
				if attack.Type == "Melee" or attack.Type == "Combo" then
					basic = basic or attack
				end
				if attack ~= boss.LastSpecial or #phase.Attacks <= 2 then
					table.insert(candidates, attack)
				end
			end
		end
		local choice = nil
		if #candidates > 0 then
			choice = candidates[rng:NextInteger(1, #candidates)]
		else
			choice = basic
		end
		if choice then
			if choice.Type ~= "Melee" and choice.Type ~= "Combo" then
				boss.LastSpecial = choice
			end
			Brain.StartAttack(boss, choice, target, now)
			return
		end
	end

	-- Close the distance (bosses are big: stop a little outside their body)
	local stopDistance = 7 + boss:GetRadius()
	if dist > stopDistance or not hasSight then
		Brain.MoveToward(boss, tPos, now)
	else
		boss:Stop()
		boss:Face(tPos)
	end
end

return BossBrain

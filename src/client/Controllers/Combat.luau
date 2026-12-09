--[[
	Combat (client)
	Turns inputs into attack / ability intents with instant local feedback:
	  * light combo (4 hits, hold to keep swinging), heavy, launcher, air attacks
	  * abilities 1-4 and the ultimate
	  * aim assist and lock-on targeting
	The client only predicts animation, facing and cooldown display. The server
	decides hits, damage, costs and cooldowns (see CombatService / AbilityService).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Abilities = require(Shared.Config.Abilities)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local COMBAT = GameConfig.Combat

local Combat = {}
local C

local combo = 0
local lastLight = 0
local lastHeavy = 0
local lightHeld = false
local bufferedLight = 0 -- os.clock() of a press that arrived slightly early
local lockTarget = nil -- enemy model
local lockMarker = nil

---------------------------------------------------------------------------
-- Targeting
---------------------------------------------------------------------------
local function enemiesFolder()
	return workspace:FindFirstChild("Enemies")
end

local function alive(model)
	if not model or not model.Parent then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function modelPosition(model)
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return root and root.Position
end

-- Best enemy for aim assist: close, in front of the camera/character
local function findTarget(origin, forward, maxRange, maxAngle)
	local folder = enemiesFolder()
	if not folder then
		return nil
	end
	local best, bestScore = nil, math.huge
	local cosLimit = math.cos(math.rad(maxAngle))
	for _, model in ipairs(folder:GetChildren()) do
		if alive(model) then
			local pos = modelPosition(model)
			if pos then
				local offset = (pos - origin) * Vector3.new(1, 0, 1)
				local dist = offset.Magnitude
				if dist <= maxRange and dist > 0.1 then
					local dot = offset.Unit:Dot(forward)
					if dot >= cosLimit then
						local score = dist * (2 - dot)
						if score < bestScore then
							best, bestScore = model, score
						end
					end
				end
			end
		end
	end
	return best
end

local function flatForward()
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
end

-- Direction the next attack/ability should go
function Combat.AimDirection(range)
	local char, humanoid, root = C.Movement.Character()
	if not char then
		return flatForward()
	end
	if lockTarget and alive(lockTarget) then
		local pos = modelPosition(lockTarget)
		if pos then
			local d = (pos - root.Position) * Vector3.new(1, 0, 1)
			if d.Magnitude > 0.1 then
				return d.Unit
			end
		end
	end
	-- Intent: where the player is steering, else where the camera looks (PC), else facing
	local intent
	if C.Input.Device == "KeyboardMouse" then
		intent = flatForward()
	elseif humanoid.MoveDirection.Magnitude > 0.1 then
		intent = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z).Unit
	else
		local look = root.CFrame.LookVector
		intent = Vector3.new(look.X, 0, look.Z).Unit
	end
	local assist = findTarget(root.Position, intent, range or 16, 65)
	if assist then
		local d = (modelPosition(assist) - root.Position) * Vector3.new(1, 0, 1)
		if d.Magnitude > 0.1 then
			return d.Unit
		end
	end
	return intent
end

local function face(direction)
	local _, _, root = C.Movement.Character()
	if root and direction.Magnitude > 0.01 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
	end
end

local function clearLock()
	lockTarget = nil
	if lockMarker then
		lockMarker:Destroy()
		lockMarker = nil
	end
	local _, humanoid = C.Movement.Character()
	if humanoid then
		humanoid.AutoRotate = true
	end
end

local function setLock(model)
	clearLock()
	if not model then
		return
	end
	lockTarget = model
	local adornee = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	local gui = Instance.new("BillboardGui")
	gui.Name = "LockOn"
	gui.Size = UDim2.fromOffset(34, 34)
	gui.AlwaysOnTop = true
	gui.Adornee = adornee
	local ring = Instance.new("Frame")
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 80, 80)
	stroke.Thickness = 2.5
	stroke.Parent = ring
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring
	gui.Parent = player:WaitForChild("PlayerGui")
	lockMarker = gui
end

function Combat.ToggleLock()
	if lockTarget then
		-- cycle to the next target, or release if there is none
		local _, _, root = C.Movement.Character()
		local current = lockTarget
		clearLock()
		if root then
			local folder = enemiesFolder()
			local candidates = {}
			for _, model in ipairs(folder and folder:GetChildren() or {}) do
				local pos = alive(model) and modelPosition(model)
				if pos and model ~= current and (pos - root.Position).Magnitude < 70 then
					table.insert(candidates, { model = model, d = (pos - root.Position).Magnitude })
				end
			end
			table.sort(candidates, function(a, b)
				return a.d < b.d
			end)
			if candidates[1] then
				setLock(candidates[1].model)
			end
		end
		return
	end
	local _, _, root = C.Movement.Character()
	if root then
		setLock(findTarget(root.Position, flatForward(), 80, 70))
	end
end

function Combat.GetLockTarget()
	return lockTarget
end

---------------------------------------------------------------------------
-- Attacks
---------------------------------------------------------------------------
local function style()
	return GameConfig.WeaponStyles[player:GetAttribute("WeaponStyle") or "Fists"] or GameConfig.WeaponStyles.Fists
end

local function canAct()
	local char = C.Movement.Character()
	return char ~= nil and not C.Movement.IsStunned() and not C.Movement.IsBlocking() and C.Input.GameplayEnabled
end

local function tryLight()
	if not canAct() then
		return false
	end
	local now = os.clock()
	local interval = style().Interval
	if now - lastLight < interval then
		bufferedLight = now
		return false
	end
	if now - lastLight > COMBAT.ComboResetTime then
		combo = 1
	else
		combo = combo % COMBAT.ComboLength + 1
	end
	lastLight = now
	bufferedLight = 0
	local char, humanoid = C.Movement.Character()
	local dir = Combat.AimDirection(style().Range + 6)
	face(dir)
	Remotes.Get("RequestAttack"):FireServer("Light", dir)
	local airborne = humanoid.FloorMaterial == Enum.Material.Air
	C.Poses.Play(char, airborne and "Air" or ("Light" .. combo), math.max(interval * 1.05, 0.26))
	C.Effects.WeaponTrail(char, 0.22)
	C.Audio.Play("Swing", char:GetPivot().Position, combo == COMBAT.ComboLength and 1.2 or 0.8)
	if combo == COMBAT.ComboLength then
		C.Effects.Shake(0.12, 0.1)
	end
	return true
end

local function tryHeavy()
	if not canAct() then
		return
	end
	local now = os.clock()
	if now - lastHeavy < COMBAT.HeavyCooldown then
		return
	end
	if (player:GetAttribute("Stamina") or 0) < GameConfig.Stamina.HeavyCost then
		C.Interface.Toast("Not enough stamina", "Error")
		return
	end
	local launcher = combo == 3 and now - lastLight < COMBAT.ComboResetTime
	lastHeavy = now
	combo = 0
	local char = C.Movement.Character()
	local dir = Combat.AimDirection(style().Range + 6)
	face(dir)
	Remotes.Get("RequestAttack"):FireServer("Heavy", dir)
	C.Poses.Play(char, launcher and "Launcher" or "Heavy")
	task.delay(launcher and 0.15 or 0.3, function()
		C.Effects.WeaponTrail(char, 0.3)
		C.Effects.Shake(0.25, 0.15)
	end)
	C.Audio.Play("Heavy", char:GetPivot().Position)
end

---------------------------------------------------------------------------
-- Abilities
---------------------------------------------------------------------------
function Combat.UseAbility(slot)
	local profile = C.Store.Get()
	if not profile or not canAct() then
		return
	end
	local id
	if slot <= Abilities.HotbarSize then
		id = profile.abilities.hotbar[slot]
	else
		id = profile.abilities.ultimate
	end
	local def = id and id ~= "" and Abilities.Get(id)
	if not def then
		C.Interface.Toast(slot > Abilities.HotbarSize and "No ultimate equipped (Skills menu)" or "Empty ability slot (Skills menu)", "Error")
		return
	end
	local left = C.Store.CooldownLeft(id)
	if left > 0.05 then
		C.Interface.Toast(string.format("%s ready in %.1fs", def.Name, left), "Error")
		return
	end
	if (player:GetAttribute("Energy") or 0) < (def.Energy or 0) then
		C.Interface.Toast("Not enough energy", "Error")
		return
	end
	if def.Ultimate and (player:GetAttribute("Ult") or 0) < GameConfig.Ultimate.Max then
		C.Interface.Toast("Eclipse gauge not full", "Error")
		return
	end
	local range = def.Range or def.Length or def.Distance or 20
	local dir = Combat.AimDirection(math.min(range, 40))
	face(dir)
	Remotes.Get("RequestAbility"):FireServer(slot, dir)
	local char = C.Movement.Character()
	C.Poses.Play(char, def.Ultimate and "Ultimate" or (def.Pose or "Cast"))
	-- optimistic cooldown so the hotbar reacts instantly; the ack corrects it
	C.Store.SetCooldown(id, 0.4)
end

local function onAbilityAck(ok, idOrReason, cooldown)
	if ok then
		if typeof(idOrReason) == "string" and typeof(cooldown) == "number" then
			C.Store.SetCooldown(idOrReason, cooldown)
		end
	else
		C.Interface.Toast(tostring(idOrReason or "Cannot use that now"), "Error")
		-- clear optimistic cooldowns
		for id, cd in pairs(C.Store.Cooldowns) do
			if cd.total <= 0.4 then
				C.Store.Cooldowns[id] = nil
			end
		end
		C.Store.CooldownsChanged:Fire()
	end
end

function Combat.Init(registry)
	C = registry
end

function Combat.Start()
	C.Input.Action:Connect(function(action, began)
		if action == "LightAttack" then
			lightHeld = began
			if began then
				tryLight()
			end
		elseif action == "HeavyAttack" and began then
			tryHeavy()
		elseif began and string.sub(action, 1, 7) == "Ability" then
			local slot = tonumber(string.sub(action, 8))
			if slot then
				Combat.UseAbility(slot)
			end
		elseif action == "Ultimate" and began then
			Combat.UseAbility(Abilities.HotbarSize + 1)
		elseif action == "LockOn" and began then
			Combat.ToggleLock()
		elseif action == "QuickHeal" and began then
			Remotes.Get("UseItem"):FireServer("QuickHeal")
		end
	end)
	Remotes.Get("AbilityAck").OnClientEvent:Connect(onAbilityAck)
	player.CharacterAdded:Connect(function()
		clearLock()
		combo = 0
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		-- hold-to-attack and short input buffer
		if (lightHeld or (bufferedLight > 0 and now - bufferedLight < 0.25)) and now - lastLight >= style().Interval then
			tryLight()
		end
		-- lock-on maintenance: face the target, drop it when dead / far
		if lockTarget then
			local _, humanoid, root = C.Movement.Character()
			local pos = alive(lockTarget) and modelPosition(lockTarget)
			if not root or not pos or (pos - root.Position).Magnitude > 100 then
				clearLock()
			else
				humanoid.AutoRotate = false
				local d = (pos - root.Position) * Vector3.new(1, 0, 1)
				if d.Magnitude > 0.5 then
					root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + d.Unit), 0.25)
				end
			end
		end
	end)
end

return Combat

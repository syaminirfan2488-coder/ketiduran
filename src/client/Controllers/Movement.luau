--[[
	Movement (client)
	Sprint, dodge (with i-frames granted by the server), block, double jump for
	air combat, knockback and stagger reactions.

	The client owns its character's physics (Roblox network ownership), so
	movement is applied locally for responsiveness. Everything that matters for
	combat (stamina cost, i-frame window, block state) is decided by the server:
	the client only sends intents and plays the motion.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local MOVE = GameConfig.Movement

local Movement = {}
local C

local sprintHeld = false
local sprintToggled = false
local sprintSent = false
local lastDodge = 0
local doubleJumpUsed = false
local lastGrounded = 0
local blocking = false

local function character()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return char, humanoid, root
	end
	return nil
end
Movement.Character = character

function Movement.IsStunned()
	local untilTime = player:GetAttribute("StunnedUntil") or 0
	return workspace:GetServerTimeNow() < untilTime
end

function Movement.IsDodging()
	return os.clock() - lastDodge < MOVE.DodgeDuration
end

-- Short constrained push along a horizontal direction (dodge / knockback)
local function push(root, direction, speed, duration)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "PushAttachment"
	attachment.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = attachment
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = flat.Unit
	lv.LineVelocity = speed
	lv.MaxForce = 1e6
	lv.Parent = root
	task.delay(duration, function()
		attachment:Destroy()
		lv:Destroy()
	end)
end

---------------------------------------------------------------------------
-- Sprint
---------------------------------------------------------------------------
local function wantSprint()
	return (sprintHeld or sprintToggled) and not blocking
end

local function updateSprint()
	local _, humanoid = character()
	local moving = humanoid and humanoid.MoveDirection.Magnitude > 0.1
	local stamina = player:GetAttribute("Stamina") or 0
	local desired = wantSprint() and moving and stamina > 5
	if stamina <= 1 then
		sprintToggled = false
	end
	if desired ~= sprintSent then
		sprintSent = desired
		Remotes.Get("SetSprint"):FireServer(desired)
	end
end

---------------------------------------------------------------------------
-- Dodge
---------------------------------------------------------------------------
function Movement.Dodge()
	local char, humanoid, root = character()
	if not char or Movement.IsStunned() then
		return
	end
	local now = os.clock()
	if now - lastDodge < MOVE.DodgeCooldown then
		return
	end
	if (player:GetAttribute("Stamina") or 0) < GameConfig.Stamina.DodgeCost then
		C.Interface.Toast("Not enough stamina", "Error")
		return
	end
	lastDodge = now
	local dir = humanoid.MoveDirection
	if dir.Magnitude < 0.1 then
		dir = -root.CFrame.LookVector -- backstep
	end
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	Remotes.Get("RequestDodge"):FireServer(dir)
	if blocking then
		Movement.SetBlock(false)
	end
	push(root, dir, MOVE.DodgeDistance / MOVE.DodgeDuration, MOVE.DodgeDuration)
	C.Poses.Play(char, "Dodge")
	C.Effects.Afterimage(char)
	task.delay(0.08, function()
		C.Effects.Afterimage(char)
	end)
	C.Audio.Play("Dodge", root.Position)
end

---------------------------------------------------------------------------
-- Block
---------------------------------------------------------------------------
function Movement.SetBlock(enabled)
	local char = character()
	if enabled and (not char or Movement.IsStunned()) then
		return
	end
	if enabled == blocking then
		return
	end
	blocking = enabled
	Remotes.Get("SetBlock"):FireServer(enabled)
	if char then
		if enabled then
			C.Poses.Hold(char, "Block")
		else
			C.Poses.Release(char)
		end
	end
	updateSprint()
end

function Movement.IsBlocking()
	return blocking
end

---------------------------------------------------------------------------
-- Double jump (air combat)
---------------------------------------------------------------------------
local function onJump()
	local char, humanoid, root = character()
	if not char then
		return
	end
	local state = humanoid:GetState()
	local airborne = state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
	-- JumpRequest repeats while the key is held: require a moment in the air first
	if airborne and not doubleJumpUsed and os.clock() - lastGrounded > 0.2 and (player:GetAttribute("Stamina") or 0) >= 8 then
		doubleJumpUsed = true
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, humanoid.JumpPower * 0.95, v.Z)
		C.Effects.Shockwave(root.Position - Vector3.new(0, 3, 0), 4, Color3.fromRGB(200, 230, 255), 0.3)
		C.Audio.Play("Jump", root.Position)
	end
end

---------------------------------------------------------------------------
-- Reactions
---------------------------------------------------------------------------
local function onKnockback(velocity, blocked)
	local char, _, root = character()
	if not char or typeof(velocity) ~= "Vector3" then
		return
	end
	if Movement.IsDodging() then
		return
	end
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	if flat.Magnitude > 1 then
		push(root, flat, math.min(flat.Magnitude, 80), blocked and 0.08 or 0.18)
	end
	if velocity.Y > 1 then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, math.min(velocity.Y, 60), v.Z)
	end
	C.Poses.Play(char, blocked and "Hit" or "Stagger", blocked and 0.2 or 0.45)
	C.Effects.Shake(blocked and 0.15 or 0.35, 0.2)
	if blocked then
		C.Audio.Play("Block", root.Position)
	end
end

local function onPerfectDodge()
	local char, _, root = character()
	C.Effects.Flash(Color3.fromRGB(170, 210, 255), 0.25, 0.5)
	if root then
		C.Effects.WorldText(root.Position + Vector3.new(0, 4, 0), "PERFECT DODGE", Color3.fromRGB(170, 220, 255), 1.1)
		C.Effects.Afterimage(char, Color3.fromRGB(120, 200, 255))
	end
	C.Audio.Play("Parry")
end

function Movement.Init(registry)
	C = registry
end

function Movement.Start()
	C.Input.Action:Connect(function(action, began)
		if action == "Sprint" then
			sprintHeld = began
			updateSprint()
		elseif action == "SprintToggle" and began then
			sprintToggled = not sprintToggled
			updateSprint()
		elseif action == "Dodge" and began then
			Movement.Dodge()
		elseif action == "Block" then
			Movement.SetBlock(began)
		elseif action == "Jump" then
			onJump()
		end
	end)
	Remotes.Get("Knockback").OnClientEvent:Connect(onKnockback)
	Remotes.Get("PerfectDodge").OnClientEvent:Connect(onPerfectDodge)

	-- Keep the pose in sync if the server drops our block (stamina / guard break)
	player:GetAttributeChangedSignal("Blocking"):Connect(function()
		if player:GetAttribute("Blocking") == false and blocking then
			blocking = false
			local char = character()
			if char then
				C.Poses.Release(char)
			end
		end
	end)
	player:GetAttributeChangedSignal("StunnedUntil"):Connect(function()
		local char = character()
		if char and Movement.IsStunned() then
			C.Poses.Play(char, "Stagger", math.clamp((player:GetAttribute("StunnedUntil") or 0) - workspace:GetServerTimeNow(), 0.3, 1.5))
		end
	end)
	player.CharacterAdded:Connect(function()
		blocking = false
		sprintToggled = false
		sprintSent = false
		doubleJumpUsed = false
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		local _, humanoid = character()
		if humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
			doubleJumpUsed = false
			lastGrounded = os.clock()
		end
		accumulator += dt
		if accumulator >= 0.15 then
			accumulator = 0
			updateSprint()
		end
	end)
end

return Movement

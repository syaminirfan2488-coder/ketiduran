--[[
	Effects (client)
	All visual feedback, built from neon parts, tweens and the default particle
	texture, so no image or mesh assets are required:
	  telegraphs, damage numbers, hit sparks, shockwaves, beams, projectiles,
	  ability visuals, weapon trails, after-images, screen shake and flashes.
	Respects the player's VFX quality, shake and damage-number settings.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Config.Abilities)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer

local Effects = {}
local C

local folder
local rng = Random.new()
local numberPool = {}
local shakeUntil, shakeIntensity = 0, 0
local flashCC

---------------------------------------------------------------------------
-- Primitives
---------------------------------------------------------------------------
local function quality()
	local vfx = C and C.Store.Settings().vfx or "High"
	return vfx == "Low" and 0.35 or (vfx == "Medium" and 0.65 or 1)
end
Effects.Quality = quality

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = folder
	return p
end
Effects.Part = part

local function tween(inst, time, props, style, direction)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end
Effects.Tween = tween

local function fadeOut(p, time, props)
	props = props or {}
	props.Transparency = 1
	tween(p, time, props)
	task.delay(time + 0.05, function()
		p:Destroy()
	end)
end
Effects.FadeOut = fadeOut

local function disc(position, radius, color, transparency, thickness)
	return part({
		Shape = Enum.PartType.Cylinder, Color = color, Transparency = transparency or 0.5,
		Size = Vector3.new(thickness or 0.2, radius * 2, radius * 2),
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
	})
end

-- Ground height under a point (client raycast against the world)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
local function ground(position)
	local world = workspace:FindFirstChild("World")
	groundParams.FilterDescendantsInstances = world and { world, workspace.Terrain } or { workspace.Terrain }
	local result = workspace:Raycast(position + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), groundParams)
	return result and result.Position or position
end
Effects.Ground = ground

---------------------------------------------------------------------------
-- Telegraphs (enemy warnings)
---------------------------------------------------------------------------
local TELEGRAPH = Color3.fromRGB(255, 50, 50)

function Effects.Telegraph(shapes, windup, style)
	local color = TELEGRAPH
	if style == "Ice" then
		color = Color3.fromRGB(120, 200, 255)
	elseif style == "Void" then
		color = Color3.fromRGB(190, 70, 255)
	end
	windup = math.max(0.1, windup or 0.6)
	for _, shape in ipairs(shapes or {}) do
		if shape.k == "circle" then
			local p = ground(shape.p) + Vector3.new(0, 0.12, 0)
			local outline = disc(p, shape.r, color, 0.65)
			local fill = disc(p + Vector3.new(0, 0.02, 0), 0.2, color, 0.35, 0.22)
			tween(fill, windup, { Size = Vector3.new(0.22, shape.r * 2, shape.r * 2) }, Enum.EasingStyle.Linear)
			task.delay(windup, function()
				fadeOut(outline, 0.15)
				fadeOut(fill, 0.15)
			end)
		elseif shape.k == "ring" then
			local p = ground(shape.p) + Vector3.new(0, 0.12, 0)
			local outer = disc(p, shape.ro, color, 0.55)
			local inner
			if (shape.ri or 0) > 0 then
				inner = disc(p + Vector3.new(0, 0.03, 0), shape.ri, Color3.fromRGB(60, 255, 120), 0.6, 0.24)
			end
			tween(outer, windup, { Transparency = 0.3 }, Enum.EasingStyle.Linear)
			task.delay(windup, function()
				fadeOut(outer, 0.15)
				if inner then
					fadeOut(inner, 0.15)
				end
			end)
		elseif shape.k == "rect" then
			local cf = shape.cf
			local base = CFrame.new(ground(cf.Position) + Vector3.new(0, 0.12, 0)) * (cf - cf.Position)
			local outline = part({ Color = color, Transparency = 0.65, Size = Vector3.new(shape.w, 0.2, shape.l), CFrame = base })
			-- fill grows from the attacker's end toward the far end
			local back = base * CFrame.new(0, 0.02, shape.l / 2)
			local fill = part({ Color = color, Transparency = 0.35, Size = Vector3.new(shape.w, 0.22, 0.2), CFrame = back * CFrame.new(0, 0, -0.1) })
			tween(fill, windup, { Size = Vector3.new(shape.w, 0.22, shape.l), CFrame = back * CFrame.new(0, 0, -shape.l / 2) }, Enum.EasingStyle.Linear)
			task.delay(windup, function()
				fadeOut(outline, 0.15)
				fadeOut(fill, 0.15)
			end)
		end
	end
	if C then
		C.Audio.Play("Telegraph")
	end
end

---------------------------------------------------------------------------
-- Damage numbers
---------------------------------------------------------------------------
local NUMBER_COLORS = {
	Player = Color3.fromRGB(255, 80, 80),
	Blocked = Color3.fromRGB(170, 180, 200),
	Heal = Color3.fromRGB(90, 255, 120),
	Burn = Color3.fromRGB(255, 140, 40),
	Ability = Color3.fromRGB(140, 210, 255),
	Default = Color3.fromRGB(255, 255, 255),
	Crit = Color3.fromRGB(255, 210, 60),
}

local function getNumber()
	local entry = table.remove(numberPool)
	if entry then
		return entry
	end
	local anchor = part({ Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2) })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 50)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 160
	gui.Adornee = anchor
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	return { anchor = anchor, gui = gui, label = label }
end

function Effects.Number(position, amount, crit, kind)
	if C and not C.Store.Settings().damageNumbers then
		return
	end
	local entry = getNumber()
	local label = entry.label
	local color = crit and NUMBER_COLORS.Crit or NUMBER_COLORS[kind or "Default"] or NUMBER_COLORS.Default
	label.Text = (kind == "Heal" and "+" or "") .. tostring(amount) .. (crit and "!" or "")
	label.TextColor3 = color
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.2
	local size = crit and 1.45 or (kind == "Player" and 1.1 or 1)
	entry.gui.Size = UDim2.fromOffset(110 * size, 44 * size)
	local start = position + Vector3.new(rng:NextNumber(-1.2, 1.2), rng:NextNumber(0, 1), rng:NextNumber(-1.2, 1.2))
	entry.anchor.CFrame = CFrame.new(start)
	entry.gui.Enabled = true
	tween(entry.anchor, 0.8, { CFrame = CFrame.new(start + Vector3.new(0, 3.5, 0)) })
	task.delay(0.45, function()
		tween(label, 0.35, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	task.delay(0.85, function()
		entry.gui.Enabled = false
		if #numberPool < 40 then
			table.insert(numberPool, entry)
		else
			entry.anchor:Destroy()
		end
	end)
end

function Effects.WorldText(position, text, color, size)
	local anchor = part({ Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(position) })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220 * (size or 1), 60 * (size or 1))
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.1
	label.Parent = gui
	tween(anchor, 1, { CFrame = CFrame.new(position + Vector3.new(0, 3, 0)) })
	task.delay(0.6, function()
		tween(label, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	task.delay(1.1, function()
		anchor:Destroy()
	end)
end

---------------------------------------------------------------------------
-- Impacts
---------------------------------------------------------------------------
function Effects.Spark(position, color, count, speed)
	count = math.max(1, math.floor((count or 6) * quality()))
	for _ = 1, count do
		local dir = rng:NextUnitVector()
		local len = rng:NextNumber(0.8, 1.8)
		local p = part({ Color = color or Color3.fromRGB(255, 240, 200), Size = Vector3.new(0.12, 0.12, len), CFrame = CFrame.lookAt(position, position + dir) })
		fadeOut(p, 0.22, { CFrame = CFrame.lookAt(position + dir * (speed or 4), position + dir * ((speed or 4) + 1)), Size = Vector3.new(0.05, 0.05, len * 0.3) })
	end
end

function Effects.Burst(position, radius, color, time)
	local p = part({ Shape = Enum.PartType.Ball, Color = color, Transparency = 0.25, Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(position) })
	fadeOut(p, time or 0.35, { Size = Vector3.new(radius * 2, radius * 2, radius * 2) })
end

function Effects.Shockwave(position, radius, color, time)
	local p = disc(ground(position) + Vector3.new(0, 0.2, 0), 1, color, 0.2, 0.4)
	fadeOut(p, time or 0.45, { Size = Vector3.new(0.3, radius * 2, radius * 2) })
end

function Effects.Pillar(position, color, height, time)
	local base = ground(position)
	local p = part({ Shape = Enum.PartType.Cylinder, Color = color, Transparency = 0.2, Size = Vector3.new(height, 3, 3),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	fadeOut(p, time or 0.8, { Size = Vector3.new(height, 9, 9) })
end

function Effects.Beam(origin, direction, length, width, color, time)
	local dir = direction.Magnitude > 0 and direction.Unit or Vector3.new(0, 0, -1)
	local center = origin + dir * (length / 2)
	local p = part({ Color = color, Transparency = 0.1, Size = Vector3.new(width, width * 0.6, length), CFrame = CFrame.lookAt(center, center + dir) })
	local core = part({ Color = Color3.new(1, 1, 1), Transparency = 0.1, Size = Vector3.new(width * 0.3, width * 0.2, length), CFrame = p.CFrame })
	fadeOut(p, time or 0.35, { Size = Vector3.new(width * 0.1, width * 0.1, length) })
	fadeOut(core, (time or 0.35) * 0.7)
end

-- Visual projectile; stops at walls (pure cosmetic: the server owns the hit)
function Effects.Orb(origin, direction, speed, range, radius, color, onEnd)
	local dir = direction.Magnitude > 0 and direction.Unit or Vector3.new(0, 0, -1)
	local orb = part({ Shape = Enum.PartType.Ball, Color = color, Size = Vector3.new(radius * 2, radius * 2, radius * 2), CFrame = CFrame.new(origin) })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 6
	light.Parent = orb
	if quality() > 0.5 then
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, radius * 0.6, 0)
		a0.Parent = orb
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -radius * 0.6, 0)
		a1.Parent = orb
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = ColorSequence.new(color)
		trail.Transparency = NumberSequence.new(0.2, 1)
		trail.Lifetime = 0.25
		trail.LightEmission = 1
		trail.Parent = orb
	end
	local travelled = 0
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local world = workspace:FindFirstChild("World")
	params.FilterDescendantsInstances = world and { world, workspace.Terrain } or { workspace.Terrain }
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		local step = speed * dt
		local pos = orb.Position
		local hit = workspace:Raycast(pos, dir * step, params)
		travelled += step
		if hit or travelled >= range or not orb.Parent then
			connection:Disconnect()
			local endPos = hit and hit.Position or pos + dir * step
			if orb.Parent then
				orb:Destroy()
			end
			if onEnd then
				onEnd(endPos)
			end
			return
		end
		orb.CFrame = CFrame.new(pos + dir * step)
	end)
	return orb
end

---------------------------------------------------------------------------
-- Camera feedback
---------------------------------------------------------------------------
function Effects.Shake(intensity, duration)
	if C and not C.Store.Settings().shake then
		return
	end
	local now = os.clock()
	shakeIntensity = math.max(intensity, now < shakeUntil and shakeIntensity or 0)
	shakeUntil = math.max(shakeUntil, now + duration)
end

function Effects.Flash(color, strength, time)
	if not flashCC then
		return
	end
	flashCC.TintColor = color
	flashCC.Brightness = strength or 0.15
	tween(flashCC, time or 0.3, { TintColor = Color3.new(1, 1, 1), Brightness = 0 })
end

---------------------------------------------------------------------------
-- Character effects
---------------------------------------------------------------------------
function Effects.WeaponTrail(character, duration)
	local weapon = character and character:FindFirstChild("Weapon")
	if not weapon then
		return
	end
	for _, trail in ipairs(weapon:GetDescendants()) do
		if trail:IsA("Trail") and trail.Name == "SwingTrail" then
			trail.Enabled = true
			task.delay(duration or 0.25, function()
				trail.Enabled = false
			end)
		end
	end
end

function Effects.Afterimage(character, color)
	if not character or quality() < 0.5 then
		return
	end
	for _, p in ipairs(character:GetChildren()) do
		if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "HumanoidRootPart" then
			local ghost = part({ Color = color or Color3.fromRGB(160, 200, 255), Transparency = 0.5, Size = p.Size, CFrame = p.CFrame, Material = Enum.Material.ForceField })
			fadeOut(ghost, 0.35)
		end
	end
end

function Effects.Aura(character, color, duration)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Rate = 30 * quality()
	emitter.Lifetime = NumberRange.new(0.6, 1)
	emitter.Speed = NumberRange.new(2, 4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.Parent = attachment
	task.delay(duration or 2, function()
		emitter.Enabled = false
		task.wait(1)
		attachment:Destroy()
	end)
end

---------------------------------------------------------------------------
-- Ability visuals (payload from AbilityFX: p = caster, id, o = origin, d = dir, t = target)
---------------------------------------------------------------------------
function Effects.Ability(payload)
	local def = Abilities.Get(payload.id)
	if not def then
		return
	end
	local color = def.Color or Color3.new(1, 1, 1)
	local origin = payload.o
	local dir = payload.d or Vector3.new(0, 0, -1)
	local caster = payload.p
	local character = caster and caster.Character
	if character and caster ~= player and C then
		-- remote players: play the cast pose (local player already did)
		C.Poses.Play(character, def.Ultimate and "Ultimate" or (def.Pose or "Cast"))
	end
	if character then
		Effects.WeaponTrail(character, 0.4)
	end
	local kind = def.Kind
	if def.Ultimate then
		Effects.Pillar(origin, color, 40, 1)
		Effects.Shake(0.6, 0.5)
		if C then
			C.Audio.Play("Ultimate", origin)
		end
	elseif C then
		C.Audio.Play(kind == "Dash" and "Dodge" or "Cast", origin)
	end

	if kind == "Projectile" then
		local count = def.Count or 1
		local spread = math.rad(def.Spread or 0)
		for i = 1, count do
			local angle = count > 1 and (-spread / 2 + spread * (i - 1) / (count - 1)) or 0
			local d = CFrame.Angles(0, angle, 0):VectorToWorldSpace(dir)
			Effects.Orb(origin + Vector3.new(0, 1.5, 0) + d * 2, d, def.Speed or 90, def.Range or 80, math.max(0.6, (def.Radius or 2) * 0.5), color, function(endPos)
				if def.Explode then
					Effects.Burst(endPos, def.Explode, color, 0.35)
					if C then
						C.Audio.Play("Explosion", endPos, 0.6)
					end
				else
					Effects.Spark(endPos, color, 6)
				end
			end)
		end
	elseif kind == "Area" then
		local center = payload.t or origin
		local ticks = def.Ticks or 1
		local interval = def.TickInterval or 0.3
		local delayTime = def.Delay or 0
		local marker = disc(ground(center) + Vector3.new(0, 0.15, 0), def.Radius, color, 0.7)
		task.delay(delayTime + ticks * interval, function()
			fadeOut(marker, 0.3)
		end)
		for tick = 1, ticks do
			task.delay(delayTime + (tick - 1) * interval, function()
				local offset = ticks > 1 and Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * def.Radius * 0.5 or Vector3.zero
				Effects.Shockwave(center + offset, def.Radius * (ticks > 1 and 0.6 or 1), color, 0.4)
				Effects.Burst(ground(center + offset) + Vector3.new(0, 1, 0), def.Radius * 0.35, color, 0.3)
				if def.Ultimate then
					Effects.Beam(center + offset + Vector3.new(0, 60, 0), Vector3.new(0, -1, 0), 60, 3, color, 0.3)
				end
				Effects.Shake(def.Ultimate and 0.5 or 0.2, 0.15)
				if C then
					C.Audio.Play("Explosion", center, 0.5)
				end
			end)
		end
	elseif kind == "Cone" then
		local length = def.Length or 14
		for i = -2, 2 do
			local d = CFrame.Angles(0, math.rad(i * 12), 0):VectorToWorldSpace(dir)
			Effects.Beam(origin + Vector3.new(0, 1, 0), d, length, 1.2, color, 0.3)
		end
		Effects.Burst(origin + dir * (length * 0.5), length * 0.3, color, 0.3)
	elseif kind == "Dash" then
		local distance = def.Distance or 20
		Effects.Beam(origin + Vector3.new(0, 1, 0), dir, distance, def.Width or 4, color, 0.45)
		if character then
			for i = 0, 3 do
				task.delay(i * 0.04, function()
					Effects.Afterimage(character, color)
				end)
			end
		end
	elseif kind == "Beam" then
		task.delay(def.Delay or 0.2, function()
			Effects.Beam(origin + Vector3.new(0, 1.5, 0), dir, def.Length or 50, def.Width or 4, color, 0.5)
			Effects.Shake(0.25, 0.2)
		end)
	elseif kind == "Leap" then
		local landing = origin + dir * (def.Distance or 20)
		task.delay(0.6, function()
			Effects.Shockwave(landing, def.Radius or 10, color, 0.5)
			Effects.Burst(ground(landing) + Vector3.new(0, 1, 0), (def.Radius or 10) * 0.4, color, 0.3)
			Effects.Shake(0.4, 0.25)
			if C then
				C.Audio.Play("Explosion", landing, 0.7)
			end
		end)
	elseif kind == "Buff" then
		Effects.Aura(character, color, def.Duration or 6)
		Effects.Shockwave(origin, 8, color, 0.4)
	elseif kind == "Heal" then
		Effects.Shockwave(origin, def.Radius or 20, Color3.fromRGB(120, 255, 150), 0.6)
		Effects.Aura(character, Color3.fromRGB(120, 255, 150), 1.5)
	end
end

---------------------------------------------------------------------------
-- Player combat broadcasts (CombatFX, unreliable)
---------------------------------------------------------------------------
local function onCombatFX(payload)
	if typeof(payload) ~= "table" then
		return
	end
	local who = payload.p
	local character = who and who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local k = payload.k
	if k == "Light" or k == "Finisher" or k == "Heavy" or k == "Launcher" then
		if who ~= player and character then
			local pose = k == "Heavy" and "Heavy" or (k == "Launcher" and "Launcher" or (payload.air and "Air" or ("Light" .. math.clamp(payload.i or 1, 1, 4))))
			C.Poses.Play(character, pose)
			Effects.WeaponTrail(character, 0.3)
			if root then
				C.Audio.Play(k == "Heavy" and "Heavy" or "Swing", root.Position, 0.7)
			end
		end
	elseif k == "Dodge" then
		if who ~= player and character then
			Effects.Afterimage(character)
			C.Poses.Play(character, "Dodge")
		end
	elseif k == "Parry" and root then
		Effects.Burst(root.Position + root.CFrame.LookVector * 2, 4, Color3.fromRGB(255, 255, 220), 0.25)
		Effects.Spark(root.Position + root.CFrame.LookVector * 2, Color3.fromRGB(255, 240, 150), 14, 7)
		Effects.WorldText(root.Position + Vector3.new(0, 4, 0), "PARRY!", Color3.fromRGB(255, 240, 150), 1.2)
		C.Audio.Play("Parry", root.Position)
		if who == player then
			Effects.Shake(0.35, 0.15)
			Effects.Flash(Color3.fromRGB(255, 250, 220), 0.2, 0.25)
		end
	elseif k == "GuardBreak" and root then
		Effects.Burst(root.Position, 5, Color3.fromRGB(255, 120, 60), 0.3)
		Effects.WorldText(root.Position + Vector3.new(0, 4, 0), "GUARD BROKEN", Color3.fromRGB(255, 120, 60))
		if character then
			C.Poses.Play(character, "Stagger")
		end
	elseif k == "LevelUp" and root then
		Effects.Pillar(root.Position, Color3.fromRGB(255, 220, 120), 30, 1.2)
		Effects.Shockwave(root.Position, 14, Color3.fromRGB(255, 220, 120), 0.8)
		C.Audio.Play("LevelUp", root.Position)
	elseif k == "Potion" and character then
		Effects.Aura(character, payload.c or Color3.fromRGB(120, 255, 150), 1)
	elseif k == "Enhance" and root then
		Effects.Spark(root.Position + Vector3.new(0, 2, 0), Color3.fromRGB(255, 200, 80), 18, 6)
		C.Audio.Play("Reward")
	elseif k == "PlayerDeath" and root then
		Effects.Burst(root.Position, 6, Color3.fromRGB(40, 0, 60), 0.6)
		C.Audio.Play("Death", root.Position)
	end
end

local function onDamage(payload)
	if typeof(payload) ~= "table" or typeof(payload.p) ~= "Vector3" then
		return
	end
	if payload.k == "Parry" then
		return -- shown by the CombatFX parry effect
	elseif payload.k == "Dodge" then
		Effects.WorldText(payload.p, "DODGE", Color3.fromRGB(170, 220, 255), 0.8)
		return
	end
	Effects.Number(payload.p, payload.n or 0, payload.c, payload.k)
	if payload.k ~= "Heal" and payload.k ~= "Burn" then
		Effects.Spark(payload.p, payload.c and Color3.fromRGB(255, 220, 80) or nil, payload.c and 10 or 5)
		C.Audio.Play(payload.c and "Crit" or "Hit", payload.p, 0.8)
	end
end

function Effects.Init(registry)
	C = registry
	folder = Instance.new("Folder")
	folder.Name = "ClientFX"
	folder.Parent = workspace
	flashCC = Instance.new("ColorCorrectionEffect")
	flashCC.Name = "EclipseFlash"
	flashCC.Parent = Lighting
end

function Effects.Start()
	Remotes.Get("CombatFX").OnClientEvent:Connect(onCombatFX)
	Remotes.Get("DamageFX").OnClientEvent:Connect(onDamage)
	Remotes.Get("AbilityFX").OnClientEvent:Connect(function(payload)
		if typeof(payload) == "table" then
			Effects.Ability(payload)
		end
	end)
	-- Screen shake through the humanoid camera offset (no camera takeover)
	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local now = os.clock()
		if now < shakeUntil then
			local s = shakeIntensity * math.clamp((shakeUntil - now) * 4, 0, 1)
			humanoid.CameraOffset = Vector3.new(rng:NextNumber(-s, s), rng:NextNumber(-s, s), rng:NextNumber(-s, s) * 0.5)
		elseif humanoid.CameraOffset ~= Vector3.zero then
			humanoid.CameraOffset = Vector3.zero
		end
	end)
end

return Effects

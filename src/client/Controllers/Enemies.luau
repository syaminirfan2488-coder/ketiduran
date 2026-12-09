--[[
	Enemies (client)
	* Floating health bars (name, level, tier, HP, poise/status) for enemies
	  near the camera; bosses use the big HUD bar instead.
	* Reacts to EnemyFX broadcasts: telegraph shapes, poses, projectiles,
	  impacts, guard/heal/summon effects and death dissolves.
	Purely cosmetic: enemy state lives on the server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Enemies = {}
local C

local BAR_RANGE = 90
local TIER_COLORS = {
	Normal = Color3.fromRGB(230, 230, 230),
	Veteran = Color3.fromRGB(120, 200, 255),
	Elite = Color3.fromRGB(255, 170, 40),
	Boss = Color3.fromRGB(255, 70, 70),
}
local TIER_TAGS = { Normal = "", Veteran = "Veteran ", Elite = "Elite ", Boss = "" }

local bars = {} -- model -> { gui, fill, lag, humanoid }

local function rootOf(model)
	return model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
end

local function createBar(model)
	if bars[model] or model:GetAttribute("IsBoss") then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = rootOf(model)
	if not humanoid or not root then
		return
	end
	local tier = model:GetAttribute("Tier") or "Normal"
	local color = TIER_COLORS[tier] or TIER_COLORS.Normal
	local height = 0
	local ok, size = pcall(function()
		return model:GetExtentsSize()
	end)
	if ok then
		height = size.Y / 2
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "EnemyBar"
	gui.Size = UDim2.fromOffset(150, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height + 1.6, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = BAR_RANGE
	gui.Adornee = root
	gui.Enabled = false

	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 16)
	name.Font = Enum.Font.GothamBold
	name.TextSize = 13
	name.TextColor3 = color
	name.TextStrokeTransparency = 0.3
	name.Text = string.format("%s%s  Lv %d", TIER_TAGS[tier] or "", model:GetAttribute("DisplayName") or model.Name, model:GetAttribute("Level") or 1)
	name.Parent = gui

	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(10, 19)
	back.Size = UDim2.new(1, -20, 0, 8)
	back.BackgroundColor3 = Color3.fromRGB(25, 20, 30)
	back.BorderSizePixel = 0
	back.Parent = gui
	Instance.new("UICorner", back).CornerRadius = UDim.new(0, 3)
	local lag = Instance.new("Frame")
	lag.Size = UDim2.fromScale(1, 1)
	lag.BackgroundColor3 = Color3.fromRGB(255, 230, 180)
	lag.BorderSizePixel = 0
	lag.Parent = back
	Instance.new("UICorner", lag).CornerRadius = UDim.new(0, 3)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = tier == "Elite" and Color3.fromRGB(255, 140, 40) or Color3.fromRGB(220, 50, 60)
	fill.BorderSizePixel = 0
	fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 3)
	local poise = Instance.new("Frame")
	poise.Position = UDim2.new(0, 10, 0, 29)
	poise.Size = UDim2.new(1, -20, 0, 2)
	poise.BackgroundColor3 = Color3.fromRGB(255, 220, 120)
	poise.BorderSizePixel = 0
	poise.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")
	bars[model] = { gui = gui, fill = fill, lag = lag, poise = poise, humanoid = humanoid, root = root, lagValue = 1, shownUntil = 0 }
	humanoid.HealthChanged:Connect(function()
		local bar = bars[model]
		if bar then
			bar.shownUntil = os.clock() + 8
		end
	end)
	model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			local bar = bars[model]
			if bar then
				bar.gui:Destroy()
				bars[model] = nil
			end
		end
	end)
end

local function updateBars(dt)
	local camPos = camera.CFrame.Position
	for model, bar in pairs(bars) do
		local humanoid = bar.humanoid
		local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
		local dist = (bar.root.Position - camPos).Magnitude
		local engaged = hp < 1 or os.clock() < bar.shownUntil or model == C.Combat.GetLockTarget()
		bar.gui.Enabled = humanoid.Health > 0 and dist < BAR_RANGE and (engaged or dist < 45)
		if bar.gui.Enabled then
			bar.fill.Size = UDim2.fromScale(hp, 1)
			bar.lagValue = bar.lagValue > hp and math.max(hp, bar.lagValue - dt * 0.6) or hp
			bar.lag.Size = UDim2.fromScale(bar.lagValue, 1)
			local poise = model:GetAttribute("Poise")
			bar.poise.Size = UDim2.new((poise or 1) * (1 - 20 / 150), 0, 0, 2)
			bar.poise.Visible = poise ~= nil and poise < 1
		end
	end
end

---------------------------------------------------------------------------
-- EnemyFX
---------------------------------------------------------------------------
local function dissolve(model, isBoss)
	local root = rootOf(model)
	if not root then
		return
	end
	local pos = root.Position
	C.Effects.Burst(pos, isBoss and 12 or 5, Color3.fromRGB(90, 30, 140), isBoss and 1.2 or 0.5)
	C.Effects.Spark(pos, Color3.fromRGB(200, 120, 255), isBoss and 30 or 10, isBoss and 12 or 6)
	if isBoss then
		C.Effects.Shake(0.8, 1)
		C.Effects.Pillar(pos, Color3.fromRGB(255, 220, 140), 80, 2)
		C.Effects.Flash(Color3.fromRGB(255, 240, 210), 0.35, 1.2)
	end
	-- fade local copies of the parts (the server removes the model shortly after)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 1 then
			C.Effects.Tween(part, 0.6, { Transparency = 1 })
		end
	end
end

local function onEnemyFX(data)
	if typeof(data) ~= "table" then
		return
	end
	local model = data.m
	local action = data.a
	local root = model and rootOf(model)
	if action == "Telegraph" then
		C.Effects.Telegraph(data.shapes, data.w, data.style)
	elseif action == "Anim" then
		if model then
			C.Poses.Play(model, data.n, data.w)
			if data.n == "Roar" and root then
				C.Audio.Play("Roar", root.Position, model:GetAttribute("IsBoss") and 1.2 or 0.6)
				if model:GetAttribute("IsBoss") then
					C.Effects.Shake(0.3, 0.6)
				end
			elseif (data.n == "Strike" or data.n == "StrikeAlt" or data.n == "Lunge") and root then
				C.Audio.Play("Swing", root.Position, 0.7)
			end
		end
	elseif action == "Projectile" then
		local color = data.c or Color3.fromRGB(255, 90, 60)
		C.Effects.Orb(data.o, data.d, data.sp or 60, data.r or 80, math.max(0.5, (data.rad or 2) * 0.5), color, function(endPos)
			C.Effects.Spark(endPos, color, 6)
		end)
	elseif action == "Impact" then
		local style = data.style
		local color = style == "Ice" and Color3.fromRGB(150, 220, 255) or (style == "Void" and Color3.fromRGB(180, 80, 255) or Color3.fromRGB(255, 120, 50))
		C.Effects.Shockwave(data.p, data.r or 8, color, 0.4)
		C.Effects.Burst(C.Effects.Ground(data.p) + Vector3.new(0, 1, 0), (data.r or 8) * 0.35, color, 0.3)
		local _, _, myRoot = C.Movement.Character()
		if myRoot and (myRoot.Position - data.p).Magnitude < (data.r or 8) + 25 then
			C.Effects.Shake(0.3, 0.2)
		end
		C.Audio.Play("Explosion", data.p, 0.6)
	elseif action == "Guard" and model then
		C.Poses.Play(model, "Block", data.w)
		if root then
			C.Effects.Burst(root.Position, 4, Color3.fromRGB(140, 180, 255), 0.3)
		end
	elseif action == "Heal" and root then
		C.Effects.Shockwave(root.Position, data.r or 20, Color3.fromRGB(120, 255, 140), 0.6)
	elseif action == "Summon" and root then
		C.Effects.Shockwave(root.Position, 16, Color3.fromRGB(170, 60, 255), 0.6)
		C.Effects.Pillar(root.Position, Color3.fromRGB(170, 60, 255), 20, 0.8)
	elseif action == "Alert" and root then
		C.Effects.WorldText(root.Position + Vector3.new(0, 5, 0), "!", Color3.fromRGB(255, 80, 80), 0.6)
	elseif action == "Stagger" and model then
		C.Poses.Play(model, "Stagger")
		if root then
			C.Effects.WorldText(root.Position + Vector3.new(0, 4, 0), "STAGGER", Color3.fromRGB(255, 220, 120), 0.9)
		end
	elseif action == "GuardBreak" and root then
		C.Effects.WorldText(root.Position + Vector3.new(0, 4, 0), "GUARD BREAK", Color3.fromRGB(255, 140, 60), 1)
		C.Effects.Burst(root.Position, 5, Color3.fromRGB(255, 140, 60), 0.3)
	elseif action == "Blocked" and root then
		C.Effects.Spark(root.Position + Vector3.new(0, 1, 0), Color3.fromRGB(180, 200, 255), 6)
		C.Audio.Play("Block", root.Position)
	elseif action == "Cancel" and model then
		C.Poses.Play(model, "Hit")
	elseif action == "Death" and model then
		dissolve(model, data.boss)
	end
end

function Enemies.Init(registry)
	C = registry
end

function Enemies.Start()
	Remotes.Get("EnemyFX").OnClientEvent:Connect(onEnemyFX)
	task.spawn(function()
		local folder = workspace:WaitForChild("Enemies")
		folder.ChildAdded:Connect(function(model)
			model:WaitForChild("HumanoidRootPart", 5) -- streaming may deliver parts late
			model:WaitForChild("Humanoid", 2)
			if model.Parent then
				createBar(model)
			end
		end)
		for _, model in ipairs(folder:GetChildren()) do
			createBar(model)
		end
	end)
	RunService.Heartbeat:Connect(updateBars)
end

return Enemies

--[[
	Boss UI: cinematic intro (camera sweep + name card), the boss health bar
	with phase pips and enrage state, phase announcements and the victory card.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Boss = {}
local ctx, Kit, T
local bar, setHP, nameLabel, titleLabel, phaseLabel, pips, enrageLabel, introCard
local currentModel
local introActive = false

local function bossRoot(model)
	return model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
end

local function showBar(model)
	currentModel = model
	if not model then
		bar.Visible = false
		return
	end
	nameLabel.Text = string.upper(model:GetAttribute("DisplayName") or model.Name)
	titleLabel.Text = model:GetAttribute("Title") or ""
	local count = model:GetAttribute("PhaseCount") or 1
	Kit.Clear(pips, true)
	for i = 1, count do
		local pip = Kit.Frame({ Name = "Pip" .. i, Size = UDim2.fromOffset(18, 6), BackgroundColor3 = T.Ult, LayoutOrder = i, Parent = pips })
		Kit.corner(pip, 3)
	end
	bar.Visible = true
end

local function cinematic(model, duration, name, title, text)
	local root = bossRoot(model)
	if not root or introActive then
		return
	end
	introActive = true
	introCard.BossName.Text = string.upper(name or "")
	introCard.BossTitle.Text = title or ""
	introCard.Quote.Text = text and ('"' .. text .. '"') or ""
	introCard.Visible = true
	for _, label in ipairs({ introCard.BossName, introCard.BossTitle, introCard.Quote }) do
		label.TextTransparency = 1
		Kit.Tween(label, 0.6, { TextTransparency = 0 })
	end
	local previousType = camera.CameraType
	local startCF = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	local look = root.CFrame.LookVector
	local size = model:GetExtentsSize()
	local focus = root.Position + Vector3.new(0, size.Y * 0.25, 0)
	local closeCF = CFrame.lookAt(focus + look * (size.Magnitude * 0.9 + 8) + Vector3.new(0, 3, 0), focus)
	local wideCF = CFrame.lookAt(focus + look * (size.Magnitude * 1.6 + 18) + Vector3.new(6, 10, 0), focus)
	camera.CFrame = wideCF
	local t = TweenService:Create(camera, TweenInfo.new(duration * 0.7, Enum.EasingStyle.Sine), { CFrame = closeCF })
	t:Play()
	ctx.C.Effects.Shake(0.4, duration * 0.6)
	task.delay(duration * 0.8, function()
		TweenService:Create(camera, TweenInfo.new(duration * 0.2), { CFrame = startCF }):Play()
	end)
	task.delay(duration, function()
		camera.CameraType = previousType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or previousType
		for _, label in ipairs({ introCard.BossName, introCard.BossTitle, introCard.Quote }) do
			Kit.Tween(label, 0.5, { TextTransparency = 1 })
		end
		task.delay(0.5, function()
			introCard.Visible = false
		end)
		introActive = false
	end)
end

function Boss.OnEvent(payload)
	if typeof(payload) ~= "table" then
		return
	end
	local model = payload.m
	if payload.t == "Intro" then
		showBar(model)
		cinematic(model, payload.d or 3, payload.name, payload.title, payload.text)
	elseif payload.t == "Start" then
		showBar(model)
	elseif payload.t == "Phase" then
		if model then
			showBar(model)
		end
		phaseLabel.Text = payload.text or ("Phase " .. tostring(payload.phase))
		phaseLabel.TextTransparency = 0
		phaseLabel.Visible = true
		ctx.C.Effects.Shake(0.5, 0.6)
		ctx.C.Effects.Flash(Color3.fromRGB(255, 120, 160), 0.2, 0.6)
		task.delay(3, function()
			Kit.Tween(phaseLabel, 0.6, { TextTransparency = 1 })
		end)
	elseif payload.t == "Enrage" then
		enrageLabel.Visible = true
		ctx.Interface.Toast("The boss is ENRAGED!", "Warning")
		ctx.C.Effects.Flash(Color3.fromRGB(255, 60, 60), 0.25, 0.8)
	elseif payload.t == "Defeated" then
		bar.Visible = false
		enrageLabel.Visible = false
		currentModel = nil
		local feed = ctx.Interface.Get("Feed")
		if feed then
			feed.Banner("VICTORY", (payload.name or "The boss") .. " has fallen", T.Accent)
		end
		ctx.C.Audio.Play("LevelUp")
	elseif payload.t == "Reset" then
		bar.Visible = false
		enrageLabel.Visible = false
		currentModel = nil
		ctx.Interface.Toast("The boss has recovered.", "Warning")
	end
end

function Boss.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	bar = Kit.Frame({ Name = "BossBar", BackgroundTransparency = 1, Size = UDim2.fromOffset(640, 70), Position = UDim2.new(0.5, 0, 0, 18),
		AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = c.Hud })
	nameLabel = Kit.Label({ Text = "", Font = Kit.FontBlack, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 22),
		TextColor3 = Color3.fromRGB(255, 225, 225), TextStrokeTransparency = 0.4, Parent = bar })
	titleLabel = Kit.Label({ Text = "", TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 22),
		TextColor3 = T.Sub, TextStrokeTransparency = 0.6, Parent = bar })
	local _
	_, setHP = Kit.Bar({ Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 38), Parent = bar, TextSize = 11 }, Color3.fromRGB(200, 40, 70), true)
	pips = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 8), Position = UDim2.fromOffset(0, 58), Parent = bar })
	Kit.list(pips, Enum.FillDirection.Horizontal, 4, Enum.HorizontalAlignment.Center)
	enrageLabel = Kit.Label({ Text = "ENRAGED", Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Bad, TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 22), Visible = false, Parent = bar })

	phaseLabel = Kit.Label({ Name = "Phase", Text = "", Font = Kit.FontBlack, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(900, 40), Position = UDim2.new(0.5, 0, 0, 100), AnchorPoint = Vector2.new(0.5, 0), TextColor3 = Color3.fromRGB(255, 150, 190),
		TextStrokeTransparency = 0.3, Visible = false, Parent = c.Overlay })

	introCard = Kit.Frame({ Name = "BossIntro", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = c.Overlay })
	local top = Kit.Frame({ BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.new(1, 0, 0.12, 0), Parent = introCard })
	local bottom = Kit.Frame({ BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.new(1, 0, 0.12, 0), Position = UDim2.fromScale(0, 0.88), Parent = introCard })
	local _top, _bottom = top, bottom
	Kit.Label({ Name = "BossName", Font = Kit.FontBlack, TextSize = 54, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0.8, 0, 0, 60),
		Position = UDim2.new(0.06, 0, 0.62, 0), TextColor3 = Color3.fromRGB(255, 235, 235), TextStrokeTransparency = 0.3, Parent = introCard })
	Kit.Label({ Name = "BossTitle", Font = Kit.FontBold, TextSize = 22, Size = UDim2.new(0.8, 0, 0, 28), Position = UDim2.new(0.06, 0, 0.62, 62),
		TextColor3 = Color3.fromRGB(255, 120, 150), TextStrokeTransparency = 0.5, Parent = introCard })
	Kit.Label({ Name = "Quote", Font = Kit.Font, TextSize = 18, Size = UDim2.new(0.7, 0, 0, 50), Position = UDim2.new(0.06, 0, 0.62, 96),
		TextColor3 = T.Text, TextStrokeTransparency = 0.6, Parent = introCard })
end

function Boss.Start()
	RunService.Heartbeat:Connect(function()
		if not bar.Visible then
			return
		end
		local model = currentModel
		local humanoid = model and model.Parent and model:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			bar.Visible = false
			return
		end
		-- hide when far from the arena (another player's fight)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local center = model:GetAttribute("ArenaCenter")
		if root and typeof(center) == "Vector3" and (root.Position - center).Magnitude > (model:GetAttribute("ArenaRadius") or 50) + 80 then
			bar.Visible = false
			return
		end
		local hp = math.max(0, humanoid.Health)
		setHP(humanoid.MaxHealth > 0 and hp / humanoid.MaxHealth or 0, string.format("%s / %s", Kit.Number(hp), Kit.Number(humanoid.MaxHealth)))
		local phase = model:GetAttribute("Phase") or 1
		for _, pip in ipairs(pips:GetChildren()) do
			if pip:IsA("Frame") then
				local index = tonumber(string.sub(pip.Name, 4)) or 1
				pip.BackgroundColor3 = index <= phase and T.Ult or T.Panel3
			end
		end
		enrageLabel.Visible = model:GetAttribute("Enraged") == true
	end)
end

return Boss

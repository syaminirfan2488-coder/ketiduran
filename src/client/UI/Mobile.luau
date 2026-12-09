--[[
	Mobile controls: thumb-reachable action cluster on the right (attack, heavy,
	dodge, block, sprint, lock-on, potion) and the ability arc. Uses the default
	Roblox thumbstick + jump button for movement. Size follows the
	"Button scale" setting. Only shown on touch devices.
]]

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local Mobile = {}
local ctx, Kit, T
local root, scale
local allowed = false

local function actionButton(text, position, size, action, color, hold)
	local button = Kit.make("TextButton", {
		Text = text, Font = Kit.FontBlack, TextSize = size > 70 and 16 or 12, TextColor3 = T.Text, AutoButtonColor = false,
		BackgroundColor3 = color or T.Panel2, BackgroundTransparency = 0.25, Size = UDim2.fromOffset(size, size),
		Position = position, AnchorPoint = Vector2.new(0.5, 0.5), Parent = root,
	})
	Kit.corner(button, size)
	Kit.stroke(button, Color3.new(1, 1, 1), 2, 0.55)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			button.BackgroundTransparency = 0.05
			ctx.C.Input.Fire(action, true)
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			button.BackgroundTransparency = 0.25
			if hold then
				ctx.C.Input.Fire(action, false)
			end
		end
	end)
	return button
end

local function updateVisibility()
	root.Visible = allowed and ctx.C.Input.IsTouch() and not ctx.Interface.IsPanelOpen()
end

function Mobile.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	root = Kit.Frame({ Name = "MobileControls", BackgroundTransparency = 1, Size = UDim2.fromOffset(360, 330), Position = UDim2.new(1, -10, 1, -10),
		AnchorPoint = Vector2.new(1, 1), Visible = false, Parent = c.Overlay })
	scale = Kit.make("UIScale", { Parent = root })
	-- positions are relative to the bottom-right corner of the cluster
	local function at(x, y)
		return UDim2.new(1, -x, 1, -y)
	end
	actionButton("ATTACK", at(90, 120), 96, "LightAttack", Color3.fromRGB(150, 50, 70), true)
	actionButton("HEAVY", at(190, 70), 62, "HeavyAttack", Color3.fromRGB(120, 60, 50))
	actionButton("DODGE", at(40, 225), 60, "Dodge", Color3.fromRGB(60, 90, 140))
	actionButton("BLOCK", at(190, 160), 58, "Block", Color3.fromRGB(70, 80, 110), true)
	actionButton("SPRINT", at(300, 40), 50, "SprintToggle", T.Panel2)
	actionButton("LOCK", at(300, 100), 46, "LockOn", T.Panel2)
	actionButton("POT", at(250, 210), 46, "QuickHeal", Color3.fromRGB(150, 50, 80))
	actionButton("1", at(120, 250), 54, "Ability1", T.Panel3)
	actionButton("2", at(180, 290), 54, "Ability2", T.Panel3)
	actionButton("3", at(240, 270), 54, "Ability3", T.Panel3)
	actionButton("4", at(300, 220), 54, "Ability4", T.Panel3)
	actionButton("ULT", at(310, 160), 58, "Ultimate", Color3.fromRGB(150, 40, 110))
	-- menu shortcut for touch (panels are also reachable from the HUD buttons)
	Mobile.Root = root
end

function Mobile.SetAllowed(value)
	allowed = value
	updateVisibility()
end

function Mobile.Start()
	local C = ctx.C
	C.Input.DeviceChanged:Connect(updateVisibility)
	C.Input.Action:Connect(function()
		task.defer(updateVisibility)
	end)
	C.Store.Changed:Connect(function()
		scale.Scale = C.Store.Settings().buttonScale or 1
	end)
	player:GetAttributeChangedSignal("Loaded"):Connect(updateVisibility)
	task.spawn(function()
		while true do
			task.wait(0.5)
			updateVisibility()
		end
	end)
end

return Mobile

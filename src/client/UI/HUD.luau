--[[
	HUD: vitals (HP / energy / stamina), level + XP bar, gold, region and
	combat state, active buffs and the menu button row.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Regions = require(Shared.Config.Regions)
local Abilities = require(Shared.Config.Abilities)

local player = Players.LocalPlayer

local HUD = {}
local ctx, Kit, T
local root
local setHP, setEnergy, setStamina, setXP
local levelLabel, goldLabel, regionLabel, combatLabel, pointsLabel, buffRow
local menuButtons = {}

local MENU = {
	{ Action = "Character", Label = "Character" },
	{ Action = "Skills", Label = "Skills" },
	{ Action = "Quests", Label = "Quests" },
	{ Action = "Map", Label = "Map" },
	{ Action = "Party", Label = "Party" },
	{ Action = "Settings", Label = "Settings" },
}

local function refreshMenuHints()
	for action, button in pairs(menuButtons) do
		local hint = ctx.C.Input.Hint(action)
		button.Text = hint ~= "" and string.format("%s  <font color=\"#a59fbe\">[%s]</font>", action, hint) or action
	end
end

-- Buffs granted by consumables (Items.luau) rather than abilities
local ITEM_BUFFS = {
	fury = { Name = "Fury", Color = Color3.fromRGB(255, 120, 90) },
	iron = { Name = "Iron Skin", Color = Color3.fromRGB(160, 190, 220) },
}

local function refreshBuffs()
	Kit.Clear(buffRow, true)
	local now = os.time()
	for name, value in pairs(player:GetAttributes()) do
		if string.sub(name, 1, 5) == "Buff_" and typeof(value) == "number" and value > now then
			local id = string.sub(name, 6)
			local def = Abilities.Get(id) or ITEM_BUFFS[id]
			local chip = Kit.Frame({ Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = T.Panel2, Parent = buffRow })
			Kit.corner(chip, 6)
			Kit.pad(chip, 2, 8)
			Kit.Label({ Text = string.format("%s %ds", def and def.Name or id, math.max(0, math.floor(value - now))), TextSize = 12, Font = Kit.FontBold,
				TextColor3 = def and def.Color or T.Accent, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18), TextWrapped = false, Parent = chip })
		end
	end
end

function HUD.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	root = Kit.Frame({ Name = "HUD", BackgroundTransparency = 1, Visible = false, Parent = c.Hud })

	-- Vitals panel (top-left)
	local vitals = Kit.Frame({ Size = UDim2.fromOffset(330, 92), Position = UDim2.fromOffset(18, 16), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.25, Parent = root })
	Kit.corner(vitals, 10)
	Kit.stroke(vitals, T.Line, 1, 0.4)
	local badge = Kit.Frame({ Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(10, 16), BackgroundColor3 = T.Panel3, Parent = vitals })
	Kit.corner(badge, 30)
	Kit.stroke(badge, T.Accent, 2, 0)
	Kit.gradient(badge, Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 160, 200))
	Kit.Label({ Text = "LV", TextSize = 11, TextColor3 = T.Sub, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 9), Parent = badge })
	levelLabel = Kit.Label({ Text = "1", TextSize = 24, Font = Kit.FontBlack, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 22), Parent = badge })
	Kit.Label({ Text = player.DisplayName, TextSize = 14, Font = Kit.FontBold, Size = UDim2.fromOffset(240, 16), Position = UDim2.fromOffset(80, 8), Parent = vitals })
	local _
	_, setHP = Kit.Bar({ Size = UDim2.fromOffset(234, 18), Position = UDim2.fromOffset(80, 28), Parent = vitals }, T.HP, true)
	_, setEnergy = Kit.Bar({ Size = UDim2.fromOffset(234, 12), Position = UDim2.fromOffset(80, 50), Parent = vitals, TextSize = 10 }, T.Energy)
	_, setStamina = Kit.Bar({ Size = UDim2.fromOffset(234, 8), Position = UDim2.fromOffset(80, 66), Parent = vitals, TextSize = 1 }, T.Stamina)
	pointsLabel = Kit.Label({ Text = "", TextSize = 11, Font = Kit.FontBold, TextColor3 = T.Accent, Size = UDim2.fromOffset(240, 12), Position = UDim2.fromOffset(80, 77), Parent = vitals })

	buffRow = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.fromOffset(330, 24), Position = UDim2.fromOffset(18, 114), Parent = root })
	Kit.list(buffRow, Enum.FillDirection.Horizontal, 4)

	-- XP bar (bottom)
	local xpBack
	xpBack, setXP = Kit.Bar({ Size = UDim2.new(0.5, 0, 0, 8), Position = UDim2.new(0.5, 0, 1, -10), AnchorPoint = Vector2.new(0.5, 1), Parent = root, TextSize = 1, Radius = 3 }, T.XP)
	xpBack.Name = "XPBar"

	-- Gold / region / combat (top-right)
	local info = Kit.Frame({ Size = UDim2.fromOffset(300, 60), Position = UDim2.new(1, -18, 0, 16), AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Parent = root })
	regionLabel = Kit.Label({ Text = "", TextSize = 16, Font = Kit.FontBold, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, 0, 0, 20), TextStrokeTransparency = 0.6, Parent = info })
	goldLabel = Kit.Label({ Text = "", TextSize = 15, Font = Kit.FontBold, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 22), TextStrokeTransparency = 0.6, Parent = info })
	combatLabel = Kit.Label({ Text = "IN COMBAT", TextSize = 12, Font = Kit.FontBlack, TextColor3 = T.Bad, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, 0, 0, 14),
		Position = UDim2.fromOffset(0, 42), Visible = false, Parent = info })

	-- Menu buttons (right side, under info)
	local menu = Kit.Frame({ Size = UDim2.fromOffset(150, 230), Position = UDim2.new(1, -18, 0, 84), AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Parent = root })
	Kit.list(menu, Enum.FillDirection.Vertical, 5, Enum.HorizontalAlignment.Right)
	for i, entry in ipairs(MENU) do
		local button = Kit.Button(entry.Label, { Size = UDim2.fromOffset(140, 30), BackgroundColor3 = T.Panel2, BackgroundTransparency = 0.15, TextSize = 13, LayoutOrder = i, RichText = true }, function()
			c.Interface.TogglePanel(entry.Action)
		end)
		button.Parent = menu
		menuButtons[entry.Action] = button
	end
	HUD.Root = root
end

function HUD.SetVisible(visible)
	root.Visible = visible
end

function HUD.Start()
	local C = ctx.C
	refreshMenuHints()
	C.Input.DeviceChanged:Connect(refreshMenuHints)
	player.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 5) == "Buff_" then
			refreshBuffs()
		end
	end)
	local buffTimer = 0
	RunService.Heartbeat:Connect(function(dt)
		if not root.Visible then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local hp = math.max(0, math.floor(humanoid.Health))
			setHP(humanoid.MaxHealth > 0 and hp / humanoid.MaxHealth or 0, string.format("%s / %s", Kit.Number(hp), Kit.Number(humanoid.MaxHealth)))
		end
		local energy, maxEnergy = player:GetAttribute("Energy") or 0, player:GetAttribute("MaxEnergy") or 100
		setEnergy(energy / math.max(1, maxEnergy), string.format("%d / %d", math.floor(energy), math.floor(maxEnergy)))
		local stamina, maxStamina = player:GetAttribute("Stamina") or 0, player:GetAttribute("MaxStamina") or 100
		setStamina(stamina / math.max(1, maxStamina))
		local xp, xpNext = player:GetAttribute("XP") or 0, player:GetAttribute("XPNext") or 1
		setXP(xp / math.max(1, xpNext))
		levelLabel.Text = tostring(player:GetAttribute("Level") or 1)
		goldLabel.Text = Kit.Number(player:GetAttribute("Gold") or 0) .. " Gold"
		local region = Regions.ById[player:GetAttribute("Region") or ""]
		regionLabel.Text = region and region.Name or ""
		combatLabel.Visible = player:GetAttribute("InCombat") == true
		local sp, st = player:GetAttribute("SkillPoints") or 0, player:GetAttribute("StatPoints") or 0
		local parts = {}
		if st > 0 then
			table.insert(parts, st .. " stat pts")
		end
		if sp > 0 then
			table.insert(parts, sp .. " skill pts")
		end
		pointsLabel.Text = #parts > 0 and (table.concat(parts, "  ·  ") .. " to spend") or ""
		buffTimer += dt
		if buffTimer > 1 then
			buffTimer = 0
			refreshBuffs()
		end
	end)
end

return HUD

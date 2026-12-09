--[[
	Settings: camera shake, damage numbers, VFX quality, SFX / music volume,
	touch button size, plus a controls reference for every input device.
	Saved to the profile through SaveSettings (validated by the server).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local SettingsUI = {}
local ctx, Kit, T
local window, list
local pending = nil

local CONTROLS = {
	{ "Action", "Keyboard / Mouse", "Gamepad", "Touch" },
	{ "Light attack (hold for combo)", "Left click", "RB", "ATTACK" },
	{ "Heavy / launcher (after 3rd hit)", "Right click / T", "RT", "HEAVY" },
	{ "Dodge (i-frames)", "Q", "B", "DODGE" },
	{ "Block / parry (tap just before a hit)", "F (hold)", "LB (hold)", "BLOCK" },
	{ "Sprint", "Shift (hold)", "Left stick click", "SPRINT" },
	{ "Jump / double jump", "Space", "A", "Jump" },
	{ "Abilities 1-4", "1 2 3 4", "D-pad", "1-4" },
	{ "Ultimate", "R", "Y", "ULT" },
	{ "Potion", "H", "LT", "POT" },
	{ "Lock-on / cycle", "Tab", "Right stick click", "LOCK" },
	{ "Interact", "E", "X", "Tap prompt" },
	{ "Menus", "C K L M P O", "Select", "HUD buttons" },
}

local function current()
	local s = ctx.C.Store.Settings()
	return pending or { shake = s.shake, damageNumbers = s.damageNumbers, vfx = s.vfx, sfx = s.sfx, music = s.music, buttonScale = s.buttonScale }
end

local function save(changes)
	pending = current()
	for k, v in pairs(changes) do
		pending[k] = v
	end
	Remotes.Get("SaveSettings"):FireServer(pending)
	-- apply locally right away (the server echoes the saved values on next sync)
	local profile = ctx.C.Store.Get()
	if profile then
		for k, v in pairs(pending) do
			profile.settings[k] = v
		end
		ctx.C.Store.Changed:Fire(profile)
	end
end

local function rowFrame(order, label)
	local row = Kit.Frame({ BackgroundColor3 = T.Panel2, Size = UDim2.new(1, -8, 0, 40), LayoutOrder = order, Parent = list })
	Kit.corner(row, 8)
	Kit.Label({ Text = label, Font = Kit.FontBold, TextSize = 14, Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = row })
	local controls = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(0.5, -12, 1, 0), Position = UDim2.fromScale(0.5, 0), Parent = row })
	Kit.list(controls, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	return controls
end

local function choice(parent, options, value, onPick)
	for i, option in ipairs(options) do
		local selected = option.Value == value
		Kit.Button(option.Label, { Size = UDim2.fromOffset(76, 28), TextSize = 12, LayoutOrder = i,
			BackgroundColor3 = selected and Color3.fromRGB(90, 130, 90) or T.Panel3 }, function()
			onPick(option.Value)
		end).Parent = parent
	end
end

local function stepper(parent, value, step, min, max, display, onChange)
	Kit.Button("-", { Size = UDim2.fromOffset(30, 28), LayoutOrder = 1 }, function()
		onChange(math.clamp(math.floor((value - step) * 100 + 0.5) / 100, min, max))
	end).Parent = parent
	Kit.Label({ Text = display(value), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromOffset(60, 28), LayoutOrder = 2, Parent = parent })
	Kit.Button("+", { Size = UDim2.fromOffset(30, 28), LayoutOrder = 3 }, function()
		onChange(math.clamp(math.floor((value + step) * 100 + 0.5) / 100, min, max))
	end).Parent = parent
end

local function refresh()
	if not window.Visible then
		return
	end
	Kit.Clear(list, true)
	local s = current()
	choice(rowFrame(1, "Camera shake"), { { Label = "On", Value = true }, { Label = "Off", Value = false } }, s.shake, function(v)
		save({ shake = v })
	end)
	choice(rowFrame(2, "Damage numbers"), { { Label = "On", Value = true }, { Label = "Off", Value = false } }, s.damageNumbers, function(v)
		save({ damageNumbers = v })
	end)
	choice(rowFrame(3, "Effects quality"), { { Label = "Low", Value = "Low" }, { Label = "Medium", Value = "Medium" }, { Label = "High", Value = "High" } }, s.vfx, function(v)
		save({ vfx = v })
	end)
	local function percent(v)
		return string.format("%d%%", math.floor(v * 100 + 0.5))
	end
	stepper(rowFrame(4, "Sound effects volume"), s.sfx, 0.1, 0, 1, percent, function(v)
		save({ sfx = v })
	end)
	stepper(rowFrame(5, "Music volume"), s.music, 0.1, 0, 1, percent, function(v)
		save({ music = v })
	end)
	stepper(rowFrame(6, "Touch button size"), s.buttonScale, 0.1, 0.7, 1.4, function(v)
		return string.format("%.1fx", v)
	end, function(v)
		save({ buttonScale = v })
	end)
	Kit.Label({ Text = "CONTROLS", Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = 20, Parent = list })
	for i, line in ipairs(CONTROLS) do
		local row = Kit.Frame({ BackgroundTransparency = i == 1 and 1 or 0.4, BackgroundColor3 = T.Panel2, Size = UDim2.new(1, -8, 0, 24), LayoutOrder = 20 + i, Parent = list })
		for col = 1, 4 do
			Kit.Label({ Text = line[col], TextSize = 12, Font = i == 1 and Kit.FontBlack or Kit.Font, TextColor3 = i == 1 and T.Sub or T.Text,
				Size = UDim2.new(col == 1 and 0.34 or 0.22, 0, 1, 0), Position = UDim2.new(col == 1 and 0 or (0.34 + (col - 2) * 0.22), 8, 0, 0),
				TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		end
	end
	local persistent = ctx.C.Store.Attr("Persistent", true)
	Kit.Label({ Text = persistent and "Progress saves automatically every 2 minutes and when you leave." or "Studio test mode: progress is NOT saved.",
		TextSize = 12, TextColor3 = persistent and T.Sub or T.Bad, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 60, Parent = list })
end

function SettingsUI.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	local content
	window, content = Kit.Window(c.Panels, "Settings", UDim2.fromOffset(720, 560), function()
		c.Interface.ClosePanels()
	end)
	SettingsUI.Frame = window
	list = Kit.Scroll({ Parent = content })
	Kit.list(list, Enum.FillDirection.Vertical, 6)
end

function SettingsUI.Open()
	pending = nil
	window.Visible = true
	refresh()
end

function SettingsUI.Close()
	window.Visible = false
	pending = nil
end

function SettingsUI.Start()
	ctx.C.Store.Changed:Connect(refresh)
end

return SettingsUI

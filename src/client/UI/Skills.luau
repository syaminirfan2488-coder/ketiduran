--[[
	Skill tree: five paths, each a small tree of nodes laid out by Node {Col, Row}
	with connector lines for prerequisites. Selecting a node shows its details;
	learning spends skill points (validated by the server) and actives can be
	slotted to hotbar 1-4, ultimates to the ultimate slot.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Config.Abilities)
local Remotes = require(Shared.Remotes)

local Skills = {}
local ctx, Kit, T
local window, tabs, canvas, detail, pointsLabel
local currentPath = Abilities.Paths[1].Id
local selected = nil

local COL_W, ROW_H = 150, 74

local function nodeState(profile, id)
	if profile.abilities.unlocked[id] then
		return "Learned"
	end
	local ok = Abilities.CanUnlock(profile, id)
	return ok and "Available" or "Locked"
end

local function describe(def)
	local lines = {}
	if def.Kind ~= "Passive" then
		table.insert(lines, string.format("%s%s  ·  %d energy  ·  %.0fs cooldown", def.Ultimate and "ULTIMATE · " or "", def.Kind, def.Energy or 0, def.Cooldown or 0))
		if def.Damage then
			table.insert(lines, string.format("%.0f%% %s damage%s", def.Damage * 100, def.Scaling == "Ability" and "ability" or "attack",
				(def.Ticks or 1) > 1 and string.format(" x%d hits", def.Ticks) or ((def.Count or 1) > 1 and string.format(" x%d", def.Count) or "")))
		end
	else
		table.insert(lines, "Passive")
		local bonus = {}
		for stat, value in pairs(def.Stats or {}) do
			table.insert(bonus, string.format("+%s %s", math.abs(value) < 1 and string.format("%.0f%%", value * 100) or tostring(value), stat))
		end
		table.sort(bonus)
		if #bonus > 0 then
			table.insert(lines, table.concat(bonus, ", "))
		end
	end
	return table.concat(lines, "\n")
end

local function showDetail(id)
	selected = id
	Kit.Clear(detail, true)
	local C = ctx.C
	local profile = C.Store.Get()
	local def = id and Abilities.Get(id)
	if not def or not profile then
		Kit.Label({ Text = "Select a skill.", TextColor3 = T.Sub, Parent = detail })
		return
	end
	Kit.Label({ Text = def.Name, Font = Kit.FontBlack, TextSize = 18, TextColor3 = def.Color or T.Accent, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = detail })
	Kit.Label({ Text = string.format("Requires level %d  ·  Cost %d SP", def.Level or 1, def.Cost or 1), TextSize = 12, TextColor3 = T.Sub,
		AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = detail })
	Kit.Label({ Text = describe(def), TextSize = 13, TextColor3 = T.Good, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, Parent = detail })
	Kit.Label({ Text = def.Description or "", TextSize = 13, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4, Parent = detail })
	local state = nodeState(profile, id)
	local actions = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 5, Parent = detail })
	Kit.make("UIGridLayout", { CellSize = UDim2.fromOffset(104, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = actions })
	if state == "Available" then
		Kit.Button("Learn", { BackgroundColor3 = Color3.fromRGB(70, 120, 70) }, function()
			Remotes.Get("UnlockSkill"):FireServer(id)
		end).Parent = actions
	elseif state == "Locked" then
		local _, reason = Abilities.CanUnlock(profile, id)
		Kit.Label({ Text = reason or "Locked", TextColor3 = T.Bad, TextSize = 13, LayoutOrder = 6, AutomaticSize = Enum.AutomaticSize.Y, Parent = detail })
	elseif def.Kind ~= "Passive" then
		if def.Ultimate then
			local equipped = profile.abilities.ultimate == id
			Kit.Button(equipped and "Equipped" or "Set Ultimate", { BackgroundColor3 = equipped and T.Panel2 or Color3.fromRGB(130, 50, 100) }, function()
				if not equipped then
					Remotes.Get("SetHotbar"):FireServer(Abilities.HotbarSize + 1, id)
				end
			end).Parent = actions
		else
			for slot = 1, Abilities.HotbarSize do
				local here = profile.abilities.hotbar[slot] == id
				Kit.Button(here and ("Slot " .. slot .. " ✔") or ("To slot " .. slot), { BackgroundColor3 = here and Color3.fromRGB(70, 120, 70) or T.Panel3, LayoutOrder = slot }, function()
					Remotes.Get("SetHotbar"):FireServer(slot, here and "" or id)
				end).Parent = actions
			end
		end
	end
end

local function drawLine(a, b, color)
	local delta = b - a
	local length = delta.Magnitude
	local line = Kit.Frame({ BackgroundColor3 = color, Size = UDim2.fromOffset(length, 3), Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2),
		AnchorPoint = Vector2.new(0.5, 0.5), Rotation = math.deg(math.atan2(delta.Y, delta.X)), ZIndex = 1, Parent = canvas })
	return line
end

local function nodeCenter(def)
	return Vector2.new(20 + (def.Node.Col - 1) * COL_W + 65, 14 + (def.Node.Row - 1) * ROW_H + 26)
end

local function refresh()
	if not window.Visible then
		return
	end
	local C = ctx.C
	local profile = C.Store.Get()
	if not profile then
		return
	end
	pointsLabel.Text = string.format("Skill points: %d", profile.skillPoints)
	for _, button in ipairs(tabs:GetChildren()) do
		if button:IsA("TextButton") then
			button.BackgroundColor3 = button.Name == currentPath and T.Panel3 or T.Panel2
		end
	end
	Kit.Clear(canvas)
	local list = Abilities.ForPath(currentPath)
	local byId = {}
	for _, entry in ipairs(list) do
		byId[entry.Id] = entry
	end
	-- connectors first
	for _, def in ipairs(list) do
		for _, req in ipairs(def.Requires or {}) do
			local other = byId[req]
			if other then
				local learned = profile.abilities.unlocked[def.Id] and profile.abilities.unlocked[req]
				drawLine(nodeCenter(other), nodeCenter(def), learned and T.Accent or T.Line)
			end
		end
	end
	for _, def in ipairs(list) do
		local state = nodeState(profile, def.Id)
		local center = nodeCenter(def)
		local color = state == "Learned" and (def.Color or T.Accent) or (state == "Available" and Color3.fromRGB(90, 160, 90) or T.Panel2)
		local node = Kit.Button("", { Size = UDim2.fromOffset(130, 52), Position = UDim2.fromOffset(center.X, center.Y), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = T.Panel, ZIndex = 2 }, function()
			showDetail(def.Id)
		end)
		node.Parent = canvas
		Kit.stroke(node, color, selected == def.Id and 3 or 2, 0)
		local tag = def.Ultimate and "ULT" or (def.Kind == "Passive" and "PASSIVE" or "ACTIVE")
		Kit.Label({ Text = def.Name, TextSize = 12, Font = Kit.FontBold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
			TextColor3 = state == "Locked" and T.Sub or T.Text, Size = UDim2.new(1, -8, 0, 30), Position = UDim2.fromOffset(4, 2), Parent = node })
		Kit.Label({ Text = string.format("%s · Lv%d", tag, def.Level or 1), TextSize = 10, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
			TextColor3 = color, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 1, -17), Parent = node })
	end
	showDetail(selected)
end

function Skills.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	local content
	window, content = Kit.Window(c.Panels, "Skills", UDim2.fromOffset(900, 580), function()
		c.Interface.ClosePanels()
	end)
	Skills.Frame = window
	tabs = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), Parent = content })
	Kit.list(tabs, Enum.FillDirection.Horizontal, 6)
	for i, path in ipairs(Abilities.Paths) do
		local button = Kit.Button(path.Name, { Name = path.Id, Size = UDim2.fromOffset(150, 30), TextSize = 12, TextColor3 = path.Color, LayoutOrder = i }, function()
			currentPath = path.Id
			selected = nil
			refresh()
		end)
		button.Parent = tabs
	end
	pointsLabel = Kit.Label({ Text = "", Font = Kit.FontBold, TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(120, 30), LayoutOrder = 10, Parent = tabs })
	canvas = Kit.Frame({ BackgroundColor3 = T.Bg, BackgroundTransparency = 0.35, Size = UDim2.new(1, -290, 1, -44), Position = UDim2.fromOffset(0, 42), ClipsDescendants = true, Parent = content })
	Kit.corner(canvas, 8)
	local right = Kit.Frame({ BackgroundColor3 = T.Bg, BackgroundTransparency = 0.3, Size = UDim2.new(0, 280, 1, -44), Position = UDim2.new(1, -280, 0, 42), Parent = content })
	Kit.corner(right, 8)
	Kit.pad(right, 12)
	detail = Kit.Scroll({ Parent = right })
	Kit.list(detail, Enum.FillDirection.Vertical, 8)
end

function Skills.Open()
	window.Visible = true
	refresh()
end

function Skills.Close()
	window.Visible = false
end

function Skills.Start()
	ctx.C.Store.Changed:Connect(refresh)
end

return Skills

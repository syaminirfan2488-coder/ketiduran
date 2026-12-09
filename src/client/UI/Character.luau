--[[
	Character panel
	Left: equipment slots + derived stats + attribute allocation.
	Right: inventory grid (rarity coloured, sortable) with an item detail card
	(equip / unequip / use / sell). All actions are server requests.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Config.Items)
local Rarity = require(Shared.Config.Rarity)
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local Character = {}
local ctx, Kit, T
local window, equipList, statsList, grid, detail, capacityLabel
local selectedUid = nil
local filter = "All"

local STAT_LABELS = {
	{ "MaxHP", "Max HP", "%d" }, { "Attack", "Attack", "%d" }, { "AbilityPower", "Ability Power", "%d" }, { "Defense", "Defense", "%d" },
	{ "CritChance", "Crit Chance", "pct" }, { "CritDamage", "Crit Damage", "x" }, { "MaxEnergy", "Max Energy", "%d" },
	{ "MaxStamina", "Max Stamina", "%d" }, { "EnergyRegen", "Energy Regen", "%.1f/s" }, { "CooldownReduction", "Cooldown Reduction", "pct" },
	{ "DamageReduction", "Damage Reduction", "pct" }, { "Lifesteal", "Lifesteal", "pct" }, { "MoveSpeed", "Move Speed", "pct" },
}

local ATTRIBUTES = {
	{ "STR", "Strength", "Attack, crit damage" },
	{ "VIT", "Vitality", "HP, defense" },
	{ "SPI", "Spirit", "Ability power, energy" },
	{ "AGI", "Agility", "Stamina, crit chance, speed" },
}

local function formatStat(value, fmt)
	if fmt == "pct" then
		return string.format("%.1f%%", value * 100)
	elseif fmt == "x" then
		return string.format("%.2fx", value)
	end
	if fmt == "%d" then
		return tostring(math.floor(value))
	end
	return string.format(fmt, value)
end

local function statLines(def, enh)
	local lines = {}
	if def.Stats then
		local mult = 1 + (enh or 0) * GameConfig.Shop.EnhanceStatPerLevel
		for stat, value in pairs(def.Stats) do
			local pct = Items.PercentStats[stat]
			local v = pct and value or value * mult
			table.insert(lines, string.format("+%s %s", pct and string.format("%.0f%%", v * 100) or tostring(math.floor(v)), Items.StatNames and Items.StatNames[stat] or stat))
		end
		table.sort(lines)
	end
	return lines
end

local function itemName(entry, def)
	return def.Name .. ((entry.enh or 0) > 0 and (" +" .. entry.enh) or "")
end

---------------------------------------------------------------------------
-- Detail card
---------------------------------------------------------------------------
local function showDetail(uid)
	selectedUid = uid
	Kit.Clear(detail, true)
	local C = ctx.C
	local entry = uid and C.Store.FindEntry(uid)
	local def = entry and Items.Get(entry.id)
	if not def then
		Kit.Label({ Text = "Select an item to see its details.", TextColor3 = T.Sub, AutomaticSize = Enum.AutomaticSize.Y, Parent = detail })
		return
	end
	local color = Rarity.Color(def.Rarity)
	Kit.Label({ Text = itemName(entry, def), Font = Kit.FontBlack, TextSize = 18, TextColor3 = color, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = detail })
	local typeLine = def.Type == "Equipment" and string.format("%s %s%s", def.Rarity, def.Slot, def.Style and (" · " .. def.Style) or "") or (def.Rarity .. " " .. def.Type)
	Kit.Label({ Text = typeLine .. string.format("   ·   Lv %d", def.Level or 1), TextSize = 13, TextColor3 = T.Sub, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = detail })
	for i, line in ipairs(statLines(def, entry.enh)) do
		Kit.Label({ Text = line, TextSize = 14, TextColor3 = T.Good, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 + i, Parent = detail })
	end
	if def.Use then
		local parts = {}
		if def.Use.Heal then
			table.insert(parts, string.format("Restores %d%% HP", math.floor(def.Use.Heal * 100 + 0.5)))
		end
		if def.Use.Energy then
			table.insert(parts, string.format("Restores %d%% energy", math.floor(def.Use.Energy * 100 + 0.5)))
		end
		if def.Use.Stamina then
			table.insert(parts, "Restores stamina")
		end
		if def.Use.Buff then
			table.insert(parts, string.format("Grants a %ds buff", math.floor(def.Use.Buff.Duration or 0)))
		end
		Kit.Label({ Text = table.concat(parts, ". "), TextSize = 14, TextColor3 = T.Good, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 20, Parent = detail })
	end
	if def.Description then
		Kit.Label({ Text = def.Description, TextSize = 13, TextColor3 = T.Sub, Font = Enum.Font.GothamMedium, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 21, Parent = detail })
	end
	local profile = C.Store.Get()
	if def.Level and profile and profile.level < def.Level then
		Kit.Label({ Text = "Requires level " .. def.Level, TextSize = 13, TextColor3 = T.Bad, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 22, Parent = detail })
	end
	Kit.Label({ Text = string.format("Sell value: %d gold%s", math.max(1, math.floor(def.Price * GameConfig.Shop.SellRatio * (1 + (entry.enh or 0) * 0.15))),
		entry.qty > 1 and (" each (x" .. entry.qty .. ")") or ""), TextSize = 12, TextColor3 = T.Gold, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 23, Parent = detail })

	local actions = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 30, Parent = detail })
	Kit.list(actions, Enum.FillDirection.Horizontal, 6)
	local equipped = C.Store.IsEquipped(uid)
	if def.Type == "Equipment" then
		if equipped then
			Kit.Button("Unequip", { Size = UDim2.fromOffset(96, 32) }, function()
				Remotes.Get("UnequipItem"):FireServer(def.Slot)
			end).Parent = actions
		else
			Kit.Button("Equip", { Size = UDim2.fromOffset(96, 32), BackgroundColor3 = Color3.fromRGB(60, 110, 70) }, function()
				Remotes.Get("EquipItem"):FireServer(uid)
				C.Audio.Play("Equip")
			end).Parent = actions
		end
	elseif def.Type == "Consumable" then
		Kit.Button("Use", { Size = UDim2.fromOffset(96, 32), BackgroundColor3 = Color3.fromRGB(60, 110, 70) }, function()
			Remotes.Get("UseItem"):FireServer(uid)
		end).Parent = actions
	end
	local sellable = not equipped and def.Rarity ~= "Mythic" and entry.id ~= "sunstone_shard"
	if sellable then
		Kit.Button("Sell 1", { Size = UDim2.fromOffset(80, 32), BackgroundColor3 = Color3.fromRGB(120, 90, 40) }, function()
			Remotes.Get("SellItem"):FireServer(uid, 1)
		end).Parent = actions
		if entry.qty > 1 then
			Kit.Button("Sell all", { Size = UDim2.fromOffset(80, 32), BackgroundColor3 = Color3.fromRGB(120, 70, 40) }, function()
				Remotes.Get("SellItem"):FireServer(uid, entry.qty)
			end).Parent = actions
		end
	end
end

---------------------------------------------------------------------------
-- Equipment + stats
---------------------------------------------------------------------------
local function refreshLeft()
	local C = ctx.C
	local profile = C.Store.Get()
	Kit.Clear(equipList, true)
	Kit.Clear(statsList, true)
	if not profile then
		return
	end
	for i, slot in ipairs(Items.Slots) do
		local uid = profile.equipment[slot]
		local entry = uid and C.Store.FindEntry(uid)
		local def = entry and Items.Get(entry.id)
		local row = Kit.Button("", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = T.Panel2, LayoutOrder = i }, function()
			if entry then
				showDetail(uid)
			end
		end)
		row.Parent = equipList
		Kit.Label({ Text = slot, TextSize = 12, TextColor3 = T.Sub, Size = UDim2.new(0, 70, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = row })
		Kit.Label({ Text = def and itemName(entry, def) or "— empty —", TextSize = 13, Font = Kit.FontBold, TextColor3 = def and Rarity.Color(def.Rarity) or T.Sub,
			Size = UDim2.new(1, -90, 1, 0), Position = UDim2.fromOffset(84, 0), TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	end

	local stats = C.Store.Stats()
	if stats then
		for i, info in ipairs(STAT_LABELS) do
			local value = stats[info[1]]
			if value and (value ~= 0 or info[3] ~= "pct") then
				local row = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = i, Parent = statsList })
				Kit.Label({ Text = info[2], TextSize = 12, TextColor3 = T.Sub, Size = UDim2.new(0.6, 0, 1, 0), Parent = row })
				Kit.Label({ Text = formatStat(value, info[3]), TextSize = 12, Font = Kit.FontBold, TextXAlignment = Enum.TextXAlignment.Right,
					Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.fromScale(0.6, 0), Parent = row })
			end
		end
	end
	local points = profile.statPoints
	Kit.Label({ Text = string.format("ATTRIBUTES  <font color=\"#ffbe5a\">(%d points)</font>", points), Font = Kit.FontBlack, TextSize = 12,
		TextColor3 = T.Sub, LayoutOrder = 50, Parent = statsList })
	for i, info in ipairs(ATTRIBUTES) do
		local row = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 50 + i, Parent = statsList })
		Kit.Label({ Text = string.format("<b>%s</b> %d  <font color=\"#a59fbe\" size=\"11\">%s</font>", info[2], profile.stats[info[1]] or 0, info[3]),
			TextSize = 13, Size = UDim2.new(1, -70, 1, 0), Parent = row })
		if points > 0 then
			Kit.Button("+1", { Size = UDim2.fromOffset(30, 24), Position = UDim2.new(1, -66, 0, 2), BackgroundColor3 = Color3.fromRGB(60, 110, 70), TextSize = 12 }, function()
				Remotes.Get("AllocateStat"):FireServer(info[1], 1)
			end).Parent = row
			Kit.Button("+5", { Size = UDim2.fromOffset(30, 24), Position = UDim2.new(1, -32, 0, 2), BackgroundColor3 = Color3.fromRGB(60, 110, 70), TextSize = 12 }, function()
				Remotes.Get("AllocateStat"):FireServer(info[1], math.min(5, points))
			end).Parent = row
		end
	end
end

---------------------------------------------------------------------------
-- Inventory grid
---------------------------------------------------------------------------
local function refreshGrid()
	local C = ctx.C
	local profile = C.Store.Get()
	Kit.Clear(grid, true)
	if not profile then
		return
	end
	capacityLabel.Text = string.format("%d / %d", #profile.inventory, GameConfig.InventoryCapacity)
	for index, entry in ipairs(profile.inventory) do
		local def = Items.Get(entry.id)
		if def and (filter == "All" or def.Type == filter) then
			local color = Rarity.Color(def.Rarity)
			local cell = Kit.Button("", { Size = UDim2.fromOffset(74, 74), BackgroundColor3 = T.Panel2, LayoutOrder = index }, function()
				showDetail(entry.uid)
			end)
			cell.Parent = grid
			Kit.stroke(cell, color, entry.uid == selectedUid and 3 or 1.5, entry.uid == selectedUid and 0 or 0.25)
			local swatch = Kit.Frame({ Size = UDim2.new(1, -10, 0, 6), Position = UDim2.fromOffset(5, 5), BackgroundColor3 = def.Color or color, Parent = cell })
			Kit.corner(swatch, 3)
			Kit.Label({ Text = def.Name, TextSize = 10, Font = Kit.FontBold, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, -6, 0, 40), Position = UDim2.fromOffset(3, 14), Parent = cell })
			local corner = entry.qty > 1 and ("x" .. entry.qty) or ((entry.enh or 0) > 0 and ("+" .. entry.enh) or "")
			Kit.Label({ Text = corner, TextSize = 11, Font = Kit.FontBlack, TextXAlignment = Enum.TextXAlignment.Right,
				Size = UDim2.new(1, -8, 0, 14), Position = UDim2.new(0, 4, 1, -17), Parent = cell })
			if C.Store.IsEquipped(entry.uid) then
				Kit.Label({ Text = "E", TextSize = 11, Font = Kit.FontBlack, TextColor3 = T.Accent, Size = UDim2.fromOffset(14, 14), Position = UDim2.new(0, 5, 1, -17), Parent = cell })
			end
		end
	end
end

local function refresh()
	if not window or not window.Visible then
		return
	end
	refreshLeft()
	refreshGrid()
	if selectedUid and not ctx.C.Store.FindEntry(selectedUid) then
		selectedUid = nil
	end
	showDetail(selectedUid)
end

function Character.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	local content
	window, content = Kit.Window(c.Panels, "Character", UDim2.fromOffset(980, 580), function()
		c.Interface.ClosePanels()
	end)
	Character.Frame = window

	local left = Kit.Frame({ BackgroundColor3 = T.Bg, BackgroundTransparency = 0.3, Size = UDim2.new(0, 300, 1, 0), Parent = content })
	Kit.corner(left, 8)
	Kit.pad(left, 10)
	local leftScroll = Kit.Scroll({ Parent = left })
	Kit.list(leftScroll, Enum.FillDirection.Vertical, 8)
	Kit.Label({ Text = "EQUIPMENT", Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = 1, Parent = leftScroll })
	equipList = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = leftScroll })
	Kit.list(equipList, Enum.FillDirection.Vertical, 4)
	Kit.Label({ Text = "STATS", Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = 3, Parent = leftScroll })
	statsList = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4, Parent = leftScroll })
	Kit.list(statsList, Enum.FillDirection.Vertical, 3)

	local middle = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, -580, 1, 0), Position = UDim2.fromOffset(310, 0), Parent = content })
	local toolbar = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = middle })
	Kit.list(toolbar, Enum.FillDirection.Horizontal, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	for i, f in ipairs({ "All", "Equipment", "Consumable", "Material" }) do
		Kit.Button(f == "Equipment" and "Gear" or (f == "Consumable" and "Use" or (f == "Material" and "Mats" or f)), { Size = UDim2.fromOffset(52, 26), TextSize = 11, LayoutOrder = i }, function()
			filter = f
			refreshGrid()
		end).Parent = toolbar
	end
	for i, mode in ipairs({ "Rarity", "Level", "Type" }) do
		Kit.Button("Sort: " .. mode, { Size = UDim2.fromOffset(78, 26), TextSize = 11, LayoutOrder = 10 + i, BackgroundColor3 = T.Panel2 }, function()
			Remotes.Get("SortInventory"):FireServer(mode)
		end).Parent = toolbar
	end
	capacityLabel = Kit.Label({ Text = "", TextSize = 12, TextColor3 = T.Sub, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(70, 26), LayoutOrder = 20, Parent = toolbar })
	grid = Kit.Scroll({ Size = UDim2.new(1, 0, 1, -36), Position = UDim2.fromOffset(0, 36), Parent = middle })
	Kit.make("UIGridLayout", { CellSize = UDim2.fromOffset(74, 74), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })

	local right = Kit.Frame({ BackgroundColor3 = T.Bg, BackgroundTransparency = 0.3, Size = UDim2.new(0, 260, 1, 0), Position = UDim2.new(1, -260, 0, 0), Parent = content })
	Kit.corner(right, 8)
	Kit.pad(right, 12)
	detail = Kit.Scroll({ Parent = right })
	Kit.list(detail, Enum.FillDirection.Vertical, 6)
end

function Character.Open()
	window.Visible = true
	refresh()
end

function Character.Close()
	window.Visible = false
end

function Character.Start()
	ctx.C.Store.Changed:Connect(refresh)
end

return Character

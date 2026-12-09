--[[
	Shop panel: Buy (the merchant's stock), Sell (anything sellable in the
	inventory) and Enhance (blacksmiths only: +1..+10 for gold + materials).
	Prices shown here are informational; the server charges the real cost.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Config.Items)
local Rarity = require(Shared.Config.Rarity)
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Util.Formulas)
local Remotes = require(Shared.Remotes)

local Shop = {}
local ctx, Kit, T
local window, titleLabel, tabs, list, goldLabel
local current -- payload from the server
local tab = "Buy"

local function statSummary(def, enh)
	local parts = {}
	if def.Stats then
		local mult = 1 + (enh or 0) * GameConfig.Shop.EnhanceStatPerLevel
		for stat, value in pairs(def.Stats) do
			local pct = Items.PercentStats[stat]
			table.insert(parts, string.format("+%s %s", pct and string.format("%.0f%%", value * 100) or tostring(math.floor(value * mult)), Items.StatNames[stat] or stat))
		end
		table.sort(parts)
	elseif def.Description then
		table.insert(parts, def.Description)
	end
	return table.concat(parts, "  ·  ")
end

local function row(order, def, title, subtitle, buttonText, buttonColor, onClick, disabled)
	local frame = Kit.Frame({ Size = UDim2.new(1, -8, 0, 52), BackgroundColor3 = T.Panel2, LayoutOrder = order, Parent = list })
	Kit.corner(frame, 8)
	local bar = Kit.Frame({ Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = Rarity.Color(def.Rarity), Parent = frame })
	Kit.corner(bar, 3)
	Kit.Label({ Text = title, Font = Kit.FontBold, TextSize = 14, TextColor3 = Rarity.Color(def.Rarity), Size = UDim2.new(1, -160, 0, 20), Position = UDim2.fromOffset(14, 6),
		TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = frame })
	Kit.Label({ Text = subtitle, TextSize = 12, TextColor3 = T.Sub, Size = UDim2.new(1, -160, 0, 18), Position = UDim2.fromOffset(14, 27),
		TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = frame })
	local button = Kit.Button(buttonText, { Size = UDim2.fromOffset(136, 34), Position = UDim2.new(1, -144, 0.5, -17), TextSize = 13,
		BackgroundColor3 = disabled and T.Panel3 or buttonColor, TextColor3 = disabled and T.Sub or T.Text }, function()
		if not disabled then
			onClick()
		end
	end)
	button.Parent = frame
	return frame
end

local function refresh()
	if not window.Visible or not current then
		return
	end
	local C = ctx.C
	local profile = C.Store.Get()
	if not profile then
		return
	end
	goldLabel.Text = Kit.Number(profile.gold) .. " Gold"
	for _, button in ipairs(tabs:GetChildren()) do
		if button:IsA("TextButton") then
			button.BackgroundColor3 = button.Name == tab and T.Panel3 or T.Panel2
			button.Visible = button.Name ~= "Enhance" or current.blacksmith
		end
	end
	Kit.Clear(list, true)
	if tab == "Buy" then
		for i, item in ipairs(current.items or {}) do
			local def = Items.Get(item.id)
			if def then
				local affordable = profile.gold >= item.price
				local levelOk = profile.level >= (def.Level or 1)
				local subtitle = string.format("Lv %d %s  ·  %s", def.Level or 1, def.Type == "Equipment" and def.Slot or def.Type, statSummary(def))
				if not levelOk then
					subtitle ..= "  ·  needs a higher level to use"
				end
				row(i, def, def.Name, subtitle, string.format("Buy  %s g", Kit.Number(item.price)), Color3.fromRGB(70, 120, 70), function()
					Remotes.Get("BuyItem"):FireServer(current.shop, item.id, 1)
				end, not affordable)
			end
		end
	elseif tab == "Sell" then
		local order = 0
		for _, entry in ipairs(profile.inventory) do
			local def = Items.Get(entry.id)
			if def and not C.Store.IsEquipped(entry.uid) and def.Rarity ~= "Mythic" and entry.id ~= "sunstone_shard" then
				order += 1
				local value = math.max(1, math.floor(def.Price * GameConfig.Shop.SellRatio * (1 + (entry.enh or 0) * 0.15)))
				row(order, def, def.Name .. ((entry.enh or 0) > 0 and (" +" .. entry.enh) or "") .. (entry.qty > 1 and (" x" .. entry.qty) or ""),
					statSummary(def, entry.enh), string.format("Sell  %s g", Kit.Number(value)), Color3.fromRGB(130, 95, 40), function()
						Remotes.Get("SellItem"):FireServer(entry.uid, 1)
					end)
			end
		end
		if order == 0 then
			Kit.Label({ Text = "Nothing to sell. (Equipped, mythic and story items cannot be sold.)", TextColor3 = T.Sub, AutomaticSize = Enum.AutomaticSize.Y, Parent = list })
		end
	elseif tab == "Enhance" and current.blacksmith then
		local order = 0
		for _, entry in ipairs(profile.inventory) do
			local def = Items.Get(entry.id)
			if def and def.Type == "Equipment" then
				order += 1
				local enh = entry.enh or 0
				if enh >= GameConfig.Shop.EnhanceMax then
					row(order, def, def.Name .. " +" .. enh, "Maximum enhancement reached", "MAX", T.Panel3, function() end, true)
				else
					local gold, qty = Formulas.EnhanceCost(def, enh)
					local material = Items.EnhanceMaterial(def.Level)
					local matDef = Items.Get(material)
					local have = C.Store.CountItem(material)
					local can = profile.gold >= gold and have >= qty
					local subtitle = string.format("+%d → +%d  ·  %s g + %d %s (have %d)", enh, enh + 1, Kit.Number(gold), qty, matDef and matDef.Name or material, have)
					row(order, def, def.Name .. (enh > 0 and (" +" .. enh) or "") .. (C.Store.IsEquipped(entry.uid) and "  (equipped)" or ""), subtitle,
						"Enhance", Color3.fromRGB(150, 100, 40), function()
							Remotes.Get("EnhanceItem"):FireServer(current.shop, entry.uid)
						end, not can)
				end
			end
		end
	end
end

function Shop.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	local content
	window, content = Kit.Window(c.Panels, "Shop", UDim2.fromOffset(720, 560), function()
		c.Interface.ClosePanels()
	end)
	Shop.Frame = window
	titleLabel = Kit.Label({ Text = "", Font = Kit.FontBlack, TextSize = 16, Size = UDim2.new(1, -200, 0, 24), Parent = content })
	goldLabel = Kit.Label({ Text = "", Font = Kit.FontBold, TextColor3 = T.Gold, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(190, 24),
		Position = UDim2.new(1, -190, 0, 0), Parent = content })
	tabs = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Position = UDim2.fromOffset(0, 30), Parent = content })
	Kit.list(tabs, Enum.FillDirection.Horizontal, 6)
	for i, name in ipairs({ "Buy", "Sell", "Enhance" }) do
		Kit.Button(name, { Name = name, Size = UDim2.fromOffset(110, 30), LayoutOrder = i }, function()
			tab = name
			refresh()
		end).Parent = tabs
	end
	list = Kit.Scroll({ Size = UDim2.new(1, 0, 1, -72), Position = UDim2.fromOffset(0, 70), Parent = content })
	Kit.list(list, Enum.FillDirection.Vertical, 6)
end

function Shop.Open(payload)
	if typeof(payload) ~= "table" then
		return
	end
	current = payload
	tab = payload.tab == "Enhance" and payload.blacksmith and "Enhance" or "Buy"
	titleLabel.Text = payload.name or "Shop"
	window.Visible = true
	refresh()
end

function Shop.Close()
	window.Visible = false
end

function Shop.Start()
	ctx.C.Store.Changed:Connect(refresh)
end

return Shop

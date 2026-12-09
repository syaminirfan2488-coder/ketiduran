--[[
	Hotbar: abilities 1-4, ultimate (with the Eclipse gauge) and the potion
	slot. Shows key hints for the active device, energy costs and cooldowns.
	Slots are clickable / tappable.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Abilities = require(Shared.Config.Abilities)
local Items = require(Shared.Config.Items)
local GameConfig = require(Shared.Config.GameConfig)

local player = Players.LocalPlayer

local Hotbar = {}
local ctx, Kit, T
local root
local slots = {}
local potionSlot

local function makeSlot(parent, index, size, onClick)
	local frame = Kit.Button("", { Size = UDim2.fromOffset(size, size), BackgroundColor3 = T.Panel, BackgroundTransparency = 0.1, LayoutOrder = index }, onClick)
	frame.Parent = parent
	Kit.corner(frame, 10)
	local stroke = Instance.new("UIStroke")
	stroke.Color = T.Line
	stroke.Thickness = 2
	stroke.Parent = frame
	local icon = Kit.Frame({ Name = "Icon", Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = T.Panel2, Parent = frame })
	Kit.corner(icon, 8)
	Kit.gradient(icon, Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 120, 140))
	local name = Kit.Label({ Name = "AbilityName", Text = "", TextSize = 11, Font = Kit.FontBold, TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -8, 0, 26), Position = UDim2.new(0, 4, 0.5, -13), TextStrokeTransparency = 0.4, Parent = frame })
	local key = Kit.Label({ Name = "Key", Text = "", TextSize = 11, Font = Kit.FontBlack, TextColor3 = T.Accent, Size = UDim2.fromOffset(40, 14),
		Position = UDim2.fromOffset(6, 3), TextWrapped = false, TextStrokeTransparency = 0.3, Parent = frame })
	local cost = Kit.Label({ Name = "Cost", Text = "", TextSize = 10, Font = Kit.FontBold, TextColor3 = T.Energy, TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.fromOffset(40, 14), Position = UDim2.new(1, -46, 1, -17), TextWrapped = false, TextStrokeTransparency = 0.3, Parent = frame })
	local cooldown = Kit.Frame({ Name = "Cooldown", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), ZIndex = 4, Parent = frame })
	Kit.corner(cooldown, 10)
	local cdText = Kit.Label({ Name = "CDText", Text = "", TextSize = 20, Font = Kit.FontBlack, TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1), ZIndex = 5, TextStrokeTransparency = 0.2, Parent = frame })
	return { frame = frame, stroke = stroke, icon = icon, name = name, key = key, cost = cost, cooldown = cooldown, cdText = cdText }
end

local function shortName(name)
	if #name <= 12 then
		return name
	end
	local words = string.split(name, " ")
	return words[#words]
end

local function refresh()
	local profile = ctx.C.Store.Get()
	local input = ctx.C.Input
	for i, slot in ipairs(slots) do
		local id
		if profile then
			id = i <= Abilities.HotbarSize and profile.abilities.hotbar[i] or profile.abilities.ultimate
		end
		local def = id and id ~= "" and Abilities.Get(id)
		slot.id = def and id or nil
		slot.name.Text = def and shortName(def.Name) or (i <= Abilities.HotbarSize and "Empty" or "Ultimate")
		slot.name.TextColor3 = def and T.Text or T.Sub
		slot.icon.BackgroundColor3 = def and def.Color or T.Panel2
		slot.icon.BackgroundTransparency = def and 0.35 or 0
		slot.cost.Text = def and def.Energy and def.Energy > 0 and tostring(def.Energy) or ""
		slot.key.Text = input.Hint(i <= Abilities.HotbarSize and ("Ability" .. i) or "Ultimate")
	end
	potionSlot.key.Text = input.Hint("QuickHeal")
	local potions = 0
	if profile then
		for _, entry in ipairs(profile.inventory) do
			local def = Items.Get(entry.id)
			if def and def.Use and def.Use.Heal then
				potions += entry.qty
			end
		end
	end
	potionSlot.name.Text = "Potion"
	potionSlot.cost.Text = "x" .. potions
	potionSlot.cost.TextColor3 = potions > 0 and T.Good or T.Bad
end

function Hotbar.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	root = Kit.Frame({ Name = "Hotbar", BackgroundTransparency = 1, Size = UDim2.fromOffset(520, 90), Position = UDim2.new(0.5, 0, 1, -24),
		AnchorPoint = Vector2.new(0.5, 1), Visible = false, Parent = c.Hud })
	Kit.list(root, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
	for i = 1, Abilities.HotbarSize + 1 do
		local size = i == Abilities.HotbarSize + 1 and 82 or 66
		local slot = makeSlot(root, i, size, function()
			ctx.C.Combat.UseAbility(i)
		end)
		slots[i] = slot
	end
	local ult = slots[Abilities.HotbarSize + 1]
	ult.stroke.Color = T.Ult
	ult.gauge = Kit.Frame({ Name = "Gauge", BackgroundColor3 = T.Ult, BackgroundTransparency = 0.55, Size = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1), ZIndex = 2, Parent = ult.frame })
	Kit.corner(ult.gauge, 10)
	potionSlot = makeSlot(root, 10, 56, function()
		ctx.C.Input.Fire("QuickHeal", true)
	end)
	potionSlot.icon.BackgroundColor3 = Color3.fromRGB(220, 70, 90)
	potionSlot.icon.BackgroundTransparency = 0.4
	Hotbar.Root = root
end

function Hotbar.SetVisible(visible)
	root.Visible = visible
end

function Hotbar.Start()
	local C = ctx.C
	C.Store.Changed:Connect(refresh)
	C.Input.DeviceChanged:Connect(refresh)
	refresh()
	RunService.Heartbeat:Connect(function()
		if not root.Visible then
			return
		end
		local energy = player:GetAttribute("Energy") or 0
		for i, slot in ipairs(slots) do
			local def = slot.id and Abilities.Get(slot.id)
			local left, total = 0, 1
			if slot.id then
				left, total = C.Store.CooldownLeft(slot.id)
			end
			slot.cooldown.Size = UDim2.fromScale(1, left > 0 and math.clamp(left / total, 0, 1) or 0)
			slot.cdText.Text = left > 0.05 and (left >= 10 and string.format("%d", math.floor(left)) or string.format("%.1f", left)) or ""
			local affordable = not def or energy >= (def.Energy or 0)
			slot.cost.TextColor3 = affordable and T.Energy or T.Bad
			if i == Abilities.HotbarSize + 1 then
				local ult = (player:GetAttribute("Ult") or 0) / GameConfig.Ultimate.Max
				slot.gauge.Size = UDim2.fromScale(1, math.clamp(ult, 0, 1))
				slot.stroke.Thickness = ult >= 1 and (2 + math.sin(os.clock() * 6) * 1.2 + 1.2) or 2
			end
		end
		local ready = (player:GetAttribute("PotionReadyAt") or 0) - workspace:GetServerTimeNow()
		potionSlot.cdText.Text = ready > 0.05 and string.format("%.0f", math.ceil(ready)) or ""
		potionSlot.cooldown.Size = UDim2.fromScale(1, ready > 0 and math.clamp(ready / 6, 0, 1) or 0)
	end)
end

return Hotbar

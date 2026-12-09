--[[
	Quest tracker (right side): the tracked quest with live objective progress,
	plus a compact list of other active quests (dailies included).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local NPCs = require(Shared.Config.NPCs)

local Tracker = {}
local ctx, Kit, T
local root, list

local TYPE_COLORS = {
	Main = Color3.fromRGB(255, 200, 90),
	Side = Color3.fromRGB(140, 210, 255),
	Daily = Color3.fromRGB(150, 255, 170),
}

local function questBlock(id, state, detailed, order)
	local def = Quests.Get(id)
	if not def then
		return
	end
	local block = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = list })
	Kit.list(block, Enum.FillDirection.Vertical, 2)
	Kit.Label({ Text = def.Name, Font = Kit.FontBold, TextSize = detailed and 15 or 13, TextColor3 = TYPE_COLORS[def.Type] or T.Text,
		AutomaticSize = Enum.AutomaticSize.Y, TextStrokeTransparency = 0.6, Parent = block })
	if not detailed then
		return
	end
	local ready = true
	for i, objective in ipairs(def.Objectives) do
		local count = objective.Count or 1
		local progress = state.progress[i] or 0
		local done = progress >= count
		ready = ready and done
		local text = objective.Text or objective.Type
		if count > 1 then
			text = string.format("%s  %d/%d", text, math.min(progress, count), count)
		end
		Kit.Label({ Text = (done and "✔ " or "• ") .. text, TextSize = 13, TextColor3 = done and T.Good or T.Text, AutomaticSize = Enum.AutomaticSize.Y,
			TextStrokeTransparency = 0.7, Parent = block })
	end
	if ready and def.TurnIn then
		local npc = NPCs.Get(def.TurnIn)
		Kit.Label({ Text = "→ Return to " .. (npc and npc.Name or def.TurnIn), TextSize = 13, Font = Kit.FontBold, TextColor3 = T.Accent,
			AutomaticSize = Enum.AutomaticSize.Y, TextStrokeTransparency = 0.6, Parent = block })
	end
end

local function refresh()
	Kit.Clear(list, true)
	local profile = ctx.C.Store.Get()
	if not profile then
		return
	end
	local tracked = profile.quests.tracked
	local order = 1
	if tracked ~= "" and profile.quests.active[tracked] then
		questBlock(tracked, profile.quests.active[tracked], true, order)
		order += 1
	end
	local others = {}
	for id in pairs(profile.quests.active) do
		if id ~= tracked then
			table.insert(others, id)
		end
	end
	table.sort(others, function(a, b)
		local da, db = Quests.Get(a), Quests.Get(b)
		local ra = da and (da.Type == "Main" and 0 or (da.Type == "Side" and 1 or 2)) or 3
		local rb = db and (db.Type == "Main" and 0 or (db.Type == "Side" and 1 or 2)) or 3
		if ra == rb then
			return a < b
		end
		return ra < rb
	end)
	for i, id in ipairs(others) do
		if i > 4 then
			break
		end
		questBlock(id, profile.quests.active[id], false, order)
		order += 1
	end
	root.Visible = root:GetAttribute("Allowed") == true and order > 1
end

function Tracker.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	root = Kit.Frame({ Name = "Tracker", Size = UDim2.fromOffset(280, 0), AutomaticSize = Enum.AutomaticSize.Y, Position = UDim2.new(1, -180, 0, 84),
		AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.45, Visible = false, Parent = c.Hud })
	Kit.corner(root, 10)
	Kit.pad(root, 10)
	Kit.list(root, Enum.FillDirection.Vertical, 6)
	Kit.Label({ Text = "QUESTS", Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = 0, Parent = root })
	list = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = root })
	Kit.list(list, Enum.FillDirection.Vertical, 8)
	Tracker.Root = root
end

function Tracker.SetVisible(visible)
	root:SetAttribute("Allowed", visible)
	refresh()
end

function Tracker.Start()
	ctx.C.Store.Changed:Connect(refresh)
end

return Tracker

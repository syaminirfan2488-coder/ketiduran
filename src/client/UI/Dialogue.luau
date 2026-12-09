--[[
	Dialogue box: NPC name/title, typewriter text, an optional quest card
	(objectives + rewards) and the option list sent by the server. Choices are
	sent back as option ids; the server re-validates everything.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Config.Items)
local Rarity = require(Shared.Config.Rarity)
local Remotes = require(Shared.Remotes)

local Dialogue = {}
local ctx, Kit, T
local box, nameLabel, titleLabel, textLabel, options, questCard
local typing = 0

local KIND_COLORS = {
	Accept = Color3.fromRGB(70, 120, 70),
	TurnIn = Color3.fromRGB(150, 110, 40),
	Offer = Color3.fromRGB(70, 90, 140),
	Shop = Color3.fromRGB(110, 80, 50),
	Enhance = Color3.fromRGB(120, 70, 40),
	Bye = Color3.fromRGB(70, 50, 60),
}

local function typewrite(text)
	typing += 1
	local token = typing
	textLabel.Text = text
	textLabel.MaxVisibleGraphemes = 0
	local length = utf8.len(text) or #text
	task.spawn(function()
		local shown = 0
		while shown < length and token == typing do
			shown = math.min(length, shown + 2)
			textLabel.MaxVisibleGraphemes = shown
			task.wait(0.015)
		end
		if token == typing then
			textLabel.MaxVisibleGraphemes = -1
		end
	end)
end

local function renderQuest(quest)
	Kit.Clear(questCard, true)
	questCard.Visible = quest ~= nil
	if not quest then
		return
	end
	Kit.Label({ Text = string.format("%s  <font color=\"#a59fbe\">Lv %d %s</font>", quest.name, quest.level or 1, quest.type == "Main" and "Story" or "Side"),
		Font = Kit.FontBold, TextSize = 14, TextColor3 = T.Accent, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = questCard })
	for i, objective in ipairs(quest.objectives or {}) do
		Kit.Label({ Text = string.format("• %s%s", objective.text, objective.count > 1 and string.format("  %d/%d", math.min(objective.progress, objective.count), objective.count) or ""),
			TextSize = 13, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 + i, Parent = questCard })
	end
	local r = quest.rewards or {}
	local parts = { Kit.Number(r.xp or 0) .. " XP", Kit.Number(r.gold or 0) .. " gold" }
	if (r.skillPoints or 0) > 0 then
		table.insert(parts, r.skillPoints .. " skill point(s)")
	end
	for _, item in ipairs(r.items or {}) do
		local def = Items.Get(item.id)
		if def then
			table.insert(parts, string.format("<font color=\"#%s\">%s%s</font>", Rarity.Color(def.Rarity):ToHex(), def.Name, item.qty > 1 and (" x" .. item.qty) or ""))
		end
	end
	Kit.Label({ Text = "Rewards: " .. table.concat(parts, ", "), TextSize = 13, TextColor3 = T.Gold, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 20, Parent = questCard })
end

function Dialogue.Show(payload)
	nameLabel.Text = payload.name or ""
	titleLabel.Text = payload.title or ""
	typewrite(payload.text or "")
	renderQuest(payload.quest)
	Kit.Clear(options, true)
	for i, option in ipairs(payload.options or {}) do
		local button = Kit.Button(option.label, { Size = UDim2.new(1, 0, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 14, LayoutOrder = i,
			BackgroundColor3 = KIND_COLORS[option.kind] or T.Panel3 }, function()
			Remotes.Get("DialogueChoice"):FireServer(option.id)
		end)
		Kit.pad(button, 0, 12)
		button.Parent = options
	end
	if ctx.C.Input.IsGamepad() then
		task.defer(Kit.FocusFirst, options)
	end
end

function Dialogue.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	box = Kit.Frame({ Name = "Dialogue", Size = UDim2.new(0, 820, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Position = UDim2.new(0.5, 0, 1, -30),
		AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.08, Visible = false, Parent = c.Panels })
	Kit.corner(box, 12)
	Kit.stroke(box, T.Accent, 1.5, 0.3)
	Kit.pad(box, 16)
	Kit.list(box, Enum.FillDirection.Vertical, 8)
	Dialogue.Frame = box
	local header = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 1, Parent = box })
	nameLabel = Kit.Label({ Font = Kit.FontBlack, TextSize = 20, TextColor3 = T.Accent, Size = UDim2.new(0.5, 0, 1, 0), Parent = header })
	titleLabel = Kit.Label({ TextSize = 13, TextColor3 = T.Sub, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0.5, -40, 1, 0), Position = UDim2.fromScale(0.5, 0), Parent = header })
	Kit.Button("X", { Size = UDim2.fromOffset(28, 24), Position = UDim2.new(1, -28, 0, 0), BackgroundColor3 = Color3.fromRGB(90, 40, 60) }, function()
		Remotes.Get("DialogueChoice"):FireServer("bye")
		c.Interface.ClosePanels()
	end).Parent = header
	textLabel = Kit.Label({ TextSize = 16, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = box })
	questCard = Kit.Frame({ BackgroundColor3 = T.Panel, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, Visible = false, Parent = box })
	Kit.corner(questCard, 8)
	Kit.pad(questCard, 10)
	Kit.list(questCard, Enum.FillDirection.Vertical, 4)
	options = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4, Parent = box })
	Kit.list(options, Enum.FillDirection.Vertical, 5)
end

function Dialogue.Open(payload)
	box.Visible = true
	if payload then
		Dialogue.Show(payload)
	end
end

function Dialogue.Close()
	box.Visible = false
	typing += 1
end

return Dialogue

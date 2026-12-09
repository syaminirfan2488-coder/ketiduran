--[[
	Quest journal: active quests grouped by type (story / side / daily) with
	objectives, rewards and a Track button; plus story progress.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local NPCs = require(Shared.Config.NPCs)
local Items = require(Shared.Config.Items)
local Rarity = require(Shared.Config.Rarity)
local Remotes = require(Shared.Remotes)

local QuestsUI = {}
local ctx, Kit, T
local window, list, detail
local selected

local GROUPS = { { "Main", "STORY" }, { "Side", "SIDE QUESTS" }, { "Daily", "DAILY" } }

local function showDetail(id)
	selected = id
	Kit.Clear(detail, true)
	local profile = ctx.C.Store.Get()
	local def = id and Quests.Get(id)
	local state = def and profile and profile.quests.active[id]
	if not def or not state then
		Kit.Label({ Text = "Select a quest.", TextColor3 = T.Sub, Parent = detail })
		return
	end
	Kit.Label({ Text = def.Name, Font = Kit.FontBlack, TextSize = 18, TextColor3 = T.Accent, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = detail })
	if def.Offer then
		Kit.Label({ Text = def.Offer, TextSize = 13, TextColor3 = T.Sub, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = detail })
	end
	local ready = true
	for i, objective in ipairs(def.Objectives) do
		local count = objective.Count or 1
		local progress = math.min(state.progress[i] or 0, count)
		ready = ready and progress >= count
		Kit.Label({ Text = string.format("%s %s  %d/%d", progress >= count and "✔" or "•", objective.Text or objective.Type, progress, count),
			TextSize = 14, TextColor3 = progress >= count and T.Good or T.Text, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 + i, Parent = detail })
	end
	if def.TurnIn then
		local npc = NPCs.Get(def.TurnIn)
		Kit.Label({ Text = (ready and "Ready! Return to " or "Turn in to ") .. (npc and npc.Name or def.TurnIn), TextSize = 13, Font = Kit.FontBold,
			TextColor3 = ready and T.Accent or T.Sub, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 20, Parent = detail })
	elseif def.Type == "Daily" then
		Kit.Label({ Text = "Completes automatically. Resets daily (UTC).", TextSize = 12, TextColor3 = T.Sub, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 20, Parent = detail })
	end
	local rewards = state.rewards or def.Rewards or {}
	local parts = {}
	if rewards.XP then
		table.insert(parts, Kit.Number(rewards.XP) .. " XP")
	end
	if rewards.Gold then
		table.insert(parts, Kit.Number(rewards.Gold) .. " gold")
	end
	if rewards.SkillPoints then
		table.insert(parts, rewards.SkillPoints .. " skill point" .. (rewards.SkillPoints > 1 and "s" or ""))
	end
	Kit.Label({ Text = "Rewards: " .. table.concat(parts, ", "), TextSize = 13, TextColor3 = T.Gold, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 21, Parent = detail })
	for i, item in ipairs(rewards.Items or {}) do
		local itemDef = Items.Get(item.Id)
		if itemDef then
			Kit.Label({ Text = string.format("  %s%s", itemDef.Name, (item.Qty or 1) > 1 and (" x" .. item.Qty) or ""), TextSize = 13,
				TextColor3 = Rarity.Color(itemDef.Rarity), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 21 + i, Parent = detail })
		end
	end
	local tracked = profile.quests.tracked == id
	Kit.Button(tracked and "Tracking" or "Track quest", { Size = UDim2.fromOffset(140, 32), BackgroundColor3 = tracked and T.Panel2 or Color3.fromRGB(70, 110, 160), LayoutOrder = 40 }, function()
		Remotes.Get("TrackQuest"):FireServer(tracked and "" or id)
	end).Parent = detail
end

local function refresh()
	if not window.Visible then
		return
	end
	Kit.Clear(list, true)
	local profile = ctx.C.Store.Get()
	if not profile then
		return
	end
	local order = 0
	-- story progress summary
	local mainDone = 0
	for _, id in ipairs(Quests.MainOrder or {}) do
		if profile.quests.completed[id] then
			mainDone += 1
		end
	end
	order += 1
	Kit.Label({ Text = string.format("Story progress: %d / %d chapters", mainDone, #(Quests.MainOrder or {})), TextColor3 = T.Accent, Font = Kit.FontBold, TextSize = 13, LayoutOrder = order, Parent = list })
	for _, group in ipairs(GROUPS) do
		local ids = {}
		for id in pairs(profile.quests.active) do
			local def = Quests.Get(id)
			if def and def.Type == group[1] then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		order += 1
		Kit.Label({ Text = group[2] .. string.format("  (%d)", #ids), Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = order, Parent = list })
		if #ids == 0 then
			order += 1
			Kit.Label({ Text = group[1] == "Main" and "Speak with quest givers (!) to continue the story." or "None active.", TextSize = 12, TextColor3 = T.Sub,
				AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = list })
		end
		for _, id in ipairs(ids) do
			order += 1
			local def = Quests.Get(id)
			local isTracked = profile.quests.tracked == id
			Kit.Button((isTracked and "► " or "") .. def.Name, { Size = UDim2.new(1, -8, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 13,
				BackgroundColor3 = selected == id and T.Panel3 or T.Panel2, LayoutOrder = order }, function()
				showDetail(id)
				refresh()
			end).Parent = list
		end
	end
	if selected and not profile.quests.active[selected] then
		selected = nil
	end
	showDetail(selected or profile.quests.tracked ~= "" and profile.quests.tracked or nil)
end

function QuestsUI.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	local content
	window, content = Kit.Window(c.Panels, "Quest Journal", UDim2.fromOffset(860, 540), function()
		c.Interface.ClosePanels()
	end)
	QuestsUI.Frame = window
	local left = Kit.Frame({ BackgroundColor3 = T.Bg, BackgroundTransparency = 0.3, Size = UDim2.new(0, 330, 1, 0), Parent = content })
	Kit.corner(left, 8)
	Kit.pad(left, 10)
	list = Kit.Scroll({ Parent = left })
	Kit.list(list, Enum.FillDirection.Vertical, 5)
	local right = Kit.Frame({ BackgroundColor3 = T.Bg, BackgroundTransparency = 0.3, Size = UDim2.new(1, -340, 1, 0), Position = UDim2.fromOffset(340, 0), Parent = content })
	Kit.corner(right, 8)
	Kit.pad(right, 14)
	detail = Kit.Scroll({ Parent = right })
	Kit.list(detail, Enum.FillDirection.Vertical, 8)
end

function QuestsUI.Open()
	window.Visible = true
	refresh()
end

function QuestsUI.Close()
	window.Visible = false
end

function QuestsUI.Start()
	ctx.C.Store.Changed:Connect(refresh)
end

return QuestsUI

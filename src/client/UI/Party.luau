--[[
	Party panel: current party (leader, members with level / HP), invite other
	players on the server, leave / kick, and the incoming invite popup.
	Party members share boss credit and kill XP nearby (server rules).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer

local Party = {}
local ctx, Kit, T
local window, list, invitePopup, partyHud

local function memberLine(parent, member, order, isLeader, canKick)
	local row = Kit.Frame({ BackgroundColor3 = T.Panel2, Size = UDim2.new(1, -8, 0, 40), LayoutOrder = order, Parent = parent })
	Kit.corner(row, 8)
	Kit.Label({ Text = string.format("%s%s  <font color=\"#a59fbe\">Lv %s</font>", isLeader and "★ " or "", member.DisplayName, tostring(member:GetAttribute("Level") or "?")),
		Font = Kit.FontBold, TextSize = 14, Size = UDim2.new(1, -120, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = row })
	if canKick then
		Kit.Button("Kick", { Size = UDim2.fromOffset(80, 28), Position = UDim2.new(1, -88, 0.5, -14), BackgroundColor3 = Color3.fromRGB(120, 50, 60) }, function()
			Remotes.Get("PartyKick"):FireServer(member)
		end).Parent = row
	end
end

local function refreshHud()
	Kit.Clear(partyHud, true)
	local data = ctx.C.Store.Party
	partyHud.Visible = data ~= nil and partyHud:GetAttribute("Allowed") == true
	if not data then
		return
	end
	for i, member in ipairs(data.members or {}) do
		if member ~= player and member.Parent then
			local row = Kit.Frame({ BackgroundColor3 = T.Bg, BackgroundTransparency = 0.35, Size = UDim2.fromOffset(200, 30), LayoutOrder = i, Parent = partyHud })
			Kit.corner(row, 6)
			Kit.Label({ Text = member.DisplayName, TextSize = 12, Font = Kit.FontBold, Size = UDim2.new(1, -10, 0, 14), Position = UDim2.fromOffset(6, 2), Parent = row })
			local _, set = Kit.Bar({ Size = UDim2.new(1, -12, 0, 6), Position = UDim2.fromOffset(6, 19), Parent = row, TextSize = 1 }, T.HP)
			row:SetAttribute("Member", member.UserId)
			local character = member.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			set(humanoid and humanoid.MaxHealth > 0 and humanoid.Health / humanoid.MaxHealth or 0)
		end
	end
end

local function refresh()
	refreshHud()
	if not window.Visible then
		return
	end
	Kit.Clear(list, true)
	local data = ctx.C.Store.Party
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end
	if data then
		local leader = data.leader
		Kit.Label({ Text = string.format("YOUR PARTY (%d/%d)", #(data.members or {}), GameConfig.Party.MaxSize), Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = nextOrder(), Parent = list })
		for _, member in ipairs(data.members or {}) do
			if member.Parent then
				memberLine(list, member, nextOrder(), member == leader, leader == player and member ~= player)
			end
		end
		Kit.Button("Leave party", { Size = UDim2.fromOffset(140, 32), BackgroundColor3 = Color3.fromRGB(120, 50, 60), LayoutOrder = nextOrder() }, function()
			Remotes.Get("PartyLeave"):FireServer()
		end).Parent = list
	else
		Kit.Label({ Text = "You are not in a party. Invite players below: party members share XP from nearby kills (+" ..
			math.floor(GameConfig.Party.XPBonusPerMember * 100) .. "% per member) and boss rewards.", TextSize = 13, TextColor3 = T.Sub,
			AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(), Parent = list })
	end
	Kit.Label({ Text = "PLAYERS ON THIS SERVER", Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = nextOrder(), Parent = list })
	local any = false
	for _, other in ipairs(Players:GetPlayers()) do
		local inMyParty = data and table.find(data.members or {}, other)
		if other ~= player and not inMyParty then
			any = true
			local row = Kit.Frame({ BackgroundColor3 = T.Panel2, Size = UDim2.new(1, -8, 0, 40), LayoutOrder = nextOrder(), Parent = list })
			Kit.corner(row, 8)
			Kit.Label({ Text = string.format("%s  <font color=\"#a59fbe\">Lv %s</font>", other.DisplayName, tostring(other:GetAttribute("Level") or "?")),
				Font = Kit.FontBold, TextSize = 14, Size = UDim2.new(1, -120, 1, 0), Position = UDim2.fromOffset(12, 0), Parent = row })
			Kit.Button("Invite", { Size = UDim2.fromOffset(80, 28), Position = UDim2.new(1, -88, 0.5, -14), BackgroundColor3 = Color3.fromRGB(70, 110, 160) }, function()
				Remotes.Get("PartyInvite"):FireServer(other)
			end).Parent = row
		end
	end
	if not any then
		Kit.Label({ Text = "No other players yet.", TextSize = 13, TextColor3 = T.Sub, LayoutOrder = nextOrder(), Parent = list })
	end
end

function Party.ShowInvite(from)
	if typeof(from) ~= "Instance" or not from:IsA("Player") then
		return
	end
	invitePopup.Message.Text = string.format("<b>%s</b> invited you to their party.", from.DisplayName)
	invitePopup.Visible = true
	local stamp = os.clock()
	invitePopup:SetAttribute("Stamp", stamp)
	task.delay(30, function()
		if invitePopup:GetAttribute("Stamp") == stamp then
			invitePopup.Visible = false
		end
	end)
end

function Party.SetHudVisible(visible)
	partyHud:SetAttribute("Allowed", visible)
	refreshHud()
end

function Party.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	local content
	window, content = Kit.Window(c.Panels, "Party", UDim2.fromOffset(560, 500), function()
		c.Interface.ClosePanels()
	end)
	Party.Frame = window
	list = Kit.Scroll({ Parent = content })
	Kit.list(list, Enum.FillDirection.Vertical, 6)

	invitePopup = Kit.Frame({ Name = "PartyInvite", Size = UDim2.fromOffset(360, 110), Position = UDim2.new(0.5, 0, 0, 150), AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = T.Panel, Visible = false, Parent = c.Overlay })
	Kit.corner(invitePopup, 10)
	Kit.stroke(invitePopup, T.Accent, 1.5, 0.2)
	Kit.Label({ Name = "Message", Text = "", TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 10), Parent = invitePopup })
	Kit.Button("Accept", { Size = UDim2.fromOffset(140, 34), Position = UDim2.new(0.5, -150, 1, -46), BackgroundColor3 = Color3.fromRGB(70, 120, 70) }, function()
		Remotes.Get("PartyRespond"):FireServer(true)
		invitePopup.Visible = false
	end).Parent = invitePopup
	Kit.Button("Decline", { Size = UDim2.fromOffset(140, 34), Position = UDim2.new(0.5, 10, 1, -46), BackgroundColor3 = Color3.fromRGB(120, 50, 60) }, function()
		Remotes.Get("PartyRespond"):FireServer(false)
		invitePopup.Visible = false
	end).Parent = invitePopup

	partyHud = Kit.Frame({ Name = "PartyHud", BackgroundTransparency = 1, Size = UDim2.fromOffset(200, 140), Position = UDim2.fromOffset(18, 150), Visible = false, Parent = c.Hud })
	Kit.list(partyHud, Enum.FillDirection.Vertical, 4)
end

function Party.Open()
	window.Visible = true
	refresh()
end

function Party.Close()
	window.Visible = false
end

function Party.Start()
	ctx.C.Store.PartyChanged:Connect(refresh)
	Players.PlayerAdded:Connect(refresh)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if partyHud.Visible then
				refreshHud()
			end
		end
	end)
end

return Party

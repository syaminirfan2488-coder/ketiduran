--[[
	World map: regions (with level ranges), waystones (fast travel to attuned
	ones, out of combat), boss lairs, the player's position and Sunstone shard
	progress per region. The Underdeep (below Aurelith) is drawn as an inset.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Regions = require(Shared.Config.Regions)
local Bosses = require(Shared.Config.Bosses)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer

local Map = {}
local ctx, Kit, T
local window, canvas, side, marker
local selectedWaystone

local MIN_X, MAX_X = -320, 2620
local MIN_Z, MAX_Z = -1960, 320
local INSET_OFFSET = Vector2.new(-150, 230) -- where the Underdeep inset is drawn relative to its real position

local function toMap(x, z, regionId)
	local size = canvas.AbsoluteSize
	if size.X <= 0 then
		size = Vector2.new(620, 480)
	end
	local u = (x - MIN_X) / (MAX_X - MIN_X)
	local v = (z - MIN_Z) / (MAX_Z - MIN_Z)
	local p = Vector2.new(u * size.X, v * size.Y)
	if regionId == "underdeep" then
		p += INSET_OFFSET * (size.X / 620)
	end
	return p
end

local function mapScale()
	local size = canvas.AbsoluteSize
	return (size.X > 0 and size.X or 620) / (MAX_X - MIN_X)
end

local function sidePanel()
	Kit.Clear(side, true)
	local profile = ctx.C.Store.Get()
	if not profile then
		return
	end
	local total, owned = 0, 0
	for _ in pairs(profile.shards) do
		owned += 1
	end
	total = Regions.TotalShards
	Kit.Label({ Text = string.format("Sunstone Shards  <b>%d / %d</b>", owned, total), TextColor3 = T.Accent, TextSize = 14, LayoutOrder = 1, Parent = side })
	if selectedWaystone then
		local w = Regions.Waystones[selectedWaystone]
		local attuned = profile.waystones[selectedWaystone]
		Kit.Label({ Text = w.Name, Font = Kit.FontBlack, TextSize = 16, LayoutOrder = 2, Parent = side })
		Kit.Label({ Text = Regions.ById[w.Region].Name, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = 3, Parent = side })
		if attuned then
			Kit.Button("Fast travel", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Color3.fromRGB(70, 110, 160), LayoutOrder = 4 }, function()
				Remotes.Get("FastTravel"):FireServer(selectedWaystone)
				ctx.Interface.ClosePanels()
			end).Parent = side
		else
			Kit.Label({ Text = "Not attuned. Visit it to unlock fast travel.", TextSize = 12, TextColor3 = T.Bad, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4, Parent = side })
		end
	end
	Kit.Label({ Text = "REGIONS", Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = 10, Parent = side })
	for i, region in ipairs(Regions.List) do
		local got = 0
		for _, shard in ipairs(region.Shards) do
			if profile.shards[shard.Id] then
				got += 1
			end
		end
		local discovered = profile.discovered[region.Id]
		local bossKills = region.Boss and profile.bossKills[region.Boss.Id] or 0
		Kit.Label({
			Text = string.format("%s%s  <font color=\"#a59fbe\">Lv %d-%d · shards %d/%d%s</font>", discovered and "" or "??? ", discovered and region.Name or "",
				region.Levels[1], region.Levels[2], got, #region.Shards, bossKills > 0 and " · boss ✔" or ""),
			TextSize = 12, TextColor3 = region.MapColor, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 10 + i, Parent = side,
		})
	end
	-- Hints for shards not yet found in discovered regions
	Kit.Label({ Text = "RUMOURS", Font = Kit.FontBlack, TextSize = 12, TextColor3 = T.Sub, LayoutOrder = 40, Parent = side })
	local hints = 0
	for _, region in ipairs(Regions.List) do
		if profile.discovered[region.Id] then
			for _, shard in ipairs(region.Shards) do
				if not profile.shards[shard.Id] and hints < 6 then
					hints += 1
					Kit.Label({ Text = "• " .. region.Name .. ": " .. shard.Hint, TextSize = 12, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 40 + hints, Parent = side })
				end
			end
		end
	end
end

local function draw()
	Kit.Clear(canvas)
	local profile = ctx.C.Store.Get()
	if not profile then
		return
	end
	local scale = mapScale()
	-- connections between regions (roads / bridges)
	local links = { { "dawnreach", "solenne" }, { "solenne", "whisperwood" }, { "whisperwood", "aurelith" }, { "aurelith", "emberfall" }, { "aurelith", "frostspire" } }
	for _, link in ipairs(links) do
		local a, b = Regions.ById[link[1]], Regions.ById[link[2]]
		local pa, pb = toMap(a.Center.X, a.Center.Z), toMap(b.Center.X, b.Center.Z)
		local d = pb - pa
		Kit.Frame({ BackgroundColor3 = Color3.fromRGB(150, 130, 100), BackgroundTransparency = 0.4, Size = UDim2.fromOffset(d.Magnitude, 6),
			Position = UDim2.fromOffset((pa.X + pb.X) / 2, (pa.Y + pb.Y) / 2), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = math.deg(math.atan2(d.Y, d.X)), Parent = canvas })
	end
	for _, region in ipairs(Regions.List) do
		local p = toMap(region.Center.X, region.Center.Z, region.Id)
		local r = region.Radius * scale
		local discovered = profile.discovered[region.Id]
		local blob = Kit.Frame({ BackgroundColor3 = region.MapColor, BackgroundTransparency = discovered and 0.25 or 0.75, Size = UDim2.fromOffset(r * 2, r * 2),
			Position = UDim2.fromOffset(p.X, p.Y), AnchorPoint = Vector2.new(0.5, 0.5), Parent = canvas })
		Kit.corner(blob, r)
		Kit.stroke(blob, region.Underground and Color3.fromRGB(160, 110, 255) or (region.Sky and Color3.fromRGB(255, 90, 160) or Color3.fromRGB(0, 0, 0)), 2, 0.3)
		Kit.Label({ Text = discovered and region.Name or "???", Font = Kit.FontBlack, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center,
			TextStrokeTransparency = 0.3, Size = UDim2.fromOffset(160, 16), Position = UDim2.fromOffset(p.X, p.Y - r - 4), AnchorPoint = Vector2.new(0.5, 1), Parent = canvas })
		Kit.Label({ Text = string.format("Lv %d-%d%s", region.Levels[1], region.Levels[2], region.Underground and " · below" or (region.Sky and " · sky" or "")),
			TextSize = 10, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4, Size = UDim2.fromOffset(160, 12),
			Position = UDim2.fromOffset(p.X, p.Y - r + 10), AnchorPoint = Vector2.new(0.5, 0), Parent = canvas })
		if region.Boss and discovered then
			local def = Bosses.Get(region.Boss.Id)
			local bp = toMap(region.Center.X + region.Boss.Offset.X, region.Center.Z + region.Boss.Offset.Z, region.Id)
			local skull = Kit.Label({ Text = "☠", TextSize = 16, TextColor3 = Color3.fromRGB(255, 90, 90), TextXAlignment = Enum.TextXAlignment.Center,
				TextStrokeTransparency = 0.2, Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(bp.X, bp.Y), AnchorPoint = Vector2.new(0.5, 0.5), Parent = canvas })
			skull.Name = def and def.Name or "Boss"
		end
		local w = region.Waystone
		local wp = toMap(region.Center.X + w.Offset.X, region.Center.Z + w.Offset.Z, region.Id)
		local attuned = profile.waystones[w.Id]
		local button = Kit.Button("", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(wp.X, wp.Y), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45, ZIndex = 3,
			BackgroundColor3 = attuned and Color3.fromRGB(255, 210, 120) or Color3.fromRGB(80, 80, 90) }, function()
			selectedWaystone = w.Id
			sidePanel()
		end)
		button.Parent = canvas
		Kit.stroke(button, selectedWaystone == w.Id and Color3.new(1, 1, 1) or Color3.new(0, 0, 0), 2, 0)
	end
	marker = Kit.Frame({ Name = "PlayerMarker", Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(80, 255, 140), ZIndex = 5, Parent = canvas })
	Kit.corner(marker, 6)
	Kit.stroke(marker, Color3.new(0, 0, 0), 2, 0)
end

function Map.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	local content
	window, content = Kit.Window(c.Panels, "World Map", UDim2.fromOffset(960, 580), function()
		c.Interface.ClosePanels()
	end)
	Map.Frame = window
	canvas = Kit.Frame({ BackgroundColor3 = Color3.fromRGB(30, 60, 95), Size = UDim2.new(1, -300, 1, 0), ClipsDescendants = true, Parent = content })
	Kit.corner(canvas, 8)
	Kit.gradient(canvas, Color3.fromRGB(255, 255, 255), Color3.fromRGB(160, 170, 200))
	local right = Kit.Frame({ BackgroundColor3 = T.Bg, BackgroundTransparency = 0.3, Size = UDim2.new(0, 290, 1, 0), Position = UDim2.new(1, -290, 0, 0), Parent = content })
	Kit.corner(right, 8)
	Kit.pad(right, 12)
	side = Kit.Scroll({ Parent = right })
	Kit.list(side, Enum.FillDirection.Vertical, 6)
end

function Map.Open(waystoneId)
	window.Visible = true
	if typeof(waystoneId) == "string" then
		selectedWaystone = waystoneId
	end
	task.defer(function()
		draw()
		sidePanel()
	end)
end

function Map.Close()
	window.Visible = false
end

function Map.Start()
	ctx.C.Store.Changed:Connect(function()
		if window.Visible then
			draw()
			sidePanel()
		end
	end)
	RunService.RenderStepped:Connect(function()
		if not window.Visible or not marker or not marker.Parent then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local regionId = root.Position.Y < -250 and "underdeep" or nil
			local p = toMap(root.Position.X, root.Position.Z, regionId)
			marker.Position = UDim2.fromOffset(p.X, p.Y)
			marker.Visible = true
		else
			marker.Visible = false
		end
	end)
end

return Map

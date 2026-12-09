--[[
	Feed: toasts (top centre), loot feed (right), banners (level up / quest
	complete), region title cards and the death screen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Config.Items)
local Rarity = require(Shared.Config.Rarity)
local GameConfig = require(Shared.Config.GameConfig)

local player = Players.LocalPlayer

local Feed = {}
local ctx, Kit, T
local toastList, lootList, bannerFrame, regionFrame, deathFrame

local KIND_COLORS = {
	Error = Color3.fromRGB(255, 100, 100),
	Warning = Color3.fromRGB(255, 190, 90),
	Reward = Color3.fromRGB(255, 215, 100),
	Legendary = Color3.fromRGB(255, 170, 40),
	Quest = Color3.fromRGB(140, 220, 255),
	Discovery = Color3.fromRGB(180, 140, 255),
	Skill = Color3.fromRGB(160, 120, 255),
	Gold = Color3.fromRGB(255, 210, 80),
	Heal = Color3.fromRGB(110, 230, 130),
	Party = Color3.fromRGB(120, 220, 200),
	Info = Color3.fromRGB(230, 230, 240),
}

function Feed.Toast(text, kind)
	if not toastList then
		return
	end
	local color = KIND_COLORS[kind or "Info"] or KIND_COLORS.Info
	local toast = Kit.Frame({ Size = UDim2.fromOffset(420, 34), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.15, Parent = toastList })
	Kit.corner(toast, 8)
	Kit.stroke(toast, color, 1.2, 0.2)
	Kit.Label({ Text = tostring(text), TextColor3 = color, Font = Kit.FontBold, TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), TextSize = 15, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = toast })
	if kind == "Error" then
		ctx.C.Audio.Play("Error")
	elseif kind == "Reward" or kind == "Legendary" or kind == "Discovery" then
		ctx.C.Audio.Play("Reward")
	end
	local children = 0
	for _, child in ipairs(toastList:GetChildren()) do
		if child:IsA("Frame") then
			children += 1
		end
	end
	if children > 4 then
		for _, child in ipairs(toastList:GetChildren()) do
			if child:IsA("Frame") and child ~= toast then
				child:Destroy()
				break
			end
		end
	end
	task.delay(kind == "Error" and 2.2 or 3.5, function()
		if toast.Parent then
			Kit.Tween(toast, 0.3, { BackgroundTransparency = 1 })
			for _, d in ipairs(toast:GetDescendants()) do
				if d:IsA("TextLabel") then
					Kit.Tween(d, 0.3, { TextTransparency = 1 })
				elseif d:IsA("UIStroke") then
					Kit.Tween(d, 0.3, { Transparency = 1 })
				end
			end
			task.wait(0.35)
			toast:Destroy()
		end
	end)
end

local function lootLine(text, color)
	local line = Kit.Frame({ Size = UDim2.fromOffset(260, 26), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.25, Parent = lootList })
	Kit.corner(line, 6)
	local bar = Kit.Frame({ Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = color, Parent = line })
	Kit.corner(bar, 2)
	Kit.Label({ Text = text, TextColor3 = color, Font = Kit.FontBold, TextSize = 14, Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(12, 0),
		TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = line })
	task.delay(4.5, function()
		if line.Parent then
			line:Destroy()
		end
	end)
end

function Feed.Loot(payload)
	if typeof(payload) ~= "table" or not lootList then
		return
	end
	if (payload.xp or 0) > 0 then
		lootLine("+" .. Kit.Number(payload.xp) .. " XP", T.XP)
	end
	if (payload.gold or 0) > 0 then
		lootLine("+" .. Kit.Number(payload.gold) .. " Gold", T.Gold)
	end
	for _, item in ipairs(payload.items or {}) do
		local def = Items.Get(item.Id)
		if def then
			lootLine(string.format("%s%s", def.Name, (item.Qty or 1) > 1 and (" x" .. item.Qty) or ""), Rarity.Color(def.Rarity))
			if Rarity.Rank(def.Rarity) >= 5 then
				Feed.Banner(string.upper(def.Rarity) .. " DROP", def.Name, Rarity.Color(def.Rarity))
			end
		end
	end
end

function Feed.Banner(title, subtitle, color)
	if not bannerFrame then
		return
	end
	bannerFrame.Title.Text = title
	bannerFrame.Title.TextColor3 = color or T.Accent
	bannerFrame.Subtitle.Text = subtitle or ""
	bannerFrame.Visible = true
	bannerFrame.Title.TextTransparency = 1
	bannerFrame.Subtitle.TextTransparency = 1
	bannerFrame.Size = UDim2.fromOffset(700, 60)
	Kit.Tween(bannerFrame, 0.35, { Size = UDim2.fromOffset(700, 90) }, Enum.EasingStyle.Back)
	Kit.Tween(bannerFrame.Title, 0.3, { TextTransparency = 0 })
	Kit.Tween(bannerFrame.Subtitle, 0.3, { TextTransparency = 0 })
	local stamp = os.clock()
	bannerFrame:SetAttribute("Stamp", stamp)
	task.delay(2.8, function()
		if bannerFrame:GetAttribute("Stamp") == stamp then
			Kit.Tween(bannerFrame.Title, 0.4, { TextTransparency = 1 })
			Kit.Tween(bannerFrame.Subtitle, 0.4, { TextTransparency = 1 })
			task.wait(0.45)
			if bannerFrame:GetAttribute("Stamp") == stamp then
				bannerFrame.Visible = false
			end
		end
	end)
end

function Feed.RegionCard(region)
	if not regionFrame then
		return
	end
	regionFrame.RegionName.Text = string.upper(region.Name)
	regionFrame.Sub.Text = string.format("%s  ·  Lv %d-%d", region.Subtitle or "", region.Levels[1], region.Levels[2])
	regionFrame.Visible = true
	for _, label in ipairs({ regionFrame.RegionName, regionFrame.Sub }) do
		label.TextTransparency = 1
		Kit.Tween(label, 0.8, { TextTransparency = 0 })
	end
	local stamp = os.clock()
	regionFrame:SetAttribute("Stamp", stamp)
	task.delay(3.5, function()
		if regionFrame:GetAttribute("Stamp") == stamp then
			Kit.Tween(regionFrame.RegionName, 1, { TextTransparency = 1 })
			Kit.Tween(regionFrame.Sub, 1, { TextTransparency = 1 })
		end
	end)
end

local function onCharacter(character)
	deathFrame.Visible = false
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	humanoid.Died:Connect(function()
		deathFrame.Visible = true
		deathFrame.BackgroundTransparency = 1
		Kit.Tween(deathFrame, 1, { BackgroundTransparency = 0.45 })
		local left = GameConfig.RespawnTime
		while left > 0 and deathFrame.Visible do
			deathFrame.Timer.Text = string.format("Returning to your last waystone in %d...", left)
			task.wait(1)
			left -= 1
		end
		deathFrame.Timer.Text = "Rising again..."
	end)
end

function Feed.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	toastList = Kit.Frame({ Name = "Toasts", BackgroundTransparency = 1, Size = UDim2.fromOffset(420, 200), Position = UDim2.new(0.5, 0, 0, 110),
		AnchorPoint = Vector2.new(0.5, 0), Parent = c.Overlay })
	Kit.list(toastList, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Center)
	lootList = Kit.Frame({ Name = "Loot", BackgroundTransparency = 1, Size = UDim2.fromOffset(260, 260), Position = UDim2.new(1, -24, 0.62, 0),
		AnchorPoint = Vector2.new(1, 1), Parent = c.Hud })
	Kit.list(lootList, Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)

	bannerFrame = Kit.Frame({ Name = "Banner", BackgroundColor3 = T.Bg, BackgroundTransparency = 0.35, Size = UDim2.fromOffset(700, 90),
		Position = UDim2.new(0.5, 0, 0.22, 0), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ClipsDescendants = true, Parent = c.Overlay })
	Kit.gradient(bannerFrame, Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255), 0)
	bannerFrame:FindFirstChildOfClass("UIGradient").Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1),
	})
	Kit.Label({ Name = "Title", Font = Kit.FontBlack, TextSize = 40, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 8), TextStrokeTransparency = 0.6, Parent = bannerFrame })
	Kit.Label({ Name = "Subtitle", Font = Kit.FontBold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 58), TextColor3 = T.Text, Parent = bannerFrame })

	regionFrame = Kit.Frame({ Name = "RegionCard", BackgroundTransparency = 1, Size = UDim2.fromOffset(800, 90), Position = UDim2.new(0.5, 0, 0.3, 0),
		AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = c.Overlay })
	Kit.Label({ Name = "RegionName", Font = Kit.FontBlack, TextSize = 46, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 56),
		TextColor3 = Color3.fromRGB(255, 245, 225), TextStrokeTransparency = 0.5, Parent = regionFrame })
	Kit.Label({ Name = "Sub", Font = Kit.Font, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.fromOffset(0, 58), TextColor3 = T.Sub, TextStrokeTransparency = 0.6, Parent = regionFrame })

	deathFrame = Kit.Frame({ Name = "Death", BackgroundColor3 = Color3.fromRGB(20, 0, 10), BackgroundTransparency = 0.45, Visible = false, Parent = c.Overlay })
	Kit.Label({ Text = "YOU HAVE FALLEN", Font = Kit.FontBlack, TextSize = 52, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(220, 60, 80),
		Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromScale(0, 0.4), Parent = deathFrame })
	Kit.Label({ Name = "Timer", Text = "", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = T.Sub,
		Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 0.4, 70), Parent = deathFrame })
end

function Feed.Start()
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

return Feed

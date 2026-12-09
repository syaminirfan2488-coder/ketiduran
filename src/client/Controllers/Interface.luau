--[[
	Interface (client)
	Owns the ScreenGuis and every UI module in client/UI. Handles:
	  * exclusive panels (Character, Skills, Map, Quests, Party, Settings,
	    Dialogue, Shop): opening one closes the others and pauses gameplay input
	  * routing server UI events (Notify, Loot, LevelUp, QuestComplete,
	    OpenDialogue, OpenShop, OpenMap, BossEvent, PartyInviteReceived)
	  * scaling for phones / consoles (UIScale + safe areas)
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local UIFolder = script.Parent.Parent.UI
local Kit = require(UIFolder.Kit)

local Interface = {}
local C

local modules = {}
local panels = {} -- name -> module (with Open/Close)
local openPanel = nil
local ctx

local MODULE_ORDER = { "Feed", "HUD", "Hotbar", "Tracker", "Boss", "Mobile", "Character", "Skills", "Map", "Quests", "Party", "Settings", "Dialogue", "Shop", "Menu" }
local PANELS = { Character = true, Skills = true, Map = true, Quests = true, Party = true, Settings = true, Dialogue = true, Shop = true }

function Interface.IsPanelOpen(name)
	if name then
		return openPanel == name
	end
	return openPanel ~= nil
end

function Interface.ClosePanels()
	if openPanel then
		local module = panels[openPanel]
		openPanel = nil
		if module and module.Close then
			module.Close()
		end
	end
	GuiService.SelectedObject = nil
	C.Input.SetGameplayEnabled(true)
end

function Interface.OpenPanel(name, ...)
	local module = panels[name]
	if not module then
		return
	end
	if modules.Menu and modules.Menu.IsShowing and modules.Menu.IsShowing() and name ~= "Settings" then
		return
	end
	if openPanel and openPanel ~= name then
		local previous = panels[openPanel]
		openPanel = nil
		if previous and previous.Close then
			previous.Close()
		end
	end
	openPanel = name
	C.Input.SetGameplayEnabled(false)
	C.Movement.SetBlock(false)
	module.Open(...)
	if C.Input.IsGamepad() and module.Frame then
		task.defer(Kit.FocusFirst, module.Frame)
	end
end

function Interface.TogglePanel(name, ...)
	if openPanel == name then
		Interface.ClosePanels()
	else
		Interface.OpenPanel(name, ...)
	end
end

function Interface.Toast(text, kind)
	if modules.Feed then
		modules.Feed.Toast(text, kind)
	end
end

function Interface.RegionCard(region)
	if modules.Feed and region then
		modules.Feed.RegionCard(region)
	end
end

function Interface.Get(name)
	return modules[name]
end

local function scaleForDevice()
	local camera = workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local scale = math.clamp(math.min(viewport.X / 1280, viewport.Y / 760), 0.62, 1.25)
	if C.Input.IsGamepad() then
		scale *= 1.08 -- console: read from the couch
	end
	ctx.Scale.Scale = scale
	ctx.PanelScale.Scale = scale
end

function Interface.Init(registry)
	C = registry
	Kit.OnClick = function()
		C.Audio.Play("Click")
	end
	local playerGui = player:WaitForChild("PlayerGui")
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	local hud = Kit.make("ScreenGui", { Name = "EclipseHUD", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, DisplayOrder = 5, Parent = playerGui })
	local panelGui = Kit.make("ScreenGui", { Name = "EclipsePanels", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10, Parent = playerGui })
	local overlay = Kit.make("ScreenGui", { Name = "EclipseOverlay", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 20, Parent = playerGui })
	local scale = Kit.make("UIScale", { Parent = hud })
	local panelScale = Kit.make("UIScale", { Parent = panelGui })

	ctx = { C = C, Kit = Kit, Interface = Interface, Hud = hud, Panels = panelGui, Overlay = overlay, Scale = scale, PanelScale = panelScale }
	for _, name in ipairs(MODULE_ORDER) do
		local moduleScript = UIFolder:FindFirstChild(name)
		if moduleScript then
			local ok, module = pcall(require, moduleScript)
			if ok then
				modules[name] = module
				if PANELS[name] then
					panels[name] = module
				end
			else
				warn("[Interface] failed to load UI." .. name .. ": " .. tostring(module))
			end
		end
	end
	for _, name in ipairs(MODULE_ORDER) do
		local module = modules[name]
		if module and module.Build then
			local ok, err = pcall(module.Build, ctx)
			if not ok then
				warn("[Interface] UI." .. name .. ".Build failed: " .. tostring(err))
			end
		end
	end
end

function Interface.Start()
	scaleForDevice()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(scaleForDevice)
	C.Input.DeviceChanged:Connect(scaleForDevice)

	C.Input.Action:Connect(function(action, began)
		if not began then
			return
		end
		if action == "Back" then
			Interface.ClosePanels()
		elseif PANELS[action] then
			Interface.TogglePanel(action)
		end
	end)

	Remotes.Get("Notify").OnClientEvent:Connect(function(text, kind)
		Interface.Toast(text, kind)
	end)
	Remotes.Get("Loot").OnClientEvent:Connect(function(payload)
		if modules.Feed then
			modules.Feed.Loot(payload)
		end
	end)
	Remotes.Get("LevelUp").OnClientEvent:Connect(function(level, gained)
		if modules.Feed then
			modules.Feed.Banner("LEVEL UP", string.format("You reached level %d%s", level, (gained or 1) > 1 and string.format(" (+%d)", gained) or ""), Kit.Theme.Accent)
		end
		C.Audio.Play("LevelUp")
	end)
	Remotes.Get("QuestComplete").OnClientEvent:Connect(function(id, text)
		local Quests = require(Shared.Config.Quests)
		local def = Quests.Get(id)
		if modules.Feed then
			modules.Feed.Banner("QUEST COMPLETE", def and def.Name or tostring(id), Kit.Theme.Good)
		end
		C.Audio.Play("Reward")
		local _ = text
	end)
	Remotes.Get("OpenDialogue").OnClientEvent:Connect(function(payload)
		if payload == nil then
			if openPanel == "Dialogue" then
				Interface.ClosePanels()
			end
			return
		end
		if openPanel == "Dialogue" and modules.Dialogue.Show then
			modules.Dialogue.Show(payload)
		else
			Interface.OpenPanel("Dialogue", payload)
		end
	end)
	Remotes.Get("OpenShop").OnClientEvent:Connect(function(payload)
		Interface.OpenPanel("Shop", payload)
	end)
	Remotes.Get("OpenMap").OnClientEvent:Connect(function(waystoneId)
		Interface.OpenPanel("Map", waystoneId)
	end)
	Remotes.Get("BossEvent").OnClientEvent:Connect(function(payload)
		if modules.Boss then
			modules.Boss.OnEvent(payload)
		end
	end)
	Remotes.Get("PartyInviteReceived").OnClientEvent:Connect(function(from)
		if modules.Party and modules.Party.ShowInvite then
			modules.Party.ShowInvite(from)
		end
	end)

	for _, name in ipairs(MODULE_ORDER) do
		local module = modules[name]
		if module and module.Start then
			local ok, err = pcall(module.Start)
			if not ok then
				warn("[Interface] UI." .. name .. ".Start failed: " .. tostring(err))
			end
		end
	end
end

return Interface

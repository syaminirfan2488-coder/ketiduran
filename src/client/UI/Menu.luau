--[[
	Main menu: title screen over a slow cinematic camera of Dawnreach.
	"Play" is enabled once the server has loaded the profile; it asks the
	server to spawn the character (ReadyToPlay) and then hands the camera and
	HUD over to gameplay.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local GameConfig = require(Shared.Config.GameConfig)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Menu = {}
local ctx, Kit, T
local root, playButton, statusLabel, controlsCard
local showing = false
local cameraConnection

function Menu.IsShowing()
	return showing
end

local function setGameplayUI(visible)
	local Interface = ctx.Interface
	for _, name in ipairs({ "HUD", "Hotbar" }) do
		local module = Interface.Get(name)
		if module and module.SetVisible then
			module.SetVisible(visible)
		end
	end
	local tracker = Interface.Get("Tracker")
	if tracker then
		tracker.SetVisible(visible)
	end
	local mobile = Interface.Get("Mobile")
	if mobile then
		mobile.SetAllowed(visible)
	end
	local party = Interface.Get("Party")
	if party then
		party.SetHudVisible(visible)
	end
end

local function startMenuCamera()
	camera.CameraType = Enum.CameraType.Scriptable
	local base = workspace:GetAttribute("MenuCamera")
	local start = os.clock()
	cameraConnection = RunService.RenderStepped:Connect(function()
		local cf = workspace:GetAttribute("MenuCamera") or base
		if typeof(cf) == "CFrame" then
			local t = os.clock() - start
			camera.CFrame = cf * CFrame.Angles(0, math.sin(t * 0.05) * 0.25, 0) * CFrame.new(math.sin(t * 0.1) * 6, math.sin(t * 0.13) * 2, 0)
		end
	end)
end

local function stopMenuCamera()
	if cameraConnection then
		cameraConnection:Disconnect()
		cameraConnection = nil
	end
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

local function play()
	if not player:GetAttribute("Loaded") then
		return
	end
	playButton.Text = "Entering..."
	Remotes.Get("ReadyToPlay"):FireServer()
	local character = player.Character or player.CharacterAdded:Wait()
	character:WaitForChild("HumanoidRootPart", 10)
	showing = false
	Kit.Tween(root, 0.6, { BackgroundTransparency = 1 })
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			Kit.Tween(d, 0.5, { TextTransparency = 1, BackgroundTransparency = 1 })
		elseif d:IsA("Frame") then
			Kit.Tween(d, 0.5, { BackgroundTransparency = 1 })
		elseif d:IsA("UIStroke") then
			Kit.Tween(d, 0.5, { Transparency = 1 })
		end
	end
	stopMenuCamera()
	task.delay(0.6, function()
		root.Visible = false
	end)
	setGameplayUI(true)
	ctx.C.Input.SetGameplayEnabled(true)
end

local function updateStatus()
	if player:GetAttribute("Loaded") then
		playButton.Text = "PLAY"
		playButton.BackgroundColor3 = Color3.fromRGB(200, 140, 50)
		local persistent = player:GetAttribute("Persistent")
		statusLabel.Text = persistent == false and "Studio test mode — progress will not be saved" or "Your journey is saved automatically"
		statusLabel.TextColor3 = persistent == false and T.Bad or T.Sub
	else
		playButton.Text = "Loading your save..."
		playButton.BackgroundColor3 = T.Panel3
		statusLabel.Text = "Connecting to the Dawn..."
	end
end

function Menu.Build(c)
	ctx = c
	Kit = c.Kit
	T = Kit.Theme
	root = Kit.Frame({ Name = "MainMenu", BackgroundColor3 = Color3.fromRGB(8, 5, 14), BackgroundTransparency = 0.35, Parent = c.Overlay })
	Kit.gradient(root, Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255), 0)
	root:FindFirstChildOfClass("UIGradient").Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 0.6), NumberSequenceKeypoint.new(1, 1) })

	local column = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.new(0, 520, 1, 0), Position = UDim2.fromOffset(70, 0), Parent = root })
	local eclipse = Kit.Frame({ Size = UDim2.fromOffset(90, 90), Position = UDim2.new(0, 0, 0.18, 0), BackgroundColor3 = Color3.fromRGB(10, 0, 15), Parent = column })
	Kit.corner(eclipse, 45)
	local glow = Instance.new("UIStroke")
	glow.Color = Color3.fromRGB(255, 120, 180)
	glow.Thickness = 5
	glow.Parent = eclipse
	Kit.Label({ Text = "PROJECT", Font = Kit.FontBold, TextSize = 22, TextColor3 = Color3.fromRGB(255, 170, 200), Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.new(0, 0, 0.18, 104), Parent = column })
	Kit.Label({ Text = "ECLIPSE", Font = Kit.FontBlack, TextSize = 86, TextColor3 = Color3.fromRGB(255, 240, 225), Size = UDim2.new(1, 0, 0, 90),
		Position = UDim2.new(0, 0, 0.18, 126), TextStrokeTransparency = 0.6, Parent = column })
	Kit.Label({ Text = "The sun is dying. You carry its last spark.", TextSize = 18, TextColor3 = T.Sub, Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.new(0, 0, 0.18, 220), Parent = column })

	local buttons = Kit.Frame({ BackgroundTransparency = 1, Size = UDim2.fromOffset(300, 200), Position = UDim2.new(0, 0, 0.18, 270), Parent = column })
	Kit.list(buttons, Enum.FillDirection.Vertical, 10)
	playButton = Kit.Button("Loading...", { Size = UDim2.fromOffset(300, 54), TextSize = 22, Font = Kit.FontBlack, LayoutOrder = 1 }, play)
	playButton.Parent = buttons
	Kit.Button("Settings", { Size = UDim2.fromOffset(300, 40), LayoutOrder = 2, BackgroundColor3 = T.Panel2 }, function()
		c.Interface.OpenPanel("Settings")
	end).Parent = buttons
	Kit.Button("How to play", { Size = UDim2.fromOffset(300, 40), LayoutOrder = 3, BackgroundColor3 = T.Panel2 }, function()
		controlsCard.Visible = not controlsCard.Visible
	end).Parent = buttons
	statusLabel = Kit.Label({ Text = "", TextSize = 13, TextColor3 = T.Sub, Size = UDim2.fromOffset(400, 18), LayoutOrder = 4, Parent = buttons })

	controlsCard = Kit.Frame({ Size = UDim2.fromOffset(460, 300), Position = UDim2.new(1, -60, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = T.Panel,
		BackgroundTransparency = 0.1, Visible = false, Parent = root })
	Kit.corner(controlsCard, 10)
	Kit.pad(controlsCard, 16)
	Kit.list(controlsCard, Enum.FillDirection.Vertical, 6)
	for i, line in ipairs({
		"<b>Explore</b> eight regions, attune waystones and find all Sunstone shards.",
		"<b>Fight</b>: chain light attacks into a finisher; a heavy after the 3rd hit launches enemies.",
		"<b>Red zones</b> on the ground show incoming attacks. Dodge through them for i-frames — a last-moment dodge is a Perfect Dodge.",
		"<b>Block</b> just before a hit to parry and stun the attacker.",
		"<b>Learn skills</b> on five paths and fill your Eclipse gauge to unleash an ultimate.",
		"<b>Talk</b> to people marked with prompts for story and side quests.",
		"Full controls for keyboard, gamepad and touch are in Settings.",
	}) do
		Kit.Label({ Text = line, TextSize = 14, AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = i, Parent = controlsCard })
	end
	Kit.Label({ Text = "v" .. GameConfig.Version .. "  ·  original content", TextSize = 11, TextColor3 = T.Sub, Size = UDim2.fromOffset(300, 14),
		Position = UDim2.new(0, 20, 1, -24), Parent = root })
end

function Menu.Start()
	showing = true
	setGameplayUI(false)
	ctx.C.Input.SetGameplayEnabled(false)
	updateStatus()
	player:GetAttributeChangedSignal("Loaded"):Connect(updateStatus)
	player:GetAttributeChangedSignal("Persistent"):Connect(updateStatus)
	task.spawn(function()
		if not workspace:GetAttribute("WorldReady") then
			workspace:GetAttributeChangedSignal("WorldReady"):Wait()
		end
		if showing then
			startMenuCamera()
		end
	end)
	if ctx.C.Input.IsGamepad() then
		task.defer(function()
			game:GetService("GuiService").SelectedObject = playButton
		end)
	end
end

return Menu

--[[
	Input
	Maps keyboard/mouse, gamepad and touch to named actions so every other
	controller is device agnostic.

	Actions (began = true on press, false on release):
		LightAttack, HeavyAttack, Dodge, Block, Sprint, Ability1..4, Ultimate,
		QuickHeal, LockOn, Jump
		Menu toggles: Character, Skills, Map, Quests, Party, Settings, Back

	Default bindings
		PC:       LMB light, RMB/T heavy, Q dodge, F block (hold), Shift sprint (hold),
		          1-4 abilities, R ultimate, H potion, Tab lock-on,
		          C character, K skills, M map, L quests, P party, O settings
		Gamepad:  R1 light, R2 heavy, B dodge, L1 block, L3 sprint (toggle),
		          D-pad abilities, Y ultimate, L2 potion, R3 lock-on, Select menu
		Touch:    on-screen buttons (UI/MobileControls) call Input.Fire
]]

local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Signal = require(script.Parent.Parent.Util.Signal)

local Input = {}
Input.Action = Signal.new() -- (name, began)
Input.DeviceChanged = Signal.new() -- (device)
Input.Device = "KeyboardMouse"
Input.GameplayEnabled = true

local KEYS = {
	[Enum.KeyCode.Q] = "Dodge",
	[Enum.KeyCode.F] = "Block",
	[Enum.KeyCode.LeftShift] = "Sprint",
	[Enum.KeyCode.T] = "HeavyAttack",
	[Enum.KeyCode.One] = "Ability1",
	[Enum.KeyCode.Two] = "Ability2",
	[Enum.KeyCode.Three] = "Ability3",
	[Enum.KeyCode.Four] = "Ability4",
	[Enum.KeyCode.R] = "Ultimate",
	[Enum.KeyCode.H] = "QuickHeal",
	[Enum.KeyCode.Tab] = "LockOn",
	[Enum.KeyCode.C] = "Character",
	[Enum.KeyCode.I] = "Character",
	[Enum.KeyCode.K] = "Skills",
	[Enum.KeyCode.M] = "Map",
	[Enum.KeyCode.L] = "Quests",
	[Enum.KeyCode.P] = "Party",
	[Enum.KeyCode.O] = "Settings",
	[Enum.KeyCode.Backspace] = "Back",
}

local PAD = {
	[Enum.KeyCode.ButtonR1] = "LightAttack",
	[Enum.KeyCode.ButtonR2] = "HeavyAttack",
	[Enum.KeyCode.ButtonB] = "Dodge",
	[Enum.KeyCode.ButtonL1] = "Block",
	[Enum.KeyCode.ButtonL3] = "SprintToggle",
	[Enum.KeyCode.DPadUp] = "Ability1",
	[Enum.KeyCode.DPadRight] = "Ability2",
	[Enum.KeyCode.DPadDown] = "Ability3",
	[Enum.KeyCode.DPadLeft] = "Ability4",
	[Enum.KeyCode.ButtonY] = "Ultimate",
	[Enum.KeyCode.ButtonL2] = "QuickHeal",
	[Enum.KeyCode.ButtonR3] = "LockOn",
	[Enum.KeyCode.ButtonSelect] = "Character",
}

local MOUSE = {
	[Enum.UserInputType.MouseButton1] = "LightAttack",
	[Enum.UserInputType.MouseButton2] = "HeavyAttack",
}

-- Actions still allowed while a menu panel is open
local MENU_ACTIONS = {
	Character = true, Skills = true, Map = true, Quests = true, Party = true, Settings = true, Back = true,
}

-- Human-readable binding hints per device (HUD / hotbar labels)
Input.Hints = {
	KeyboardMouse = {
		LightAttack = "LMB", HeavyAttack = "RMB", Dodge = "Q", Block = "F", Sprint = "Shift",
		Ability1 = "1", Ability2 = "2", Ability3 = "3", Ability4 = "4", Ultimate = "R", QuickHeal = "H", LockOn = "Tab",
		Character = "C", Skills = "K", Map = "M", Quests = "L", Party = "P", Settings = "O", Interact = "E",
	},
	Gamepad = {
		LightAttack = "RB", HeavyAttack = "RT", Dodge = "B", Block = "LB", Sprint = "LS",
		Ability1 = "Up", Ability2 = "Right", Ability3 = "Down", Ability4 = "Left", Ultimate = "Y", QuickHeal = "LT", LockOn = "RS",
		Character = "Select", Skills = "", Map = "", Quests = "", Party = "", Settings = "", Interact = "X",
	},
	Touch = {},
}

function Input.Hint(action)
	local map = Input.Hints[Input.Device] or {}
	return map[action] or ""
end

local function setDevice(device)
	if device ~= Input.Device then
		Input.Device = device
		Input.DeviceChanged:Fire(device)
	end
end

local function deviceFor(inputType)
	if inputType == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.find(inputType.Name, "Gamepad") then
		return "Gamepad"
	elseif inputType == Enum.UserInputType.Keyboard or string.find(inputType.Name, "Mouse") then
		return "KeyboardMouse"
	end
	return nil
end

-- Called by on-screen touch buttons and by the bindings below
function Input.Fire(name, began)
	if not Input.GameplayEnabled and not MENU_ACTIONS[name] then
		return
	end
	Input.Action:Fire(name, began)
end

function Input.SetGameplayEnabled(enabled)
	Input.GameplayEnabled = enabled
end

local function handle(input, processed, began)
	local device = deviceFor(input.UserInputType)
	if device and began then
		setDevice(device)
	end
	local action
	if input.UserInputType == Enum.UserInputType.Keyboard then
		action = KEYS[input.KeyCode]
	elseif string.find(input.UserInputType.Name, "Gamepad") then
		action = PAD[input.KeyCode]
		-- With a menu open, B closes it instead of dodging
		if action == "Dodge" and not Input.GameplayEnabled then
			action = "Back"
		end
	else
		action = MOUSE[input.UserInputType]
	end
	if not action then
		return
	end
	if processed and began then
		-- typing in a TextBox / clicking a button must not trigger gameplay
		if UserInputService:GetFocusedTextBox() or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.MouseButton2 then
			return
		end
		-- gamepad selection mode on menus consumes face buttons
		if GuiService.SelectedObject and not MENU_ACTIONS[action] and action ~= "Back" then
			return
		end
	end
	if action == "SprintToggle" then
		if began then
			Input.Fire("SprintToggle", true)
		end
		return
	end
	Input.Fire(action, began)
end

function Input.IsTouch()
	return Input.Device == "Touch"
end

function Input.IsGamepad()
	return Input.Device == "Gamepad"
end

function Input.Init()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		Input.Device = "Touch"
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		Input.Device = "Gamepad"
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		handle(input, processed, true)
	end)
	UserInputService.InputEnded:Connect(function(input, processed)
		handle(input, processed, false)
	end)
	UserInputService.LastInputTypeChanged:Connect(function(inputType)
		local device = deviceFor(inputType)
		if device then
			setDevice(device)
		end
	end)
	UserInputService.JumpRequest:Connect(function()
		Input.Action:Fire("Jump", true)
	end)
end

function Input.Start() end

return Input

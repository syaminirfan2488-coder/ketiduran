--[[
	Kit
	Tiny declarative helpers + the Eclipse UI theme. Everything is built from
	Frames / TextLabels / UIStroke / UIGradient (no image assets).
]]

local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Kit = {}

Kit.Theme = {
	Bg = Color3.fromRGB(14, 12, 22),
	Panel = Color3.fromRGB(24, 21, 36),
	Panel2 = Color3.fromRGB(36, 32, 52),
	Panel3 = Color3.fromRGB(50, 45, 72),
	Line = Color3.fromRGB(90, 80, 130),
	Accent = Color3.fromRGB(255, 190, 90),
	Accent2 = Color3.fromRGB(160, 110, 255),
	Text = Color3.fromRGB(240, 236, 250),
	Sub = Color3.fromRGB(165, 160, 190),
	Good = Color3.fromRGB(110, 230, 130),
	Bad = Color3.fromRGB(255, 90, 90),
	HP = Color3.fromRGB(225, 55, 70),
	Energy = Color3.fromRGB(80, 170, 255),
	Stamina = Color3.fromRGB(120, 225, 120),
	Ult = Color3.fromRGB(255, 80, 170),
	XP = Color3.fromRGB(255, 200, 90),
	Gold = Color3.fromRGB(255, 210, 80),
}
local T = Kit.Theme

Kit.Font = Enum.Font.Gotham
Kit.FontBold = Enum.Font.GothamBold
Kit.FontBlack = Enum.Font.GothamBlack

Kit.OnClick = nil -- set by Interface (click sound)

function Kit.make(className, props, children)
	local inst = Instance.new(className)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local make = Kit.make

function Kit.corner(inst, radius)
	make("UICorner", { CornerRadius = UDim.new(0, radius or 8), Parent = inst })
	return inst
end

function Kit.stroke(inst, color, thickness, transparency)
	make("UIStroke", { Color = color or T.Line, Thickness = thickness or 1, Transparency = transparency or 0.2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = inst })
	return inst
end

function Kit.pad(inst, all, horizontal)
	make("UIPadding", {
		PaddingTop = UDim.new(0, all), PaddingBottom = UDim.new(0, all),
		PaddingLeft = UDim.new(0, horizontal or all), PaddingRight = UDim.new(0, horizontal or all), Parent = inst,
	})
	return inst
end

function Kit.list(inst, direction, gap, hAlign, vAlign)
	make("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		Parent = inst,
	})
	return inst
end

function Kit.gradient(inst, top, bottom, rotation)
	make("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = rotation or 90, Parent = inst })
	return inst
end

function Kit.Frame(props)
	local defaults = { BackgroundColor3 = T.Panel, Size = UDim2.fromScale(1, 1) }
	for k, v in pairs(props or {}) do
		defaults[k] = v
	end
	return make("Frame", defaults)
end

function Kit.Label(props)
	local defaults = {
		BackgroundTransparency = 1, Font = Kit.Font, TextColor3 = T.Text, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Size = UDim2.new(1, 0, 0, 18), RichText = true,
	}
	for k, v in pairs(props or {}) do
		defaults[k] = v
	end
	return make("TextLabel", defaults)
end

function Kit.Button(text, props, onClick)
	local defaults = {
		BackgroundColor3 = T.Panel3, Font = Kit.FontBold, TextColor3 = T.Text, TextSize = 14, Text = text,
		Size = UDim2.fromOffset(120, 34), AutoButtonColor = false, Selectable = true,
	}
	for k, v in pairs(props or {}) do
		defaults[k] = v
	end
	local button = make("TextButton", defaults)
	Kit.corner(button, 6)
	local base = button.BackgroundColor3
	button.MouseEnter:Connect(function()
		TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.12) }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = base }):Play()
	end)
	button.SelectionGained:Connect(function()
		button.BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.18)
	end)
	button.SelectionLost:Connect(function()
		button.BackgroundColor3 = base
	end)
	if onClick then
		button.Activated:Connect(function()
			if Kit.OnClick then
				Kit.OnClick()
			end
			onClick(button)
		end)
	end
	return button
end

-- Recolour a button created by Kit.Button (keeps hover behaviour sane)
function Kit.SetButtonColor(button, color)
	button.BackgroundColor3 = color
end

function Kit.Scroll(props)
	local defaults = {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = T.Line,
		ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false,
	}
	for k, v in pairs(props or {}) do
		defaults[k] = v
	end
	return make("ScrollingFrame", defaults)
end

-- Horizontal bar: returns frame and setter(fraction, text?)
function Kit.Bar(props, color, withLag)
	local back = Kit.Frame({ BackgroundColor3 = Color3.fromRGB(20, 16, 28), Size = props.Size, Position = props.Position,
		AnchorPoint = props.AnchorPoint or Vector2.zero, Parent = props.Parent, LayoutOrder = props.LayoutOrder or 0 })
	Kit.corner(back, props.Radius or 4)
	Kit.stroke(back, Color3.fromRGB(0, 0, 0), 1, 0.4)
	local lag
	if withLag then
		lag = Kit.Frame({ BackgroundColor3 = Color3.fromRGB(255, 240, 200), Size = UDim2.fromScale(1, 1), Parent = back })
		Kit.corner(lag, props.Radius or 4)
	end
	local fill = Kit.Frame({ BackgroundColor3 = color, Size = UDim2.fromScale(1, 1), Parent = back })
	Kit.corner(fill, props.Radius or 4)
	Kit.gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	local label = Kit.Label({ Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = props.TextSize or 12,
		Font = Kit.FontBold, TextStrokeTransparency = 0.5, ZIndex = 3, Parent = back })
	local lagValue = 1
	local function set(fraction, text)
		fraction = math.clamp(fraction, 0, 1)
		fill.Size = UDim2.fromScale(fraction, 1)
		if lag then
			if fraction < lagValue then
				TweenService:Create(lag, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.25), { Size = UDim2.fromScale(fraction, 1) }):Play()
			else
				lag.Size = UDim2.fromScale(fraction, 1)
			end
			lagValue = fraction
		end
		label.Text = text or ""
	end
	return back, set, fill
end

-- Standard window: title bar + close button + content area
function Kit.Window(parent, title, size, onClose)
	local window = Kit.Frame({
		Name = title, Size = size or UDim2.fromOffset(760, 500), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = T.Panel, Visible = false, Parent = parent,
	})
	Kit.corner(window, 12)
	Kit.stroke(window, T.Line, 1.5, 0.1)
	Kit.gradient(window, Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 195, 215))
	make("UISizeConstraint", { MaxSize = Vector2.new(1100, 760), Parent = window })
	local header = Kit.Frame({ Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = T.Panel2, Parent = window })
	Kit.corner(header, 12)
	Kit.Label({ Text = string.upper(title), Font = Kit.FontBlack, TextSize = 18, Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(18, 0),
		TextColor3 = T.Accent, Parent = header })
	local close = Kit.Button("X", { Size = UDim2.fromOffset(34, 30), Position = UDim2.new(1, -42, 0, 7), BackgroundColor3 = Color3.fromRGB(90, 40, 60) }, function()
		if onClose then
			onClose()
		end
	end)
	close.Parent = header
	local content = Kit.Frame({ Name = "Content", BackgroundTransparency = 1, Size = UDim2.new(1, -24, 1, -58), Position = UDim2.fromOffset(12, 50), Parent = window })
	return window, content, close
end

-- Gamepad: focus the first selectable button inside a container
function Kit.FocusFirst(container)
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("GuiButton") and d.Selectable and d.Visible and d.AbsoluteSize.X > 0 then
			GuiService.SelectedObject = d
			return
		end
	end
end

function Kit.Clear(container, keepLayouts)
	for _, child in ipairs(container:GetChildren()) do
		if not (keepLayouts and (child:IsA("UIListLayout") or child:IsA("UIGridLayout") or child:IsA("UIPadding"))) then
			child:Destroy()
		end
	end
end

function Kit.Number(n)
	n = math.floor(n or 0)
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	local s = tostring(n)
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

function Kit.Tween(inst, time, props, style)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad), props)
	t:Play()
	return t
end

return Kit

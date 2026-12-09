--[[
	Visuals
	Procedural weapon models built from Parts. Nothing here relies on uploaded
	assets, so the game works out of the box. Blades carry two attachments
	(TrailTop / TrailBottom) and a disabled Trail that clients switch on while
	swinging.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared.Config.Rarity)

local Visuals = {}

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	return p
end

local function addTrail(blade, length, color)
	local top = Instance.new("Attachment")
	top.Name = "TrailTop"
	top.Position = Vector3.new(0, length / 2, 0)
	top.Parent = blade
	local bottom = Instance.new("Attachment")
	bottom.Name = "TrailBottom"
	bottom.Position = Vector3.new(0, -length / 2 + 0.2, 0)
	bottom.Parent = blade
	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.18
	trail.MinLength = 0.05
	trail.FaceCamera = true
	trail.LightEmission = 0.8
	trail.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Enabled = false
	trail.Parent = blade
end

--[[
	Builds a weapon Model whose PrimaryPart "Handle" sits at the origin with
	the blade pointing along +Y.
]]
function Visuals.BuildWeapon(style, color, rarityName, scale)
	scale = scale or 1
	color = color or Color3.fromRGB(180, 180, 190)
	local model = Instance.new("Model")
	model.Name = "Weapon"
	local glow = rarityName and Rarity.Rank(rarityName) >= 4
	local metal = Color3.fromRGB(205, 210, 220):Lerp(color, 0.35)
	local grip = Color3.fromRGB(60, 45, 35)

	local handle = part({
		Name = "Handle",
		Size = Vector3.new(0.3, 1.3, 0.3) * scale,
		Color = grip,
		Material = Enum.Material.Wood,
	})
	handle.CFrame = CFrame.new()
	handle.Parent = model
	model.PrimaryPart = handle

	local pieces = {}
	local function piece(props, cf)
		local p = part(props)
		p.CFrame = cf
		p.Parent = model
		table.insert(pieces, p)
		return p
	end

	local blade = nil
	if style == "Sword" or style == "Katana" or style == "Greatsword" then
		local length = (style == "Greatsword" and 5.4 or style == "Katana" and 4.4 or 3.8) * scale
		local width = (style == "Greatsword" and 1.05 or style == "Katana" and 0.38 or 0.62) * scale
		local thick = (style == "Katana" and 0.14 or 0.22) * scale
		if style == "Greatsword" then
			handle.Size = Vector3.new(0.34, 1.8, 0.34) * scale
		end
		local guardY = handle.Size.Y / 2
		if style == "Katana" then
			piece({ Name = "Guard", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.18, 0.75, 0.75) * scale, Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal },
				CFrame.new(0, guardY, 0) * CFrame.Angles(0, 0, math.rad(90)))
		else
			piece({ Name = "Guard", Size = Vector3.new(0.4, 0.26, width * 2.1) * scale, Color = color, Material = Enum.Material.Metal },
				CFrame.new(0, guardY, 0))
		end
		blade = piece({
			Name = "Blade",
			Size = Vector3.new(thick, length, width),
			Color = metal,
			Material = glow and Enum.Material.Neon or Enum.Material.Metal,
			Reflectance = glow and 0 or 0.15,
		}, CFrame.new(0, guardY + length / 2 + 0.1, 0))
		if not glow then
			piece({ Name = "Edge", Size = Vector3.new(thick * 0.6, length * 0.96, width * 0.22), Color = color, Material = Enum.Material.Neon },
				CFrame.new(0, guardY + length / 2 + 0.1, width * 0.42))
		end
		piece({ Name = "Pommel", Shape = Enum.PartType.Ball, Size = Vector3.new(0.42, 0.42, 0.42) * scale, Color = color, Material = Enum.Material.Metal },
			CFrame.new(0, -handle.Size.Y / 2, 0))
		addTrail(blade, length, color)
	elseif style == "Spear" then
		handle.Size = Vector3.new(0.28, 7, 0.28) * scale
		handle.CFrame = CFrame.new(0, 1.6 * scale, 0)
		blade = piece({ Name = "Blade", Size = Vector3.new(0.18, 1.6, 0.6) * scale, Color = metal, Material = glow and Enum.Material.Neon or Enum.Material.Metal },
			CFrame.new(0, (1.6 + 3.5 + 0.8) * scale, 0))
		piece({ Name = "Collar", Size = Vector3.new(0.4, 0.3, 0.4) * scale, Color = color, Material = Enum.Material.Metal },
			CFrame.new(0, (1.6 + 3.4) * scale, 0))
		addTrail(blade, 1.6 * scale, color)
	elseif style == "Staff" then
		handle.Size = Vector3.new(0.32, 6, 0.32) * scale
		handle.CFrame = CFrame.new(0, 1.4 * scale, 0)
		blade = piece({ Name = "Blade", Shape = Enum.PartType.Ball, Size = Vector3.new(0.95, 0.95, 0.95) * scale, Color = color, Material = Enum.Material.Neon },
			CFrame.new(0, (1.4 + 3.4) * scale, 0))
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 10
		light.Brightness = 1.5
		light.Parent = blade
		piece({ Name = "Cradle", Size = Vector3.new(0.9, 0.25, 0.25) * scale, Color = Color3.fromRGB(80, 70, 60), Material = Enum.Material.Wood },
			CFrame.new(0, (1.4 + 2.95) * scale, 0))
		addTrail(blade, 1, color)
	elseif style == "Axe" then
		handle.Size = Vector3.new(0.3, 3.4, 0.3) * scale
		handle.CFrame = CFrame.new(0, 0.8 * scale, 0)
		blade = piece({ Name = "Blade", Size = Vector3.new(0.25, 1.3, 1.6) * scale, Color = metal, Material = Enum.Material.Metal },
			CFrame.new(0, 2.1 * scale, 0.7 * scale))
		addTrail(blade, 1.3 * scale, color)
	elseif style == "Bow" then
		handle.Size = Vector3.new(0.3, 1, 0.3) * scale
		piece({ Name = "LimbTop", Size = Vector3.new(0.22, 2.4, 0.22) * scale, Color = color, Material = Enum.Material.Wood },
			CFrame.new(0, 1.6 * scale, -0.3 * scale) * CFrame.Angles(math.rad(-18), 0, 0))
		piece({ Name = "LimbBottom", Size = Vector3.new(0.22, 2.4, 0.22) * scale, Color = color, Material = Enum.Material.Wood },
			CFrame.new(0, -1.6 * scale, -0.3 * scale) * CFrame.Angles(math.rad(18), 0, 0))
		piece({ Name = "String", Size = Vector3.new(0.05, 5.2, 0.05) * scale, Color = Color3.new(0.9, 0.9, 0.9), Material = Enum.Material.SmoothPlastic },
			CFrame.new(0, 0, 0.35 * scale))
	end

	if glow and blade then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(color)
		emitter.LightEmission = 1
		emitter.Rate = 6
		emitter.Lifetime = NumberRange.new(0.4, 0.8)
		emitter.Speed = NumberRange.new(0.5, 1.5)
		emitter.Size = NumberSequence.new(0.25, 0)
		emitter.Transparency = NumberSequence.new(0.2, 1)
		emitter.Parent = blade
	end
	return model
end

-- Gauntlets: plates welded around both hands
local function buildGauntlets(character, color)
	local folder = Instance.new("Model")
	folder.Name = "Weapon"
	for _, handName in ipairs({ "RightHand", "LeftHand", "Right Arm", "Left Arm" }) do
		local hand = character:FindFirstChild(handName)
		if hand then
			local plate = part({
				Name = "Gauntlet",
				Size = hand.Size * Vector3.new(1.35, 1.25, 1.35),
				Color = color,
				Material = Enum.Material.Metal,
			})
			plate.CFrame = hand.CFrame
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = hand
			weld.Part1 = plate
			weld.Parent = plate
			plate.Parent = folder
		end
	end
	folder.Parent = character
	return folder
end

-- Attach a weapon model to a character's right hand
function Visuals.AttachToHand(character, model)
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not model.PrimaryPart then
		model:Destroy()
		return nil
	end
	local handle = model.PrimaryPart
	-- blade (+Y) points forward (-Z of the hand) when the arm hangs down
	local gripOffset = hand.Name == "RightHand" and CFrame.new(0, -0.15, 0) or CFrame.new(0, -1, 0)
	local offset = gripOffset * CFrame.Angles(-math.pi / 2, 0, 0)
	-- Parts were built in "grip space" (grip point at the origin). Move them so
	-- the grip sits in the hand, then weld the handle with the same transform.
	local handleCF = handle.CFrame
	local target = hand.CFrame * offset
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CFrame = target * p.CFrame
		end
	end
	local weld = Instance.new("Weld")
	weld.Name = "GripWeld"
	weld.Part0 = hand
	weld.Part1 = handle
	weld.C0 = offset
	weld.C1 = handleCF:Inverse()
	weld.Parent = handle
	-- Weld the remaining pieces only after they are in their final positions
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p ~= handle then
			local constraint = Instance.new("WeldConstraint")
			constraint.Part0 = handle
			constraint.Part1 = p
			constraint.Parent = p
		end
	end
	model.Parent = character
	return model
end

function Visuals.AttachPlayerWeapon(character, itemDef)
	local existing = character:FindFirstChild("Weapon")
	if existing then
		existing:Destroy()
	end
	if not itemDef then
		return nil
	end
	if itemDef.Style == "Gauntlet" then
		return buildGauntlets(character, itemDef.Color or Color3.fromRGB(150, 150, 160))
	end
	local model = Visuals.BuildWeapon(itemDef.Style, itemDef.Color, itemDef.Rarity, 1)
	return Visuals.AttachToHand(character, model)
end

return Visuals

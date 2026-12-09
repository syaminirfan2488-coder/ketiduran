--[[
	ModelFactory
	Builds enemy, boss and NPC models without any uploaded assets.

	Humanoid bodies: an R15 rig created from a HumanoidDescription (body colors
	only, no catalog assets) + gear made from Parts (helmets, capes, glowing
	eyes, weapons). Rigs are cached per look and cloned.

	Beast bodies: an invisible HumanoidRootPart driven by a Humanoid, a "Body"
	part connected through a Motor6D called BodyMotor (clients animate its
	Transform for breathing / lunges), and decorative parts welded to Body.
	Shapes: Crab, Quad, Blob, Golem, Imp, Wraith, Crawler, Treant, Drake, Horror, Biped
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Visuals = require(script.Parent.Parent.Util.Visuals)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local ModelFactory = {}

local templateCache = {}

local function decorPart(props)
	local p = Instance.new("Part")
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true
	p.Massless = true
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	return p
end

local function weldTo(base, part)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = part
	weld.Parent = part
end

local function glowEyes(model, head, color, spacing, size, forwardOffset)
	for _, side in ipairs({ -1, 1 }) do
		local eye = decorPart({
			Name = "Eye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			Color = color,
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
		eye.CFrame = head.CFrame * CFrame.new(side * spacing, size * 0.2, -forwardOffset)
		eye.Parent = model
		weldTo(head, eye)
	end
end

---------------------------------------------------------------------------
-- Humanoid gear
---------------------------------------------------------------------------
local function addHelmet(model, head, kind, color)
	if not kind then
		return
	end
	local hs = head.Size
	local pieces = {}
	local function add(props, cf)
		local p = decorPart(props)
		p.CFrame = head.CFrame * cf
		p.Parent = model
		table.insert(pieces, p)
		return p
	end
	if kind == "Bandana" then
		add({ Name = "Helmet", Size = hs * Vector3.new(1.08, 0.35, 1.08), Color = color, Material = Enum.Material.Fabric }, CFrame.new(0, hs.Y * 0.3, 0))
		add({ Name = "Helmet", Size = Vector3.new(0.3, 0.5, 0.25), Color = color, Material = Enum.Material.Fabric }, CFrame.new(0.3, hs.Y * 0.1, hs.Z * 0.6))
	elseif kind == "Helm" then
		add({ Name = "Helmet", Size = hs * Vector3.new(1.18, 1.1, 1.18), Color = color, Material = Enum.Material.Metal }, CFrame.new(0, hs.Y * 0.08, 0))
		add({ Name = "Visor", Size = hs * Vector3.new(0.9, 0.12, 0.1), Color = Color3.new(0.05, 0.05, 0.05), Material = Enum.Material.SmoothPlastic }, CFrame.new(0, hs.Y * 0.05, -hs.Z * 0.6))
		add({ Name = "Crest", Size = hs * Vector3.new(0.12, 0.45, 0.9), Color = color:Lerp(Color3.new(1, 0.2, 0.2), 0.5), Material = Enum.Material.Fabric }, CFrame.new(0, hs.Y * 0.72, 0))
	elseif kind == "Hood" then
		add({ Name = "Helmet", Size = hs * Vector3.new(1.25, 1.2, 1.25), Color = color, Material = Enum.Material.Fabric }, CFrame.new(0, hs.Y * 0.12, hs.Z * 0.08))
		add({ Name = "HoodShadow", Size = hs * Vector3.new(0.95, 0.85, 0.1), Color = Color3.new(0.02, 0.02, 0.02), Material = Enum.Material.SmoothPlastic }, CFrame.new(0, 0, -hs.Z * 0.56))
	elseif kind == "Horns" then
		for _, side in ipairs({ -1, 1 }) do
			add({ Name = "Horn", Size = Vector3.new(0.3, 1.1, 0.3), Color = color, Material = Enum.Material.Slate },
				CFrame.new(side * hs.X * 0.45, hs.Y * 0.75, 0) * CFrame.Angles(0, 0, math.rad(-side * 25)))
			add({ Name = "HornTip", Size = Vector3.new(0.2, 0.7, 0.2), Color = color:Lerp(Color3.new(1, 1, 1), 0.3), Material = Enum.Material.Slate },
				CFrame.new(side * hs.X * 0.75, hs.Y * 1.25, 0) * CFrame.Angles(0, 0, math.rad(-side * 50)))
		end
	elseif kind == "Crown" then
		add({ Name = "Crown", Size = hs * Vector3.new(1.05, 0.3, 1.05), Color = color, Material = Enum.Material.Neon }, CFrame.new(0, hs.Y * 0.62, 0))
		for i = 0, 4 do
			local angle = math.rad(i * 72)
			add({ Name = "CrownSpike", Size = Vector3.new(0.18, 0.5, 0.18), Color = color, Material = Enum.Material.Neon },
				CFrame.new(math.cos(angle) * hs.X * 0.45, hs.Y * 0.9, math.sin(angle) * hs.Z * 0.45))
		end
	elseif kind == "Tricorn" then
		add({ Name = "Hat", Size = hs * Vector3.new(1.7, 0.18, 1.5), Color = color, Material = Enum.Material.Fabric }, CFrame.new(0, hs.Y * 0.55, 0))
		add({ Name = "HatTop", Size = hs * Vector3.new(1.05, 0.5, 1.0), Color = color, Material = Enum.Material.Fabric }, CFrame.new(0, hs.Y * 0.8, 0))
		add({ Name = "HatBand", Size = hs * Vector3.new(1.07, 0.1, 1.02), Color = Color3.fromRGB(200, 170, 60), Material = Enum.Material.Metal }, CFrame.new(0, hs.Y * 0.62, 0))
	elseif kind == "Antlers" then
		for _, side in ipairs({ -1, 1 }) do
			add({ Name = "Antler", Size = Vector3.new(0.22, 1.6, 0.22), Color = color, Material = Enum.Material.Wood },
				CFrame.new(side * hs.X * 0.4, hs.Y * 1.0, 0) * CFrame.Angles(0, 0, math.rad(-side * 30)))
			add({ Name = "AntlerBranch", Size = Vector3.new(0.18, 0.9, 0.18), Color = color, Material = Enum.Material.Wood },
				CFrame.new(side * hs.X * 0.95, hs.Y * 1.35, 0) * CFrame.Angles(0, 0, math.rad(-side * 70)))
			add({ Name = "AntlerBranch", Size = Vector3.new(0.18, 0.8, 0.18), Color = color, Material = Enum.Material.Wood },
				CFrame.new(side * hs.X * 0.55, hs.Y * 1.7, -0.2) * CFrame.Angles(math.rad(20), 0, math.rad(-side * 10)))
		end
	end
	for _, p in ipairs(pieces) do
		weldTo(head, p)
	end
end

local function addCape(model, torso, color)
	local ts = torso.Size
	local cape = decorPart({
		Name = "Cape",
		Size = Vector3.new(ts.X * 1.05, ts.Y * 2.1, 0.12),
		Color = color,
		Material = Enum.Material.Fabric,
	})
	cape.CFrame = torso.CFrame * CFrame.new(0, -ts.Y * 0.45, ts.Z * 0.55) * CFrame.Angles(math.rad(8), 0, 0)
	cape.Parent = model
	weldTo(torso, cape)
	for _, side in ipairs({ -1, 1 }) do
		local pad = decorPart({
			Name = "Pauldron",
			Size = Vector3.new(ts.X * 0.42, ts.Y * 0.3, ts.Z * 1.25),
			Color = color:Lerp(Color3.new(0.8, 0.8, 0.8), 0.3),
			Material = Enum.Material.Metal,
		})
		pad.CFrame = torso.CFrame * CFrame.new(side * ts.X * 0.62, ts.Y * 0.45, 0)
		pad.Parent = model
		weldTo(torso, pad)
	end
end

local function addWings(model, torso, color)
	local ts = torso.Size
	for _, side in ipairs({ -1, 1 }) do
		local wing = decorPart({
			Name = "Wing",
			Size = Vector3.new(ts.X * 1.8, ts.Y * 1.6, 0.15),
			Color = color,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
		})
		wing.CFrame = torso.CFrame * CFrame.new(side * ts.X * 1.1, ts.Y * 0.4, ts.Z * 0.7) * CFrame.Angles(0, math.rad(side * 25), math.rad(side * 20))
		wing.Parent = model
		weldTo(torso, wing)
	end
end

local function buildHumanoidRig(look)
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = look.Skin or Color3.fromRGB(200, 160, 130)
	desc.TorsoColor = look.Shirt or Color3.fromRGB(120, 120, 120)
	desc.LeftArmColor = look.Shirt or Color3.fromRGB(120, 120, 120)
	desc.RightArmColor = look.Shirt or Color3.fromRGB(120, 120, 120)
	desc.LeftLegColor = look.Pants or Color3.fromRGB(80, 80, 80)
	desc.RightLegColor = look.Pants or Color3.fromRGB(80, 80, 80)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[ModelFactory] CreateHumanoidModelFromDescription failed: " .. tostring(model))
		return nil
	end
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	for _, child in ipairs(model:GetDescendants()) do
		if child:IsA("Script") or child:IsA("LocalScript") then
			child:Destroy()
		end
	end
	local head = model:FindFirstChild("Head")
	if head then
		local face = head:FindFirstChildOfClass("Decal")
		if face and look.Eyes then
			face:Destroy()
		end
	end
	return model
end

local function decorateHumanoid(model, look, withWeapon)
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("UpperTorso")
	if head then
		addHelmet(model, head, look.Helmet, look.HelmetColor or Color3.fromRGB(90, 90, 90))
		if look.Eyes then
			glowEyes(model, head, look.Eyes, head.Size.X * 0.2, 0.22, head.Size.Z * 0.48)
		end
	end
	if torso and look.Cape then
		addCape(model, torso, look.Cape)
	end
	if torso and look.Wings then
		addWings(model, torso, look.Wings)
	end
	if withWeapon and look.Weapon and look.Weapon ~= "Fists" then
		local weapon = Visuals.BuildWeapon(look.Weapon, look.WeaponColor, nil, 1)
		Visuals.AttachToHand(model, weapon)
	end
end

---------------------------------------------------------------------------
-- Beast bodies
---------------------------------------------------------------------------
-- Each shape returns: list of {name, size, offset CFrame (relative to body), color key, shape, material}
-- plus body size and hip height (all in units of `s`)
local SHAPES = {}

SHAPES.Crab = function()
	return {
		body = { Size = Vector3.new(3.2, 1.5, 2.6), Shape = Enum.PartType.Ball },
		hip = 0.9,
		parts = {
			{ "ClawL", Vector3.new(0.9, 0.7, 1.4), CFrame.new(-1.5, 0, -1.6) * CFrame.Angles(0, math.rad(20), 0), "Primary" },
			{ "ClawR", Vector3.new(0.9, 0.7, 1.4), CFrame.new(1.5, 0, -1.6) * CFrame.Angles(0, math.rad(-20), 0), "Primary" },
			{ "PincerL", Vector3.new(0.4, 0.5, 0.8), CFrame.new(-1.7, 0, -2.5), "Secondary" },
			{ "PincerR", Vector3.new(0.4, 0.5, 0.8), CFrame.new(1.7, 0, -2.5), "Secondary" },
			{ "LegL1", Vector3.new(0.25, 1.2, 0.25), CFrame.new(-1.6, -0.6, 0.2) * CFrame.Angles(0, 0, math.rad(35)), "Secondary" },
			{ "LegL2", Vector3.new(0.25, 1.2, 0.25), CFrame.new(-1.5, -0.6, 0.9) * CFrame.Angles(0, 0, math.rad(35)), "Secondary" },
			{ "LegR1", Vector3.new(0.25, 1.2, 0.25), CFrame.new(1.6, -0.6, 0.2) * CFrame.Angles(0, 0, math.rad(-35)), "Secondary" },
			{ "LegR2", Vector3.new(0.25, 1.2, 0.25), CFrame.new(1.5, -0.6, 0.9) * CFrame.Angles(0, 0, math.rad(-35)), "Secondary" },
			{ "EyeStalkL", Vector3.new(0.15, 0.6, 0.15), CFrame.new(-0.4, 0.9, -1.0), "Secondary" },
			{ "EyeStalkR", Vector3.new(0.15, 0.6, 0.15), CFrame.new(0.4, 0.9, -1.0), "Secondary" },
		},
		eyes = { Offset = CFrame.new(0, 1.25, -1.0), Spacing = 0.4, Size = 0.28 },
	}
end

SHAPES.Quad = function(look)
	local parts = {
		{ "Head", Vector3.new(1.4, 1.3, 1.6), CFrame.new(0, 0.5, -2.5), "Primary" },
		{ "Snout", Vector3.new(0.9, 0.7, 1.0), CFrame.new(0, 0.2, -3.6), "Secondary" },
		{ "EarL", Vector3.new(0.3, 0.6, 0.4), CFrame.new(-0.5, 1.4, -2.3), "Primary" },
		{ "EarR", Vector3.new(0.3, 0.6, 0.4), CFrame.new(0.5, 1.4, -2.3), "Primary" },
		{ "LegFL", Vector3.new(0.5, 1.9, 0.5), CFrame.new(-0.75, -1.3, -1.4), "Primary" },
		{ "LegFR", Vector3.new(0.5, 1.9, 0.5), CFrame.new(0.75, -1.3, -1.4), "Primary" },
		{ "LegBL", Vector3.new(0.5, 1.9, 0.5), CFrame.new(-0.75, -1.3, 1.4), "Primary" },
		{ "LegBR", Vector3.new(0.5, 1.9, 0.5), CFrame.new(0.75, -1.3, 1.4), "Primary" },
		{ "Tail", Vector3.new(0.3, 0.3, 1.6), CFrame.new(0, 0.5, 2.6) * CFrame.Angles(math.rad(25), 0, 0), "Secondary" },
		{ "Belly", Vector3.new(1.6, 0.4, 3.0), CFrame.new(0, -0.75, 0), "Secondary" },
	}
	if look.Tusks then
		table.insert(parts, { "TuskL", Vector3.new(0.18, 0.18, 0.8), CFrame.new(-0.45, 0.05, -4.0) * CFrame.Angles(math.rad(30), 0, 0), "Secondary" })
		table.insert(parts, { "TuskR", Vector3.new(0.18, 0.18, 0.8), CFrame.new(0.45, 0.05, -4.0) * CFrame.Angles(math.rad(30), 0, 0), "Secondary" })
	end
	if look.Spikes then
		for i = 0, 3 do
			table.insert(parts, { "Spike", Vector3.new(0.25, 0.8, 0.25), CFrame.new(0, 1.2, -1.2 + i * 0.9) * CFrame.Angles(math.rad(-25), 0, 0), "Secondary" })
		end
	end
	return {
		body = { Size = Vector3.new(1.9, 1.7, 3.8) },
		hip = 2.0,
		parts = parts,
		eyes = { Offset = CFrame.new(0, 0.75, -3.3), Spacing = 0.4, Size = 0.25 },
	}
end

SHAPES.Blob = function()
	return {
		body = { Size = Vector3.new(2.6, 2.4, 2.6), Shape = Enum.PartType.Ball },
		hip = 0.3,
		parts = {
			{ "Cap", Vector3.new(1.2, 4.2, 4.2), CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.rad(90)), "Primary", Enum.PartType.Cylinder },
			{ "CapTop", Vector3.new(3.2, 1.6, 3.2), CFrame.new(0, 2.0, 0), "Primary", Enum.PartType.Ball },
			{ "Spot1", Vector3.new(0.7, 0.7, 0.7), CFrame.new(0.9, 2.3, 0.5), "Secondary", Enum.PartType.Ball },
			{ "Spot2", Vector3.new(0.6, 0.6, 0.6), CFrame.new(-0.8, 2.4, -0.6), "Secondary", Enum.PartType.Ball },
		},
		eyes = { Offset = CFrame.new(0, 0.2, -1.15), Spacing = 0.45, Size = 0.35 },
	}
end

SHAPES.Golem = function()
	return {
		body = { Size = Vector3.new(4, 3.6, 2.6) },
		hip = 2.6,
		parts = {
			{ "Head", Vector3.new(1.8, 1.5, 1.6), CFrame.new(0, 2.5, -0.4), "Primary" },
			{ "ArmL", Vector3.new(1.4, 3.8, 1.4), CFrame.new(-2.8, -0.4, 0), "Primary" },
			{ "ArmR", Vector3.new(1.4, 3.8, 1.4), CFrame.new(2.8, -0.4, 0), "Primary" },
			{ "FistL", Vector3.new(1.7, 1.5, 1.7), CFrame.new(-2.8, -2.6, -0.2), "Secondary" },
			{ "FistR", Vector3.new(1.7, 1.5, 1.7), CFrame.new(2.8, -2.6, -0.2), "Secondary" },
			{ "LegL", Vector3.new(1.4, 2.8, 1.4), CFrame.new(-1.0, -3.0, 0), "Primary" },
			{ "LegR", Vector3.new(1.4, 2.8, 1.4), CFrame.new(1.0, -3.0, 0), "Primary" },
			{ "Core", Vector3.new(1.1, 1.1, 0.4), CFrame.new(0, 0.2, -1.35), "Glow" },
			{ "ShoulderL", Vector3.new(1.6, 1.0, 1.6), CFrame.new(-2.8, 1.6, 0), "Secondary" },
			{ "ShoulderR", Vector3.new(1.6, 1.0, 1.6), CFrame.new(2.8, 1.6, 0), "Secondary" },
		},
		eyes = { Offset = CFrame.new(0, 2.6, -1.2), Spacing = 0.45, Size = 0.3 },
	}
end

SHAPES.Imp = function()
	return {
		body = { Size = Vector3.new(1.6, 1.8, 1.4), Shape = Enum.PartType.Ball },
		hip = 1.4,
		parts = {
			{ "Head", Vector3.new(1.3, 1.3, 1.3), CFrame.new(0, 1.4, -0.1), "Primary", Enum.PartType.Ball },
			{ "HornL", Vector3.new(0.2, 0.8, 0.2), CFrame.new(-0.45, 2.2, 0) * CFrame.Angles(0, 0, math.rad(25)), "Secondary" },
			{ "HornR", Vector3.new(0.2, 0.8, 0.2), CFrame.new(0.45, 2.2, 0) * CFrame.Angles(0, 0, math.rad(-25)), "Secondary" },
			{ "WingL", Vector3.new(1.6, 1.2, 0.1), CFrame.new(-1.2, 0.6, 0.6) * CFrame.Angles(0, math.rad(30), math.rad(25)), "Glow" },
			{ "WingR", Vector3.new(1.6, 1.2, 0.1), CFrame.new(1.2, 0.6, 0.6) * CFrame.Angles(0, math.rad(-30), math.rad(-25)), "Glow" },
			{ "ArmL", Vector3.new(0.35, 1.2, 0.35), CFrame.new(-0.9, -0.2, -0.2), "Primary" },
			{ "ArmR", Vector3.new(0.35, 1.2, 0.35), CFrame.new(0.9, -0.2, -0.2), "Primary" },
			{ "LegL", Vector3.new(0.35, 1.0, 0.35), CFrame.new(-0.4, -1.2, 0), "Primary" },
			{ "LegR", Vector3.new(0.35, 1.0, 0.35), CFrame.new(0.4, -1.2, 0), "Primary" },
		},
		eyes = { Offset = CFrame.new(0, 1.5, -0.6), Spacing = 0.28, Size = 0.25 },
	}
end

SHAPES.Wraith = function()
	return {
		body = { Size = Vector3.new(2.2, 2.6, 1.6) },
		hip = 1.8,
		parts = {
			{ "Hood", Vector3.new(1.8, 1.8, 1.8), CFrame.new(0, 1.9, 0), "Primary", Enum.PartType.Ball },
			{ "Robe", Vector3.new(2.8, 2.2, 2.0), CFrame.new(0, -1.9, 0.1), "Primary" },
			{ "RobeTail", Vector3.new(1.8, 1.4, 1.3), CFrame.new(0, -3.4, 0.3), "Secondary" },
			{ "ArmL", Vector3.new(0.5, 2.2, 0.5), CFrame.new(-1.5, 0, -0.4) * CFrame.Angles(math.rad(-30), 0, 0), "Secondary" },
			{ "ArmR", Vector3.new(0.5, 2.2, 0.5), CFrame.new(1.5, 0, -0.4) * CFrame.Angles(math.rad(-30), 0, 0), "Secondary" },
			{ "Face", Vector3.new(1.2, 1.0, 0.1), CFrame.new(0, 1.8, -0.85), "Dark" },
		},
		eyes = { Offset = CFrame.new(0, 1.9, -0.95), Spacing = 0.3, Size = 0.25 },
		transparency = 0.15,
	}
end

SHAPES.Crawler = function()
	local parts = {
		{ "Abdomen", Vector3.new(3, 2.4, 3.4), CFrame.new(0, 0.4, 2.4), "Primary", Enum.PartType.Ball },
		{ "Head", Vector3.new(1.4, 1.1, 1.4), CFrame.new(0, 0.1, -1.7), "Primary", Enum.PartType.Ball },
		{ "Fang L", Vector3.new(0.2, 0.7, 0.2), CFrame.new(-0.3, -0.4, -2.3), "Secondary" },
		{ "Fang R", Vector3.new(0.2, 0.7, 0.2), CFrame.new(0.3, -0.4, -2.3), "Secondary" },
	}
	for i = 0, 3 do
		for _, side in ipairs({ -1, 1 }) do
			table.insert(parts, { "Leg", Vector3.new(0.25, 2.4, 0.25),
				CFrame.new(side * 1.6, -0.3, -0.9 + i * 0.8) * CFrame.Angles(0, 0, math.rad(side * -55)), "Secondary" })
		end
	end
	return {
		body = { Size = Vector3.new(2.2, 1.6, 2.4), Shape = Enum.PartType.Ball },
		hip = 1.0,
		parts = parts,
		eyes = { Offset = CFrame.new(0, 0.35, -2.25), Spacing = 0.3, Size = 0.22 },
	}
end

SHAPES.Treant = function()
	return {
		body = { Size = Vector3.new(3.2, 4.4, 2.6) },
		hip = 2.6,
		parts = {
			{ "Crown", Vector3.new(5.5, 4, 5.5), CFrame.new(0, 3.6, 0.2), "Secondary", Enum.PartType.Ball },
			{ "CrownL", Vector3.new(3.5, 3, 3.5), CFrame.new(-2.4, 2.8, 0.4), "Secondary", Enum.PartType.Ball },
			{ "CrownR", Vector3.new(3.5, 3, 3.5), CFrame.new(2.4, 2.8, 0.4), "Secondary", Enum.PartType.Ball },
			{ "ArmL", Vector3.new(1.0, 4.4, 1.0), CFrame.new(-2.5, -0.2, -0.3) * CFrame.Angles(0, 0, math.rad(-15)), "Primary" },
			{ "ArmR", Vector3.new(1.0, 4.4, 1.0), CFrame.new(2.5, -0.2, -0.3) * CFrame.Angles(0, 0, math.rad(15)), "Primary" },
			{ "ClawL", Vector3.new(1.6, 1.0, 1.6), CFrame.new(-3.1, -2.4, -0.4), "Primary" },
			{ "ClawR", Vector3.new(1.6, 1.0, 1.6), CFrame.new(3.1, -2.4, -0.4), "Primary" },
			{ "RootL", Vector3.new(1.3, 2.8, 1.3), CFrame.new(-0.9, -3.4, 0), "Primary" },
			{ "RootR", Vector3.new(1.3, 2.8, 1.3), CFrame.new(0.9, -3.4, 0), "Primary" },
			{ "Mouth", Vector3.new(1.6, 0.5, 0.2), CFrame.new(0, 0.4, -1.35), "Dark" },
			{ "Heart", Vector3.new(0.9, 0.9, 0.3), CFrame.new(0, -0.6, -1.35), "Glow" },
		},
		eyes = { Offset = CFrame.new(0, 1.4, -1.35), Spacing = 0.6, Size = 0.4 },
	}
end

SHAPES.Drake = function()
	local parts = {
		{ "Neck", Vector3.new(1.4, 1.4, 2.6), CFrame.new(0, 1.0, -2.9) * CFrame.Angles(math.rad(30), 0, 0), "Primary" },
		{ "Head", Vector3.new(1.8, 1.4, 2.4), CFrame.new(0, 2.0, -4.4), "Primary" },
		{ "Jaw", Vector3.new(1.5, 0.5, 2.0), CFrame.new(0, 1.2, -4.6), "Secondary" },
		{ "HornL", Vector3.new(0.3, 1.6, 0.3), CFrame.new(-0.6, 3.0, -3.8) * CFrame.Angles(math.rad(-40), 0, 0), "Secondary" },
		{ "HornR", Vector3.new(0.3, 1.6, 0.3), CFrame.new(0.6, 3.0, -3.8) * CFrame.Angles(math.rad(-40), 0, 0), "Secondary" },
		{ "WingL", Vector3.new(5, 0.2, 3), CFrame.new(-3.4, 1.4, 0) * CFrame.Angles(0, 0, math.rad(20)), "Glow" },
		{ "WingR", Vector3.new(5, 0.2, 3), CFrame.new(3.4, 1.4, 0) * CFrame.Angles(0, 0, math.rad(-20)), "Glow" },
		{ "LegFL", Vector3.new(0.9, 2.6, 0.9), CFrame.new(-1.2, -1.8, -1.4), "Primary" },
		{ "LegFR", Vector3.new(0.9, 2.6, 0.9), CFrame.new(1.2, -1.8, -1.4), "Primary" },
		{ "LegBL", Vector3.new(0.9, 2.6, 0.9), CFrame.new(-1.2, -1.8, 1.6), "Primary" },
		{ "LegBR", Vector3.new(0.9, 2.6, 0.9), CFrame.new(1.2, -1.8, 1.6), "Primary" },
		{ "Tail1", Vector3.new(1.0, 1.0, 2.6), CFrame.new(0, 0.2, 3.2) * CFrame.Angles(math.rad(-10), 0, 0), "Primary" },
		{ "Tail2", Vector3.new(0.7, 0.7, 2.4), CFrame.new(0, 0.6, 5.4) * CFrame.Angles(math.rad(-15), 0, 0), "Primary" },
		{ "Belly", Vector3.new(2.0, 0.4, 3.6), CFrame.new(0, -1.05, 0), "Glow" },
	}
	for i = 0, 3 do
		table.insert(parts, { "Spine", Vector3.new(0.3, 0.9, 0.5), CFrame.new(0, 1.4, -1.4 + i * 1.0), "Secondary" })
	end
	return {
		body = { Size = Vector3.new(2.6, 2.2, 4.4) },
		hip = 2.8,
		parts = parts,
		eyes = { Offset = CFrame.new(0, 2.4, -5.5), Spacing = 0.55, Size = 0.3 },
	}
end

SHAPES.Horror = function()
	local parts = {
		{ "Maw", Vector3.new(2.6, 1.0, 0.4), CFrame.new(0, -0.5, -2.1), "Dark" },
		{ "Crest", Vector3.new(3.0, 2.0, 3.0), CFrame.new(0, 2.2, 0.4), "Secondary", Enum.PartType.Ball },
	}
	for i = 0, 5 do
		local angle = math.rad(i * 60)
		table.insert(parts, { "Tentacle", Vector3.new(0.6, 3.6, 0.6),
			CFrame.new(math.cos(angle) * 2.2, -1.6, math.sin(angle) * 2.2) * CFrame.Angles(math.sin(angle) * 0.6, 0, -math.cos(angle) * 0.6), "Primary" })
	end
	for i = 0, 4 do
		table.insert(parts, { "Eye", Vector3.new(0.5, 0.5, 0.5),
			CFrame.new(-1.2 + i * 0.6, 0.8 + (i % 2) * 0.5, -2.0), "Glow", Enum.PartType.Ball })
	end
	return {
		body = { Size = Vector3.new(4.4, 3.8, 4.4), Shape = Enum.PartType.Ball },
		hip = 2.4,
		parts = parts,
		eyes = { Offset = CFrame.new(0, 1.2, -2.1), Spacing = 0.9, Size = 0.5 },
	}
end

SHAPES.Biped = function()
	return {
		body = { Size = Vector3.new(2, 2, 1) },
		hip = 2.0,
		parts = {
			{ "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 1.6, 0), "Primary" },
			{ "ArmL", Vector3.new(0.8, 2, 0.8), CFrame.new(-1.4, 0, 0), "Secondary" },
			{ "ArmR", Vector3.new(0.8, 2, 0.8), CFrame.new(1.4, 0, 0), "Secondary" },
			{ "LegL", Vector3.new(0.9, 2, 0.9), CFrame.new(-0.5, -2, 0), "Secondary" },
			{ "LegR", Vector3.new(0.9, 2, 0.9), CFrame.new(0.5, -2, 0), "Secondary" },
		},
		eyes = { Offset = CFrame.new(0, 1.7, -0.6), Spacing = 0.25, Size = 0.2 },
	}
end

local function buildBeast(look)
	local shapeFn = SHAPES[look.Shape] or SHAPES.Quad
	local spec = shapeFn(look)
	local s = look.Size or 1
	local primary = look.Primary or Color3.fromRGB(120, 120, 120)
	local secondary = look.Secondary or primary
	local glow = look.Glow or secondary
	local colorOf = {
		Primary = primary,
		Secondary = secondary,
		Glow = glow,
		Dark = Color3.fromRGB(10, 8, 12),
	}

	local model = Instance.new("Model")
	local bodySize = spec.body.Size * s
	local hip = spec.hip * s

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(bodySize.X * 0.9, bodySize.Y * 0.9, bodySize.Z * 0.9)
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.Anchored = false
	root.CFrame = CFrame.new(0, hip + root.Size.Y / 2, 0)
	root.Parent = model
	model.PrimaryPart = root

	local body = decorPart({
		Name = "Body",
		Size = bodySize,
		Color = primary,
		Shape = spec.body.Shape or Enum.PartType.Block,
		Transparency = spec.transparency or 0,
	})
	body.CFrame = root.CFrame
	body.Parent = model

	local motor = Instance.new("Motor6D")
	motor.Name = "BodyMotor"
	motor.Part0 = root
	motor.Part1 = body
	motor.C0 = CFrame.new()
	motor.C1 = CFrame.new()
	motor.Parent = root

	for _, entry in ipairs(spec.parts) do
		local name, size, offset, colorKey, shape = entry[1], entry[2], entry[3], entry[4], entry[5]
		local p = decorPart({
			Name = name,
			Size = size * s,
			Color = colorOf[colorKey] or primary,
			Material = (colorKey == "Glow") and Enum.Material.Neon or Enum.Material.SmoothPlastic,
			Shape = shape or Enum.PartType.Block,
			Transparency = spec.transparency or 0,
		})
		p.CFrame = body.CFrame * CFrame.new(offset.Position * s) * (offset - offset.Position)
		p.Parent = model
		weldTo(body, p)
	end

	if spec.eyes then
		local e = spec.eyes
		for _, side in ipairs({ -1, 1 }) do
			local eye = decorPart({
				Name = "Eye",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(e.Size, e.Size, e.Size) * s,
				Color = look.Glow or Color3.fromRGB(255, 240, 200),
				Material = Enum.Material.Neon,
				CastShadow = false,
			})
			eye.CFrame = body.CFrame * CFrame.new(e.Offset.Position * s) * CFrame.new(side * e.Spacing * s, 0, 0)
			eye.Parent = model
			weldTo(body, eye)
		end
	end

	if look.Glow then
		local light = Instance.new("PointLight")
		light.Color = look.Glow
		light.Range = 8 * s
		light.Brightness = 1.2
		light.Parent = body
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = hip
	humanoid.Parent = model
	local animator = Instance.new("Animator")
	animator.Parent = humanoid
	return model
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------
local function finalize(model, name, scale)
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.NameDisplayDistance = 0
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.AutoJumpEnabled = true
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	if scale and scale ~= 1 then
		pcall(function()
			model:ScaleTo(scale)
		end)
	end
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Enemies"
		end
	end
	return model
end

-- key: cache key (enemy id), look: look table, body: "Humanoid" | "Beast"
function ModelFactory.Build(key, name, body, look, scale)
	local cached = templateCache[key]
	if cached then
		local clone = cached:Clone()
		clone.Name = name
		return clone
	end
	local model = nil
	if body == "Humanoid" then
		model = buildHumanoidRig(look)
		if model then
			decorateHumanoid(model, look, true)
		else
			model = buildBeast({ Shape = "Biped", Size = 1, Primary = look.Skin, Secondary = look.Shirt, Glow = look.Eyes })
		end
	else
		model = buildBeast(look)
	end
	finalize(model, name, scale or look.Scale)
	templateCache[key] = model
	return model:Clone()
end

-- NPCs: humanoid rigs without weapons, plus a floating name tag handled by clients
function ModelFactory.BuildNPC(key, name, look)
	local cached = templateCache["npc_" .. key]
	if cached then
		return cached:Clone()
	end
	local model = buildHumanoidRig(look)
	if model then
		decorateHumanoid(model, look, false)
	else
		model = buildBeast({ Shape = "Biped", Size = 1, Primary = look.Skin, Secondary = look.Shirt })
	end
	model.Name = name
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	templateCache["npc_" .. key] = model
	return model:Clone()
end

ModelFactory.Animations = GameConfig.Animations

return ModelFactory

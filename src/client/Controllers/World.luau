--[[
	World (client)
	* Blends lighting / atmosphere / colour grading to the current region
	* Region title cards and ambient particles (fireflies, sea spray, leaves,
	  dust, embers, snow, void motes) around the camera
	* Hides Sunstone shards this player already collected (shards are shared
	  world objects; ownership is per player on the server)
	* Spins runes / shards, shows boss respawn timers on arena signs
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Regions = require(Shared.Config.Regions)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local World = {}
local C

local AMBIENT = {
	Fireflies = { Color = Color3.fromRGB(255, 240, 150), Rate = 6, Size = 0.25, Speed = 0.6, Light = 1 },
	SeaSpray = { Color = Color3.fromRGB(230, 245, 255), Rate = 8, Size = 0.2, Speed = 1.2, Light = 0.3 },
	Leaves = { Color = Color3.fromRGB(150, 210, 120), Rate = 7, Size = 0.35, Speed = 1, Light = 0 },
	Dust = { Color = Color3.fromRGB(240, 220, 170), Rate = 8, Size = 0.18, Speed = 0.5, Light = 0.2 },
	Embers = { Color = Color3.fromRGB(255, 130, 40), Rate = 16, Size = 0.22, Speed = 2.5, Light = 1 },
	Snow = { Color = Color3.fromRGB(255, 255, 255), Rate = 30, Size = 0.3, Speed = 3, Light = 0.2 },
	Void = { Color = Color3.fromRGB(200, 80, 255), Rate = 10, Size = 0.3, Speed = 0.8, Light = 1 },
}

local ambientPart, ambientEmitter
local currentRegion
local spinners = {}

local function applyRegion(regionId, instant)
	local region = Regions.ById[regionId]
	if not region then
		return
	end
	local preset = region.Lighting
	local info = TweenInfo.new(instant and 0 or 2.5, Enum.EasingStyle.Sine)
	TweenService:Create(Lighting, info, {
		ClockTime = preset.ClockTime, Brightness = preset.Brightness,
		Ambient = preset.Ambient, OutdoorAmbient = preset.OutdoorAmbient,
	}):Play()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		TweenService:Create(atmosphere, info, {
			Density = preset.AtmosphereDensity, Haze = preset.AtmosphereHaze,
			Color = preset.AtmosphereColor, Decay = preset.AtmosphereDecay,
		}):Play()
	end
	local grade = Lighting:FindFirstChild("Grade")
	if grade then
		TweenService:Create(grade, info, { TintColor = preset.Tint, Saturation = preset.Saturation, Contrast = preset.Contrast }):Play()
	end
	local ambient = AMBIENT[region.Ambient]
	if ambientEmitter then
		if ambient then
			ambientEmitter.Enabled = true
			ambientEmitter.Color = ColorSequence.new(ambient.Color)
			ambientEmitter.Rate = ambient.Rate * C.Effects.Quality()
			ambientEmitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, ambient.Size), NumberSequenceKeypoint.new(1, 0) })
			ambientEmitter.Speed = NumberRange.new(ambient.Speed * 0.5, ambient.Speed)
			ambientEmitter.LightEmission = ambient.Light
			ambientEmitter.Acceleration = region.Ambient == "Snow" and Vector3.new(1, -3, 0) or (region.Ambient == "Embers" and Vector3.new(0, 2, 0) or Vector3.zero)
		else
			ambientEmitter.Enabled = false
		end
	end
	if not instant then
		C.Interface.RegionCard(region)
	end
end

local function onRegionChanged()
	local regionId = player:GetAttribute("Region")
	if regionId and regionId ~= currentRegion then
		local first = currentRegion == nil
		currentRegion = regionId
		applyRegion(regionId, first)
		if first then
			C.Interface.RegionCard(Regions.ById[regionId])
		end
	end
end

---------------------------------------------------------------------------
-- Shards: hide collected ones locally
---------------------------------------------------------------------------
local function refreshShard(shard)
	local profile = C.Store.Get()
	local id = shard:GetAttribute("ShardId")
	local owned = profile and id and profile.shards[id] == true
	shard.Transparency = owned and 1 or 0
	for _, child in ipairs(shard:GetChildren()) do
		if child:IsA("ProximityPrompt") then
			child.Enabled = not owned
		elseif child:IsA("PointLight") or child:IsA("Sparkles") or child:IsA("ParticleEmitter") then
			child.Enabled = not owned
		end
	end
end

local function refreshAllShards()
	for _, shard in ipairs(CollectionService:GetTagged("Shard")) do
		refreshShard(shard)
	end
end

---------------------------------------------------------------------------
-- Arena signs: boss respawn countdown
---------------------------------------------------------------------------
local function updateSigns()
	local now = workspace:GetServerTimeNow()
	for _, sign in ipairs(CollectionService:GetTagged("ArenaSign")) do
		local label = sign:FindFirstChild("Label")
		local subtitle = label and label:FindFirstChild("Subtitle")
		if subtitle then
			local respawnAt = sign:GetAttribute("RespawnAt") or 0
			if respawnAt > now then
				local left = math.ceil(respawnAt - now)
				subtitle.Text = string.format("Returns in %d:%02d", left // 60, left % 60)
				subtitle.TextColor3 = Color3.fromRGB(170, 170, 180)
			elseif sign:GetAttribute("BaseSubtitle") then
				subtitle.Text = sign:GetAttribute("BaseSubtitle")
				subtitle.TextColor3 = Color3.fromRGB(255, 200, 190)
			else
				sign:SetAttribute("BaseSubtitle", subtitle.Text)
			end
		end
	end
end

function World.Init(registry)
	C = registry
end

function World.Start()
	-- Ambient particles follow the camera
	ambientPart = Instance.new("Part")
	ambientPart.Name = "AmbientEmitter"
	ambientPart.Anchored = true
	ambientPart.CanCollide = false
	ambientPart.CanQuery = false
	ambientPart.CanTouch = false
	ambientPart.Transparency = 1
	ambientPart.Size = Vector3.new(70, 1, 70)
	ambientPart.Parent = workspace:WaitForChild("ClientFX")
	ambientEmitter = Instance.new("ParticleEmitter")
	ambientEmitter.Lifetime = NumberRange.new(4, 7)
	ambientEmitter.SpreadAngle = Vector2.new(180, 180)
	ambientEmitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(1, 1) })
	ambientEmitter.Enabled = false
	ambientEmitter.Parent = ambientPart

	player:GetAttributeChangedSignal("Region"):Connect(onRegionChanged)
	onRegionChanged()

	C.Store.Changed:Connect(refreshAllShards)
	CollectionService:GetInstanceAddedSignal("Shard"):Connect(refreshShard)
	refreshAllShards()

	local function addSpinner(inst)
		if inst:IsA("BasePart") then
			spinners[inst] = inst.CFrame
		end
	end
	CollectionService:GetInstanceAddedSignal("Spin"):Connect(addSpinner)
	CollectionService:GetInstanceRemovedSignal("Spin"):Connect(function(inst)
		spinners[inst] = nil
	end)
	for _, inst in ipairs(CollectionService:GetTagged("Spin")) do
		addSpinner(inst)
	end

	local signTimer = 0
	RunService.RenderStepped:Connect(function(dt)
		ambientPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 12, 0))
		local t = os.clock()
		local camPos = camera.CFrame.Position
		for inst, base in pairs(spinners) do
			if inst.Parent and (base.Position - camPos).Magnitude < 150 then
				inst.CFrame = base * CFrame.new(0, math.sin(t * 2) * 0.35, 0) * CFrame.Angles(0, t * 1.5, 0)
			elseif not inst.Parent then
				spinners[inst] = nil
			end
		end
		signTimer += dt
		if signTimer > 0.5 then
			signTimer = 0
			updateSigns()
		end
	end)
end

return World

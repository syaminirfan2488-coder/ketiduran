--[[
	Audio (client)
	Sound effects use only sounds that ship inside the Roblox client
	(rbxasset://sounds/...), so the game has no dependency on uploaded audio
	and no broken asset IDs. Variety comes from pitch / volume variation.

	Music: Roblox requires audio to be uploaded by the experience owner, so the
	MUSIC table is intentionally empty. Fill it with your own uploaded asset ids
	(see docs/SETUP.md); the controller cross-fades per region automatically.
]]

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local Audio = {}
local C

local SFX = {
	Swing = { Id = "rbxasset://sounds/swordslash.wav", Volume = 0.45, Pitch = { 0.95, 1.15 } },
	Heavy = { Id = "rbxasset://sounds/swordlunge.wav", Volume = 0.6, Pitch = { 0.8, 0.95 } },
	Hit = { Id = "rbxasset://sounds/collide.wav", Volume = 0.35, Pitch = { 1.4, 1.8 } },
	Crit = { Id = "rbxasset://sounds/collide.wav", Volume = 0.55, Pitch = { 1.0, 1.2 } },
	Explosion = { Id = "rbxasset://sounds/collide.wav", Volume = 0.7, Pitch = { 0.5, 0.65 } },
	Cast = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.35, Pitch = { 0.6, 0.8 } },
	Ultimate = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Pitch = { 0.35, 0.4 } },
	Dodge = { Id = "rbxasset://sounds/swordlunge.wav", Volume = 0.3, Pitch = { 1.5, 1.7 } },
	Parry = { Id = "rbxasset://sounds/unsheath.wav", Volume = 0.8, Pitch = { 1.3, 1.4 } },
	Block = { Id = "rbxasset://sounds/unsheath.wav", Volume = 0.4, Pitch = { 0.8, 0.9 } },
	Equip = { Id = "rbxasset://sounds/unsheath.wav", Volume = 0.5, Pitch = { 1, 1 } },
	Splash = { Id = "rbxasset://sounds/impact_water.mp3", Volume = 0.5, Pitch = { 0.9, 1.1 } },
	Jump = { Id = "rbxasset://sounds/action_jump.mp3", Volume = 0.3, Pitch = { 1, 1.1 } },
	Death = { Id = "rbxasset://sounds/uuhhh.mp3", Volume = 0.5, Pitch = { 1, 1 } },
	Click = { Id = "rbxasset://sounds/button.wav", Volume = 0.35, Pitch = { 1, 1.05 } },
	Notify = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.3, Pitch = { 1.2, 1.2 } },
	Reward = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.45, Pitch = { 1.5, 1.6 } },
	LevelUp = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Pitch = { 0.9, 0.9 } },
	Error = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.4, Pitch = { 0.6, 0.6 } },
	Roar = { Id = "rbxasset://sounds/swordlunge.wav", Volume = 0.8, Pitch = { 0.3, 0.35 } },
	Telegraph = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.25, Pitch = { 0.5, 0.55 } },
}

-- regionId -> asset id string ("rbxassetid://123"). Empty by design; see header.
local MUSIC = {}

local sfxGroup, musicGroup
local musicSound
local rng = Random.new()

local function settingsVolume(key)
	local settings = C.Store.Settings()
	return settings[key] or 0.8
end

function Audio.ApplySettings()
	if sfxGroup then
		sfxGroup.Volume = settingsVolume("sfx")
	end
	if musicGroup then
		musicGroup.Volume = settingsVolume("music")
	end
end

-- Plays a sound effect; with a position it is 3D, otherwise 2D (UI)
function Audio.Play(name, position, volumeScale)
	local def = SFX[name]
	if not def then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = def.Id
	sound.Volume = def.Volume * (volumeScale or 1)
	sound.PlaybackSpeed = rng:NextNumber(def.Pitch[1], def.Pitch[2])
	sound.SoundGroup = sfxGroup
	if position then
		local holder = Instance.new("Attachment")
		holder.WorldPosition = position
		holder.Parent = workspace.Terrain
		sound.RollOffMaxDistance = 160
		sound.RollOffMinDistance = 12
		sound.Parent = holder
		sound.Ended:Connect(function()
			holder:Destroy()
		end)
		task.delay(6, function()
			if holder.Parent then
				holder:Destroy()
			end
		end)
		sound:Play()
	else
		sound.Parent = SoundService
		sound.Ended:Connect(function()
			sound:Destroy()
		end)
		task.delay(6, function()
			if sound.Parent then
				sound:Destroy()
			end
		end)
		sound:Play()
	end
end

function Audio.SetMusicForRegion(regionId)
	local id = MUSIC[regionId]
	if musicSound and musicSound.SoundId == (id or "") then
		return
	end
	local old = musicSound
	if old then
		local fade = TweenService:Create(old, TweenInfo.new(1.5), { Volume = 0 })
		fade:Play()
		fade.Completed:Connect(function()
			old:Destroy()
		end)
		musicSound = nil
	end
	if id then
		local sound = Instance.new("Sound")
		sound.SoundId = id
		sound.Looped = true
		sound.Volume = 0
		sound.SoundGroup = musicGroup
		sound.Parent = SoundService
		sound:Play()
		TweenService:Create(sound, TweenInfo.new(2), { Volume = 0.5 }):Play()
		musicSound = sound
	end
end

function Audio.Init(registry)
	C = registry
	sfxGroup = Instance.new("SoundGroup")
	sfxGroup.Name = "EclipseSFX"
	sfxGroup.Parent = SoundService
	musicGroup = Instance.new("SoundGroup")
	musicGroup.Name = "EclipseMusic"
	musicGroup.Parent = SoundService
end

function Audio.Start()
	Audio.ApplySettings()
	C.Store.Changed:Connect(Audio.ApplySettings)
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("Region"):Connect(function()
		Audio.SetMusicForRegion(player:GetAttribute("Region"))
	end)
end

return Audio

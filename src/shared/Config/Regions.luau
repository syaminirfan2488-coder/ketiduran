--[[
	Regions
	World layout. Every point of interest is an offset from the region centre.
	A Y value of 0 means "snap to the ground" (resolved with a raycast on the
	server). Regions with FlatFloorY (underground / floating) use that height.

	Map (top-down, +X east, -Z north):

	                 [Eclipse Rift (sky, y=600)]
	  [Whisperwood] -- [Aurelith] -- [Frostspire]
	       |              |    (Underdeep below Aurelith, y=-400)
	  [Dawnreach] = [Port Solenne]   [Emberfall]  (Emberfall reached from Aurelith)
]]

local Regions = {}

local V = Vector3.new
local C = Color3.fromRGB

Regions.SeaLevel = 0

Regions.List = {
	{
		Id = "dawnreach",
		Name = "Dawnreach Isle",
		Subtitle = "Where the Dawnborn awaken",
		Levels = { 1, 9 },
		Center = V(0, 0, 0),
		Radius = 230,
		MapColor = C(110, 190, 100),
		Ambient = "Fireflies",
		Lighting = {
			ClockTime = 14.2, Brightness = 2.6, Ambient = C(110, 110, 120), OutdoorAmbient = C(140, 140, 150),
			AtmosphereDensity = 0.28, AtmosphereHaze = 1.2, AtmosphereColor = C(200, 220, 255), AtmosphereDecay = C(120, 150, 200),
			Tint = C(255, 250, 240), Saturation = 0.12, Contrast = 0.05,
		},
		Waystone = { Id = "dawnreach_village", Name = "Dawnreach Village", Offset = V(-40, 0, 40) },
		Npcs = {
			{ Id = "elder_maren", Offset = V(-28, 0, 22) },
			{ Id = "merchant_tobin", Offset = V(-62, 0, 52) },
			{ Id = "fisher_wren", Offset = V(78, 0, 96) },
		},
		Spawners = {
			{ Enemy = "tidecrab", Offset = V(95, 0, -50), Count = 5, Radius = 26 },
			{ Enemy = "driftwood_bandit", Offset = V(-115, 0, -80), Count = 5, Radius = 28 },
			{ Enemy = "bristleback_boar", Offset = V(40, 0, -120), Count = 4, Radius = 30 },
			{ Enemy = "bandit_brute", Offset = V(-150, 0, -120), Count = 1, Radius = 10 },
			{ Enemy = "saltreaver_captain", Offset = V(135, 0, 125), Count = 1, Radius = 8 },
		},
		Boss = { Id = "gravemaw", Offset = V(-30, 0, -175), Radius = 42 },
		Shards = {
			{ Id = "shard_dawn_1", Offset = V(158, 52, -14), Hint = "Atop the old lighthouse" },
			{ Id = "shard_dawn_2", Offset = V(-178, 0, 70), Hint = "In the cove behind the falls" },
			{ Id = "shard_dawn_3", Offset = V(142, 0, 140), Hint = "In the wreck's hold" },
		},
	},
	{
		Id = "solenne",
		Name = "Port Solenne",
		Subtitle = "Jewel of the Shattered Coast",
		Levels = { 8, 18 },
		Center = V(760, 0, 0),
		Radius = 260,
		MapColor = C(220, 200, 150),
		Ambient = "Gulls",
		Lighting = {
			ClockTime = 16.4, Brightness = 2.5, Ambient = C(120, 110, 100), OutdoorAmbient = C(150, 140, 130),
			AtmosphereDensity = 0.3, AtmosphereHaze = 1.6, AtmosphereColor = C(255, 220, 190), AtmosphereDecay = C(200, 150, 120),
			Tint = C(255, 240, 225), Saturation = 0.15, Contrast = 0.06,
		},
		Waystone = { Id = "solenne_plaza", Name = "Solenne Grand Plaza", Offset = V(0, 0, 30) },
		Npcs = {
			{ Id = "captain_lyra", Offset = V(14, 0, -8) },
			{ Id = "merchant_odette", Offset = V(46, 0, 24) },
			{ Id = "blacksmith_garrick", Offset = V(-44, 0, 26) },
			{ Id = "harbor_master_ines", Offset = V(118, 0, 86) },
			{ Id = "scholar_pell", Offset = V(-62, 0, -58) },
		},
		Spawners = {
			{ Enemy = "corsair_cutthroat", Offset = V(175, 0, -115), Count = 5, Radius = 30 },
			{ Enemy = "dockhound", Offset = V(150, 0, 150), Count = 4, Radius = 26 },
			{ Enemy = "umbral_acolyte", Offset = V(-170, 0, -125), Count = 5, Radius = 28 },
			{ Enemy = "corsair_bruiser", Offset = V(205, 0, -150), Count = 1, Radius = 10 },
			{ Enemy = "umbral_inquisitor", Offset = V(-205, 0, -175), Count = 1, Radius = 8 },
		},
		Boss = { Id = "admiral_vexx", Offset = V(-10, 0, 205), Radius = 44 },
		Shards = {
			{ Id = "shard_sol_1", Offset = V(0, 66, -62), Hint = "Atop the clock tower" },
			{ Id = "shard_sol_2", Offset = V(225, 0, 30), Hint = "Beneath the eastern pier" },
			{ Id = "shard_sol_3", Offset = V(-212, 0, -205), Hint = "Inside the cult's hideout" },
		},
	},
	{
		Id = "whisperwood",
		Name = "Whisperwood",
		Subtitle = "The forest that remembers",
		Levels = { 15, 28 },
		Center = V(760, 0, -720),
		Radius = 300,
		MapColor = C(50, 120, 60),
		Ambient = "Spores",
		Lighting = {
			ClockTime = 17.4, Brightness = 1.8, Ambient = C(70, 100, 80), OutdoorAmbient = C(90, 120, 95),
			AtmosphereDensity = 0.45, AtmosphereHaze = 2.4, AtmosphereColor = C(170, 220, 170), AtmosphereDecay = C(60, 110, 70),
			Tint = C(225, 255, 230), Saturation = 0.1, Contrast = 0.1,
		},
		Waystone = { Id = "whisperwood_glade", Name = "Druid's Glade", Offset = V(0, 0, 230) },
		Npcs = {
			{ Id = "druid_oaken", Offset = V(22, 0, 205) },
			{ Id = "wildkin_trader", Offset = V(-30, 0, 212) },
			{ Id = "ranger_kaela", Offset = V(100, 0, 10) },
		},
		Spawners = {
			{ Enemy = "thornwolf", Offset = V(-120, 0, 100), Count = 5, Radius = 30 },
			{ Enemy = "bramble_stalker", Offset = V(120, 0, 90), Count = 5, Radius = 28 },
			{ Enemy = "sporeling", Offset = V(-60, 0, -110), Count = 6, Radius = 30 },
			{ Enemy = "elder_thornwolf", Offset = V(-165, 0, -40), Count = 1, Radius = 10 },
			{ Enemy = "wildkin_shaman", Offset = V(150, 0, -150), Count = 1, Radius = 8 },
		},
		Boss = { Id = "sylthra", Offset = V(0, 0, -205), Radius = 46 },
		Shards = {
			{ Id = "shard_ww_1", Offset = V(-205, 58, 150), Hint = "In the crown of the Elder Tree" },
			{ Id = "shard_ww_2", Offset = V(205, 0, -62), Hint = "In the glowing mushroom hollow" },
			{ Id = "shard_ww_3", Offset = V(-12, 0, -268), Hint = "Behind the Heart of the Wood" },
		},
	},
	{
		Id = "aurelith",
		Name = "Ruins of Aurelith",
		Subtitle = "The kingdom that broke the sun",
		Levels = { 25, 40 },
		Center = V(1500, 0, -720),
		Radius = 300,
		MapColor = C(190, 170, 120),
		Ambient = "Dust",
		Lighting = {
			ClockTime = 18.2, Brightness = 1.9, Ambient = C(110, 95, 80), OutdoorAmbient = C(130, 110, 95),
			AtmosphereDensity = 0.42, AtmosphereHaze = 2.0, AtmosphereColor = C(240, 200, 150), AtmosphereDecay = C(150, 100, 70),
			Tint = C(255, 235, 210), Saturation = -0.1, Contrast = 0.12,
		},
		Waystone = { Id = "aurelith_gate", Name = "Fallen Gate", Offset = V(-230, 0, 0) },
		Npcs = {
			{ Id = "sir_aldric", Offset = V(-205, 0, 22) },
			{ Id = "quartermaster_bree", Offset = V(-212, 0, -24) },
			{ Id = "lady_vespera", Offset = V(60, 0, 125) },
		},
		Spawners = {
			{ Enemy = "hollow_soldier", Offset = V(-90, 0, 60), Count = 6, Radius = 30 },
			{ Enemy = "hollow_archer", Offset = V(-40, 0, -100), Count = 5, Radius = 28 },
			{ Enemy = "cursed_hound", Offset = V(100, 0, 160), Count = 5, Radius = 28 },
			{ Enemy = "hollow_knight", Offset = V(50, 0, -40), Count = 2, Radius = 14 },
			{ Enemy = "gravewarden_paladin", Offset = V(185, 0, 70), Count = 1, Radius = 8 },
		},
		Boss = { Id = "caedric", Offset = V(140, 0, -150), Radius = 44 },
		Portals = {
			{ Id = "to_underdeep", Name = "Sealed Catacomb Gate", Offset = V(-70, 0, -225), Target = "underdeep_entry", MinLevel = 55, Color = C(130, 60, 200) },
		},
		Shards = {
			{ Id = "shard_au_1", Offset = V(140, 34, -78), Hint = "On the castle rampart" },
			{ Id = "shard_au_2", Offset = V(-130, 0, -250), Hint = "Among the catacomb graves" },
			{ Id = "shard_au_3", Offset = V(-20, 0, 26), Hint = "At the bottom of the dry well" },
		},
	},
	{
		Id = "emberfall",
		Name = "Emberfall Caldera",
		Subtitle = "Where the earth still burns",
		Levels = { 38, 52 },
		Center = V(1500, 0, 0),
		Radius = 280,
		MapColor = C(200, 70, 40),
		Ambient = "Embers",
		Lighting = {
			ClockTime = 19.6, Brightness = 1.6, Ambient = C(140, 70, 50), OutdoorAmbient = C(150, 80, 60),
			AtmosphereDensity = 0.5, AtmosphereHaze = 2.6, AtmosphereColor = C(255, 140, 90), AtmosphereDecay = C(140, 50, 30),
			Tint = C(255, 220, 200), Saturation = 0.15, Contrast = 0.15,
		},
		Waystone = { Id = "emberfall_camp", Name = "Ashen Camp", Offset = V(0, 0, -230) },
		Npcs = {
			{ Id = "ashen_monk_teru", Offset = V(-22, 0, -208) },
			{ Id = "forgemaster_hale", Offset = V(24, 0, -214) },
			{ Id = "miner_dusk", Offset = V(-150, 0, -80) },
		},
		Spawners = {
			{ Enemy = "magma_imp", Offset = V(-100, 0, -100), Count = 6, Radius = 30 },
			{ Enemy = "cinder_cultist", Offset = V(100, 0, -90), Count = 5, Radius = 28 },
			{ Enemy = "obsidian_golem", Offset = V(-130, 0, 80), Count = 2, Radius = 16 },
			{ Enemy = "flamecaller_zealot", Offset = V(140, 0, 90), Count = 1, Radius = 8 },
		},
		Boss = { Id = "pyrrhax", Offset = V(0, 0, 30), Radius = 46 },
		Shards = {
			{ Id = "shard_em_1", Offset = V(-205, 0, 40), Hint = "Deep inside the lava tube" },
			{ Id = "shard_em_2", Offset = V(0, 92, 168), Hint = "On the volcano's rim" },
			{ Id = "shard_em_3", Offset = V(192, 0, -150), Hint = "On a hidden obsidian ledge" },
		},
	},
	{
		Id = "frostspire",
		Name = "Frostspire Peaks",
		Subtitle = "Where prophecy freezes",
		Levels = { 50, 65 },
		Center = V(2240, 0, -720),
		Radius = 300,
		MapColor = C(200, 230, 255),
		Ambient = "Snow",
		Lighting = {
			ClockTime = 10.5, Brightness = 2.8, Ambient = C(130, 140, 160), OutdoorAmbient = C(170, 180, 200),
			AtmosphereDensity = 0.5, AtmosphereHaze = 2.2, AtmosphereColor = C(220, 235, 255), AtmosphereDecay = C(150, 170, 210),
			Tint = C(235, 245, 255), Saturation = -0.15, Contrast = 0.08,
		},
		Waystone = { Id = "frostspire_hold", Name = "Brann's Hold", Offset = V(-230, 0, 0) },
		Npcs = {
			{ Id = "chieftain_brann", Offset = V(-208, 0, 22) },
			{ Id = "trader_sigrid", Offset = V(-214, 0, -22) },
			{ Id = "hermit_olav", Offset = V(100, 0, -150) },
		},
		Spawners = {
			{ Enemy = "frost_wolf", Offset = V(-100, 0, 90), Count = 5, Radius = 30 },
			{ Enemy = "rime_raider", Offset = V(-60, 0, -90), Count = 6, Radius = 30 },
			{ Enemy = "ice_wraith", Offset = V(80, 0, 110), Count = 5, Radius = 28 },
			{ Enemy = "glacier_troll", Offset = V(110, 0, 0), Count = 2, Radius = 16 },
			{ Enemy = "frostbound_warlord", Offset = V(165, 0, -60), Count = 1, Radius = 8 },
		},
		Boss = { Id = "ysolde", Offset = V(40, 0, -210), Radius = 44 },
		Portals = {
			{ Id = "to_rift", Name = "Rift Gate", Offset = V(185, 0, 130), Target = "rift_landing", MinLevel = 72, QuestBypass = "main_14", Color = C(255, 50, 130) },
		},
		Shards = {
			{ Id = "shard_fr_1", Offset = V(-165, 0, -175), Hint = "In the ice cave" },
			{ Id = "shard_fr_2", Offset = V(0, 118, 0), Hint = "On the highest peak" },
			{ Id = "shard_fr_3", Offset = V(150, 0, 205), Hint = "On the frozen lake" },
		},
	},
	{
		Id = "underdeep",
		Name = "The Underdeep",
		Subtitle = "Where light goes to die",
		Levels = { 58, 75 },
		Center = V(1500, -400, -720),
		Radius = 230,
		FlatFloorY = -400,
		Underground = true,
		MapColor = C(80, 50, 120),
		Ambient = "Void",
		Lighting = {
			ClockTime = 0, Brightness = 0.4, Ambient = C(70, 50, 100), OutdoorAmbient = C(60, 40, 90),
			AtmosphereDensity = 0.55, AtmosphereHaze = 3, AtmosphereColor = C(80, 50, 120), AtmosphereDecay = C(30, 10, 50),
			Tint = C(225, 210, 255), Saturation = -0.1, Contrast = 0.2,
		},
		Waystone = { Id = "underdeep_entry", Name = "Catacomb Descent", Offset = V(-170, 0, 0) },
		Npcs = {
			{ Id = "explorer_fenn", Offset = V(-160, 0, 22) },
		},
		Spawners = {
			{ Enemy = "abyss_crawler", Offset = V(-80, 0, 70), Count = 5, Radius = 18 },
			{ Enemy = "lightless_thrall", Offset = V(-80, 0, -70), Count = 5, Radius = 18 },
			{ Enemy = "void_weaver", Offset = V(20, 0, 80), Count = 4, Radius = 16 },
			{ Enemy = "deep_horror", Offset = V(20, 0, -80), Count = 2, Radius = 12 },
			{ Enemy = "nyx_herald", Offset = V(40, 0, 0), Count = 1, Radius = 6 },
		},
		Boss = { Id = "nyxmaw", Offset = V(150, 0, 0), Radius = 44 },
		Portals = {
			{ Id = "to_aurelith", Name = "Return to the Surface", Offset = V(-195, 0, -20), Target = "aurelith_gate", MinLevel = 1, Color = C(240, 210, 140) },
		},
		Shards = {
			{ Id = "shard_ud_1", Offset = V(-80, 0, 112), Hint = "In the crawler nest" },
			{ Id = "shard_ud_2", Offset = V(20, 0, -122), Hint = "In the horror's den" },
			{ Id = "shard_ud_3", Offset = V(150, 0, 60), Hint = "Beside Nyxmaw's lair" },
		},
	},
	{
		Id = "rift",
		Name = "The Eclipse Rift",
		Subtitle = "The sky has teeth",
		Levels = { 72, 100 },
		Center = V(1500, 600, -1600),
		Radius = 280,
		FlatFloorY = 600,
		Sky = true,
		MapColor = C(200, 40, 110),
		Ambient = "Void",
		Lighting = {
			ClockTime = 21.5, Brightness = 1.4, Ambient = C(120, 60, 110), OutdoorAmbient = C(130, 60, 120),
			AtmosphereDensity = 0.4, AtmosphereHaze = 2.8, AtmosphereColor = C(200, 70, 140), AtmosphereDecay = C(60, 10, 50),
			Tint = C(255, 215, 240), Saturation = 0.25, Contrast = 0.2,
		},
		Waystone = { Id = "rift_landing", Name = "Rift Landing", Offset = V(-200, 0, 0) },
		Npcs = {
			{ Id = "seer_ilyra", Offset = V(-190, 0, 24) },
		},
		Spawners = {
			{ Enemy = "eclipsed_sentinel", Offset = V(-80, 0, 90), Count = 5, Radius = 22 },
			{ Enemy = "starless_hound", Offset = V(-80, 0, -90), Count = 5, Radius = 22 },
			{ Enemy = "rift_reaver", Offset = V(30, 0, 100), Count = 2, Radius = 14 },
			{ Enemy = "eclipse_archon", Offset = V(30, 0, -100), Count = 1, Radius = 6 },
		},
		Boss = { Id = "vaelzarith", Offset = V(140, 0, 0), Radius = 50 },
		Portals = {
			{ Id = "rift_return", Name = "Return to Frostspire", Offset = V(-225, 0, -24), Target = "frostspire_hold", MinLevel = 1, Color = C(200, 230, 255) },
		},
		Shards = {
			{ Id = "shard_ri_1", Offset = V(-80, 0, 150), Hint = "On a drifting islet" },
			{ Id = "shard_ri_2", Offset = V(30, 0, -160), Hint = "Behind the archon's spire" },
			{ Id = "shard_ri_3", Offset = V(230, 0, 0), Hint = "At the edge of the world" },
		},
	},
}

Regions.ById = {}
Regions.Waystones = {}
for index, region in ipairs(Regions.List) do
	region.Index = index
	Regions.ById[region.Id] = region
	local w = region.Waystone
	Regions.Waystones[w.Id] = { Id = w.Id, Name = w.Name, Region = region.Id, Offset = w.Offset }
end

Regions.StartWaystone = "dawnreach_village"
Regions.TotalShards = 0
for _, region in ipairs(Regions.List) do
	Regions.TotalShards += #region.Shards
end

-- Horizontal world position of an offset inside a region (Y resolved later)
function Regions.WorldXZ(region, offset)
	return Vector3.new(region.Center.X + offset.X, region.Center.Y, region.Center.Z + offset.Z)
end

-- Which region contains a world position
function Regions.Find(position)
	for _, region in ipairs(Regions.List) do
		local dx = position.X - region.Center.X
		local dz = position.Z - region.Center.Z
		local inside = dx * dx + dz * dz <= (region.Radius + 40) ^ 2
		if inside then
			if region.Underground then
				if position.Y < -250 then
					return region
				end
			elseif region.Sky then
				if position.Y > 400 then
					return region
				end
			elseif position.Y > -250 and position.Y < 400 then
				return region
			end
		end
	end
	return nil
end

return Regions

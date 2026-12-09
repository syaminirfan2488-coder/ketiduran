--[[
	Poses (client)
	Procedural combat animation. Instead of uploaded animation assets, attack
	and reaction poses are layered on top of the default Roblox animations by
	offsetting Motor6D.C0 with springs. Works on any R15 rig (players, NPCs,
	humanoid enemies) and on "beast" rigs (single BodyMotor joint).

	Poses.Play(model, name, duration?) plays a keyframed pose; Poses.Hold(model,
	name) / Poses.Release(model) keep a pose (blocking, casting) active.
	All changes are local to this client: the server never reads C0.
]]

local RunService = game:GetService("RunService")

local Poses = {}

local rad = math.rad
local function A(x, y, z)
	return CFrame.Angles(rad(x or 0), rad(y or 0), rad(z or 0))
end
local function P(x, y, z, ax, ay, az)
	return CFrame.new(x or 0, y or 0, z or 0) * A(ax, ay, az)
end

local JOINTS = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	RightShoulder = "RightUpperArm", LeftShoulder = "LeftUpperArm",
	RightElbow = "RightLowerArm", LeftElbow = "LeftLowerArm",
	RightHip = "RightUpperLeg", LeftHip = "LeftUpperLeg",
	RightKnee = "RightLowerLeg", LeftKnee = "LeftLowerLeg",
}

--[[
	Pose library: name -> list of keyframes { t = fraction of duration, j = {joint -> CFrame} }
	"Body" applies to beast rigs (BodyMotor) and is ignored by humanoids.
]]
local LIB = {
	Light1 = { d = 0.32, k = {
		{ t = 0.0, j = { Waist = A(0, 35, 0), RightShoulder = A(20, 0, 70), Body = A(0, 20, 0) } },
		{ t = 0.35, j = { Waist = A(0, -40, 0), RightShoulder = A(-10, 0, 85), RightElbow = A(-10, 0, 0), Body = A(0, -25, 0) } },
		{ t = 1.0, j = {} },
	} },
	Light2 = { d = 0.32, k = {
		{ t = 0.0, j = { Waist = A(0, -35, 0), RightShoulder = A(0, 0, 110), Body = A(0, -20, 0) } },
		{ t = 0.35, j = { Waist = A(0, 40, 0), RightShoulder = A(-20, 0, 30), RightElbow = A(-15, 0, 0), Body = A(0, 25, 0) } },
		{ t = 1.0, j = {} },
	} },
	Light3 = { d = 0.34, k = {
		{ t = 0.0, j = { Waist = A(-10, 0, 0), RightShoulder = A(160, 0, 10), Body = A(10, 0, 0) } },
		{ t = 0.35, j = { Waist = A(20, 0, 0), RightShoulder = A(30, 0, 0), Root = P(0, -0.3, -0.5), Body = A(-15, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Light4 = { d = 0.45, k = {
		{ t = 0.0, j = { Waist = A(0, 70, 0), RightShoulder = A(40, 0, 100), Root = P(0, -0.4, 0), Body = A(0, 40, 0) } },
		{ t = 0.3, j = { Waist = A(0, -80, 0), RightShoulder = A(0, 0, 80), Root = P(0, -0.6, -1), RightHip = A(0, 0, -15), Body = A(0, -50, 0) } },
		{ t = 1.0, j = {} },
	} },
	Heavy = { d = 0.6, k = {
		{ t = 0.0, j = { Waist = A(-20, 30, 0), RightShoulder = A(170, 0, 20), LeftShoulder = A(150, 0, -20), Body = A(15, 0, 0) } },
		{ t = 0.45, j = { Waist = A(-25, 30, 0), RightShoulder = A(175, 0, 20), LeftShoulder = A(160, 0, -20), Root = P(0, 0.2, 0), Body = A(20, 0, 0) } },
		{ t = 0.6, j = { Waist = A(35, 0, 0), RightShoulder = A(20, 0, 0), LeftShoulder = A(20, 0, 0), Root = P(0, -0.8, -1), Body = A(-25, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Launcher = { d = 0.55, k = {
		{ t = 0.0, j = { Waist = A(25, 0, 0), RightShoulder = A(-20, 0, 20), Root = P(0, -0.8, 0), Body = A(-15, 0, 0) } },
		{ t = 0.35, j = { Waist = A(-30, 0, 0), RightShoulder = A(175, 0, 0), Root = P(0, 0.4, 0), Body = A(25, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Air = { d = 0.32, k = {
		{ t = 0.0, j = { Waist = A(-20, 0, 0), RightShoulder = A(150, 0, 0), RightHip = A(20, 0, 0), LeftHip = A(-20, 0, 0) } },
		{ t = 0.4, j = { Waist = A(30, 0, 0), RightShoulder = A(10, 0, 0), RightKnee = A(-30, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Cast = { d = 0.5, k = {
		{ t = 0.0, j = { RightShoulder = A(90, 0, 20), LeftShoulder = A(90, 0, -20), Waist = A(-5, 0, 0), Body = A(-10, 0, 0) } },
		{ t = 0.4, j = { RightShoulder = A(95, 0, 0), LeftShoulder = A(95, 0, 0), RightElbow = A(0, 0, 0), Waist = A(10, 0, 0), Body = A(10, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Thrust = { d = 0.45, k = {
		{ t = 0.0, j = { Waist = A(0, 45, 0), RightShoulder = A(60, 0, 40), RightElbow = A(-60, 0, 0), Body = A(0, 15, 0) } },
		{ t = 0.35, j = { Waist = A(10, -20, 0), RightShoulder = A(95, 0, 0), RightElbow = A(0, 0, 0), Root = P(0, -0.3, -1.2), Body = A(-10, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Slam = { d = 0.6, k = {
		{ t = 0.0, j = { RightShoulder = A(175, 0, 0), LeftShoulder = A(175, 0, 0), Waist = A(-20, 0, 0), Root = P(0, 0.5, 0), Body = A(20, 0, 0) } },
		{ t = 0.5, j = { RightShoulder = A(40, 0, 0), LeftShoulder = A(40, 0, 0), Waist = A(40, 0, 0), Root = P(0, -1.2, 0), RightKnee = A(-50, 0, 0), LeftKnee = A(-50, 0, 0), Body = A(-30, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Dash = { d = 0.4, k = {
		{ t = 0.0, j = { Waist = A(30, 0, 0), RightShoulder = A(-40, 0, 0), LeftShoulder = A(-40, 0, 0), Root = P(0, -0.5, 0), Body = A(-20, 0, 0) } },
		{ t = 0.7, j = { Waist = A(25, 0, 0), RightShoulder = A(-50, 0, 0), LeftShoulder = A(-50, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Leap = { d = 0.75, k = {
		{ t = 0.0, j = { Root = P(0, -1, 0), RightKnee = A(-60, 0, 0), LeftKnee = A(-60, 0, 0), Waist = A(20, 0, 0) } },
		{ t = 0.3, j = { RightShoulder = A(170, 0, 0), LeftShoulder = A(170, 0, 0), RightHip = A(30, 0, 0), LeftHip = A(30, 0, 0) } },
		{ t = 0.8, j = { RightShoulder = A(30, 0, 0), LeftShoulder = A(30, 0, 0), Root = P(0, -1.2, 0), Waist = A(35, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Ultimate = { d = 1.0, k = {
		{ t = 0.0, j = { RightShoulder = A(170, 0, 30), LeftShoulder = A(170, 0, -30), Waist = A(-25, 0, 0), Neck = A(-25, 0, 0), Body = A(25, 0, 0) } },
		{ t = 0.6, j = { RightShoulder = A(175, 0, 40), LeftShoulder = A(175, 0, -40), Waist = A(-30, 0, 0), Neck = A(-30, 0, 0), Root = P(0, 0.3, 0), Body = A(30, 0, 0) } },
		{ t = 0.8, j = { RightShoulder = A(60, 0, 0), LeftShoulder = A(60, 0, 0), Waist = A(30, 0, 0), Root = P(0, -1, 0), Body = A(-20, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Buff = { d = 0.6, k = {
		{ t = 0.0, j = { RightShoulder = A(30, 0, 60), LeftShoulder = A(30, 0, -60), Waist = A(-15, 0, 0), Neck = A(-20, 0, 0) } },
		{ t = 0.7, j = { RightShoulder = A(40, 0, 70), LeftShoulder = A(40, 0, -70), Waist = A(-20, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Block = { d = 0.15, k = {
		{ t = 1.0, j = { RightShoulder = A(80, 0, -50), LeftShoulder = A(80, 0, 50), RightElbow = A(-40, 0, 0), LeftElbow = A(-40, 0, 0), Waist = A(5, 0, 0), Body = A(-10, 0, 0) } },
	} },
	Dodge = { d = 0.3, k = {
		{ t = 0.0, j = { Waist = A(35, 0, 0), Root = P(0, -1, 0), RightKnee = A(-45, 0, 0), LeftKnee = A(-45, 0, 0), Body = A(-30, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Hit = { d = 0.25, k = {
		{ t = 0.0, j = { Waist = A(-20, 0, 0), Neck = A(-15, 0, 0), Body = A(15, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Stagger = { d = 0.7, k = {
		{ t = 0.0, j = { Waist = A(-30, 0, 10), Neck = A(-25, 0, 0), RightShoulder = A(-20, 0, 30), LeftShoulder = A(-20, 0, -30), Body = A(25, 0, 10) } },
		{ t = 0.6, j = { Waist = A(-20, 0, -5), Body = A(15, 0, -5) } },
		{ t = 1.0, j = {} },
	} },
	-- Enemy telegraph poses (duration comes from the server windup)
	Swing = { d = 0.6, k = {
		{ t = 1.0, j = { Waist = A(0, 60, 0), RightShoulder = A(120, 0, 60), Body = A(0, 35, 0) } },
	} },
	Strike = { d = 0.3, k = {
		{ t = 0.0, j = { Waist = A(0, -50, 0), RightShoulder = A(40, 0, 90), Body = A(0, -35, 0) } },
		{ t = 1.0, j = {} },
	} },
	StrikeAlt = { d = 0.3, k = {
		{ t = 0.0, j = { Waist = A(0, 50, 0), LeftShoulder = A(40, 0, -90), Body = A(0, 35, 0) } },
		{ t = 1.0, j = {} },
	} },
	Crouch = { d = 0.6, k = {
		{ t = 1.0, j = { Root = P(0, -1, 0), Waist = A(30, 0, 0), RightKnee = A(-60, 0, 0), LeftKnee = A(-60, 0, 0), Body = P(0, -0.8, 0, 20, 0, 0) } },
	} },
	Lunge = { d = 0.35, k = {
		{ t = 0.0, j = { Waist = A(35, 0, 0), RightShoulder = A(100, 0, 0), LeftShoulder = A(100, 0, 0), Body = A(-25, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Roar = { d = 1.2, k = {
		{ t = 0.15, j = { Waist = A(-25, 0, 0), Neck = A(-35, 0, 0), RightShoulder = A(40, 0, 70), LeftShoulder = A(40, 0, -70), Body = A(30, 0, 0) } },
		{ t = 0.85, j = { Waist = A(-30, 0, 0), Neck = A(-40, 0, 0), RightShoulder = A(45, 0, 80), LeftShoulder = A(45, 0, -80), Body = A(35, 0, 0) } },
		{ t = 1.0, j = {} },
	} },
	Wave = { d = 1.2, k = {
		{ t = 0.25, j = { RightShoulder = A(0, 0, 150) } },
		{ t = 0.5, j = { RightShoulder = A(0, 0, 130), RightElbow = A(0, 0, 25) } },
		{ t = 0.75, j = { RightShoulder = A(0, 0, 150) } },
		{ t = 1.0, j = {} },
	} },
}

-- Long-lived holds (blocking / channelling) use the last keyframe
local HOLDS = { Block = true, Swing = true, Crouch = true }

local rigs = {} -- model -> rig
local active = {} -- set of rigs being updated

local function getRig(model)
	local rig = rigs[model]
	if rig then
		return rig
	end
	if not model or not model.Parent then
		return nil
	end
	rig = { model = model, motors = {}, base = {}, current = {}, play = nil, hold = nil }
	for joint, partName in pairs(JOINTS) do
		local part = model:FindFirstChild(partName)
		local motor = part and part:FindFirstChild(joint)
		if motor and motor:IsA("Motor6D") then
			rig.motors[joint] = motor
			rig.base[joint] = motor.C0
			rig.current[joint] = CFrame.identity
		end
	end
	local body = model:FindFirstChild("BodyMotor", true)
	if body and body:IsA("Motor6D") then
		rig.motors.Body = body
		rig.base.Body = body.C0
		rig.current.Body = CFrame.identity
	end
	if next(rig.motors) == nil then
		return nil
	end
	rigs[model] = rig
	model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			rigs[model] = nil
			active[rig] = nil
		end
	end)
	return rig
end

-- Interpolated target for a playing pose
local function sample(play, now)
	local def = play.def
	local t = math.clamp((now - play.start) / play.duration, 0, 1)
	local frames = def.k
	local prev = { t = 0, j = {} }
	for _, frame in ipairs(frames) do
		if t <= frame.t then
			local span = frame.t - prev.t
			local alpha = span > 0 and (t - prev.t) / span or 1
			alpha = alpha * alpha * (3 - 2 * alpha) -- smoothstep
			return prev.j, frame.j, alpha, t >= 1
		end
		prev = frame
	end
	return prev.j, prev.j, 1, t >= 1
end

local function update(dt)
	local now = os.clock()
	local response = math.min(1, dt * 22)
	for rig in pairs(active) do
		local model = rig.model
		if not model.Parent then
			active[rig] = nil
			continue
		end
		local fromJ, toJ, alpha, finished = {}, {}, 1, false
		if rig.play then
			fromJ, toJ, alpha, finished = sample(rig.play, now)
			if finished then
				rig.play = nil
			end
		elseif rig.hold then
			toJ = rig.hold
		end
		local settled = true
		for joint, motor in pairs(rig.motors) do
			local a = fromJ[joint] or CFrame.identity
			local b = toJ[joint] or CFrame.identity
			local target = a:Lerp(b, alpha)
			local current = rig.current[joint]:Lerp(target, response)
			rig.current[joint] = current
			motor.C0 = rig.base[joint] * current
			if not rig.play and not rig.hold then
				local _, angle = current:ToAxisAngle()
				if current.Position.Magnitude + math.abs(angle) > 0.002 then
					settled = false
				end
			else
				settled = false
			end
		end
		if settled then
			for joint, motor in pairs(rig.motors) do
				rig.current[joint] = CFrame.identity
				motor.C0 = rig.base[joint]
			end
			active[rig] = nil
		end
	end
end

function Poses.Play(model, name, duration)
	local def = LIB[name]
	if not def then
		return
	end
	local rig = getRig(model)
	if not rig then
		return
	end
	rig.play = { def = def, start = os.clock(), duration = math.max(0.05, duration or def.d) }
	if HOLDS[name] and duration then
		-- telegraph poses hold their final frame for the whole windup
		rig.play = nil
		rig.hold = def.k[#def.k].j
		task.delay(duration, function()
			if rig.hold == def.k[#def.k].j then
				rig.hold = nil
			end
		end)
	end
	active[rig] = true
end

function Poses.Hold(model, name)
	local def = LIB[name]
	local rig = def and getRig(model)
	if rig then
		rig.hold = def.k[#def.k].j
		active[rig] = true
	end
end

function Poses.Release(model)
	local rig = rigs[model]
	if rig then
		rig.hold = nil
		active[rig] = true
	end
end

function Poses.Has(name)
	return LIB[name] ~= nil
end

function Poses.Duration(name)
	local def = LIB[name]
	return def and def.d or 0.3
end

function Poses.Init()
	RunService.RenderStepped:Connect(update)
end

function Poses.Start() end

return Poses

--[[
	PROJECT ECLIPSE - Client bootstrap

	Controllers are plain modules with Init(C) and Start(). They talk through
	the shared registry table `C` (e.g. C.Effects.Shake(0.3, 0.2)).
	Init wires things up (no yielding); Start connects events and loops.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

ReplicatedStorage:WaitForChild("Shared")
ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer

local ORDER = {
	"Store",
	"Input",
	"Audio",
	"Poses",
	"Effects",
	"Movement",
	"Combat",
	"Enemies",
	"World",
	"Interface",
}

local C = {}
for _, name in ipairs(ORDER) do
	local module = script.Controllers:FindFirstChild(name)
	assert(module, "Missing controller " .. name)
	C[name] = require(module)
end

for _, name in ipairs(ORDER) do
	local controller = C[name]
	if controller.Init then
		local ok, err = pcall(controller.Init, C)
		if not ok then
			warn(string.format("[Eclipse] %s.Init failed: %s", name, tostring(err)))
		end
	end
end

for _, name in ipairs(ORDER) do
	local controller = C[name]
	if controller.Start then
		local ok, err = pcall(controller.Start)
		if not ok then
			warn(string.format("[Eclipse] %s.Start failed: %s", name, tostring(err)))
		end
	end
end

print(string.format("[Eclipse] client ready for %s", player.Name))

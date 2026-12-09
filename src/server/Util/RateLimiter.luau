--[[
	RateLimiter
	Token-bucket limiter per (player, key). Used to protect every remote from
	spam. Returns false when the caller should drop the request.
]]

local Players = game:GetService("Players")

local RateLimiter = {}

local buckets = {} -- [player] = { [key] = {tokens, last} }

-- rate: tokens per second, burst: bucket size
function RateLimiter.Check(player, key, rate, burst)
	local perPlayer = buckets[player]
	if not perPlayer then
		perPlayer = {}
		buckets[player] = perPlayer
	end
	local now = os.clock()
	local b = perPlayer[key]
	if not b then
		b = { tokens = burst, last = now }
		perPlayer[key] = b
	end
	b.tokens = math.min(burst, b.tokens + (now - b.last) * rate)
	b.last = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	return false
end

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
end)

return RateLimiter

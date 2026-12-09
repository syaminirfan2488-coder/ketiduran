--[[
	Minimal synchronous signal (no BindableEvent allocation, no table copies of args).
]]
local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ _handlers = {} }, Signal)
end

function Signal:Connect(fn)
	local handler = { fn = fn, connected = true }
	table.insert(self._handlers, handler)
	local signal = self
	return {
		Disconnect = function()
			if not handler.connected then
				return
			end
			handler.connected = false
			local index = table.find(signal._handlers, handler)
			if index then
				table.remove(signal._handlers, index)
			end
		end,
	}
end

function Signal:Fire(...)
	local handlers = table.clone(self._handlers)
	for _, handler in ipairs(handlers) do
		if handler.connected then
			local ok, err = pcall(handler.fn, ...)
			if not ok then
				warn("[Signal] handler error: " .. tostring(err))
			end
		end
	end
end

return Signal

--!strict
-- CleanupManager.luau
-- Centralized tracker for connections, instances, tweens, threads, and teardown callbacks
-- to prevent progressive memory leaks across repeated global world event cycles.

local CleanupManager = {}
CleanupManager.__index = CleanupManager

export type CleanupManager = typeof(setmetatable(
	{} :: {
		_connections: { RBXScriptConnection },
		_instances: { Instance },
		_tweens: { Tween },
		_threads: { thread },
		_callbacks: { () -> () },
		_destroyed: boolean,
	},
	CleanupManager
))

function CleanupManager.new(): CleanupManager
	local self = {
		_connections = {},
		_instances = {},
		_tweens = {},
		_threads = {},
		_callbacks = {},
		_destroyed = false,
	}
	return setmetatable(self, CleanupManager)
end

function CleanupManager:GiveConnection(conn: RBXScriptConnection): RBXScriptConnection
	if self._destroyed then
		pcall(function()
			conn:Disconnect()
		end)
		return conn
	end
	table.insert(self._connections, conn)
	return conn
end

function CleanupManager:GiveInstance<T>(inst: T & Instance): T & Instance
	if self._destroyed then
		pcall(function()
			inst:Destroy()
		end)
		return inst
	end
	table.insert(self._instances, inst)
	return inst
end

function CleanupManager:GiveTween(tween: Tween): Tween
	if self._destroyed then
		pcall(function()
			tween:Cancel()
		end)
		return tween
	end
	table.insert(self._tweens, tween)
	return tween
end

function CleanupManager:GiveThread(th: thread): thread
	if self._destroyed then
		pcall(task.cancel, th)
		return th
	end
	table.insert(self._threads, th)
	return th
end

function CleanupManager:GiveCallback(fn: () -> ())
	if self._destroyed then
		pcall(fn)
		return
	end
	table.insert(self._callbacks, fn)
end

function CleanupManager:CleanAll()
	for i = #self._connections, 1, -1 do
		local conn = self._connections[i]
		pcall(function()
			if conn.Connected then
				conn:Disconnect()
			end
		end)
	end
	table.clear(self._connections)

	for i = #self._tweens, 1, -1 do
		local tw = self._tweens[i]
		pcall(function()
			tw:Cancel()
		end)
	end
	table.clear(self._tweens)

	for i = #self._threads, 1, -1 do
		local th = self._threads[i]
		if th ~= coroutine.running() then
			pcall(task.cancel, th)
		end
	end
	table.clear(self._threads)

	for i = #self._callbacks, 1, -1 do
		local fn = self._callbacks[i]
		pcall(fn)
	end
	table.clear(self._callbacks)

	for i = #self._instances, 1, -1 do
		local inst = self._instances[i]
		pcall(function()
			if inst.Parent ~= nil then
				inst:Destroy()
			end
		end)
	end
	table.clear(self._instances)
end

function CleanupManager:Destroy()
	self._destroyed = true
	self:CleanAll()
end

return CleanupManager

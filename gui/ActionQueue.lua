local logger = require('bazutils.lib.lwlogger')

---@class QueuedAction
---@field key   string
---@field label string
---@field run   fun()

---@class ActionQueue
---@field pending QueuedAction[]
---@field keys    table<string, boolean>
---@field running QueuedAction|nil
local ActionQueue = {}
ActionQueue.__index = ActionQueue

---@return ActionQueue
function ActionQueue.new()
    local self = setmetatable({}, ActionQueue)
    self.pending = {}
    self.keys = {}
    self.running = nil
    return self
end

---Add action. False if key already queued or running.
---@param key   string
---@param label string
---@param run   fun()
---@return boolean
function ActionQueue:push(key, label, run)
    if self.keys[key] then return false end
    self.keys[key] = true
    self.pending[#self.pending + 1] = { key = key, label = label, run = run }
    return true
end

---Run oldest action.
function ActionQueue:runNext()
    local action = table.remove(self.pending, 1)
    if not action then return end
    self.running = action
    local ok, err = xpcall(action.run, debug.traceback)
    self.running = nil
    self.keys[action.key] = nil
    if not ok then logger.Error('"%s" failed: %s', action.label, err) end
end

---@return integer
function ActionQueue:size()
    return #self.pending
end

---@return boolean
function ActionQueue:isIdle()
    return #self.pending == 0 and self.running == nil
end

return ActionQueue

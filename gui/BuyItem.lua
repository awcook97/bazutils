---@class BuyItemFields
---@field name             string
---@field maxPlat?         integer
---@field wanted?          integer
---@field intervalMinutes? integer
---@field enabled?         boolean
---@field bought?          integer
---@field lastRun?         integer
---@field lastBought?      integer
---@field lastResult?      string

---@class BuyItem
---@field name            string
---@field maxPlat         integer
---@field wanted          integer
---@field intervalMinutes integer
---@field enabled         boolean
---@field have            integer
---@field bought          integer
---@field lastRun         integer
---@field lastBought      integer
---@field lastResult      string
local BuyItem = {}
BuyItem.__index = BuyItem

---Whole number, never below min.
---@param value any
---@param min   integer
---@return integer
local function atLeast(value, min)
    return math.max(min, math.floor(tonumber(value) or min))
end

---Item from saved fields.
---@param fields BuyItemFields
---@return BuyItem
function BuyItem.new(fields)
    local self = setmetatable({}, BuyItem)
    self.name            = (fields.name or ''):match('^%s*(.-)%s*$')
    self.maxPlat         = atLeast(fields.maxPlat, 1)
    self.wanted          = atLeast(fields.wanted, 1)
    self.intervalMinutes = atLeast(fields.intervalMinutes or 60, 1)
    self.enabled         = fields.enabled ~= false
    self.have            = 0
    self.bought          = atLeast(fields.bought, 0)
    self.lastRun         = atLeast(fields.lastRun, 0)
    self.lastBought      = atLeast(fields.lastBought, 0)
    self.lastResult      = fields.lastResult or ''
    return self
end

---Seconds until due. Nil when off.
---@return integer|nil
function BuyItem:dueIn()
    if not self.enabled then return nil end
    return math.max(0, self.lastRun + self.intervalMinutes * 60 - os.time())
end

---Due label.
---@return string
function BuyItem:dueText()
    local due = self:dueIn()
    if not due then return 'Disabled' end
    if due == 0 then return 'Due now' end
    local hours = math.floor(due / 3600)
    local minutes = math.floor(due % 3600 / 60)
    if hours > 0 then return string.format('%dh %02dm', hours, minutes) end
    return string.format('%dm', math.max(1, minutes))
end

---Fields to save.
---@return BuyItemFields
function BuyItem:toFields()
    return {
        name            = self.name,
        maxPlat         = self.maxPlat,
        wanted          = self.wanted,
        intervalMinutes = self.intervalMinutes,
        enabled         = self.enabled,
        bought          = self.bought,
        lastRun         = self.lastRun,
        lastBought      = self.lastBought,
        lastResult      = self.lastResult,
    }
end

return BuyItem

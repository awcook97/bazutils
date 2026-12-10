local mq = require('mq')
local logger = require('bazutils.lib.lwlogger')
local BazaarUtility = require('bazutils.BazaarUtility')
local ActionQueue = require('bazutils.gui.ActionQueue')
local BuyItem = require('bazutils.gui.BuyItem')
local inventory = require('bazutils.gui.inventory')
local parcels = require('bazutils.gui.parcels')
local settings = require('bazutils.gui.settings')

local SCRIPT         = 'bazutils/gui'
local DUE_CHECK_S    = 15
local SKIP_LOG_S     = 60
local MIN_FREE_SLOTS = 10
local PARCEL_LIMIT   = 40
local ARRIVE_MS      = 120000

---@class Buyer
---@field items       BuyItem[]
---@field enabled     boolean
---@field running     boolean
---@field status      string
---@field queue       ActionQueue
---@field bazaar      BazaarUtility
---@field lastCheck   integer
---@field lastSkipLog integer
local Buyer = {}
Buyer.__index = Buyer

---Load settings, count what we have.
---@return Buyer
function Buyer.new()
    local self = setmetatable({}, Buyer)
    local loaded = settings.load()
    self.enabled = loaded.enabled == true
    self.items = {}
    for _, fields in ipairs(loaded.items or {}) do
        local item = BuyItem.new(fields)
        if item.name ~= '' then
            item.have = inventory.count(item.name)
            self.items[#self.items + 1] = item
        end
    end
    self.running = true
    self.status = 'Idle'
    self.queue = ActionQueue.new()
    self.bazaar = BazaarUtility.new()
    self.lastCheck = 0
    self.lastSkipLog = 0
    return self
end

function Buyer:save()
    local items = {}
    for index, item in ipairs(self.items) do items[index] = item:toFields() end
    settings.save({ enabled = self.enabled, items = items })
end

---@param enabled boolean
function Buyer:setEnabled(enabled)
    self.enabled = enabled
    self:save()
    logger.Info('Auto run %s.', enabled and 'on' or 'off')
end

---Turn auto run off, show why.
---@param status string
function Buyer:pause(status)
    self.enabled = false
    self.status = status
    self:save()
end

---Restart script.
function Buyer:reload()
    logger.Info('Reloading.')
    mq.cmdf('/timed 20 /lua run %s', SCRIPT)
    self.running = false
end

---Add item. False if no name.
---@param fields BuyItemFields
---@return boolean
function Buyer:addItem(fields)
    local item = BuyItem.new(fields)
    if item.name == '' then
        self.status = 'Enter an item name first.'
        return false
    end
    item.have = inventory.count(item.name)
    self.items[#self.items + 1] = item
    self:save()
    logger.Info('Added "%s".', item.name)
    return true
end

---@param index integer
function Buyer:removeItem(index)
    local item = table.remove(self.items, index)
    if not item then return end
    self:save()
    logger.Info('Removed "%s".', item.name)
end

---Clear timers, recount.
---@param item BuyItem
function Buyer:resetItem(item)
    item.lastRun = 0
    item.lastBought = 0
    item.lastResult = 'Reset'
    item.have = inventory.count(item.name)
    self:save()
end

---First due item, skipping one.
---@param except BuyItem|nil
---@return BuyItem|nil
function Buyer:firstDue(except)
    for _, item in ipairs(self.items) do
        if item ~= except and item:dueIn() == 0 then return item end
    end
    return nil
end

---Pause if bags nearly full.
---@return boolean paused
function Buyer:pauseIfFull()
    local free = inventory.freeSlots()
    if free >= MIN_FREE_SLOTS then return false end
    self:pause(string.format('Paused: %d free slots', free))
    logger.Warn('Only %d free slots (satchels ignored). Auto run paused.', free)
    return true
end

---Why not collect parcels now. Nil means go.
---@param except    BuyItem|nil
---@param ignoreDue boolean
---@return string|nil
function Buyer:parcelSkipReason(except, ignoreDue)
    if not ignoreDue then
        local due = self:firstDue(except)
        if due then return string.format('Skipping parcels, "%s" is due.', due.name) end
    end
    local waiting = parcels.waiting()
    if waiting < 1 then return 'Skipping parcels, none waiting.' end
    local free = inventory.freeSlots()
    if free < waiting then
        self:pause(string.format('Paused: parcels need %d slots', waiting))
        return string.format('Skipping parcels, %d free slots < %d parcels. Auto run paused.', free, waiting)
    end
    return nil
end

---Collect parcels, recount items.
---@param except    BuyItem|nil
---@param ignoreDue boolean
function Buyer:collectParcels(except, ignoreDue)
    local reason = self:parcelSkipReason(except, ignoreDue)
    if reason then
        logger.Info(reason)
        return
    end
    self.status = 'Collecting parcels'
    local ok = parcels.collect()
    for _, item in ipairs(self.items) do item.have = inventory.count(item.name) end
    self.status = ok and 'Parcels collected' or 'Parcel pickup failed'
    self:save()
end

---Buy up to wanted. Force runs disabled items.
---@param item  BuyItem
---@param force boolean
function Buyer:buy(item, force)
    if not item.enabled and not force then return end
    local waiting = parcels.waiting()
    if waiting >= PARCEL_LIMIT then
        logger.Info('%d parcels waiting, collecting first.', waiting)
        self:queueParcels(true)
        return
    end
    if self:pauseIfFull() then return end

    item.have = inventory.count(item.name)
    item.lastRun = os.time()
    if item.have >= item.wanted then
        item.lastResult = 'Complete'
        self.status = string.format('%s: have %d/%d', item.name, item.have, item.wanted)
        self:save()
        return
    end

    local remaining = item.wanted - item.have
    self.status = 'Searching ' .. item.name
    self:save()
    logger.Info('Searching "%s", max %dpp, want %d more.', item.name, item.maxPlat, remaining)

    local ok, bought = xpcall(function()
        return self.bazaar:buyAllIfLessThan(item.name, item.maxPlat, nil, true, remaining)
    end, debug.traceback)
    if not ok then
        item.lastBought = 0
        item.lastResult = 'Error'
        self.status = 'Error buying ' .. item.name
        logger.Error('Buying "%s" failed: %s', item.name, bought)
        self:save()
        return
    end

    item.bought = item.bought + bought
    item.lastBought = bought
    item.lastResult = bought > 0 and ('Bought ' .. bought) or 'None found'
    self.status = item.name .. ': ' .. item.lastResult
    self:save()
    if bought == 0 then return end

    logger.Info('Waiting for parcels to arrive.')
    mq.delay(ARRIVE_MS, function() return parcels.waiting() > 0 end)
    if parcels.waiting() == 0 then
        logger.Info('No parcels yet, next pass collects them.')
        return
    end
    self:collectParcels(item, false)
    logger.Info('"%s": have %d/%d.', item.name, item.have, item.wanted)
end

---@param item  BuyItem
---@param force boolean
---@return boolean queued
function Buyer:queueBuy(item, force)
    return self.queue:push('buy:' .. item.name:lower(), 'Buy ' .. item.name, function() self:buy(item, force) end)
end

function Buyer:queueAll()
    for _, item in ipairs(self.items) do
        if item.enabled then self:queueBuy(item, true) end
    end
end

---Queue first due item.
---@return boolean queued
function Buyer:queueDue()
    if not self.enabled then return false end
    local item = self:firstDue(nil)
    if item and self:queueBuy(item, false) then
        self.status = 'Queued ' .. item.name
        return true
    end
    return false
end

---@param ignoreDue boolean
---@return boolean queued
function Buyer:queueParcels(ignoreDue)
    return self.queue:push('parcels', 'Collect parcels', function() self:collectParcels(nil, ignoreDue) end)
end

---Queue parcel pickup when idle. Skip notes throttled.
---@param ignoreDue boolean
function Buyer:offerParcels(ignoreDue)
    if not self.queue:isIdle() or parcels.waiting() < 1 then return end
    local reason = self:parcelSkipReason(nil, ignoreDue)
    if not reason then
        self:queueParcels(ignoreDue)
    elseif os.time() - self.lastSkipLog >= SKIP_LOG_S then
        self.lastSkipLog = os.time()
        logger.Info(reason)
    end
end

---Main loop step.
function Buyer:tick()
    self.queue:runNext()
    local now = os.time()
    if not self.enabled or now - self.lastCheck < DUE_CHECK_S then return end
    self.lastCheck = now
    if parcels.waiting() >= PARCEL_LIMIT then
        self:offerParcels(true)
    elseif not self:pauseIfFull() and not self:queueDue() then
        self:offerParcels(false)
    end
end

return Buyer

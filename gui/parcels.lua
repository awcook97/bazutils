local mq = require('mq')
local logger = require('bazutils.lib.lwlogger')

local parcels = {}

local MERCHANT_WND = 'MerchantWnd'
local MAIL_PAGE    = 'MW_MailPage'
local VENDOR_NAMES = { 'Postmaster', 'A_Vendor_of_Reagents', 'Marius_Carver', 'Hyredel' }
local REACH        = 15
local NAV_MS       = 120000
local WINDOW_MS    = 15000
local RETRIEVE_MS  = 120000

---Wait for done, logging the wait.
---@param what      string
---@param timeoutMs integer
---@param done      fun(): boolean
---@return boolean
local function waitFor(what, timeoutMs, done)
    if done() then return true end
    logger.Info('Waiting for %s.', what)
    mq.delay(timeoutMs, done)
    return done()
end

---@param spawn spawn
---@return boolean
local function isVendor(spawn)
    if (spawn.Surname() or ''):find('Parcel', 1, true) then return true end
    local name = spawn.Name() or ''
    for _, vendorName in ipairs(VENDOR_NAMES) do
        if name:find(vendorName, 1, true) then return true end
    end
    return false
end

---@param spawn spawn
---@return number
local function distance(spawn)
    return spawn.Distance() or math.huge
end

---Parcels waiting.
---@return integer
function parcels.waiting()
    return mq.TLO.Me.ParcelStatus() or 0
end

---Nearest parcel NPC in zone.
---@return spawn|nil
function parcels.findVendor()
    local nearest
    for _, spawn in ipairs(mq.getFilteredSpawns(isVendor)) do
        if not nearest or distance(spawn) < distance(nearest) then nearest = spawn end
    end
    return nearest
end

---Nav to vendor.
---@param vendor spawn
---@return boolean
local function reach(vendor)
    local function arrived() return distance(vendor) <= REACH end
    if arrived() then return true end
    mq.cmdf('/nav id %d | distance=10', vendor.ID())
    waitFor('nav to start', WINDOW_MS, function() return mq.TLO.Navigation.Active() or arrived() end)
    waitFor(vendor.DisplayName() or 'parcel NPC', NAV_MS, function()
        return arrived() or not mq.TLO.Navigation.Active()
    end)
    mq.cmd('/squelch /nav stop')
    return arrived()
end

---Target vendor, open merchant window.
---@param vendor spawn
---@return boolean
local function openMerchant(vendor)
    if mq.TLO.Target.ID() ~= vendor.ID() then
        vendor.DoTarget()
        waitFor('target', WINDOW_MS, function() return mq.TLO.Target.ID() == vendor.ID() end)
    end
    if not mq.TLO.Merchant.Open() then mq.TLO.Merchant.OpenWindow() end
    return waitFor('merchant window', WINDOW_MS, function() return mq.TLO.Merchant.Open() == true end)
end

---@return boolean
local function selectMailTab()
    local tabs = mq.TLO.Window(MERCHANT_WND).Child('MW_MerchantSubwindows')
    local function onMail() return tabs.CurrentTab.Name() == MAIL_PAGE end
    for index = 1, 5 do
        if onMail() then return true end
        tabs.SetCurrentTab(index)
        mq.delay(1000, onMail)
    end
    return onMail()
end

---Click Retrieve All, wait for list to empty.
---@return boolean
local function retrieveAll()
    local wnd = mq.TLO.Window(MERCHANT_WND)
    local button = wnd.Child('MW_Retrieve_All_Button')
    local list = wnd.Child('MW_ItemListMail')
    if not waitFor('Retrieve All', RETRIEVE_MS, function() return button.Enabled() == true end) then
        logger.Warn('Retrieve All never enabled.')
        return false
    end
    button.LeftMouseUp()
    waitFor('parcels to empty', RETRIEVE_MS, function()
        return (list.Items() or 0) == 0 or parcels.waiting() == 0
    end)
    return true
end

---Walk to parcel NPC, take all.
---@return boolean
function parcels.collect()
    local vendor = parcels.findVendor()
    if not vendor then
        logger.Warn('No parcel NPC in zone.')
        return false
    end
    if not reach(vendor) then
        logger.Warn('Could not reach %s.', vendor.DisplayName())
        return false
    end
    if not openMerchant(vendor) then
        logger.Warn('Merchant window did not open.')
        return false
    end
    local ok = selectMailTab() and retrieveAll()
    if not ok then logger.Warn('Parcel pickup failed.') end
    mq.TLO.Window(MERCHANT_WND).DoClose()
    return ok
end

return parcels

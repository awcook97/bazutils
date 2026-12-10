local mq = require('mq')
local fs = require('lib.lawlgames.lg-fs')()
local logger = require('bazutils.lib.lwlogger')

---@class BuyerSettings
---@field enabled boolean
---@field items   BuyItemFields[]

local settings = {}

local DIR = 'bazaarBuyer'

---Settings path, relative to config dir.
---@return string
function settings.relPath()
    return string.format('%s/%s_%s.lua', DIR, mq.TLO.EverQuest.Server() or 'Unknown', mq.TLO.Me.Name() or 'Unknown')
end

---Old INI settings, if any.
---@return BuyerSettings|nil
local function importIni()
    local path = string.format('%s/%s/BazaarBuyer_%s.ini', mq.configDir, DIR, mq.TLO.Me.CleanName() or 'Unknown')
    if not fs.file_exists(path) then return nil end

    local ini = mq.TLO.Ini.File(path)
    ---@param section string
    ---@param key     string
    ---@return string|nil
    local function value(section, key)
        return ini.Section(section).Key(key).Value()
    end

    ---@type BuyerSettings
    local imported = { enabled = value('Settings', 'Enabled') == 'true', items = {} }
    for index = 1, tonumber(value('Settings', 'ItemCount')) or 0 do
        local section = 'Item' .. index
        local name = value(section, 'Name')
        if name and name ~= '' then
            imported.items[#imported.items + 1] = {
                name            = name,
                maxPlat         = tonumber(value(section, 'MaxPlat')),
                wanted          = tonumber(value(section, 'Wanted')),
                intervalMinutes = tonumber(value(section, 'IntervalMinutes')),
                enabled         = value(section, 'Enabled') ~= 'false',
                bought          = tonumber(value(section, 'Bought')),
                lastRun         = tonumber(value(section, 'LastRun')),
                lastBought      = tonumber(value(section, 'LastBought')),
                lastResult      = value(section, 'LastResult'),
            }
        end
    end
    logger.Info('Imported %s.', path)
    return imported
end

---Load character settings. Imports old INI once.
---@return BuyerSettings
function settings.load()
    local relPath = settings.relPath()
    if fs.file_exists(mq.configDir .. '/' .. relPath) then
        local ok, loaded = pcall(mq.unpickle, relPath)
        if ok and type(loaded) == 'table' then return loaded end
        logger.Warn('Failed to load %s.', relPath)
    else
        local imported = importIni()
        if imported then
            settings.save(imported)
            return imported
        end
    end
    return { enabled = false, items = {} }
end

---@param buyerSettings BuyerSettings
function settings.save(buyerSettings)
    fs.ensure_dir(mq.configDir .. '/' .. DIR)
    mq.pickle(settings.relPath(), buyerSettings)
end

return settings

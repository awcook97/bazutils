local mq = require('mq')
local logger = require('bazutils.lib.lwlogger')
local Buyer = require('bazutils.gui.Buyer')
local Window = require('bazutils.gui.Window')
local inventory = require('bazutils.gui.inventory')
local settings = require('bazutils.gui.settings')

logger.SetAppName('BazaarBuyer')
logger.SetLevel('TRACE')
logger.SetColors('AppName', 'ModuleName', 'Level', 'Time', 'Character', 'Source', 'MulticoloredVariables')
logger.SetIncludeTime('milliseconds')
logger.SetIncludeCharacter('Server.Character.Zone')
logger.SetIncludeSource('full')
logger.SetOutputFile(true)

local TICK_MS = 250

local buyer = Buyer.new()
local window = Window.new(buyer)

mq.bind('/bbuyer', function(action)
    action = (action or ''):lower()
    if action == 'run' then
        buyer:queueAll()
    elseif action == 'stop' then
        buyer.running = false
    elseif action == 'pause' then
        buyer:setEnabled(false)
    elseif action == 'start' then
        buyer:setEnabled(true)
    elseif action == 'reloadlua' or action == 'restartlua' then
        buyer:reload()
    else
        window.open = true
    end
end)

mq.imgui.init('BazaarBuyerGUI', function() window:draw() end)
logger.Info('Loaded. /bbuyer shows GUI.')
logger.Info('Settings: %s/%s', mq.configDir, settings.relPath())
logger.Info('Free slots: %d (satchels ignored).', inventory.freeSlots())

while buyer.running and mq.TLO.EverQuest.GameState() == 'INGAME' do
    mq.doevents()
    buyer:tick()
    mq.delay(TICK_MS)
end

buyer:save()
mq.unbind('/bbuyer')
logger.Info('Stopped.')

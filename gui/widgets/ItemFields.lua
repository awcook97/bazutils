local ImGui = require('ImGui')
local IntInput = require('bazutils.gui.widgets.IntInput')

local ItemFields = {}

---Max pp, Qty, Min on one line.
---@param fields BuyItem
---@param id     string
---@return boolean changed
function ItemFields.draw(fields, id)
    local maxPlat = IntInput.draw('Max pp##max' .. id, fields.maxPlat, 8, 10, 100)
    ImGui.SameLine()
    local wanted = IntInput.draw('Qty##qty' .. id, fields.wanted, 3, 1, 10)
    ImGui.SameLine()
    local interval = IntInput.draw('Min##min' .. id, fields.intervalMinutes, 4, 5, 60)

    local changed = maxPlat ~= fields.maxPlat or wanted ~= fields.wanted or interval ~= fields.intervalMinutes
    fields.maxPlat, fields.wanted, fields.intervalMinutes = maxPlat, wanted, interval
    return changed
end

return ItemFields

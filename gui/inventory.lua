local mq = require('mq')

local inventory = {}

local SATCHEL = 'trade satchel'

---Count on character and in bank. Exact name first, then partial.
---@param name string
---@return integer
function inventory.count(name)
    local exact = (mq.TLO.FindItemCount('=' .. name)() or 0) + (mq.TLO.FindItemBankCount('=' .. name)() or 0)
    if exact > 0 then return exact end
    return (mq.TLO.FindItemCount(name)() or 0) + (mq.TLO.FindItemBankCount(name)() or 0)
end

---Free slots, Trade Satchels not counted.
---@return integer
function inventory.freeSlots()
    local free = mq.TLO.Me.FreeInventory()
    for slot = 1, mq.TLO.Me.NumBagSlots() or 0 do
        local bag = mq.TLO.Me.Inventory('pack' .. slot)
        if (bag.Name() or ''):lower():find(SATCHEL, 1, true) then
            free = free - ((bag.Container() or 0) - (bag.Items() or 0))
        end
    end
    return free
end

return inventory

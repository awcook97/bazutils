local ImGui = require('ImGui')
local BuyItem = require('bazutils.gui.BuyItem')
local ItemFields = require('bazutils.gui.widgets.ItemFields')

---@class BuyerWindow
---@field buyer    Buyer
---@field open     boolean
---@field selected integer
---@field draft    BuyItem
local Window = {}
Window.__index = Window

---@param buyer Buyer
---@return BuyerWindow
function Window.new(buyer)
    local self = setmetatable({}, Window)
    self.buyer = buyer
    self.open = true
    self.selected = 1
    self.draft = BuyItem.new({ name = '', maxPlat = 1000, wanted = 1, intervalMinutes = 60 })
    return self
end

function Window:drawToolbar()
    local buyer = self.buyer
    ImGui.Text('Status: %s', buyer.status)
    ImGui.SameLine()
    ImGui.Text('Queue: %d', buyer.queue:size())
    ImGui.SameLine()
    local enabled = ImGui.Checkbox('Auto run', buyer.enabled)
    if enabled ~= buyer.enabled then buyer:setEnabled(enabled) end
    ImGui.SameLine()
    if ImGui.Button('Run Due') then buyer:queueDue() end
    ImGui.SameLine()
    if ImGui.Button('Run All Now') then buyer:queueAll() end
    ImGui.SameLine()
    if ImGui.Button('Save') then buyer:save() end
    ImGui.SameLine()
    if ImGui.Button('Parcel') then buyer:queueParcels(false) end
    ImGui.SameLine()
    if ImGui.Button('Reload Lua') then buyer:reload() end
    ImGui.SameLine()
    if ImGui.Button('Stop Lua') then buyer.running = false end
end

function Window:drawAddRow()
    ImGui.SetNextItemWidth(260)
    self.draft.name = ImGui.InputText('Item##new', self.draft.name)
    ImGui.SameLine()
    ItemFields.draw(self.draft, 'new')
    ImGui.SameLine()
    if ImGui.Button('Add') and self.buyer:addItem(self.draft:toFields()) then self.draft.name = '' end
end

function Window:drawTable()
    local flags = bit32.bor(ImGuiTableFlags.Borders, ImGuiTableFlags.RowBg, ImGuiTableFlags.ScrollY, ImGuiTableFlags.Resizable)
    if not ImGui.BeginTable('BazaarBuyerItems', 6, flags, 0, 230) then return end

    ImGui.TableSetupColumn('Item', ImGuiTableColumnFlags.WidthStretch)
    ImGui.TableSetupColumn('Have', ImGuiTableColumnFlags.WidthFixed, 58)
    ImGui.TableSetupColumn('Next', ImGuiTableColumnFlags.WidthFixed, 78)
    ImGui.TableSetupColumn('Last', ImGuiTableColumnFlags.WidthFixed, 90)
    ImGui.TableSetupColumn('On', ImGuiTableColumnFlags.WidthFixed, 34)
    ImGui.TableSetupColumn('', ImGuiTableColumnFlags.WidthFixed, 150)
    ImGui.TableHeadersRow()

    local removeIndex
    for index, item in ipairs(self.buyer.items) do
        ImGui.PushID(index)
        ImGui.TableNextRow()
        ImGui.TableNextColumn()
        if ImGui.Selectable(item.name, self.selected == index) then self.selected = index end
        ImGui.TableNextColumn()
        ImGui.Text('%d', item.have)
        ImGui.TableNextColumn()
        ImGui.Text('%s', item:dueText())
        ImGui.TableNextColumn()
        ImGui.Text('%s', item.lastResult)
        ImGui.TableNextColumn()
        local enabled = ImGui.Checkbox('##on', item.enabled)
        if enabled ~= item.enabled then
            item.enabled = enabled
            self.buyer:save()
        end
        ImGui.TableNextColumn()
        if ImGui.SmallButton('Run') then self.buyer:queueBuy(item, true) end
        ImGui.SameLine()
        if ImGui.SmallButton('Reset') then self.buyer:resetItem(item) end
        ImGui.SameLine()
        if ImGui.SmallButton('X') then removeIndex = index end
        ImGui.PopID()
    end
    ImGui.EndTable()

    if removeIndex then self.buyer:removeItem(removeIndex) end
end

function Window:drawSelected()
    local items = self.buyer.items
    if not items[self.selected] then self.selected = 1 end
    local item = items[self.selected]
    if not item then
        ImGui.Text('No item selected.')
        return
    end

    ImGui.Text('Selected: %s  Have: %d/%d', item.name, item.have, item.wanted)
    ImGui.SetNextItemWidth(320)
    local name = ImGui.InputText('Item##selected', item.name)
    local nameChanged = name ~= item.name
    item.name = name
    if ItemFields.draw(item, 'selected') or nameChanged then self.buyer:save() end
    if ImGui.Button('Run Selected') then self.buyer:queueBuy(item, true) end
    ImGui.SameLine()
    if ImGui.Button('Reset Selected') then self.buyer:resetItem(item) end
end

---Draw. Hand to mq.imgui.init.
function Window:draw()
    if not self.open then return end
    ImGui.SetNextWindowSize(ImVec2(980, 560), ImGuiCond.FirstUseEver)
    local open, visible = ImGui.Begin('Bazaar Buyer', self.open)
    self.open = open
    if visible then
        self:drawToolbar()
        ImGui.Separator()
        self:drawAddRow()
        ImGui.Separator()
        self:drawTable()
        ImGui.Separator()
        self:drawSelected()
    end
    ImGui.End()
end

return Window

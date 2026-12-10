local ImGui = require('ImGui')

local IntInput = {}

---Int input sized for digits. Never below 1.
---@param label    string
---@param value    integer
---@param digits   integer
---@param step     integer
---@param stepFast integer
---@return integer
function IntInput.draw(label, value, digits, step, stepFast)
    ImGui.SetNextItemWidth(ImGui.CalcTextSize(string.rep('0', digits)) + 54)
    return math.max(1, math.floor(ImGui.InputInt(label, value, step, stepFast)))
end

return IntInput

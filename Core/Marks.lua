local _, addon = ...
-- WoW Forever forbids addon code to call SetRaidTarget. A secure button that runs a
-- macro on your click or key press may: it targets the player by exact name and marks
-- them with /tm. The target is cleared first, so nothing is marked when the player is
-- out of range. Secure attributes can only change outside combat (see UI/AlertFrame.lua).
local Marks = {SKULL = 8}
addon.Marks = Marks

-- Names come from the game; anything that could break out of the macro line is refused.
function Marks.SafeName(name)
    if type(name) ~= "string" or name == "" or name:find("[%c/\\;%[%]\"]") then return nil end
    return name
end

-- icon: 1-8 to mark, nil to only target.
function Marks.Macro(name, icon)
    name = Marks.SafeName(name)
    if not name then return "" end
    local text = "/cleartarget\n/targetexact " .. name
    if icon then text = text .. "\n/tm [exists] " .. tostring(icon) end
    return text
end

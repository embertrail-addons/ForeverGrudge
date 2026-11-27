local _, addon = ...
local Players, Safe = addon.Players, addon.Safe
-- Adds Forever Grudge lines to player tooltips: kills, reason and note.
local Tooltip = {}
addon.Tooltip = Tooltip

-- Lines for a record: {{text, r, g, b}, ...}. dateFn formats the last kill (WoW's date).
function Tooltip.Lines(record, L, dateFn)
    local lines = {}
    if not record then return lines end
    if (record.kills or 0) > 0 then
        local text = (L.TooltipKills):format(record.kills)
        if record.lastKill and dateFn then text = text .. " · " .. (L.TooltipLast):format(dateFn("%d.%m.%Y %H:%M", record.lastKill)) end
        lines[#lines + 1] = {text, 1, 0.35, 0.25}
    end
    if record.listed then
        local reason = L["Reason_" .. tostring(record.reason)] or L.Reason_other
        lines[#lines + 1] = {(L.TooltipListed):format(reason), 1, 0.82, 0}
        if record.note then lines[#lines + 1] = {record.note, 0.9, 0.9, 0.9} end
    end
    return lines
end

local function Add(tooltip, unit)
    local runtime = addon.runtime
    if not (runtime and runtime.realmData and tooltip and tooltip.AddLine) then return end
    if not Safe.Call(UnitIsPlayer, unit) then return end
    local name, realm = Safe.Call(UnitName, unit)
    local record = Players.Find(runtime.realmData.players, Players.Key(name, realm, runtime.realm))
    if not (record and (record.listed or (record.kills or 0) > 0)) then return end
    local lines = Tooltip.Lines(record, addon.L, date)
    if #lines == 0 then return end
    tooltip:AddLine("Forever Grudge", 0.75, 0.12, 0.08)
    for _, line in ipairs(lines) do tooltip:AddLine(line[1], line[2], line[3], line[4], true) end
    if tooltip.Show then tooltip:Show() end
end

function Tooltip.Install()
    if Tooltip.installed then return end
    Tooltip.installed = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
            if tooltip ~= GameTooltip or not tooltip.GetUnit then return end
            local _, unit = tooltip:GetUnit()
            if unit and not Safe.IsSecret(unit) then Add(tooltip, unit) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip)
            local _, unit = tooltip:GetUnit()
            if unit and not Safe.IsSecret(unit) then Add(tooltip, unit) end
        end)
    end
end

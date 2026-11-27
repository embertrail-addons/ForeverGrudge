local _, addon = ...
local Players = addon.Players
-- When to warn and what the warning says. Each player warns at most once per cooldown
-- per kind of contact, so a ganker circling you does not spam the screen.
local Alerts = {}
addon.Alerts = Alerts

Alerts.SOURCES = {nearby = true, group = true, invite = true, whisper = true, channel = true, trade = true}

function Alerts.New() return {last = {}} end

function Alerts.Ready(state, key, source, now, cooldown)
    if not key then return false end
    local id = Players.Fold(key) .. "|" .. tostring(source)
    local last = state.last[id]
    if last and now - last < (cooldown or 300) then return false end
    state.last[id] = now
    return true
end

-- Group warnings repeat only when the player leaves and joins again.
function Alerts.Forget(state, key, source)
    if key then state.last[Players.Fold(key) .. "|" .. tostring(source)] = nil end
end

-- "Name (Level 60 Orc Warrior) is nearby · killed you 3x · Ganker: note"
function Alerts.Text(L, key, record, why, source)
    local name = key
    local describe = Players.Describe(record, L)
    local head = (L["Source_" .. source] or L.Source_nearby):format(describe ~= "" and (name .. " (" .. describe .. ")") or name)
    local parts = {head}
    if record and (record.kills or 0) > 0 then parts[#parts + 1] = (L.KilledYou):format(record.kills) end
    if record and record.listed then
        local reason = L["Reason_" .. tostring(record.reason)] or L.Reason_other
        parts[#parts + 1] = record.note and (reason .. ": " .. record.note) or reason
    elseif why == "killer" then
        parts[#parts + 1] = L.WhyKiller
    end
    return table.concat(parts, " · ")
end

local _, addon = ...
-- Statistics over the saved deaths: nemesis, dangerous zones and hours, ganks.
local Stats = {GANK_LEVELS = 5, WEEK = 7 * 24 * 3600}
addon.Stats = Stats

-- A gank: the killer was at least GANK_LEVELS above you, or showed "??" (level -1).
function Stats.IsGank(death)
    if not death.killerLevel then return false end
    if death.killerLevel < 0 then return true end
    return death.myLevel ~= nil and death.killerLevel - death.myLevel >= Stats.GANK_LEVELS
end

local function Top(counts)
    local bestKey, bestCount
    for key, count in pairs(counts) do
        if not bestCount or count > bestCount or (count == bestCount and tostring(key) < tostring(bestKey)) then
            bestKey, bestCount = key, count
        end
    end
    return bestKey, bestCount
end

-- dateFn: WoW's date (os.date in tests). Returns a table of figures; missing parts are nil.
function Stats.Summary(deaths, now, dateFn)
    local summary = {total = #deaths, week = 0, ganks = 0}
    local killers, zones, hours = {}, {}, {}
    for _, death in ipairs(deaths) do
        if now and death.time and now - death.time <= Stats.WEEK then summary.week = summary.week + 1 end
        if Stats.IsGank(death) then summary.ganks = summary.ganks + 1 end
        if death.killer then killers[death.killer] = (killers[death.killer] or 0) + 1 end
        if death.zone then zones[death.zone] = (zones[death.zone] or 0) + 1 end
        if dateFn and death.time then
            local hour = tonumber(dateFn("%H", death.time))
            if hour then hours[hour] = (hours[hour] or 0) + 1 end
        end
    end
    summary.nemesis, summary.nemesisKills = Top(killers)
    summary.zone, summary.zoneDeaths = Top(zones)
    summary.hour, summary.hourDeaths = Top(hours)
    return summary
end

-- Deaths caused by one killer, newest first.
function Stats.ByKiller(deaths, key)
    local list = {}
    for index = #deaths, 1, -1 do
        if deaths[index].killer == key then list[#list + 1] = deaths[index] end
    end
    return list
end

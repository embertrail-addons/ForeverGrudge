local _, addon = ...
local Players, Store = addon.Players, addon.Store
-- Turns a killer guess into a saved death and counts it on the killer's record.
local Deaths = {}
addon.Deaths = Deaths

-- place: {zone, subZone, mapID, x, y}; snapshot fallback: Players.Recent(key).
function Deaths.Record(realmData, guess, now, place, myLevel)
    if not (realmData and guess and guess.key) then return nil end
    place = place or {}
    local players = realmData.players
    local record, key = Players.Find(players, guess.key)
    if not record then
        key = guess.key
        record = {name = key:match("^[^%-]+"), firstSeen = now}
        players[key] = record
    end
    local snapshot = guess.snapshot or Players.Recent(key)
    Players.Merge(record, snapshot, now, place.zone)
    record.kills = (record.kills or 0) + 1
    record.lastKill = now
    local death = {
        time = now, killer = key, sure = guess.sure and true or false,
        others = guess.others and #guess.others > 0 and guess.others or nil,
        zone = place.zone, subZone = place.subZone, mapID = place.mapID, x = place.x, y = place.y,
        myLevel = myLevel, killerLevel = record.level, killerClass = record.classFile, killerRace = record.race,
    }
    Store.AddDeath(realmData, death)
    return death, record, key
end

-- Removes a wrongly guessed death (default: the latest) and takes it off the killer's count.
function Deaths.Remove(realmData, index)
    if not realmData then return nil end
    index = index or #realmData.deaths
    local death = realmData.deaths[index]
    if not death then return nil end
    table.remove(realmData.deaths, index)
    local record, key = Players.Find(realmData.players, death.killer)
    if not record then return death end
    record.kills = math.max(0, (record.kills or 1) - 1)
    if record.kills == 0 then
        record.kills, record.lastKill = nil, nil
        if not record.listed then realmData.players[key] = nil end
        return death
    end
    if record.lastKill == death.time then
        record.lastKill = nil
        for position = #realmData.deaths, 1, -1 do
            if realmData.deaths[position].killer == key then record.lastKill = realmData.deaths[position].time break end
        end
    end
    return death
end

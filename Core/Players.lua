local _, addon = ...
local Safe = addon.Safe
-- Player names, snapshots of what a unit shows (class, race, level, guild) and the
-- session cache of recently seen players. Only listed players and killers are saved.
local Players = {MAX_SEEN = 400}
addon.Players = Players

local function Trim(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end

-- Case-insensitive comparison that also folds German umlauts (string.lower is ASCII only).
function Players.Fold(text)
    text = tostring(text or "")
    text = text:gsub("\195\132", "\195\164"):gsub("\195\150", "\195\182"):gsub("\195\156", "\195\188")
    return text:lower()
end

-- "Name", "Name-Realm" or name + realm -> key. The own realm is dropped, so names from
-- chat ("Name-Realm") and from units ("Name", nil) give the same key.
function Players.Key(name, realm, ownRealm)
    name = Safe.String(name)
    if not name then return nil end
    name = Trim(name)
    local base, suffix = name:match("^([^%-]+)%-(.+)$")
    if base then name, realm = base, suffix end
    realm = Safe.String(realm)
    if realm then realm = realm:gsub("%s", "") end
    local own = ownRealm and tostring(ownRealm):gsub("%s", "") or nil
    if realm and realm ~= "" and (not own or Players.Fold(realm) ~= Players.Fold(own)) then
        return name .. "-" .. realm
    end
    return name
end

-- Typed input: first ASCII letter upper case, rest unchanged.
function Players.FromInput(text, ownRealm)
    text = Safe.String(text)
    if not text then return nil end
    text = Trim(text)
    if text == "" or text:find("%s") then return nil end
    text = text:gsub("^%l", string.upper)
    return Players.Key(text, nil, ownRealm)
end

-- Saved record for a key, found case-insensitively. Returns record, storedKey.
function Players.Find(players, key)
    if not key then return nil end
    if players[key] then return players[key], key end
    local folded = Players.Fold(key)
    for storedKey, record in pairs(players) do
        if Players.Fold(storedKey) == folded then return record, storedKey end
    end
    return nil
end

-- What the game shows about a player unit, or nil for NPCs, missing units and secrets.
-- api: table with the WoW unit functions (the global table in game).
function Players.Snapshot(api, unit, ownRealm)
    if not (api.UnitExists and Safe.Call(api.UnitExists, unit)) then return nil end
    if not (api.UnitIsPlayer and Safe.Call(api.UnitIsPlayer, unit)) then return nil end
    local name, realm = Safe.Call(api.UnitName, unit)
    local key = Players.Key(name, realm, ownRealm)
    if not key then return nil end
    local className, classFile = Safe.Call(api.UnitClass, unit)
    local race = Safe.Call(api.UnitRace, unit)
    local level = Safe.Number((Safe.Call(api.UnitLevel, unit)))
    local guild = api.GetGuildInfo and Safe.Call(api.GetGuildInfo, unit) or nil
    local faction = api.UnitFactionGroup and Safe.Call(api.UnitFactionGroup, unit) or nil
    local enemy = api.UnitCanAttack and Safe.Call(api.UnitCanAttack, "player", unit) or false
    return {
        key = key, name = Safe.String(name), className = Safe.String(className), classFile = Safe.String(classFile),
        race = Safe.String(race), level = level, guild = Safe.String(guild), faction = Safe.String(faction),
        enemy = enemy and true or false,
    }
end

-- Copies known snapshot fields into a saved record. Level -1 ("??") never overwrites a known level.
function Players.Merge(record, snapshot, now, zone)
    if not (record and snapshot) then return record end
    for _, field in ipairs({"className", "classFile", "race", "guild", "faction"}) do
        if snapshot[field] then record[field] = snapshot[field] end
    end
    if snapshot.level and (snapshot.level > 0 or not record.level) then record.level = snapshot.level end
    if snapshot.enemy ~= nil then record.enemy = snapshot.enemy end
    record.lastSeen = now or record.lastSeen
    record.lastZone = zone or record.lastZone
    return record
end

-- Session cache (not saved): the last snapshot of every player seen this session.
Players.seen, Players.seenCount = {}, 0

function Players.Remember(snapshot, now)
    if not snapshot then return end
    if not Players.seen[snapshot.key] then
        Players.seenCount = Players.seenCount + 1
        if Players.seenCount > Players.MAX_SEEN then Players.seen, Players.seenCount = {}, 1 end
    end
    snapshot.time = now
    Players.seen[snapshot.key] = snapshot
end

function Players.Recent(key)
    if not key then return nil end
    local snapshot = Players.seen[key]
    if snapshot then return snapshot end
    local folded = Players.Fold(key)
    for storedKey, entry in pairs(Players.seen) do
        if Players.Fold(storedKey) == folded then return entry end
    end
    return nil
end

-- Display text: "Name (Level 60 Orc Warrior, <Guild>)" with unknown parts left out.
function Players.Describe(record, L)
    if not record then return "" end
    local parts = {}
    if record.level then parts[#parts + 1] = record.level > 0 and (L.Level):format(record.level) or L.LevelUnknown end
    if record.race then parts[#parts + 1] = record.race end
    if record.className then parts[#parts + 1] = record.className end
    local text = table.concat(parts, " ")
    if record.guild then text = text ~= "" and (text .. ", <" .. record.guild .. ">") or ("<" .. record.guild .. ">") end
    return text
end

local _, addon = ...
local Players, Watchlist, Safe = addon.Players, addon.Watchlist, addon.Safe
-- Group roster, invites, whispers, channels and trades: who is it, and do they warn?
local Contacts = {}
addon.Contacts = Contacts

-- Record and reason ("listed" / "killer") for a key, or nil.
function Contacts.Lookup(players, key, settings)
    local record, storedKey = Players.Find(players, key)
    local why = Watchlist.Why(record, settings)
    if not why then return nil end
    return record, why, storedKey
end

-- Keys of everyone in your party or raid except you.
function Contacts.GroupKeys(api, ownRealm)
    local keys = {}
    local count = Safe.Number(Safe.Call(api.GetNumGroupMembers)) or 0
    if count == 0 then return keys end
    local raid = Safe.Call(api.IsInRaid)
    local prefix, last = raid and "raid" or "party", raid and count or count - 1
    for index = 1, last do
        local unit = prefix .. index
        if not Safe.Call(api.UnitIsUnit, unit, "player") then
            local name, realm = Safe.Call(api.UnitName, unit)
            local key = Players.Key(name, realm, ownRealm)
            if key and name ~= "Unknown" then keys[#keys + 1] = {key = key, unit = unit} end
        end
    end
    return keys
end

-- Compares the roster with the previous one: returns joined entries, left keys and the new set.
function Contacts.Diff(previous, current)
    local set, joined, left = {}, {}, {}
    for _, entry in ipairs(current) do
        local folded = Players.Fold(entry.key)
        set[folded] = entry.key
        if not previous[folded] then joined[#joined + 1] = entry end
    end
    for folded, key in pairs(previous) do
        if not set[folded] then left[#left + 1] = key end
    end
    return joined, left, set
end

local _, addon = ...
local Players = addon.Players
-- The watchlist: players you added yourself (any faction) with a reason and a note.
-- Killers are kept in the same records; Watchlist.Why decides whether one warns.
local Watchlist = {}
addon.Watchlist = Watchlist

Watchlist.REASONS = {"ganker", "ninja", "insult", "grief", "scam", "other"}
local valid = {}
for _, reason in ipairs(Watchlist.REASONS) do valid[reason] = true end

function Watchlist.IsReason(reason) return valid[reason] == true end

-- Adds or updates a player. Returns the record and its key.
function Watchlist.Add(players, key, reason, note, now, snapshot)
    if not key then return nil end
    local record, storedKey = Players.Find(players, key)
    if not record then
        record, storedKey = {name = key:match("^[^%-]+"), firstSeen = now}, key
        players[storedKey] = record
    end
    record.listed = record.listed or now
    record.reason = valid[reason] and reason or record.reason or "other"
    if note ~= nil then record.note = note ~= "" and note or nil end
    if snapshot then Players.Merge(record, snapshot, nil, nil) end
    return record, storedKey
end

-- Takes a player off the watchlist. Killer statistics stay unless forget is true.
function Watchlist.Remove(players, key, forget)
    local record, storedKey = Players.Find(players, key)
    if not record then return false end
    record.listed, record.reason, record.note = nil, nil, nil
    if forget or not record.kills or record.kills == 0 then players[storedKey] = nil end
    return true
end

function Watchlist.SetNote(players, key, note)
    local record = Players.Find(players, key)
    if not (record and record.listed) then return false end
    record.note = note and note ~= "" and note or nil
    return true
end

-- Why a record warns: "listed", "killer" or nil.
function Watchlist.Why(record, settings)
    if not record then return nil end
    if record.listed then return "listed" end
    if settings and settings.warnKillers and (record.kills or 0) >= (settings.killerThreshold or 2) then return "killer" end
    return nil
end

-- Sorted entries for the window. kind: "listed" or "killers".
function Watchlist.Entries(players, kind)
    local entries = {}
    for key, record in pairs(players) do
        if (kind == "listed" and record.listed) or (kind == "killers" and (record.kills or 0) > 0) then
            entries[#entries + 1] = {key = key, record = record}
        end
    end
    table.sort(entries, function(a, b)
        if kind == "killers" and (a.record.kills or 0) ~= (b.record.kills or 0) then
            return (a.record.kills or 0) > (b.record.kills or 0)
        end
        if kind == "listed" and (a.record.listed or 0) ~= (b.record.listed or 0) then
            return (a.record.listed or 0) > (b.record.listed or 0)
        end
        return Players.Fold(a.key) < Players.Fold(b.key)
    end)
    return entries
end

local _, addon = ...
-- SavedVariables layout (account-wide, so every character shares the lists):
-- ForeverGrudgeDB = {
--   version = 1,
--   settings = {...},
--   realms = {[realm] = {players = {[key] = record}, deaths = {death, ...}}},
--   errors = {entries = {...}},
-- }
local Store = {VERSION = 1, MAX_DEATHS = 500}
addon.Store = Store

Store.defaults = {
    warnNearby = true,      -- listed player shows up (nameplate, target, mouseover)
    warnGroup = true,       -- listed player in your group or invites you
    warnChat = true,        -- listed player whispers you, writes in a channel or opens a trade
    tagChat = true,         -- "[!]" in front of chat lines from listed players
    warnKillers = true,     -- killers with at least killerThreshold kills count as listed
    killerThreshold = 2,
    sound = true,
    cooldown = 300,         -- seconds between two warnings for the same player
    trackDeaths = true,
    language = "auto",
}

local function Table(value) return type(value) == "table" and value or {} end

-- Fills missing settings and tables; keeps everything already saved.
function Store.Prepare(db)
    db = Table(db)
    db.version = Store.VERSION
    db.settings = Table(db.settings)
    for key, value in pairs(Store.defaults) do
        if db.settings[key] == nil or type(db.settings[key]) ~= type(value) then db.settings[key] = value end
    end
    db.realms = Table(db.realms)
    db.errors = Table(db.errors)
    return db
end

function Store.Realm(db, realm)
    realm = realm or "?"
    local entry = Table(db.realms[realm])
    entry.players = Table(entry.players)
    entry.deaths = Table(entry.deaths)
    db.realms[realm] = entry
    return entry
end

function Store.AddDeath(realmData, death)
    table.insert(realmData.deaths, death)
    while #realmData.deaths > Store.MAX_DEATHS do table.remove(realmData.deaths, 1) end
    return death
end

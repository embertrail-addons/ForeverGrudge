local _, addon = ...
local Watchlist = addon.Watchlist
-- /fgrudge (and /fg): parsing is pure and tested; the actions live in addon.Actions.
local Commands = {}
addon.Commands = Commands

local function Words(text)
    local words = {}
    for word in tostring(text or ""):gmatch("%S+") do words[#words + 1] = word end
    return words
end

function Commands.Split(message)
    message = tostring(message or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local command, rest = message:match("^(%S+)%s*(.-)$")
    return command and command:lower() or "", rest or ""
end

-- "add [name] [reason] [note...]": without a name (or when the first word is a reason)
-- your target is meant. Returns name (or nil for target), reason, note.
function Commands.ParseAdd(rest)
    local words = Words(rest)
    local name
    if words[1] and not Watchlist.IsReason(words[1]:lower()) then name = table.remove(words, 1) end
    local reason = "other"
    if words[1] and Watchlist.IsReason(words[1]:lower()) then reason = table.remove(words, 1):lower() end
    local note = #words > 0 and table.concat(words, " ") or nil
    return name, reason, note
end

-- "note <name> <text>" -> name, text (text may be empty to clear the note).
function Commands.ParseNote(rest)
    local name, text = tostring(rest or ""):match("^(%S+)%s*(.-)$")
    return name, text
end

local toggles = {sound = "sound", nearby = "warnNearby", group = "warnGroup", chat = "warnChat", tag = "tagChat",
    killers = "warnKillers", deaths = "trackDeaths"}
Commands.TOGGLES = toggles

-- "sound on" / "killers 3" -> setting key, new value, or nil when not a setting command.
function Commands.ParseSetting(command, rest)
    local key = toggles[command]
    if not key then return nil end
    local value = Words(rest)[1]
    value = value and value:lower()
    if command == "killers" and tonumber(value) then return "killerThreshold", math.max(1, math.floor(tonumber(value))) end
    if value == "on" or value == "an" then return key, true end
    if value == "off" or value == "aus" then return key, false end
    return key, nil
end

function Commands.Help(L)
    return {L.HelpTitle, L.HelpShow, L.HelpAdd, L.HelpRemove, L.HelpNote, L.HelpUndo, L.HelpSettings, L.HelpTools}
end

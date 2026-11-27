local addonName, addon = ...
-- Runtime glue: saved data, events, warnings, killer evidence, actions and slash commands.
local Safe, Store, Players, Watchlist = addon.Safe, addon.Store, addon.Players, addon.Watchlist
local KillerGuess, Deaths, Alerts, Contacts = addon.KillerGuess, addon.Deaths, addon.Alerts, addon.Contacts
local Commands, ErrorLog = addon.Commands, addon.ErrorLog

local VERSION = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version") or "?"
local frame = CreateFrame("Frame")
local guess, alerts = KillerGuess.New(), Alerts.New()
local roster, lastHealth, ticker = {}, nil, nil
local runtime

local function L() return addon.L end
local function Now() return GetServerTime() end

local function Print(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffc0261dForever Grudge|r: " .. tostring(text)) end
end

local function Zone() return Safe.String(Safe.Call(GetRealZoneText)) end

local function InOpenWorld()
    local inInstance = Safe.Call(IsInInstance)
    return not inInstance
end

local function Refresh() if addon.Window then addon.Window.Refresh() end end

-- Warnings --------------------------------------------------------------------------

-- source: nearby / group / invite / whisper / channel / trade. target: offer the target button.
local function Warn(key, record, why, source, enemy, target)
    local settings = runtime.settings
    if not Alerts.Ready(alerts, key, source, Now(), settings.cooldown) then return end
    local text = Alerts.Text(L(), key, record, why, source)
    Print(text)
    addon.AlertFrame.Show(text, target and key or nil, enemy, settings.sound)
end

-- A unit came into view (nameplate, target, mouseover): remember it, update its record, warn.
local function Seen(unit)
    if not runtime then return end
    local snapshot = Players.Snapshot(_G, unit, runtime.realm)
    if not snapshot or Players.Fold(snapshot.key) == Players.Fold(runtime.player) then return end
    local now = Now()
    Players.Remember(snapshot, now)
    local record, why, key = Contacts.Lookup(runtime.realmData.players, snapshot.key, runtime.settings)
    local saved = Players.Find(runtime.realmData.players, snapshot.key)
    if saved then Players.Merge(saved, snapshot, now, Zone()) end
    if why and runtime.settings.warnNearby and (InOpenWorld() or not snapshot.enemy) then
        Warn(key, record, why, "nearby", snapshot.enemy, true)
    end
end

-- Killer evidence -------------------------------------------------------------------

local function TargetsMe(unit) return Safe.Call(UnitIsUnit, unit .. "target", "player") and true or false end

-- Adds evidence for every visible hostile player who has you targeted.
local function ScanAttackers(weight, includeTarget)
    if not (runtime and runtime.settings.trackDeaths) then return end
    local now, done = GetTime(), {}
    local function Check(unit, extra)
        local snapshot = Players.Snapshot(_G, unit, runtime.realm)
        if not (snapshot and snapshot.enemy) or done[snapshot.key] then return end
        local targeting = TargetsMe(unit)
        if targeting or extra then
            done[snapshot.key] = true
            Players.Remember(snapshot, Now())
            KillerGuess.Observe(guess, snapshot.key, now, targeting and weight or extra, snapshot)
        end
    end
    for index = 1, 40 do
        local unit = "nameplate" .. index
        if Safe.Call(UnitExists, unit) then Check(unit) end
    end
    Check("target", includeTarget and KillerGuess.WEIGHT_ATTACKED or nil)
    Check("mouseover")
    KillerGuess.Prune(guess, now)
end

local function HealthChanged()
    local health = Safe.Number(Safe.Call(UnitHealth, "player"))
    if health == nil then
        -- Secret health: the event itself is the only hint, so it counts half.
        ScanAttackers(KillerGuess.WEIGHT_DAMAGE / 2, true)
        return
    end
    if lastHealth and health < lastHealth then ScanAttackers(KillerGuess.WEIGHT_DAMAGE, true) end
    lastHealth = health
end

local function Place()
    local place = {zone = Zone(), subZone = Safe.String(Safe.Call(GetSubZoneText))}
    if C_Map and C_Map.GetBestMapForUnit then
        place.mapID = Safe.Number(Safe.Call(C_Map.GetBestMapForUnit, "player"))
        local position = place.mapID and Safe.Call(C_Map.GetPlayerMapPosition, place.mapID, "player")
        if position and position.GetXY then
            local x, y = Safe.Call(position.GetXY, position)
            place.x, place.y = Safe.Number(x), Safe.Number(y)
        end
    end
    return place
end

local function PlayerDied()
    if not (runtime and runtime.settings.trackDeaths) then return end
    ScanAttackers(KillerGuess.WEIGHT_DAMAGE, true)
    local result = InOpenWorld() and KillerGuess.Result(guess, GetTime()) or nil
    KillerGuess.Reset(guess)
    if not result then return end
    local myLevel = Safe.Number(Safe.Call(UnitLevel, "player"))
    local _, record, key = Deaths.Record(runtime.realmData, result, Now(), Place(), myLevel)
    if not record then return end
    local text = (result.sure and L().DeathLogged or L().DeathLoggedUnsure):format(key, record.kills)
    Print(text .. " " .. L().DeathUndoHint)
    Refresh()
end

local function StartCombat()
    if ticker or not (C_Timer and C_Timer.NewTicker) then return end
    lastHealth = Safe.Number(Safe.Call(UnitHealth, "player"))
    ticker = C_Timer.NewTicker(1, function() ErrorLog.Call("ticker", ScanAttackers, KillerGuess.WEIGHT_TARGETING) end)
end

local function StopCombat()
    if ticker then ticker:Cancel() ticker = nil end
    addon.AlertFrame.LeaveCombat()
end

-- Contacts --------------------------------------------------------------------------

local function Contact(name, source, enemy)
    if not (runtime and runtime.settings.warnChat) then return end
    local key = Players.Key(Safe.String(name), nil, runtime.realm)
    if not key or Players.Fold(key) == Players.Fold(runtime.player) then return end
    local record, why, storedKey = Contacts.Lookup(runtime.realmData.players, key, runtime.settings)
    if why then Warn(storedKey, record, why, source, enemy, false) end
end

local function GroupChanged()
    if not runtime then return end
    local joined, left, set = Contacts.Diff(roster, Contacts.GroupKeys(_G, runtime.realm))
    roster = set
    for _, key in ipairs(left) do Alerts.Forget(alerts, key, "group") end
    if not runtime.settings.warnGroup then return end
    for _, entry in ipairs(joined) do
        local snapshot = Players.Snapshot(_G, entry.unit, runtime.realm)
        if snapshot then Players.Remember(snapshot, Now()) end
        local record, why, key = Contacts.Lookup(runtime.realmData.players, entry.key, runtime.settings)
        if record and snapshot then Players.Merge(record, snapshot, Now(), Zone()) end
        if why then Warn(key, record, why, "group", false, true) end
    end
end

local function Invited(name)
    if not (runtime and runtime.settings.warnGroup) then return end
    local key = Players.Key(Safe.String(name), nil, runtime.realm)
    local record, why, storedKey = Contacts.Lookup(runtime.realmData.players, key, runtime.settings)
    if why then Warn(storedKey, record, why, "invite", false, false) end
end

-- "[!]" in front of chat lines from listed players.
local function ChatFilter(_, _, message, sender, ...)
    if not (runtime and runtime.settings.tagChat) then return false end
    if Safe.IsSecret(message) or Safe.IsSecret(sender) or type(message) ~= "string" then return false end
    local key = Players.Key(sender, nil, runtime.realm)
    local record = key and Players.Find(runtime.realmData.players, key)
    if not Watchlist.Why(record, runtime.settings) then return false end
    return false, "|cffff4030[!]|r " .. message, sender, ...
end

local CHAT_EVENTS = {"CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_GUILD"}

local function InstallChatFilter()
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if not add then return end
    for _, event in ipairs(CHAT_EVENTS) do pcall(add, event, ChatFilter) end
end

-- Actions (menus, window, commands) -------------------------------------------------

local Actions = {}
addon.Actions = Actions

local function TargetSnapshot()
    return Players.Snapshot(_G, "target", runtime.realm)
end

-- key nil: your target. unit: a unit token that shows this player (for class, race, level).
function Actions.Add(key, reason, note, unit)
    if not runtime then return end
    local snapshot = unit and Players.Snapshot(_G, unit, runtime.realm) or nil
    if not key then
        snapshot = TargetSnapshot()
        if not snapshot then Print(L().NeedTarget) return end
        key = snapshot.key
    end
    if Players.Fold(key) == Players.Fold(runtime.player) then Print(L().NotYourself) return end
    snapshot = snapshot or Players.Recent(key)
    local record, storedKey = Watchlist.Add(runtime.realmData.players, key, reason, note, Now(), snapshot)
    if not record then return end
    Print((L().Added):format(storedKey, L()["Reason_" .. record.reason] or record.reason))
    Refresh()
end

function Actions.Remove(key)
    if not runtime then return end
    if not key then local snapshot = TargetSnapshot() key = snapshot and snapshot.key end
    if key and Watchlist.Remove(runtime.realmData.players, key) then Print((L().Removed):format(key)) Refresh()
    else Print((L().NotListed):format(tostring(key or "?"))) end
end

function Actions.Forget(key)
    if key and Watchlist.Remove(runtime.realmData.players, key, true) then Print((L().Forgotten):format(key)) Refresh() end
end

function Actions.SetNote(key, text)
    if Watchlist.SetNote(runtime.realmData.players, key, text) then Print((L().NoteSaved):format(key)) Refresh()
    else Print((L().NotListed):format(tostring(key))) end
end

function Actions.PromptNote(key)
    local record = Players.Find(runtime.realmData.players, key)
    if not (record and record.listed) then return end
    addon.UnitMenu.PromptNote(key, record.note, function(text) Actions.SetNote(key, text) end)
end

function Actions.RemoveDeath(index)
    local death = Deaths.Remove(runtime.realmData, index)
    if death then Print((L().DeathRemoved):format(tostring(death.killer))) Refresh() else Print(L().NoDeaths) end
end

-- Slash commands --------------------------------------------------------------------

local function Setting(key, value)
    if value == nil then
        Print((L().SettingIs):format(key, tostring(runtime.settings[key])))
        return
    end
    runtime.settings[key] = value
    Print((L().SettingSet):format(key, tostring(value)))
end

local function Slash(message)
    if not runtime then return end
    local command, rest = Commands.Split(message)
    if command == "" or command == "show" then addon.Window.Toggle() return end
    if command == "add" then
        local name, reason, note = Commands.ParseAdd(rest)
        Actions.Add(name and Players.FromInput(name, runtime.realm), reason, note, name and nil or "target")
        return
    end
    if command == "remove" or command == "del" then
        Actions.Remove(rest ~= "" and Players.FromInput(rest, runtime.realm) or nil)
        return
    end
    if command == "note" then
        local name, text = Commands.ParseNote(rest)
        if name then Actions.SetNote(Players.FromInput(name, runtime.realm), text) else Print(L().HelpNote) end
        return
    end
    if command == "undo" then Actions.RemoveDeath() return end
    if command == "lang" then
        local language = ({de = "deDE", en = "enUS", auto = "auto"})[rest:lower()]
        if language then runtime.settings.language = language addon.SetLanguage(language) Print(L().LanguageSet) end
        return
    end
    if command == "selftest" then
        for _, line in ipairs((addon.SelfTest.Run(_G, L()))) do Print(line) end
        return
    end
    if command == "problem" then
        Print(("version=%s interface=%s"):format(VERSION, tostring(select(4, GetBuildInfo()))))
        for _, line in ipairs(ErrorLog.Summary()) do Print(line) end
        return
    end
    if command == "test" then
        addon.AlertFrame.Show(Alerts.Text(L(), "Beispiel", {level = 60, race = "Orc", className = "Rogue", kills = 3,
            listed = 1, reason = "ganker", note = L().TestNote}, "listed", "nearby"), nil, true, runtime.settings.sound)
        return
    end
    local key, value = Commands.ParseSetting(command, rest)
    if key then Setting(key, value) return end
    for _, line in ipairs(Commands.Help(L())) do Print(line) end
end

function ForeverGrudge_HandleBinding(action)
    if action == "toggle" then addon.Window.Toggle()
    elseif action == "add" then Actions.Add(nil, "other", nil, "target") end
end

-- Events ----------------------------------------------------------------------------

local handlers = {
    NAME_PLATE_UNIT_ADDED = function(unit) Seen(unit) end,
    PLAYER_TARGET_CHANGED = function() Seen("target") end,
    UPDATE_MOUSEOVER_UNIT = function() Seen("mouseover") end,
    UNIT_TARGET = function(unit)
        if type(unit) == "string" and not Safe.IsSecret(unit) and unit:find("^nameplate") and TargetsMe(unit) then
            ScanAttackers(KillerGuess.WEIGHT_TARGETING)
        end
    end,
    UNIT_HEALTH = function(unit) if unit == "player" then HealthChanged() end end,
    PLAYER_REGEN_DISABLED = StartCombat,
    PLAYER_REGEN_ENABLED = StopCombat,
    PLAYER_DEAD = PlayerDied,
    PLAYER_ALIVE = function() KillerGuess.Reset(guess) lastHealth = nil end,
    GROUP_ROSTER_UPDATE = GroupChanged,
    PARTY_INVITE_REQUEST = Invited,
    CHAT_MSG_WHISPER = function(_, sender) Contact(sender, "whisper", false) end,
    CHAT_MSG_CHANNEL = function(_, sender) Contact(sender, "channel", false) end,
    TRADE_SHOW = function() Contact(Safe.Call(UnitName, "NPC"), "trade", false) end,
    ADDON_ACTION_BLOCKED = function(name, action)
        if ErrorLog.Blocked("ADDON_ACTION_BLOCKED", name, action, addonName, Now()) then Print((L().BlockedAction):format(tostring(action))) end
    end,
    ADDON_ACTION_FORBIDDEN = function(name, action)
        if ErrorLog.Blocked("ADDON_ACTION_FORBIDDEN", name, action, addonName, Now()) then Print((L().BlockedAction):format(tostring(action))) end
    end,
}

local function Login()
    local realm = Safe.String(GetNormalizedRealmName and GetNormalizedRealmName()) or Safe.String(GetRealmName()) or "?"
    local db = ForeverGrudgeDB
    runtime = {db = db, realm = realm, realmData = Store.Realm(db, realm), settings = db.settings,
        player = Safe.String(UnitName("player")) or "?"}
    addon.runtime = runtime
    addon.SetLanguage(db.settings.language)
    BINDING_HEADER_FOREVERGRUDGE = "Forever Grudge"
    BINDING_NAME_FOREVERGRUDGE_TOGGLE = L().BindingToggle
    BINDING_NAME_FOREVERGRUDGE_ADD = L().BindingAdd
    _G["BINDING_NAME_CLICK ForeverGrudgeTargetButton:LeftButton"] = L().BindingTarget
    addon.AlertFrame.Create()
    addon.Tooltip.Install()
    addon.UnitMenu.Install()
    InstallChatFilter()
    for event in pairs(handlers) do pcall(frame.RegisterEvent, frame, event) end
    roster = select(3, Contacts.Diff({}, Contacts.GroupKeys(_G, realm)))
    SLASH_FOREVERGRUDGE1, SLASH_FOREVERGRUDGE2 = "/fgrudge", "/fg"
    SlashCmdList.FOREVERGRUDGE = function(message) ErrorLog.Call("slash", Slash, message) end
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= addonName then return end
        ForeverGrudgeDB = Store.Prepare(ForeverGrudgeDB)
        ErrorLog.Attach(ForeverGrudgeDB.errors)
        ErrorLog.version = VERSION
        return
    end
    if event == "PLAYER_LOGIN" then ErrorLog.Call(event, Login) return end
    local handler = handlers[event]
    if handler then ErrorLog.Call(event, handler, ...) end
end)
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")

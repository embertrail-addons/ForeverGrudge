-- Run from the addon folder: lua5.1 tests/run.lua
local addonName = "ForeverGrudge"
local passed = 0

local function equal(actual, expected, label)
    assert(actual == expected, ("%sExpected %s, got %s"):format(label and (label .. ": ") or "", tostring(expected), tostring(actual)))
end

local function test(name, run)
    run()
    passed = passed + 1
    print("PASS " .. name)
end

local function ReadFile(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("*a")
    file:close()
    return text
end

-- Loads every TOC file except the runtime bootstrap (it creates frames).
local tocFiles, interface = {}, nil
for line in io.lines(addonName .. ".toc") do
    interface = interface or line:match("^## Interface: (%d+)")
    if line:match("%.lua%s*$") then tocFiles[#tocFiles + 1] = (line:gsub("%s+$", ""):gsub("\\", "/")) end
end
equal(interface, "16001", "Interface")
date = date or os.date
local addon = {}
for _, path in ipairs(tocFiles) do
    if path ~= "Core/Bootstrap.lua" then assert(loadfile(path))(addonName, addon) end
end
addon.SetLanguage("enUS")
local L = addon.L
local P, W, G, D, S, A, C, M = addon.Players, addon.Watchlist, addon.KillerGuess, addon.Deaths, addon.Stats,
    addon.Alerts, addon.Contacts, addon.Marks

test("Keys drop the own realm and keep other realms", function()
    equal(P.Key("Grimbold", nil, "Forever"), "Grimbold")
    equal(P.Key("Grimbold-Forever", nil, "Forever"), "Grimbold")
    equal(P.Key("Grimbold", "Other Realm", "Forever"), "Grimbold-OtherRealm")
    equal(P.Key("Grimbold-OtherRealm", nil, "Other Realm"), "Grimbold")
    equal(P.Key("", nil, "Forever"), nil)
    equal(P.Key(nil), nil)
end)

test("Typed names are capitalized and umlauts fold for lookups", function()
    equal(P.FromInput("  grimbold ", "Forever"), "Grimbold")
    equal(P.FromInput("two words", "Forever"), nil)
    local players = {["Ärger"] = {listed = 1}}
    equal(P.Find(players, "ärger"), players["Ärger"])
    equal(P.Find(players, "ÄRGER"), players["Ärger"])
    equal(select(2, P.Find({Grimbold = {}}, "grimbold")), "Grimbold")
end)

local function FakeApi(units)
    return {
        UnitExists = function(unit) return units[unit] ~= nil end,
        UnitIsPlayer = function(unit) return units[unit] and units[unit].player end,
        UnitName = function(unit) return units[unit].name, units[unit].realm end,
        UnitClass = function(unit) return units[unit].class, units[unit].classFile end,
        UnitRace = function(unit) return units[unit].race end,
        UnitLevel = function(unit) return units[unit].level end,
        GetGuildInfo = function(unit) return units[unit].guild end,
        UnitFactionGroup = function(unit) return units[unit].faction end,
        UnitCanAttack = function(_, unit) return units[unit].enemy end,
        UnitIsUnit = function(a, b) return units[a] and units[a].is == b end,
        GetNumGroupMembers = function() return units.count or 0 end,
        IsInRaid = function() return units.raid end,
    }
end

test("Snapshots read player units, skip NPCs and treat secret values as unknown", function()
    local secret = {}
    issecretvalue = function(value) return value == secret end
    local api = FakeApi({
        nameplate1 = {player = true, name = "Grimbold", class = "Rogue", classFile = "ROGUE", race = "Orc", level = -1,
            guild = "Bloodfang", faction = "Horde", enemy = true},
        nameplate2 = {player = false, name = "Wolf"},
        nameplate3 = {player = true, name = secret},
        nameplate4 = {player = true, name = "Quietus", level = secret, enemy = false},
    })
    local snapshot = P.Snapshot(api, "nameplate1", "Forever")
    equal(snapshot.key, "Grimbold")
    equal(snapshot.level, -1)
    equal(snapshot.enemy, true)
    equal(snapshot.guild, "Bloodfang")
    equal(P.Snapshot(api, "nameplate2", "Forever"), nil)
    equal(P.Snapshot(api, "nameplate3", "Forever"), nil)
    equal(P.Snapshot(api, "nameplate4", "Forever").level, nil)
    equal(P.Snapshot(api, "nameplate9", "Forever"), nil)
    issecretvalue = nil
end)

test("Merging keeps a known level when the unit shows ??", function()
    local record = {level = 58}
    P.Merge(record, {level = -1, race = "Orc", enemy = true}, 100, "Arathi Highlands")
    equal(record.level, 58)
    equal(record.race, "Orc")
    equal(record.lastZone, "Arathi Highlands")
    P.Merge(record, {level = 60}, 101)
    equal(record.level, 60)
    local fresh = P.Merge({}, {level = -1}, 1)
    equal(fresh.level, -1)
end)

test("Watchlist adds, updates, removes and keeps killer statistics", function()
    local players = {}
    local record, key = W.Add(players, "Grimbold", "ninja", "took the Lionheart", 10)
    equal(key, "Grimbold")
    equal(record.reason, "ninja")
    W.Add(players, "grimbold", "nonsense", nil, 20)
    equal(record.reason, "ninja", "invalid reason keeps the old one")
    equal(record.note, "took the Lionheart")
    equal(record.listed, 10)
    equal(W.SetNote(players, "Grimbold", ""), true)
    equal(record.note, nil)
    equal(W.Why(record, {warnKillers = true, killerThreshold = 2}), "listed")
    record.kills = 3
    equal(W.Remove(players, "Grimbold"), true)
    equal(players.Grimbold.kills, 3, "killer statistics stay")
    equal(W.Why(players.Grimbold, {warnKillers = true, killerThreshold = 2}), "killer")
    equal(W.Why(players.Grimbold, {warnKillers = false}), nil)
    equal(W.Why({kills = 1}, {warnKillers = true, killerThreshold = 2}), nil)
    W.Remove(players, "Grimbold", true)
    equal(players.Grimbold, nil)
    W.Add(players, "Quietus", "insult", nil, 30)
    W.Remove(players, "Quietus")
    equal(players.Quietus, nil, "plain list entries disappear completely")
end)

test("Watchlist entries sort killers by kills and the list by newest first", function()
    local players = {A = {kills = 1}, B = {kills = 5}, C = {listed = 10}, D = {listed = 20, kills = 2}}
    local killers = W.Entries(players, "killers")
    equal(#killers, 3)
    equal(killers[1].key, "B")
    local listed = W.Entries(players, "listed")
    equal(#listed, 2)
    equal(listed[1].key, "D")
end)

test("Killer guess needs damage while targeted; targeting alone never counts", function()
    local state = G.New()
    for second = 1, 60 do G.Observe(state, "Watcher", second, G.WEIGHT_TARGETING) end
    equal(G.Result(state, 60), nil, "watching only")
    G.Observe(state, "Grimbold", 61, G.WEIGHT_DAMAGE, {key = "Grimbold", level = 60})
    local result = G.Result(state, 62)
    equal(result.key, "Grimbold")
    equal(result.sure, true)
    equal(result.snapshot.level, 60)
    equal(result.others[1], "Watcher")
    equal(G.Result(state, 62 + G.WINDOW + 1), nil, "too old")
end)

test("Killer guess is unsure when two players dealt similar damage", function()
    local state = G.New()
    G.Observe(state, "Alpha", 9, G.WEIGHT_DAMAGE)
    G.Observe(state, "Alpha", 10, G.WEIGHT_DAMAGE)
    G.Observe(state, "Beta", 10, G.WEIGHT_DAMAGE)
    G.Observe(state, "Alpha", 11, G.WEIGHT_DAMAGE)
    G.Observe(state, "Beta", 11, G.WEIGHT_DAMAGE)
    local result = G.Result(state, 11)
    equal(result.key, "Alpha")
    equal(result.sure, false)
    G.Prune(state, 100)
    equal(next(state.evidence), nil)
end)

test("Deaths count on the killer and can be removed again", function()
    local realm = addon.Store.Realm(addon.Store.Prepare(nil), "Forever")
    local death, record, key = D.Record(realm, {key = "Grimbold", sure = true, snapshot = {level = 60, classFile = "ROGUE",
        race = "Orc"}}, 1000, {zone = "Arathi Highlands", subZone = "Stromgarde", x = 0.5, y = 0.25}, 52)
    equal(key, "Grimbold")
    equal(record.kills, 1)
    equal(death.killerLevel, 60)
    equal(death.zone, "Arathi Highlands")
    D.Record(realm, {key = "Grimbold", sure = false, others = {"Quietus"}}, 2000, {zone = "Hillsbrad"}, 53)
    equal(record.kills, 2)
    equal(realm.deaths[2].others[1], "Quietus")
    equal(realm.deaths[2].killerLevel, 60, "level from the record")
    D.Remove(realm)
    equal(record.kills, 1)
    equal(record.lastKill, 1000)
    D.Remove(realm, 1)
    equal(realm.players.Grimbold, nil, "unlisted killer without kills is dropped")
    equal(D.Remove(realm), nil)
end)

test("Saved deaths are capped", function()
    local realm = addon.Store.Realm(addon.Store.Prepare(nil), "Forever")
    for index = 1, addon.Store.MAX_DEATHS + 5 do addon.Store.AddDeath(realm, {time = index}) end
    equal(#realm.deaths, addon.Store.MAX_DEATHS)
    equal(realm.deaths[1].time, 6)
end)

test("Store fills defaults and repairs wrong types without losing data", function()
    local db = addon.Store.Prepare({settings = {sound = false, cooldown = "x"}, realms = {Forever = {players = {A = {}}}}})
    equal(db.settings.sound, false)
    equal(db.settings.cooldown, 300)
    equal(db.settings.warnGroup, true)
    equal(addon.Store.Realm(db, "Forever").players.A ~= nil, true)
end)

test("Statistics find nemesis, zone, hour and ganks", function()
    local fixed = function(_, time) return time == 1 and "22" or "08" end
    local deaths = {
        {time = 1, killer = "Grimbold", zone = "Arathi", killerLevel = 60, myLevel = 50},
        {time = 2, killer = "Grimbold", zone = "Arathi", killerLevel = -1, myLevel = 50},
        {time = 3, killer = "Quietus", zone = "Hillsbrad", killerLevel = 51, myLevel = 50},
    }
    local summary = S.Summary(deaths, 10, fixed)
    equal(summary.total, 3)
    equal(summary.week, 3)
    equal(summary.nemesis, "Grimbold")
    equal(summary.nemesisKills, 2)
    equal(summary.zone, "Arathi")
    equal(summary.hour, 8)
    equal(summary.ganks, 2)
    equal(#S.ByKiller(deaths, "Grimbold"), 2)
    equal(S.ByKiller(deaths, "Grimbold")[1].time, 2)
end)

test("Warnings respect the cooldown per player and kind of contact", function()
    local state = A.New()
    equal(A.Ready(state, "Grimbold", "nearby", 0, 300), true)
    equal(A.Ready(state, "grimbold", "nearby", 100, 300), false)
    equal(A.Ready(state, "Grimbold", "group", 100, 300), true)
    equal(A.Ready(state, "Grimbold", "nearby", 301, 300), true)
    A.Forget(state, "Grimbold", "group")
    equal(A.Ready(state, "Grimbold", "group", 102, 300), true)
end)

test("Warning text names the player, kills, reason and note", function()
    local text = A.Text(L, "Grimbold", {level = 60, race = "Orc", className = "Rogue", kills = 3, listed = 1,
        reason = "ganker", note = "camps the flight master"}, "listed", "nearby")
    equal(text, "Grimbold (Level 60 Orc Rogue) is nearby · killed you 3x · Ganker: camps the flight master")
    equal(A.Text(L, "Quietus", {kills = 2}, "killer", "group"), "Quietus is in your group · killed you 2x · killed you before")
    addon.SetLanguage("deDE")
    equal(A.Text(L, "Quietus", {listed = 1, reason = "ninja"}, "listed", "invite"), "Quietus lädt dich in eine Gruppe ein · Ninja-Looter")
    addon.SetLanguage("enUS")
end)

test("Group roster reports joins and leaves", function()
    local api = FakeApi({count = 3, party1 = {name = "Grimbold"}, party2 = {name = "Quietus", realm = "Other"}})
    local keys = C.GroupKeys(api, "Forever")
    equal(#keys, 2)
    equal(keys[2].key, "Quietus-Other")
    local joined, left, set = C.Diff({}, keys)
    equal(#joined, 2)
    equal(#left, 0)
    joined, left = C.Diff(set, {keys[1]})
    equal(#joined, 0)
    equal(left[1], "Quietus-Other")
    equal(#C.GroupKeys(FakeApi({count = 0}), "Forever"), 0)
    local raid = FakeApi({count = 2, raid = true, raid1 = {name = "Me", is = "player"}, raid2 = {name = "Grimbold"}})
    equal(#C.GroupKeys(raid, "Forever"), 1)
end)

test("Lookup only returns players that warn", function()
    local players = {Grimbold = {listed = 1, reason = "grief"}, Quietus = {kills = 1}}
    local settings = {warnKillers = true, killerThreshold = 2}
    local record, why, key = C.Lookup(players, "grimbold", settings)
    equal(why, "listed")
    equal(key, "Grimbold")
    equal(record.reason, "grief")
    equal(C.Lookup(players, "Quietus", settings), nil)
end)

test("Mark macros target by exact name and refuse unsafe names", function()
    equal(M.Macro("Grimbold", 8), "/cleartarget\n/targetexact Grimbold\n/tm [exists] 8")
    equal(M.Macro("Grimbold-Other"), "/cleartarget\n/targetexact Grimbold-Other")
    equal(M.Macro("Bad\n/run x", 8), "")
    equal(M.Macro("Bad;x", 8), "")
    equal(M.Macro(nil), "")
end)

test("Commands parse add, note and settings", function()
    local Cmd = addon.Commands
    local command, rest = Cmd.Split("  ADD Grimbold ninja took the   loot ")
    equal(command, "add")
    local name, reason, note = Cmd.ParseAdd(rest)
    equal(name, "Grimbold")
    equal(reason, "ninja")
    equal(note, "took the loot")
    name, reason, note = Cmd.ParseAdd("ganker camps the inn")
    equal(name, nil, "reason first means target")
    equal(reason, "ganker")
    equal(note, "camps the inn")
    name, reason, note = Cmd.ParseAdd("")
    equal(name, nil)
    equal(reason, "other")
    equal(note, nil)
    name, note = Cmd.ParseNote("Grimbold")
    equal(name, "Grimbold")
    equal(note, "")
    local key, value = Cmd.ParseSetting("sound", "aus")
    equal(key, "sound")
    equal(value, false)
    key, value = Cmd.ParseSetting("killers", "3")
    equal(key, "killerThreshold")
    equal(value, 3)
    key, value = Cmd.ParseSetting("nearby", "")
    equal(key, "warnNearby")
    equal(value, nil)
    equal(Cmd.ParseSetting("unknown", "on"), nil)
end)

test("Window rows and header show players, deaths and statistics", function()
    local db = addon.Store.Prepare(nil)
    local realm = addon.Store.Realm(db, "Forever")
    W.Add(realm.players, "Quietus", "ninja", "Lionheart", 50, {level = 40, race = "Human", className = "Mage", classFile = "MAGE"})
    D.Record(realm, {key = "Grimbold", sure = false, others = {"Quietus"}, snapshot = {level = -1, classFile = "ROGUE"}}, 100,
        {zone = "Arathi", subZone = "Stromgarde"}, 40)
    local listed = addon.Window.Rows("listed", realm, L, os.date)
    equal(#listed, 1)
    equal(listed[1].key, "Quietus")
    equal(listed[1].right, "Ninja looter")
    local killers = addon.Window.Rows("killers", realm, L, os.date)
    equal(killers[1].right, "1x")
    local deaths = addon.Window.Rows("deaths", realm, L, os.date)
    equal(deaths[1].deathIndex, 1)
    assert(deaths[1].left:find("(?)", 1, true), "unsure deaths are marked")
    local header = addon.Window.Header(realm, L, 200, os.date)
    assert(header:find("Nemesis: Grimbold (1x)", 1, true), header)
    assert(header:find("1 ganks", 1, true), header)
    equal(addon.Window.Header(addon.Store.Realm(db, "Empty"), L, 0, os.date), L.HeaderEmpty)
end)

test("Tooltip lines show kills, reason and note", function()
    local lines = addon.Tooltip.Lines({kills = 2, lastKill = 0, listed = 1, reason = "scam", note = "fake trade"}, L,
        function() return "01.01.2026 12:00" end)
    equal(#lines, 3)
    equal(lines[1][1], "Killed you 2x · last 01.01.2026 12:00")
    equal(lines[2][1], "On your list: Scam")
    equal(#addon.Tooltip.Lines(nil, L), 0)
end)

test("Every used text exists in English and German", function()
    local english, german = addon.locales.enUS, addon.locales.deDE
    for key in pairs(english) do assert(rawget(german, key), "German text missing: " .. key) end
    for key in pairs(german) do assert(english[key], "German text without English: " .. key) end
    local dynamic = {Reason_ = true, Source_ = true, Tab_ = true, Empty_ = true}
    for _, path in ipairs(tocFiles) do
        local source = ReadFile(path)
        for key in source:gmatch("L%(%)%.([%a_][%w_]*)") do assert(english[key], path .. " uses missing text " .. key) end
        for key in source:gmatch("[^%w_]L%.([%a_][%w_]*)") do assert(english[key], path .. " uses missing text " .. key) end
        for prefix in source:gmatch("L%(?%)?%[\"([%a_]+)\"") do assert(dynamic[prefix], path .. " unknown dynamic text " .. prefix) end
    end
    for _, reason in ipairs(W.REASONS) do assert(english["Reason_" .. reason], reason) end
    for source in pairs(A.SOURCES) do assert(english["Source_" .. source], source) end
    for _, kind in ipairs(addon.Window.TABS) do assert(english["Tab_" .. kind] and english["Empty_" .. kind], kind) end
end)

test("Guard: no combat log and no raid marks set from addon code (forbidden on WoW Forever)", function()
    for _, path in ipairs(tocFiles) do
        local source = ReadFile(path):gsub("%-%-[^\n]*", "")
        assert(not source:find("COMBAT_LOG_EVENT", 1, true), path .. " registers the combat log")
        assert(not source:find("CombatLogGetCurrentEventInfo", 1, true), path .. " reads the combat log")
        assert(not source:find("SetRaidTarget%s*%("), path .. " calls SetRaidTarget")
        assert(not source:find("TargetUnit%s*%("), path .. " calls TargetUnit")
    end
end)

test("TOC lists every Lua file of the addon", function()
    local listed = {}
    for _, path in ipairs(tocFiles) do listed[path] = true end
    for _, folder in ipairs({"Core", "UI"}) do
        local pipe = io.popen((package.config:sub(1, 1) == "\\" and 'dir /b "%s"' or 'ls "%s"'):format(folder))
        if pipe then
            for name in pipe:lines() do
                if name:match("%.lua$") then assert(listed[folder .. "/" .. name], folder .. "/" .. name .. " is not in the TOC") end
            end
            pipe:close()
        end
    end
end)

test("Bootstrap runs login, warnings, a PvP death and slash commands with a stubbed client", function()
    local env = setmetatable({}, {__index = _G})
    env._G = env
    local frames, printed, sounds = {}, {}, 0
    local function Widget()
        local widget = {shown = false, attributes = {}, scripts = {}}
        return setmetatable(widget, {__index = function(self, key)
            if key == "IsShown" then return function() return self.shown end end
            if key == "Show" then return function() self.shown = true end end
            if key == "Hide" then return function() self.shown = false end end
            if key == "SetShown" then return function(_, value) self.shown = value and true or false end end
            if key == "SetAttribute" then return function(_, name, value) self.attributes[name] = value end end
            if key == "SetScript" then return function(_, name, fn) self.scripts[name] = fn end end
            if key == "SetText" then return function(_, value) self.text = value end end
            if key == "GetStringHeight" then return function() return 14 end end
            if key == "IsShown" then return function() return self.shown end end
            if key:match("^Create") then return function() return Widget() end end
            return function() end
        end})
    end
    local units = {
        player = {player = true, name = "Me", level = 50, health = 1000},
        target = nil,
        nameplate1 = {player = true, name = "Grimbold", class = "Rogue", classFile = "ROGUE", race = "Orc", level = 60,
            enemy = true, targetsMe = true},
    }
    env.CreateFrame = function() local widget = Widget() frames[#frames + 1] = widget return widget end
    env.UIParent, env.GameTooltip, env.UISpecialFrames = Widget(), Widget(), {}
    env.DEFAULT_CHAT_FRAME = {AddMessage = function(_, text) printed[#printed + 1] = text end}
    env.GetServerTime, env.GetTime = function() return 1000 end, function() return env.clock or 0 end
    env.GetRealmName, env.GetLocale, env.GetBuildInfo = function() return "Forever" end, function() return "enUS" end,
        function() return "1.60.1", "1", "", 16001 end
    env.InCombatLockdown, env.IsInInstance = function() return false end, function() return false end
    env.GetRealZoneText, env.GetSubZoneText = function() return "Arathi Highlands" end, function() return "Stromgarde" end
    env.C_Timer = {After = function() end, NewTicker = function() return {Cancel = function() end} end}
    env.C_Map = {GetBestMapForUnit = function() return 1417 end,
        GetPlayerMapPosition = function() return {GetXY = function() return 0.4, 0.6 end} end}
    env.SOUNDKIT, env.PlaySound = {RAID_WARNING = 1, READY_CHECK = 2}, function() sounds = sounds + 1 end
    env.SlashCmdList = {}
    env.UnitExists = function(unit) return units[unit] ~= nil end
    env.UnitIsPlayer = function(unit) return units[unit] and units[unit].player end
    env.UnitName = function(unit) return units[unit] and units[unit].name end
    env.UnitClass = function(unit) return units[unit].class, units[unit].classFile end
    env.UnitRace = function(unit) return units[unit].race end
    env.UnitLevel = function(unit) return units[unit].level end
    env.UnitCanAttack = function(_, unit) return units[unit].enemy end
    env.UnitHealth = function(unit) return units[unit].health end
    env.UnitIsUnit = function(a, b)
        local base = a:match("^(.-)target$")
        if base and base ~= "" then return units[base] and units[base].targetsMe and b == "player" end
        return a == b
    end
    env.GetNumGroupMembers, env.IsInRaid = function() return 0 end, function() return false end
    env.date = os.date
    local loaded = {}
    for _, path in ipairs(tocFiles) do setfenv(assert(loadfile(path)), env)(addonName, loaded) end
    local bootstrap = frames[1]
    local fire = bootstrap.scripts.OnEvent
    fire(bootstrap, "ADDON_LOADED", addonName)
    fire(bootstrap, "PLAYER_LOGIN")
    local db = env.ForeverGrudgeDB
    equal(type(db.realms.Forever), "table")
    local slash = env.SlashCmdList.FOREVERGRUDGE
    slash("add Grimbold ganker camps the inn")
    equal(db.realms.Forever.players.Grimbold.reason, "ganker")
    fire(bootstrap, "NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert(printed[#printed]:find("Grimbold (Level 60 Orc Rogue) is nearby", 1, true), printed[#printed])
    equal(sounds, 1)
    local button = frames[3]
    equal(button.attributes.macrotext, "/cleartarget\n/targetexact Grimbold\n/tm [exists] 8")
    fire(bootstrap, "PLAYER_REGEN_DISABLED")
    env.clock = 5
    units.player.health = 600
    fire(bootstrap, "UNIT_HEALTH", "player")
    units.player.health = 0
    fire(bootstrap, "PLAYER_DEAD")
    local deaths = db.realms.Forever.deaths
    equal(#deaths, 1)
    equal(deaths[1].killer, "Grimbold")
    equal(deaths[1].zone, "Arathi Highlands")
    equal(db.realms.Forever.players.Grimbold.kills, 1)
    slash("undo")
    equal(#deaths, 0)
    slash("sound off")
    equal(db.settings.sound, false)
    slash("remove Grimbold")
    equal(db.realms.Forever.players.Grimbold, nil)
    slash("")
    slash("selftest")
    slash("help")
    fire(bootstrap, "PLAYER_REGEN_ENABLED")
end)

print(("%d tests passed"):format(passed))
